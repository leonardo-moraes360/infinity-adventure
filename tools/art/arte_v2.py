"""Arte v2: gera as sheets (cor + normal map + JSON), exporta para assets/art e envia ao canvas.

Uso (Python com numpy e Pillow):
	python3 tools/art/arte_v2.py                 # gera tudo e grava em assets/art
	python3 tools/art/arte_v2.py vagante lobo    # só esses itens
	python3 tools/art/arte_v2.py --canvas ...    # também envia ao canvas Paprika para revisão

O JSON segue o formato "paprika" do export_sprite (frameSize, frames[], tags[]).
Normal maps (<nome>_n.png) na convenção OpenGL (Y+ para cima), mesmo layout da sheet.
"""
from __future__ import annotations

import json
import string
import sys
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import paleta  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets" / "art"
SIMBOLOS = [c for c in string.ascii_letters + string.digits + "!#$%&()*+,-/:;<=>?@[]^_{|}~" if c != "."]


@dataclass
class Item:
	nome: str
	saida: str  # relativo a assets/art, ex.: personagens/vagante.png
	frames: list[np.ndarray]  # RGBA (H, W, 4)
	normais: list[np.ndarray] | None = None
	tags: list[tuple[str, int, int]] = field(default_factory=list)
	duracao: int = 140
	canvas_xy: tuple[int, int] | None = None
	pivo: tuple[int, int] | None = None  # ponto do chão na posição do objeto (x, y no frame)
	alfa_parcial: bool = False  # só a sombra


def sheet(frames: list[np.ndarray]) -> np.ndarray:
	return np.concatenate(frames, axis=1)


def meta(item: Item) -> dict:
	h, w = item.frames[0].shape[:2]
	return {
		"frameSize": {"w": w, "h": h},
		"frames": [{"frame": i, "x": i * w, "y": 0, "w": w, "h": h, "duration": item.duracao} for i in range(len(item.frames))],
		"image": Path(item.saida).name,
		"scale": 1,
		"size": {"w": w * len(item.frames), "h": h},
		"tags": [{"name": n, "from": a, "to": b, "direction": "forward"} for n, a, b in item.tags],
		**({"pivot": {"x": item.pivo[0], "y": item.pivo[1]}} if item.pivo else {}),
		**({"pixelsPerUnit": 64} if item.nome.endswith("_hd") else {}),
	}


def checar(item: Item) -> None:
	"""Alfa binário e só cores da paleta mestre."""
	if item.alfa_parcial:
		return
	cores = set(paleta.todas()) | {c for r in paleta.rampas_hd().values() for c in r}
	for i, f in enumerate(item.frames):
		a = f[..., 3]
		assert set(np.unique(a)) <= {0, 255}, f"{item.nome}[{i}]: alfa parcial"
		op = f[a == 255][:, :3]
		for rgb in {tuple(c) for c in op}:
			h = "#%02x%02x%02x" % rgb
			assert h in cores, f"{item.nome}[{i}]: cor fora da paleta {h}"


def gravar(item: Item) -> Path:
	checar(item)
	out = ASSETS / item.saida
	out.parent.mkdir(parents=True, exist_ok=True)
	Image.fromarray(sheet(item.frames), "RGBA").save(out)
	if item.normais:
		Image.fromarray(sheet(item.normais), "RGBA").save(out.with_name(out.stem + "_n.png"))
	if len(item.frames) > 1 or item.tags or item.pivo:
		out.with_suffix(".json").write_text(json.dumps(meta(item), indent="\t", ensure_ascii=False) + "\n")
	return out


def enviar_canvas(item: Item) -> None:
	import paprika_sync as ps
	p = ps.Paprika()
	ws = ps.workspace_id(p)
	page = p.call("create_page", {"workspaceId": ws, "name": "Sprites", "ensure": True})["structuredContent"]["page"]
	nome = f"v2 · {item.nome}"
	old = ps.find_sprite(p, ws, nome)
	if old:
		p.call("delete_nodes", {"workspaceId": ws, "ids": [old]})
	usadas = set()
	for f in item.frames:
		for px in f[f[..., 3] == 255][:, :3]:
			usadas.add("#%02x%02x%02x" % tuple(px))
	cores = sorted(usadas)  # paleta só com as cores do sprite
	legend = {SIMBOLOS[i]: c for i, c in enumerate(cores)}
	inv = {c: s for s, c in legend.items()}
	h, w = item.frames[0].shape[:2]
	args = {
		"workspaceId": ws, "parentId": page, "name": nome, "gridWidth": w, "gridHeight": h,
		"palette": cores, "frames": len(item.frames), "duration": item.duracao,
		"tags": [{"name": n, "from": a, "to": b} for n, a, b in item.tags],
		"layers": ["Base"], "batch": f"sprite {nome}",
	}
	if item.canvas_xy:
		args.update({"x": item.canvas_xy[0], "y": item.canvas_xy[1], "place": "none"})
	created = p.call("create_sprite", args)["structuredContent"]
	layer = created["layerIds"][0]
	for i, f in enumerate(item.frames):
		rows = []
		for y in range(h):
			linha = ""
			for x in range(w):
				r, g, b, a = f[y, x]
				linha += inv["#%02x%02x%02x" % (r, g, b)] if a else "."
			rows.append(linha)
		p.call("paint_pixels", {"workspaceId": ws, "id": layer, "frame": i, "rows": rows,
			"legend": legend, "unlink": True, "batch": f"sprite {nome}"})


def _rig(modulo, classe: str, saida: str, xy, pivo=None) -> Item:
	import rig3d as R
	frames, normais, tags = [], [], []
	for tag, quadros in modulo.frames(classe):
		a = len(frames)
		for r, b in quadros:
			img = R.compor(r, b, paleta.RAMPAS, paleta.CONTORNO)
			frames.append(R.para_rgba(img))
			normais.append(R.normal_map(r, img))
		tags.append((tag, a, len(frames) - 1))
	return Item(classe, saida, frames, normais, tags, 140, xy, pivo)


def catalogo(nomes: list[str]) -> list[Item]:
	import monstros
	import personagens
	itens: list[Item] = []
	for i, classe in enumerate(personagens.CLASSES):
		if not nomes or classe in nomes:
			itens.append(_rig(personagens, classe, f"personagens/{classe}.png", (i * 200, 1400), (personagens.W // 2, personagens.BASE_Y)))
	for i, npc in enumerate(personagens.NPCS):
		if not nomes or npc in nomes:
			it = _rig(personagens, npc, f"personagens/{npc}.png", (1300 + i * 200, 1400), (personagens.W // 2, personagens.BASE_Y))
			# NPC parado: só o frame 0 de andar_s (contrato: 1 frame olhando para s)
			it.frames, it.normais, it.tags = it.frames[:1], it.normais[:1], []
			itens.append(it)
	for i, npc in enumerate(personagens.ALDEOES):
		if not nomes or npc in nomes or "aldeoes" in nomes:
			itens.append(_rig(personagens, npc, f"personagens/{npc}.png", (i * 200, 3200), (personagens.W // 2, personagens.BASE_Y)))
	import animais
	for i, (n, spec) in enumerate(animais.ANIMAIS.items()):
		if not nomes or n in nomes or "animais" in nomes:
			itens.append(_rig(animais, n, f"animais/{n}.png", (i * 260, 3800), (spec[1] // 2, spec[3])))
	for i, m in enumerate(monstros.CLASSES):
		if not nomes or m in nomes:
			itens.append(_rig(monstros, m, f"monstros/{m}.png", (i * 260, 1700), (monstros.W // 2, monstros.BASE_Y)))
	itens += catalogo_cenario(nomes)
	if "vagante_hd" in nomes:
		itens.append(vagante_hd())
	return itens


def vagante_hd() -> Item:
	"""Teste em 96 px (64 px por tile). Fica em docs/arte/hd: ainda não é usado pelo jogo."""
	import detalhado as D
	import rig3d as R
	frames, normais, tags = [], [], []
	for tag, quadros in D.frames():
		tags.append((tag, len(frames), len(frames) + len(quadros) - 1))
		for img, r in quadros:
			frames.append(R.para_rgba(img))
			normais.append(R.normal_map(r, img))
	return Item("vagante_hd", "../../docs/arte/hd/vagante.png", frames, normais, tags, 140, (0, 3500), (D.W // 2, D.BASE_Y))


def catalogo_cenario(nomes: list[str]) -> list[Item]:
	import cenario
	import chao
	import rig3d as R
	import ui
	itens: list[Item] = []

	def quer(n):
		return not nomes or n in nomes or any(n.startswith(k + "_") for k in nomes)

	x = 0
	for nome in cenario.PROPS:
		if quer(nome):
			r, b, pv = cenario.render_prop(nome)
			img = R.compor(r, b, paleta.RAMPAS, paleta.CONTORNO)
			itens.append(Item(nome, f"props/{nome}.png", [R.para_rgba(img)], [R.normal_map(r, img)], canvas_xy=(x, 2000), pivo=pv))
		x += 140
	for d, phi in cenario.CASA_DIRS:
		if quer(f"casa_{d}") or quer("casa"):
			r, b, pv = cenario.render_casa(phi)
			img = R.compor(r, b, paleta.RAMPAS, paleta.CONTORNO)
			it = Item(f"casa_{d}", f"props/casa_{d}.png", [R.para_rgba(img)], [R.normal_map(r, img)], canvas_xy=(x, 2000), pivo=pv)
			itens.append(it)
			x += 240
	for i, nome in enumerate(chao.TILES):
		if quer(nome):
			t = chao.TILES[nome]()
			itens.append(Item(nome, f"tiles/{nome}.png", [t.rgba()], [t.normal()], canvas_xy=(i * 140, 2300)))
	if quer("fundo_serra"):
		itens.append(Item("fundo_serra", "fundo/fundo_serra.png", [chao.fundo_serra()], canvas_xy=(0, 2500)))
	if quer("fundo_mata"):
		itens.append(Item("fundo_mata", "fundo/fundo_mata.png", [chao.fundo_mata()], canvas_xy=(700, 2500)))
	if quer("sombra"):
		itens.append(Item("sombra", "fx/sombra.png", [chao.sombra()], alfa_parcial=True))
	for i, tipo in enumerate(("vida", "mana", "estamina")):
		if quer(f"pocao_{tipo}") or quer("pocoes"):
			itens.append(Item(f"pocao_{tipo}", f"itens/pocao_{tipo}.png", [ui.pocao(tipo)], canvas_xy=(i * 140, 2800)))
	if quer("hud"):
		itens.append(Item("barra_moldura", "ui/barra_moldura.png", [ui.barra_moldura()], canvas_xy=(500, 2800)))
		for i, tipo in enumerate(("vida", "mana", "estamina", "xp")):
			itens.append(Item(f"barra_{tipo}", f"ui/barra_{tipo}.png", [ui.barra_preenchimento(tipo)]))
			itens.append(Item(f"icone_{tipo}", f"ui/icone_{tipo}.png", [ui.icone(tipo)], canvas_xy=(500 + i * 140, 2950)))
	return itens


def main(argv: list[str]) -> None:
	canvas = "--canvas" in argv
	nomes = [a for a in argv if not a.startswith("--")]
	for item in catalogo(nomes):
		out = gravar(item)
		print(f"{item.nome}: {out.resolve().relative_to(ROOT)} ({len(item.frames)} frames)", flush=True)
		if canvas and item.canvas_xy:
			enviar_canvas(item)
			print(f"  canvas: v2 · {item.nome}")


if __name__ == "__main__":
	main(sys.argv[1:])
