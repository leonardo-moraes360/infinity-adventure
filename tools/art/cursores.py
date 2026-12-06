"""Cursores pixel art UI-27 ("Ofício de Guerra"):
	assets/art/ui/cursor_padrao.png     16×16 nativo ampliado 2× (32×32 px): ponteiro de aço e latão
	assets/art/ui/cursor_interacao.png  16×16 nativo ampliado 2× (32×32 px): luva de couro/latão apontando

100% quantizados à paleta mestre docs/arte/itens_v2/paleta_itens.gpl, alfa binário e contorno #17100f.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

PAL = {
	"o": "#17100f",  # contorno seletivo escuro
	"W": "#f4ecdc",  # destaque aço/papel claro (alto contraste)
	"S": "#cbbd9a",  # corpo aço quente claro
	"s": "#8a867b",  # sombra aço
	"L": "#ecdcb8",  # latão luz
	"l": "#d8bc7c",  # latão meio
	"d": "#76602f",  # latão sombra
	"C": "#7a5a40",  # couro luz
	"c": "#5a402e",  # couro meio
	"k": "#3e2c21",  # couro sombra
	"A": "#7ef0e0",  # micro-acento Corrente no punho
}


def _rgb(h: str) -> tuple[int, int, int]:
	return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16))


def _from_grid(rows: list[str]) -> np.ndarray:
	h, w = len(rows), len(rows[0])
	img = np.zeros((h, w, 4), np.uint8)
	for y, row in enumerate(rows):
		for x, ch in enumerate(row):
			if ch in PAL:
				img[y, x] = (*_rgb(PAL[ch]), 255)
	return img


def cursor_padrao_nativo() -> np.ndarray:
	"""Ponteiro medieval/dieselpunk de aço e latão 16×16 (hotspot nativo 1,1 -> 2,2 em 2×)."""
	return _from_grid([
		".oo.............",
		".oWo............",
		".oWWo...........",
		".oWSSo..........",
		".oWSSSo.........",
		".oWSSsso........",
		".oWSSssso.......",
		".oWSSsssso......",
		".oWSSssssso.....",
		".oWSSsslllo.....",
		".oWSsollddo.....",
		".oWSolco........",
		".oWso.ocko......",
		".ooo...ocko.....",
		"........oo......",
		"................",
	])


def cursor_interacao_nativo() -> np.ndarray:
	"""Luva de couro com punho de latão apontando 16×16 (hotspot nativo 5,1 -> 10,2 em 2×)."""
	return _from_grid([
		"....ooo.........",
		"....oWWo........",
		"....oWCo........",
		"....oWCo........",
		"....oWCo.oo.....",
		"....oWCooCco....",
		"..oooWCcCccoo...",
		".oWCoWCcCcCco...",
		".oWCCWCcCcCco...",
		"..oCCCCccccko...",
		"..oCCCcccckko...",
		"...oCCccckko....",
		"...oLLLLlddo....",
		"...oLllAlddo....",
		"...ooooooooo....",
		"................",
	])


def _quantize_master(img: np.ndarray, gpl_path: Path) -> np.ndarray:
	pal = []
	for line in gpl_path.read_text(encoding="utf-8").splitlines():
		p = line.strip().split()
		if len(p) >= 3 and p[0].isdigit():
			pal.append((int(p[0]), int(p[1]), int(p[2])))
	arr = np.array(pal, dtype=np.int32)
	out = img.copy()
	mask = out[..., 3] > 0
	if not np.any(mask):
		return out
	rgb = out[mask, :3].astype(np.int32)
	d2 = ((rgb[:, None, :] - arr[None, :, :]) ** 2).sum(axis=2)
	out[mask, :3] = arr[d2.argmin(axis=1)].astype(np.uint8)
	out[mask, 3] = 255
	return out


def _upscale2x(img: np.ndarray) -> np.ndarray:
	return np.repeat(np.repeat(img, 2, axis=0), 2, axis=1)


if __name__ == "__main__":
	root = Path(__file__).resolve().parents[2]
	out_dir = root / "assets" / "art" / "ui"
	gpl = root / "docs" / "arte" / "itens_v2" / "paleta_itens.gpl"
	scratch = Path("/tmp/cursores_nativos")
	scratch.mkdir(parents=True, exist_ok=True)
	for name, fn in (("cursor_padrao", cursor_padrao_nativo), ("cursor_interacao", cursor_interacao_nativo)):
		nat = _quantize_master(fn(), gpl)
		Image.fromarray(nat, "RGBA").save(scratch / f"{name}_16.png")
		Image.fromarray(_upscale2x(nat), "RGBA").save(out_dir / f"{name}.png")
		print(f"{name}.png -> 32x32 (nativo 16x16 @2x)")
