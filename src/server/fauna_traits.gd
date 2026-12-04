class_name FaunaTraits
extends RefCounted
## Traços de comportamento da fauna (bestiário §3.1, §4): regras de grupo usadas por
## Animal e Wolf no servidor. Knobs em data/fauna/especies.json → tracos_cfg.


static func cfg() -> Dictionary:
	return Catalog.load_json(Fauna.DATA).get("tracos_cfg", {})


static func has(def: Dictionary, trait_name: String) -> bool:
	return trait_name in def.get("tracos", [])


## O bicho tem `evita:<espécie>`? Devolve a espécie evitada ou "".
static func avoids(def: Dictionary) -> String:
	for t: Variant in def.get("tracos", []):
		if String(t).begins_with("evita:"):
			return String(t).get_slice(":", 1)
	return ""


## Alarme e manada: quem foge avisa. Presas com `alarme` num raio (×clima) e membros da
## mesma manada fogem da mesma ameaça. Devolve quantos avisou.
static func alarm(source: Node3D, threat: Node3D, alarm_factor: float, tree: SceneTree) -> int:
	var c: Dictionary = cfg()
	var def: Dictionary = source.get("_def")
	var r_alarm: float = float(c.get("alarme_raio", 6.0)) * alarm_factor if has(def, "alarme") else 0.0
	var r_herd: float = float(c.get("manada_raio", 8.0)) if has(def, "manada") else 0.0
	var n: int = 0
	for a: Node in tree.get_nodes_in_group("animals"):
		if a == source or a.is_dead() or a.get("_target") != null:
			continue
		var other: Dictionary = a.get("_def")
		if int(other.get("temperament", 0)) != Fauna.Temperament.FOGE:
			continue
		var d: float = (a as Node3D).position.distance_to(source.position)
		var herd: bool = r_herd > 0.0 and a.get("species") == source.get("species") and d <= r_herd
		if herd or (r_alarm > 0.0 and has(other, "presa") and d <= r_alarm):
			a.set("_target", threat)
			n += 1
	return n


## Predador vivo mais perto (lobo e bicho com `predador`), ou null. Um bicho com `caca:<sp>`
## só assusta essas espécies (raposa só caça coelho); `prey` é a espécie de quem foge.
static func nearest_predator(pos: Vector3, radius: float, tree: SceneTree, prey: String = "") -> Node3D:
	var best: Node3D = null
	var best_d: float = radius
	var cands: Array[Node] = tree.get_nodes_in_group("wolves")
	for a: Node in tree.get_nodes_in_group("animals"):
		var def: Variant = a.get("_def")
		if def is Dictionary and has(def, "predador") and hunts(def, prey):
			cands.append(a)
	for w: Node in cands:
		if w.is_dead():
			continue
		var d: float = (w as Node3D).position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = w
	return best


## O predador caça `prey`? Sem nenhum `caca:` caça qualquer presa.
static func hunts(def: Dictionary, prey: String) -> bool:
	var any: bool = false
	for t: Variant in def.get("tracos", []):
		if String(t).begins_with("caca:"):
			any = true
			if String(t).substr(5) == prey:
				return true
	return not any


## Presa viva mais perto para um predador caçar.
static func nearest_prey(pos: Vector3, radius: float, tree: SceneTree) -> Node3D:
	var best: Node3D = null
	var best_d: float = radius
	for a: Node in tree.get_nodes_in_group("animals"):
		if a.is_dead() or not has(a.get("_def"), "presa"):
			continue
		var d: float = (a as Node3D).position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = a
	return best


## Membros vivos da mesma matilha/manada (meta "pack"), sem o próprio.
static func mates(node: Node, tree: SceneTree, group: String = "wolves") -> Array[Node3D]:
	var out: Array[Node3D] = []
	if not node.has_meta("pack"):
		return out
	for o: Node in tree.get_nodes_in_group(group):
		if o != node and o.has_meta("pack") and o.get_meta("pack") == node.get_meta("pack") and not o.is_dead():
			out.append(o)
	return out


## Moral da matilha (bestiário §4): recua quando vivos/iniciais < 0,5 e o alfa morreu, ou
## quando um membro sozinho fica com menos de 25% de vida.
static func pack_breaks(node: Node3D, hp_ratio: float, tree: SceneTree) -> bool:
	if not node.has_meta("pack"):
		return false
	var c: Dictionary = cfg()
	var alive: Array[Node3D] = mates(node, tree)
	var total: int = int(node.get_meta("pack_size", 1))
	var alpha_alive: bool = node.get_meta("alfa", false) or alive.any(func(m: Node3D) -> bool: return m.get_meta("alfa", false))
	if float(alive.size() + 1) / maxf(float(total), 1.0) < float(c.get("moral_vivos", 0.5)) and not alpha_alive:
		return true
	var near: bool = alive.any(func(m: Node3D) -> bool:
		return m.position.distance_to(node.position) <= float(c.get("moral_sozinho_raio", 6.0)))
	return not near and hp_ratio < float(c.get("moral_sozinho_vida", 0.25))


## Ponto de cerco: cada membro mira um ângulo diferente em volta do alvo (bestiário §3.1).
static func encircle_point(node: Node, target: Node3D, reach: float, tree: SceneTree) -> Vector3:
	var all: Array[Node3D] = mates(node, tree)
	all.append(node as Node3D)
	if all.size() <= 1:
		return target.position
	all.sort_custom(func(a: Node3D, b: Node3D) -> bool: return str(a.name) < str(b.name))
	var i: int = all.find(node)
	var ang: float = TAU * float(i) / float(all.size())
	return target.position + Vector3(cos(ang), 0, sin(ang)) * reach * 0.8
