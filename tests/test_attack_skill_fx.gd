extends TestCase
## Animações de ataque (AttackFx), projéteis de skill (Projectile) e animações de skill (SkillFx).

var root: Node3D


func before_each() -> void:
	root = Node3D.new()
	tree.root.add_child(root)


func after_each() -> void:
	root.queue_free()
	await frames(1)


func test_estilos_de_ataque_para_todas_as_armas() -> void:
	for weapon: String in Combat.PATTERNS:
		var style: StringName = AttackFx.weapon_style(weapon)
		check(style != &"", "arma %s tem estilo visual" % weapon)
		var fx: AttackFx = AttackFx.spawn_swing(root, Vector3.ZERO, Vector3(1, 0, 0), weapon, 1, false)
		check(fx != null and fx.get_child_count() > 0, "swing de %s cria malhas" % weapon)
		eq(String(fx.get_meta("style")), String(style))
	check(AttackFx.swing_duration(3, true) > AttackFx.swing_duration(1, false), "fecho dura mais que elo 1")
	var closer: AttackFx = AttackFx.spawn_swing(root, Vector3.ZERO, Vector3(0, 0, 1), "espada_escudo", 3, true)
	eq(int(closer.get_meta("elo")), 3, "fecho marcado como elo 3")
	var burst: AttackFx = AttackFx.spawn_hit_burst(root, Vector3.ZERO, 2, true)
	check(burst != null and burst.get_child_count() >= 6, "impacto pesado cria anel + faíscas")


func test_todas_as_skills_tem_cor_e_estilo() -> void:
	for id: String in Skills.DEFS:
		check(SkillFx.COLORS.has(id), "skill %s tem cor em SkillFx.COLORS" % id)
		check(SkillFx.STYLES.has(id), "skill %s tem estilo em SkillFx.STYLES" % id)


func test_skill_fx_instantaneos_e_marcadores() -> void:
	for kind: String in ["giro", "cura", "escudo_arcano", "grito_de_guerra", "furia_do_urso",
			"teleporte", "pacto", "espirito_lobo", "folego", "rolamento", "bola_de_fogo",
			"raio_gelido", "circuito_lamina", "correntes_sombrias", "golpe_esmagador"]:
		var before: int = root.get_child_count()
		SkillFx.spawn(root, kind, Vector3.ZERO, 1.5)
		eq(root.get_child_count(), before + 1, "%s cria nó raiz" % kind)
		var node: Node = root.get_child(root.get_child_count() - 1)
		check(node.get_child_count() > 0, "%s cria elementos animados" % kind)
	# Marcadores com delay continuam adicionando 1 nó raiz com filhos de impacto dedicados
	for area_kind: String in ["chuva_de_flechas", "luz_sagrada", "circuito_descarga", "golpe_esmagador"]:
		var p := Node3D.new()
		root.add_child(p)
		SkillFx.spawn(p, area_kind, Vector3.ZERO, 2.0, 0.4)
		eq(p.get_child_count(), 1, "marcador %s cria 1 nó raiz" % area_kind)
		var m: Node = p.get_child(0)
		check(is_equal_approx(float(m.get_meta("life")), SkillFx.marker_life(0.4)))
		check(m.get_child_count() >= 3, "marcador %s inclui fill, borda e animação de impacto" % area_kind)


func test_projeteis_de_skill_criam_no_com_cauda() -> void:
	for sid: String in ["", "centelha", "tiro_perfurante", "bola_de_fogo", "raio_gelido", "correntes_sombrias", "drenar_vida"]:
		var before: int = root.get_child_count()
		Projectile.spawn(root, Vector3.ZERO, Vector3(4, 0, 0), GameClasses.Id.MAGO, 14.0, sid)
		eq(root.get_child_count(), before + 1, "projétil '%s' criado" % sid)
		var proj: Node = root.get_child(root.get_child_count() - 1)
		check(proj.get_child_count() >= 1, "projétil '%s' tem cauda visual" % sid)
