extends TestCase
## Verifica os entregáveis não-botânicos da Seção 1 do Cenário (Síntese 5 · 72 ppu):
## pesca (boia/fisgada · COL-05), armadilha (armada/disparada · VFX-12) e Poço da Praça 3D (CON-12).
## Nota: a família botânica (FLO-01..13, COL-01, COL-02) está sob a sessão de Flora (PR #182).


func test_pesca_e_armadilha_carregam_tags_e_normal_map() -> void:
	var boia_p: String = "res://assets/art/fx/pesca_boia.png"
	check(SpriteSheet.exists(boia_p), "pesca_boia existe")
	eq(int(SpriteSheet.read_meta(boia_p).get("pixelsPerUnit", 0)), 72, "pesca_boia 72 ppu")
	var boia: AnimatedSprite3D = SpriteSheet.make_animated(boia_p)
	check(boia.sprite_frames.has_animation(&"boia"), "tag boia")
	eq(boia.sprite_frames.get_frame_count(&"boia"), 4, "boia 4q")
	check(boia.sprite_frames.has_animation(&"fisgada"), "tag fisgada")
	eq(boia.sprite_frames.get_frame_count(&"fisgada"), 3, "fisgada 3q")
	check(boia.material_override != null, "pesca_boia normal ativo")
	boia.free()

	var trap_p: String = "res://assets/art/fx/armadilha.png"
	check(SpriteSheet.exists(trap_p), "armadilha existe")
	eq(int(SpriteSheet.read_meta(trap_p).get("pixelsPerUnit", 0)), 72, "armadilha 72 ppu")
	var trap_sp: AnimatedSprite3D = SpriteSheet.make_animated(trap_p)
	check(trap_sp.sprite_frames.has_animation(&"armada"), "tag armada")
	check(trap_sp.sprite_frames.has_animation(&"disparada"), "tag disparada")
	check(trap_sp.material_override != null, "armadilha normal ativo")
	trap_sp.free()


func test_poco_3d_e_trap_instanciam_visualmente() -> void:
	var prev_vis: bool = World.force_visuals
	World.force_visuals = true
	var well: Node3D = Props3D.well()
	check(well != null and well.name == "PocoDaPraca", "Poço 3D construído")
	check(well.get_node_or_null(^"LuzRunaGraca") is OmniLight3D, "Poço 3D tem luz da Runa da Graça")
	well.free()

	var trap_sc: PackedScene = load("res://scenes/entities/trap.tscn")
	var trap: Trap = trap_sc.instantiate()
	tree.root.add_child(trap)
	check(trap._sprite != null, "Trap usa AnimatedSprite3D")
	if trap._sprite != null:
		eq(trap._sprite.animation, &"armada", "Trap inicia na tag armada")
	trap.queue_free()
	await tree.process_frame
	World.force_visuals = prev_vis
