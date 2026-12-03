"""Exporta a arte em 96 px (64 px por tile), em paralelo, para assets/art.

Uso (Python com numpy e Pillow; usa todos os núcleos):
	python3 tools/art/arte_96.py                       # tudo
	python3 tools/art/arte_96.py personagens lobo      # grupos: personagens, npcs, lobo,
	                                                   # animais, props, tiles

Saídas (todas com <nome>_n.png e JSON com pivot e pixelsPerUnit = 64):
	personagens/corpo/<classe>_<m|f>.png    camada corpo (andar_*, atacar_*)
	personagens/cabeca/<nome>_<m|f>.png     camada cabeça, mesmo layout
	personagens/arma/<nome>_<m|f>.png       camada arma, mesmo layout
	personagens/<npc>.png                   NPCs em sheet única (andar_*)
	monstros/lobo.png, animais/<nome>.png, props/*.png, tiles/*.png
Poções, HUD e fundos continuam em arte_v2.py (não dependem da densidade do mundo).
"""
from __future__ import annotations

import os
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import arte_v2 as V  # noqa: E402
import paleta  # noqa: E402

PPU = 64
V.PPU = PPU


def _hd(r, b):
	import rig3d as R
	img = R.compor(r, b, paleta.rampas_hd(), paleta.CONTORNO, borda_interna=4.0, tom_borda=4)
	return R.para_rgba(img), R.normal_map(r, img)


def renderizar(spec):
	"""Executa num processo filho: um quadro -> (cor RGBA, normal RGBA)."""
	import rig3d as R
	kind = spec[0]
	if kind == "pers":
		import personagens as P
		img, r = P.quadro(*spec[1:])
		return R.para_rgba(img), R.normal_map(r, img)
	if kind == "esguio":
		import manequim as Mq
		img, r = Mq.quadro(*spec[1:])
		return R.para_rgba(img), R.normal_map(r, img)
	if kind == "lobo":
		import monstros as M
		ang, (bal, bob, at) = spec[1:]
		b = M.lobo(bal, bob, at)
		return _hd(R.render(b, ang, M.W, M.H, M.BASE_Y, escala=M.ESCALA, elevacao=M.ELEV, limiares=M.LIMIARES), b)
	if kind == "animal":
		import animais as A
		nome, ang, pose = spec[1:]
		r, b = A.quadro(nome, ang, pose, 2)
		return _hd(r, b)
	if kind == "prop":
		import cenario as C
		r, b, _ = C.render_prop(spec[1])
		return _hd(r, b)
	if kind == "casa":
		import cenario as C
		r, b, _ = C.render_casa(spec[1])
		return _hd(r, b)
	raise ValueError(spec)


def _sheet(nome, saida, tags_specs, pivo, duracao=140):
	"""tags_specs: [(tag, [spec, ...])] -> (Item, lista plana de specs)."""
	specs, tags = [], []
	for tag, lst in tags_specs:
		tags.append((tag, len(specs), len(specs) + len(lst) - 1))
		specs += lst
	return V.Item(nome, saida, [], [], tags, duracao, None, pivo), specs


def planejar(grupos):
	import animais as A
	import cenario as C
	import monstros as M
	import personagens as P
	import rig3d as R
	plano = []
	piv = (P.W // 2, P.BASE_Y)
	if "personagens" in grupos:
		for sexo in ("m", "f"):
			for classe in P.ROUPAS:
				plano.append(_sheet(f"{classe}_{sexo}", f"personagens/corpo/{classe}_{sexo}.png", P.tarefas("corpo", classe, sexo), piv))
			for cab in P.CABECAS:
				plano.append(_sheet(f"{cab}_{sexo}", f"personagens/cabeca/{cab}_{sexo}.png", P.tarefas("cabeca", cab, sexo), piv))
			for arma in P.ARMAS:
				plano.append(_sheet(f"{arma}_{sexo}", f"personagens/arma/{arma}_{sexo}.png", P.tarefas("arma", arma, sexo), piv))
	for g in grupos:  # "arma:machado,lanca" exporta só essas camadas de arma
		if g.startswith("arma:"):
			for arma in g.split(":", 1)[1].split(","):
				for sexo in ("m", "f"):
					plano.append(_sheet(f"{arma}_{sexo}", f"personagens/arma/{arma}_{sexo}.png", P.tarefas("arma", arma, sexo), piv))
	if "esguio" in grupos:  # proposta de corpo esguio (teste): assets/art/personagens/esguio/
		import manequim as Mq
		piv_e = (Mq.W // 2, Mq.BASE_Y)
		for sexo in ("m", "f"):
			cab = "cabelo_curto" if sexo == "m" else "cabelo_longo"
			for tipo, nome in (("corpo", "vagante"), ("arma", "porrete"), ("cabeca", cab)):
				tags = [(t, [("esguio",) + spec for spec in lst]) for t, lst in Mq.tarefas(tipo, sexo)]
				plano.append(_sheet(f"esguio_{nome}_{sexo}", f"personagens/esguio/{tipo}/{nome}_{sexo}.png", tags, piv_e))
	if "npcs" in grupos:
		for npc in P.NPCS:
			item, specs = _sheet(npc, f"personagens/{npc}.png", P.tarefas("npc", npc), piv)
			if npc == "mestre_de_classes":  # parado olhando para s
				item.tags, specs = [], specs[:1]
			plano.append((item, specs))
	plano = [(it, [s if s[0] in ("pers", "lobo", "animal", "prop", "casa", "esguio") else ("pers",) + s for s in sp]) for it, sp in plano]
	if "lobo" in grupos:
		tags = []
		for acao, poses in (("andar", M.ANDAR), ("atacar", M.ATACAR)):
			for d, ang in R.DIRECOES:
				tags.append((f"{acao}_{d}", [("lobo", ang, p) for p in poses]))
		plano.append(_sheet("lobo", "monstros/lobo.png", tags, (M.W // 2, M.BASE_Y)))
	if "animais" in grupos:
		for nome, (_, w, h, base, andar, outras) in A.ANIMAIS.items():
			tags = []
			for acao, poses in {"andar": andar, **outras}.items():
				for d, ang in R.DIRECOES:
					tags.append((f"{acao}_{d}", [("animal", nome, ang, p) for p in poses]))
			plano.append(_sheet(nome, f"animais/{nome}.png", tags, (w, base * 2 + 1)))
	if "props" in grupos:
		for nome, (_, w, h, base, _) in C.PROPS.items():
			item, specs = _sheet(nome, f"props/{nome}.png", [("", [("prop", nome)])], (w * C.K // 2, base * C.K + C.K - 1))
			item.tags = []
			plano.append((item, specs))
		_, w, h, base = C.CASA
		for d, phi in C.CASA_DIRS:
			item, specs = _sheet(f"casa_{d}", f"props/casa_{d}.png", [("", [("casa", phi)])], (w * C.K // 2, base * C.K + C.K - 1))
			item.tags = []
			plano.append((item, specs))
	return plano


def tiles():
	import chao
	chao.T = PPU
	saida = []
	for nome, fab in chao.TILES.items():
		t = fab()
		saida.append(V.Item(nome, f"tiles/{nome}.png", [t.rgba()], [t.normal()]))
	return saida


def main(argv):
	grupos = set(argv) or {"personagens", "npcs", "lobo", "animais", "props", "tiles"}
	plano = planejar(grupos)
	todas = [s for _, specs in plano for s in specs]
	print(f"{len(plano)} sheets, {len(todas)} quadros", flush=True)
	if todas:
		with Pool(max(1, (os.cpu_count() or 2) - 2)) as pool:
			res = pool.map(renderizar, todas, chunksize=2)
	i = 0
	for item, specs in plano:
		pares = res[i:i + len(specs)]
		i += len(specs)
		item.frames = [p[0] for p in pares]
		item.normais = [p[1] for p in pares]
		out = V.gravar(item)
		print(f"{item.nome}: {out.relative_to(V.ROOT)} ({len(item.frames)})", flush=True)
	if "tiles" in grupos:
		for item in tiles():
			out = V.gravar(item)
			print(f"{item.nome}: {out.relative_to(V.ROOT)}", flush=True)


if __name__ == "__main__":
	main(sys.argv[1:])
