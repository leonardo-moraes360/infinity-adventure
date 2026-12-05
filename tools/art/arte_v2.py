"""Arte v2: fundos, sombra, poções e HUD; e as funções de gravação usadas por arte_96.py.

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
PPU = 32  # pixels de arte por tile; arte_96.py muda para 64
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
		**({"pixelsPerUnit": PPU} if PPU != 32 or item.nome.endswith("_hd") else {}),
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


def catalogo(nomes: list[str]) -> list[Item]:
	"""Itens desenhados fora da escala do mundo: fundos, sombra, poções e HUD.
	Personagens, animais, props e tiles saem de arte_96.py."""
	import chao
	import ui
	itens: list[Item] = []

	def quer(n):
		return not nomes or n in nomes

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
		for tipo in ("fantasma", "peso", "peso_pesado", "peso_travado"):
			itens.append(Item(f"barra_{tipo}", f"ui/barra_{tipo}.png", [ui.barra_preenchimento(tipo)]))
	if quer("minimapa"):
		import minimapa as Mm
		itens.append(Item("minimapa_mascara", "ui/minimapa_mascara.png", [Mm.mascara()]))
		itens.append(Item("minimapa_moldura", "ui/minimapa_moldura.png", [Mm.moldura()], canvas_xy=(0, 3300)))
		itens.append(Item("minimapa_ceu", "ui/minimapa_ceu.png", Mm.ceus(), canvas_xy=(0, 3500), duracao=1000))
		itens.append(Item("minimapa_sol", "ui/minimapa_sol.png", [Mm.sol()], canvas_xy=(280, 3500)))
		itens.append(Item("minimapa_lua", "ui/minimapa_lua.png", [Mm.lua()], canvas_xy=(420, 3500)))
		itens.append(Item("minimapa_seta", "ui/minimapa_seta.png", Mm.seta(), canvas_xy=(280, 3300), duracao=1000))
		itens.append(Item("minimapa_icones", "ui/minimapa_icones.png", Mm.icones(), canvas_xy=(560, 3300), duracao=1000))
	if quer("kit"):
		import ui_kit as K
		for nome, fab in K.PECAS.items():
			itens.append(Item(nome, f"ui/{nome}.png", [fab()], canvas_xy=(list(K.PECAS).index(nome) * 160, 3700)))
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
