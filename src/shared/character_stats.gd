class_name CharacterStats
extends RefCounted
## Estado de um personagem: classe, nível, XP, vida, mana, estamina e poções.
##
## Lógica pura (sem nós), usada pelo servidor para aplicar as regras e serializada
## com to_dict()/from_dict() para o cliente desenhar o HUD.

signal leveled_up(new_level: int)
## Mudou algo que precisa ser gravado na hora (XP, nível, classe, ouro).
signal progressed

const MAX_GOLD: int = 999_999  # economia §3.1 (o valor em dados manda; este é o padrão)


## Teto de ouro por personagem (data/economia/economia.json).
static func max_gold() -> int:
	return int(Catalog.load_json(Items.ECONOMY_DATA).get("ouro_max", MAX_GOLD))

var class_id: int = GameClasses.Id.VAGANTE
var level: int = 1
var xp: int = 0  ## XP dentro do nível atual (0 .. xp_to_next - 1)
var hp: float = 0.0
var mana: float = 0.0
var stamina: float = 0.0
var gold: int = 0
## Exposição (a Queima) de quem nasceu sem Graça: 0 a Exposure.MAX. Ver Exposure.
var exposure: float = 0.0
## Queimado: chegou ao máximo de Exposição e ainda não baixou de Exposure.RECOVER_BELOW.
var burned: bool = false
## Carga de Corrente de quem nasceu sem Graça (0 a Circuits.MAX_CHARGE). Ver Circuits.
var charge: float = 0.0
## Pet domado (D17): {species, level, xp, hunger}; vazio = nenhum. Ver Pets.
var pet: Dictionary = {}
## Missões: {id: {state, count}}. Ver Quests.
var quests: Dictionary = {}
## Estado narrativo: {flags, rep, codex, dreams, chapter} (historia-e-progressao §3.9).
var story: Dictionary = Quests.fresh_story()
## Ofícios (D10): {ofício: [nível, xp]}. Ver Crafts.
var crafts: Dictionary = Crafts.fresh()
## Aparência (Appearance) e se a criação já foi feita (D2, D18).
var appearance: Dictionary = Appearance.default_look()
var customized: bool = false
## Skills (D5): id -> rank; barra de atalhos (D8): ids por slot ("" = vazio).
var skills: Dictionary = {}
## Escolha no rank 3 das básicas (§3.6): id -> "a" ou "b".
var variants: Dictionary = {}
var skill_bar: Array = Skills.empty_bar()
## Só no servidor: recarga restante por skill (s). Não é gravada.
var skill_cooldowns: Dictionary = {}
var potion_cooldown: float = 0.0
var attack_cooldown: float = 0.0


func _init() -> void:
	refill()


## Bônus dos feitios do equipamento vestido (Items.gear_bonus; o Player atualiza).
var gear_bonus: Dictionary = {}


func max_hp() -> int:
	return floori(GameClasses.max_hp(class_id, level) * Exposure.hp_factor(burned)) + int(gear_bonus.get("max_hp", 0))


func max_mana() -> int:
	return GameClasses.max_resource(class_id, level) + int(gear_bonus.get("max_mana", 0)) if GameClasses.uses_mana(class_id) else 0


func max_stamina() -> int:
	if not GameClasses.uses_stamina(class_id):
		return 0
	return floori(GameClasses.max_resource(class_id, level) * Exposure.stamina_factor(exposure)) + int(gear_bonus.get("max_stamina", 0))


## Fator da Exposição ganha (feitio Isolada; itens §3.3).
func _exposure_gain() -> float:
	return 1.0 - int(gear_bonus.get("exposure_pct", 0)) / 100.0


func is_dead() -> bool:
	return hp <= 0.0


func refill() -> void:
	hp = max_hp()
	mana = max_mana()
	stamina = max_stamina()


## Ritmo por nascimento (classes §3.1): s desde o último gasto de estamina/mana e Exausto.
var since_stamina_spend: float = 99.0
var since_mana_spend: float = 99.0
var exhausted_left: float = 0.0
## O próximo básico sai sem custo (dado pelo Exausto).
var free_basic: bool = false
var _last_stamina: float = -1.0
var _last_mana: float = -1.0


func is_exhausted() -> bool:
	return exhausted_left > 0.0


## Em Calma (com Graça): CALM_DELAY s sem gastar mana (+ atraso do clima).
func in_calm(extra_delay: float = 0.0) -> bool:
	return since_mana_spend >= GameClasses.CALM_DELAY + extra_delay


## `regen_stamina` = false com carga pesada (D9). `climate`: multiplicadores do clima no
## recurso (habilidades §3.8): {estamina, mana_calma, calm_delay}.
var _bond_acc: Dictionary = {}


func tick(delta: float, regen_stamina: bool = true, climate: Dictionary = {}) -> void:
	potion_cooldown = maxf(0.0, potion_cooldown - delta)
	for id: String in skill_cooldowns.keys():
		skill_cooldowns[id] -= delta
		if skill_cooldowns[id] <= 0.0:
			skill_cooldowns.erase(id)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	if not pet.is_empty():
		pet["hunger"] = maxf(0.0, float(pet["hunger"]) - Pets.HUNGER_PER_SECOND * delta)
		if Pets.tick_bond(pet, _bond_acc, delta) != 0:  # vínculo com o dono online (pets F5)
			progressed.emit()
	if is_dead():
		return
	if exposure > 0.0:
		_set_exposure(Exposure.after_decay(exposure, delta))
	hp = minf(max_hp(), hp + GameClasses.HP_REGEN * delta)
	# Gasto desde o último tick reinicia os contadores; zerar a estamina causa Exausto.
	if _last_stamina >= 0.0 and stamina < _last_stamina - 0.0001:
		since_stamina_spend = 0.0
		if stamina <= 0.0001 and GameClasses.uses_stamina(class_id):
			exhausted_left = GameClasses.EXHAUSTED_TIME
			free_basic = true
	if _last_mana >= 0.0 and mana < _last_mana - 0.0001:
		since_mana_spend = 0.0
	since_stamina_spend += delta
	since_mana_spend += delta
	exhausted_left = maxf(0.0, exhausted_left - delta)
	var calm: bool = in_calm(float(climate.get("calm_delay", 0.0)))
	var mana_rate: float = GameClasses.MANA_REGEN_CALM * maxf(GameClasses.CLIMATE_RESOURCE_MIN, float(climate.get("mana_calma", 1.0))) \
		if calm else GameClasses.MANA_REGEN
	mana = minf(max_mana(), mana + mana_rate * delta)
	if regen_stamina and since_stamina_spend >= GameClasses.STAMINA_REGEN_DELAY:
		var k: float = maxf(GameClasses.CLIMATE_RESOURCE_MIN, float(climate.get("estamina", 1.0)))
		stamina = minf(max_stamina(), stamina + GameClasses.STAMINA_REGEN * k * delta)
	_last_stamina = stamina
	_last_mana = mana


func take_damage(amount: float) -> void:
	hp = maxf(0.0, hp - amount)


## Morte: quem nasceu sem Graça ganha Exposição. Retorna quanto ganhou.
func on_death() -> float:
	if has_grace():
		return 0.0
	var before: float = exposure
	_set_exposure(exposure + (Exposure.after_death(exposure) - exposure) * _exposure_gain())
	progressed.emit()
	return exposure - before


## Trata a Exposição com o ouro que der (Exposure.TREAT_PRICE_PER_POINT por ponto).
## Retorna quantos pontos tratou (0 se não havia o que tratar ou faltou ouro).
func treat_exposure() -> int:
	var points: int = mini(Exposure.treat_points(exposure), gold / Exposure.TREAT_PRICE_PER_POINT)
	if points <= 0:
		return 0
	gold -= points * Exposure.TREAT_PRICE_PER_POINT
	gold_moved.emit(-points * Exposure.TREAT_PRICE_PER_POINT, "ilsa")
	_set_exposure(maxf(0.0, exposure - points))
	progressed.emit()
	return points


## Carga máxima: só quem nasceu sem Graça absorve Corrente.
func max_charge() -> int:
	return 0 if has_grace() else int(Circuits.MAX_CHARGE)


## Soma Carga (até o máximo). Retorna quanto entrou.
func add_charge(amount: float) -> float:
	var before: float = charge
	charge = clampf(charge + amount, 0.0, max_charge())
	return charge - before


## Grau e feitio Isolado de cada circuito encaixado (itens §3.10): id -> {q, iso}.
var circuit_quality: Dictionary = {}
const CIRCUITS_KEY: String = "_circuitos"


## Gasta Carga num circuito: conduzir a Corrente sem teia soma Exposição (pelo grau do
## circuito encaixado, itens F4.4).
func spend_charge(amount: float, circuit: String = "") -> void:
	charge = maxf(0.0, charge - amount)
	var cq: Dictionary = circuit_quality.get(circuit, {})
	var per_use: float = Circuits.exposure_per_use(int(cq.get("q", -1)), bool(cq.get("iso", false)))
	_set_exposure(exposure + per_use * _exposure_gain())


## Soma XP no ofício. Retorna quantos níveis do ofício subiu.
func add_craft_xp(id: String, amount: int) -> int:
	var gained: int = Crafts.add_xp(crafts, id, amount)
	progressed.emit()
	return gained


## Muda a Exposição, atualiza o estado Queimado e corta vida e estamina aos máximos novos.
func _set_exposure(value: float) -> void:
	exposure = clampf(value, 0.0, Exposure.MAX)
	burned = Exposure.burned_after(exposure, burned)
	hp = minf(hp, max_hp())
	stamina = minf(stamina, max_stamina())


func heal(amount: float) -> void:
	if not is_dead():
		hp = minf(max_hp(), hp + amount)


## Soma XP e sobe quantos níveis couberem. Retorna quantos níveis subiu.
func add_xp(amount: int) -> int:
	var gained: int = 0
	xp += amount
	while level < Progression.MAX_LEVEL and xp >= Progression.xp_to_next(level):
		xp -= Progression.xp_to_next(level)
		level += 1
		gained += 1
	if level >= Progression.MAX_LEVEL:
		xp = 0
	if gained > 0:
		refill()
		leveled_up.emit(level)
	if amount != 0:
		progressed.emit()
	return gained


## Motivo pelo qual a poção não pode ser usada, ou "" se pode. A posse do item é
## conferida no inventário (Player.server_use_potion).
func potion_block_reason(kind: int) -> String:
	if not Items.POTIONS.has(kind):
		return "Item desconhecido."
	if is_dead():
		return "Você está caído."
	if potion_cooldown > 0.0:
		return "Aguarde a recarga."
	match kind:
		Items.Potion.VIDA:
			if hp >= max_hp():
				return "Vida já está cheia."
		Items.Potion.MANA:
			if max_mana() == 0:
				return "%s não usa mana." % GameClasses.display_name(class_id)
			if mana >= max_mana():
				return "Mana já está cheia."
		Items.Potion.ESTAMINA:
			if max_stamina() == 0:
				return "%s não usa estamina." % GameClasses.display_name(class_id)
			if stamina >= max_stamina():
				return "Estamina já está cheia."
	return ""


## Aplica o efeito da poção se possível (sem gastar o item). Retorna "" ou o motivo.
func drink_potion(kind: int, mult: float = 1.0) -> String:
	var reason: String = potion_block_reason(kind)
	if reason != "":
		return reason
	var amount: float = Items.POTIONS[kind]["restore"] * mult  # grau de quem fez (itens §3.5)
	match kind:
		Items.Potion.VIDA:
			hp = minf(max_hp(), hp + amount)
		Items.Potion.MANA:
			mana = minf(max_mana(), mana + amount)
		Items.Potion.ESTAMINA:
			stamina = minf(max_stamina(), stamina + amount)
	potion_cooldown = Items.POTION_COOLDOWN
	return ""


## Custo e recurso do ataque básico. Retorna "" se pode atacar, ou o motivo.
func attack_block_reason() -> String:
	if is_dead():
		return "Você está caído."
	if attack_cooldown > 0.0:
		return "cooldown"
	var cost: float = basic_cost()
	if GameClasses.uses_mana(class_id) and mana < cost:
		return "Mana insuficiente."
	if GameClasses.uses_stamina(class_id) and stamina < cost and not free_basic:
		return "Estamina insuficiente."
	return ""


## Custo do básico agora: metade com Graça e mana baixa (§3.1 com Graça 3).
func basic_cost() -> float:
	var cost: float = float(GameClasses.get_def(class_id)["cost"])
	if GameClasses.uses_mana(class_id) and mana < max_mana() * GameClasses.GRACE_LOW_MANA:
		cost *= 0.5
	return cost


## Paga o custo do ataque e inicia a recarga. Chame só se attack_block_reason() == "".
func spend_attack(cooldown_mult: float = 1.0) -> void:
	var d: Dictionary = GameClasses.get_def(class_id)
	if GameClasses.uses_mana(class_id):
		mana -= basic_cost()
	elif free_basic:
		free_basic = false  # Exausto: este sai sem custo
	else:
		stamina = maxf(0.0, stamina - basic_cost())
	attack_cooldown = d["cooldown"] * cooldown_mult * (1.0 - int(gear_bonus.get("basic_cd_pct", 0)) / 100.0)  # Ligeira


## Se nasceu com Graça (deriva da classe; a Graça não muda).
func has_grace() -> bool:
	return GameClasses.has_grace(class_id)


## Define o nascimento na criação: com Graça vira o Vagante de mana (VAGANTE_GRACA), sem Graça
## fica Vagante de estamina.
## Só vale no nível 1 e antes de evoluir; retorna "" ou o motivo.
func choose_birth(grace: bool) -> String:
	if not GameClasses.is_start_class(class_id) or level > 1:
		return "O nascimento só se escolhe na criação."
	class_id = GameClasses.start_class(grace)
	refill()
	return ""


func can_evolve() -> bool:
	return GameClasses.is_start_class(class_id) and level >= Progression.EVOLUTION_LEVEL


## Motivo pelo qual não pode evoluir para `target`, ou "" se pode.
func evolve_block_reason(target: int) -> String:
	if not GameClasses.is_start_class(class_id):
		return "Você já escolheu sua classe."
	if level < Progression.EVOLUTION_LEVEL:
		return "Volte quando chegar ao nível %d." % Progression.EVOLUTION_LEVEL
	if not GameClasses.is_evolution(target):
		return "Classe inválida."
	if not target in GameClasses.evolutions_of(class_id):
		return "Quem nasceu %s Graça não segue o caminho do %s." \
			% ["com" if has_grace() else "sem", GameClasses.display_name(target)]
	if gold < Progression.EVOLUTION_PRICE:
		return "Faltam %d de ouro." % (Progression.EVOLUTION_PRICE - gold)
	return ""


func evolve(target: int) -> String:
	var reason: String = evolve_block_reason(target)
	if reason != "":
		return reason
	gold -= Progression.EVOLUTION_PRICE  # grava junto da classe no mesmo save (ADR-0002)
	gold_moved.emit(-Progression.EVOLUTION_PRICE, "evolucao")
	class_id = target
	refill()
	progressed.emit()
	return ""


func to_dict() -> Dictionary:
	return {
		"class_id": class_id,
		"level": level,
		"xp": xp,
		"xp_next": Progression.xp_to_next(level),
		"hp": int(ceil(hp)),
		"max_hp": max_hp(),
		"mana": int(mana),
		"max_mana": max_mana(),
		"stamina": int(stamina),
		"max_stamina": max_stamina(),
		"potion_cd": snappedf(potion_cooldown, 0.1),
		"graca": has_grace(),
		"exposicao": int(ceil(exposure)),
		"queimado": burned,
		"oficios": crafts.duplicate(true),
		"carga": int(charge),
		"pet": {} if pet.is_empty() else {"especie": pet["species"], "nivel": pet["level"], "fome": int(pet["hunger"])},
		"max_carga": max_charge(),
		"aparencia": appearance.duplicate(),
		"sexo": appearance["sexo"],
		"criado": customized,
		"skills": skills.duplicate(),
		"variantes": variants.duplicate(),
		"bar": skill_bar.duplicate(),
		"skill_cd": _cooldowns_view(),
	}


## Ouro moveu (telemetria, economia §8 critério 9): + entrada, − saída, com o motivo.
signal gold_moved(amount: int, reason: String)


func add_gold(amount: int, reason: String = "outro") -> void:
	if amount > 0:
		var before: int = gold
		gold = mini(max_gold(), gold + amount)
		gold_moved.emit(gold - before, reason)
		progressed.emit()


## Gasta se houver o bastante. Não emite `progressed`: quem gasta grava junto com o
## que comprou, na mesma transação (Session.commit_items com save_character).
func spend_gold(amount: int, reason: String = "outro") -> bool:
	if amount < 0 or gold < amount:
		return false
	gold -= amount
	gold_moved.emit(-amount, reason)
	return true


func _cooldowns_view() -> Dictionary:
	var out: Dictionary = {}
	for id: String in skill_cooldowns:
		out[id] = snappedf(skill_cooldowns[id], 0.1)
	return out


## Sobe a skill um rank (D5). Retorna "" ou o motivo.
func rank_up(id: String) -> String:
	var reason: String = Skills.rank_up_block(id, class_id, level, skills)
	if reason != "":
		return reason
	skills[id] = int(skills.get(id, 0)) + 1
	if int(skills[id]) == 1 and not id in skill_bar:  # primeira vez: põe no primeiro slot vazio
		var free: int = skill_bar.find("")
		if free >= 0:
			skill_bar[free] = id
	progressed.emit()
	return ""


## Põe a skill (ou "" para limpar) no slot da barra (D8). Retorna "" ou o motivo.
func bind_skill(slot: int, id: String) -> String:
	if slot < 0 or slot >= Skills.BAR_SIZE:
		return "Slot inválido."
	if id != "" and int(skills.get(id, 0)) <= 0:
		return "Aprenda a skill antes de colocar na barra."
	var old: int = skill_bar.find(id) if id != "" else -1
	if old >= 0:  # já estava em outro slot: troca de lugar
		skill_bar[old] = skill_bar[slot]
	skill_bar[slot] = id
	progressed.emit()
	return ""


## Chave das escolhas de rank 3 dentro de skills_json (sem coluna nova).
const VARIANTS_KEY: String = "_variantes"


## Variante escolhida da skill ("" = nenhuma).
func variant_of(id: String) -> String:
	return String(variants.get(id, ""))


## Escolhe a variante do rank 3 (§3.6). "" ou o motivo de não poder.
func choose_variant(id: String, v: String) -> String:
	if not Skills.has_variants(id):
		return "Essa skill não tem escolha."
	if int(skills.get(id, 0)) < Skills.VARIANT_RANK:
		return "A escolha abre no rank %d." % Skills.VARIANT_RANK
	if not v in ["a", "b"]:
		return "Escolha inválida."
	if variants.has(id):
		return "Já escolhido; refaça os pontos com o Mestre para trocar."
	variants[id] = v
	progressed.emit()
	return ""


func _skills_with_variants() -> Dictionary:
	var out: Dictionary = skills.duplicate()
	if not variants.is_empty():
		out[VARIANTS_KEY] = variants.duplicate()
	if not circuit_quality.is_empty():
		out[CIRCUITS_KEY] = circuit_quality.duplicate(true)
	return out


## Devolve todos os pontos (D5). Não cobra: quem chama cobra o ouro.
func reset_skills() -> void:
	var kept: Dictionary = {}
	for id: String in skills:  # especiais (livros, circuitos encaixados) continuam, no rank 1
		if Skills.is_special(id) and int(skills[id]) > 0:
			kept[id] = 1
	skills = kept
	variants.clear()  # refazer os pontos reabre a escolha (§3.6)
	skill_bar = Skills.empty_bar()
	for id: String in kept:
		skill_bar[skill_bar.find("")] = id
	skill_cooldowns.clear()


## Campos que o servidor grava (ver Store). Não inclui recargas.
func to_save() -> Dictionary:
	return {
		"class_id": class_id,
		"level": level,
		"xp": xp,
		"hp": hp,
		"mana": mana,
		"stamina": stamina,
		"gold": gold,
		"exposure": exposure,
		"burned": 1 if burned else 0,
		"crafts_json": JSON.stringify(crafts),
		"charge": charge,
		"pet_json": JSON.stringify(pet),
		"quests_json": JSON.stringify(Quests.pack_state(quests, story)),
		"appearance_json": JSON.stringify(appearance),
		"customized": 1 if customized else 0,
		"skills_json": JSON.stringify(_skills_with_variants()),
		"skill_bar_json": JSON.stringify(skill_bar),
	}


## Restaura o que veio do banco, corrigindo valores fora da faixa.
func apply_save(data: Dictionary) -> void:
	class_id = int(data.get("class_id", class_id))
	if not GameClasses.DEFS.has(class_id):
		class_id = GameClasses.Id.VAGANTE
	level = clampi(int(data.get("level", level)), 1, Progression.MAX_LEVEL)
	xp = clampi(int(data.get("xp", xp)), 0, maxi(0, Progression.xp_to_next(level) - 1))
	exposure = 0.0 if has_grace() else clampf(float(data.get("exposure", 0.0)), 0.0, Exposure.MAX)
	burned = int(data.get("burned", 0)) != 0 and Exposure.burned_after(exposure, true)
	charge = clampf(float(data.get("charge", 0.0)), 0.0, max_charge())
	pet = Pets.sanitize(JSON.parse_string(str(data.get("pet_json", "{}"))))
	var qs: Dictionary = Quests.sanitize_state(JSON.parse_string(str(data.get("quests_json", "{}"))))
	quests = qs["quests"]
	Quests.reset_live_steps(quests)  # escoltar/defender/guiar voltam ao início ao entrar (missoes §5)
	story = qs["story"]
	crafts = Crafts.sanitize(JSON.parse_string(str(data.get("crafts_json", "{}"))))
	hp = clampf(float(data.get("hp", hp)), 0.0, max_hp())
	mana = clampf(float(data.get("mana", mana)), 0.0, max_mana())
	stamina = clampf(float(data.get("stamina", stamina)), 0.0, max_stamina())
	gold = clampi(int(data.get("gold", gold)), 0, max_gold())
	appearance = Appearance.sanitize(JSON.parse_string(str(data.get("appearance_json", "{}"))))
	customized = int(data.get("customized", 0)) != 0
	skills = {}
	variants = {}
	var saved_skills: Variant = JSON.parse_string(str(data.get("skills_json", "{}")))
	if saved_skills is Dictionary and saved_skills.get(VARIANTS_KEY) is Dictionary:
		var vs: Dictionary = saved_skills[VARIANTS_KEY]
		for id: Variant in vs:
			if Skills.has_variants(str(id)) and str(vs[id]) in ["a", "b"]:
				variants[str(id)] = str(vs[id])
	circuit_quality = {}
	if saved_skills is Dictionary and saved_skills.get(CIRCUITS_KEY) is Dictionary:
		var cs: Dictionary = saved_skills[CIRCUITS_KEY]
		for id: Variant in cs:
			if Circuits.is_circuit(str(id)) and cs[id] is Dictionary:
				circuit_quality[str(id)] = {"q": clampi(int(cs[id].get("q", -1)), -1, 100), "iso": bool(cs[id].get("iso", false))}
	if saved_skills is Dictionary:
		for id: Variant in saved_skills:
			if Skills.exists(str(id)):
				skills[str(id)] = clampi(int(saved_skills[id]), 0, Skills.MAX_RANK)
	skill_bar = Skills.empty_bar()
	var saved_bar: Variant = JSON.parse_string(str(data.get("skill_bar_json", "[]")))
	if saved_bar is Array:
		for i: int in mini(saved_bar.size(), Skills.BAR_SIZE):
			if Skills.exists(str(saved_bar[i])):
				skill_bar[i] = str(saved_bar[i])
	if is_dead():  # caiu morto: volta inteiro, como no renascer
		refill()
