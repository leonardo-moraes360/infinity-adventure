"""Texturas do cenário 3D (docs/arte/CONTRATO_CENARIO_3D.md): 64 px por unidade, sem emenda.

Uso: python3 tools/art/texturas3d.py   (grava em assets/art/cenario/)

Cada material sai de um mapa de altura periódico (o tile dá a volta nas quatro bordas):
a cor vem da altura e de variações locais, quantizada numa rampa curta do material, e o
normal map (OpenGL) sai do gradiente da altura. Não há luz direcional pintada: só oclusão
leve nas frestas (rejunte, juntas, entre telhas); o volume fica com o normal map e o sol
do jogo.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from chao import ruido_periodico  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "art" / "cenario"

# rampas do mais claro ao mais escuro (sem luz direcional: só valor do material e fresta)
RAMPAS = {
	"reboco": ["#f2e6cc", "#e6d6b6", "#d6c39e", "#c2ad86", "#a08a68", "#7c6a50"],
	"tijolo": ["#c47a5a", "#a85e46", "#864634"],
	"madeira": ["#b98a5a", "#a27448", "#8a5f3a", "#704a2e", "#563824", "#3a261a"],
	"telha": ["#d8775a", "#c66048", "#ae4c3a", "#923c30", "#742e28", "#542220"],
	"pedra": ["#c8c4b8", "#b2ad9f", "#9b9688", "#837e72", "#6a665c", "#4e4b44"],
	"musgo": ["#8aa650", "#6c8a3e", "#526e32"],
	"paredao": ["#a8865e", "#94744e", "#7e6242", "#685036", "#523e2c", "#3a2c22"],
	"raiz": ["#6a5038", "#4e3a2a"],
	"grama": ["#a8d468", "#8cc04e", "#74a84a", "#5c9040", "#467a34", "#36602a"],
	"flor": ["#f8f4e8", "#f8e060", "#a8c0ff", "#ff9aaa", "#d0a830"],
}


def _rgb(h):
	return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def _quant(v, rampa):
	"""v em [0, 1] (1 = claro) -> índice da rampa."""
	n = len(RAMPAS[rampa])
	return np.clip(((1 - v) * n).astype(int), 0, n - 1)


class Tex:
	def __init__(self, n=128):
		self.n = n
		self.cor = np.zeros((n, n, 3), np.uint8)
		self.alt = np.zeros((n, n))
		self.alfa = np.full((n, n), 255, np.uint8)

	def pintar(self, mask, rampa, idx):
		r = np.array([_rgb(c) for c in RAMPAS[rampa]], np.uint8)
		self.cor[mask] = r[idx[mask]]

	def normal(self, forca=3.0):
		h = self.alt
		dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * forca
		dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * forca
		nrm = np.stack([-dx, dy, np.ones_like(h)], -1)
		nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
		out = np.zeros((self.n, self.n, 4), np.uint8)
		out[..., :3] = np.clip((nrm * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8)
		out[..., 3] = self.alfa
		return out

	def rgba(self):
		return np.dstack([self.cor, self.alfa])


def _voronoi(pts, n, aniso=(1.0, 1.0)):
	yy, xx = np.mgrid[0:n, 0:n] + 0.5
	d1 = np.full((n, n), 1e9)
	d2 = np.full((n, n), 1e9)
	cel = np.zeros((n, n), int)
	for i, (px, py) in enumerate(pts):
		dx = np.abs(xx - px)
		dx = np.minimum(dx, n - dx) * aniso[0]
		dy = np.abs(yy - py)
		dy = np.minimum(dy, n - dy) * aniso[1]
		d = np.hypot(dx, dy)
		m = d < d1
		d2 = np.where(m, d1, np.minimum(d2, d))
		cel = np.where(m, i, cel)
		d1 = np.where(m, d, d1)
	return d2 - d1, cel


def reboco(semente=1):
	"""Reboco caiado com manchas, rachaduras finas e alguns tijolos aparecendo."""
	rng = np.random.default_rng(semente)
	t = Tex()
	n = t.n
	base = ruido_periodico(n, [4, 8, 16, 32], rng)
	manchas = ruido_periodico(n, [3, 6], rng)
	t.alt = base * 0.35
	v = 0.78 - (base - 0.5) * 0.35 - np.where(manchas > 0.72, 0.18, 0.0)
	idx = _quant(v, "reboco")
	t.pintar(np.ones((n, n), bool), "reboco", idx)
	# tijolos expostos onde o reboco caiu (2 manchas)
	queda = ruido_periodico(n, [2, 5, 10], rng) > 0.9
	yy, xx = np.mgrid[0:n, 0:n]
	fiada = yy // 8
	junta = ((yy % 8) == 0) | (((xx + (fiada % 2) * 8) % 16) == 0)
	t.alt[queda] = -0.2
	tij = queda & ~junta
	tijolo_id = fiada * 31 + (xx + (fiada % 2) * 8) // 16
	t.pintar(tij, "tijolo", (tijolo_id * 7 % 3).astype(int))
	t.pintar(queda & junta, "reboco", np.full((n, n), 5))
	t.alt[queda & junta] = -0.45
	# borda da queda um pouco mais escura (espessura do reboco)
	borda = queda ^ (np.roll(queda, 1, 0) & np.roll(queda, -1, 0) & np.roll(queda, 1, 1) & np.roll(queda, -1, 1))
	t.pintar(borda & ~queda | (borda & queda & ~tij), "reboco", np.full((n, n), 4))
	# rachaduras: caminhos aleatórios de 1 px
	for _ in range(3):
		x, y = rng.integers(0, n, 2)
		for _ in range(int(rng.integers(12, 26))):
			t.cor[y % n, x % n] = _rgb(RAMPAS["reboco"][4])
			t.alt[y % n, x % n] = -0.3
			x += int(rng.choice([-1, 0, 1]))
			y += 1
	return t


def madeira(semente=2):
	"""Tábuas verticais de 16 px com veio, nós e fresta entre tábuas."""
	rng = np.random.default_rng(semente)
	t = Tex()
	n = t.n
	yy, xx = np.mgrid[0:n, 0:n]
	larg = 16
	tabua = xx // larg
	off = rng.integers(0, n, n // larg)[tabua]
	tom = rng.uniform(-0.08, 0.08, n // larg)[tabua]
	veio = np.sin((xx % larg) * 0.9 + np.sin((yy + off) / n * 2 * np.pi * 3) * 2.2 + tabua)
	ruido = ruido_periodico(n, [4, 16, 32], rng)
	v = 0.55 + veio * 0.12 + (ruido - 0.5) * 0.25 + tom
	# nós
	for _ in range(5):
		cx, cy = rng.uniform(0, n, 2)
		dx = np.abs(xx - cx)
		dx = np.minimum(dx, n - dx)
		dy = np.abs(yy - cy)
		dy = np.minimum(dy, n - dy)
		d = np.hypot(dx * 1.4, dy * 0.8)
		v = np.where(d < 2.5, 0.15, np.where(d < 4.0, v - 0.15, v))
	fresta = (xx % larg) == 0
	borda = (xx % larg) == 1
	v = np.where(fresta, 0.02, np.where(borda, v + 0.1, v))
	# pregos no topo e no meio de cada tábua
	pregos = ((xx % larg) == larg // 2) & ((yy % 64) == 6)
	t.alt = np.where(fresta, -0.6, veio * 0.08 + ruido * 0.15)
	idx = _quant(np.clip(v, 0, 1), "madeira")
	t.pintar(np.ones((n, n), bool), "madeira", idx)
	t.cor[pregos] = _rgb(RAMPAS["pedra"][4])
	t.alt[pregos] = 0.4
	return t


def telha(semente=3):
	"""Telhas capa-canal em fiadas de 16 px, borda de baixo arredondada e desencontrada."""
	rng = np.random.default_rng(semente)
	t = Tex()
	n = t.n
	yy, xx = np.mgrid[0:n, 0:n]
	alt_f, larg = 16, 16
	fiada = yy // alt_f
	u = (xx + (fiada % 2) * (larg // 2)) % larg
	v_ = (yy % alt_f) / alt_f  # 0 topo da fiada, 1 base
	# curvatura de cada telha (canal) e base arredondada (a fiada de cima cobre a de baixo)
	curva = np.cos((u / larg - 0.5) * np.pi)  # 1 no meio, 0 nas juntas
	base_curva = 1.0 - (1 - curva) * 0.35
	cobre = v_ > base_curva  # abaixo da curva aparece a sombra da próxima fiada
	h = curva * 0.6 + v_ * 0.4
	tom = rng.uniform(-0.12, 0.12, (n // alt_f + 1, n // larg + 2))
	tt = tom[fiada, (xx + (fiada % 2) * (larg // 2)) // larg % (n // larg)]
	ruido = ruido_periodico(n, [8, 32], rng)
	v = 0.45 + curva * 0.22 + tt + (ruido - 0.5) * 0.15 - v_ * 0.08
	v = np.where(cobre, 0.05, v)
	v = np.where((yy % alt_f) == 0, v + 0.08, v)  # borda de cima mais clara (espessura)
	t.alt = np.where(cobre, -0.4, h * 0.5)
	idx = _quant(np.clip(v, 0, 1), "telha")
	t.pintar(np.ones((n, n), bool), "telha", idx)
	# líquen em algumas telhas
	liq = (ruido_periodico(n, [3, 6], rng) > 0.9) & ~cobre & (curva > 0.6)
	t.pintar(liq, "musgo", np.where(v_ < 0.5, 1, 2))
	return t


def pedra(semente=4):
	"""Muro de pedra em fiadas irregulares (Voronoi achatado), com rejunte e musgo."""
	rng = np.random.default_rng(semente)
	t = Tex()
	n = t.n
	pts = []
	y = 0.0
	while y < n:
		h = rng.uniform(10, 16)
		x = rng.uniform(0, 8)
		while x < n:
			w = rng.uniform(14, 26)
			pts.append((x + w / 2, y + h / 2))
			x += w
		y += h
	pts = np.array(pts)
	pts[:, 1] = pts[:, 1] * n / max(y, 1)
	borda, cel = _voronoi(pts, n, (0.75, 1.15))
	alt = np.clip(borda / 4.0, 0, 1)
	tom = rng.uniform(-0.12, 0.12, len(pts))[cel]
	ruido = ruido_periodico(n, [8, 16, 32], rng)
	rejunte = borda < 1.2
	v = 0.62 + tom + (ruido - 0.5) * 0.25 - (1 - alt) * 0.2
	v = np.where(rejunte, 0.04, v)
	t.alt = np.where(rejunte, -0.5, alt * 0.6 + ruido * 0.2)
	idx = _quant(np.clip(v, 0, 1), "pedra")
	t.pintar(np.ones((n, n), bool), "pedra", idx)
	musgo = (ruido_periodico(n, [4, 8], rng) > 0.78) & (borda < 3.0)
	t.pintar(musgo, "musgo", np.where(rejunte, 2, 1))
	return t


def paredao(semente=5):
	"""Barranco de terra: camadas inclinadas, pedrinhas e raízes."""
	rng = np.random.default_rng(semente)
	t = Tex()
	n = t.n
	yy, xx = np.mgrid[0:n, 0:n]
	ondula = ruido_periodico(n, [2, 4], rng)
	camada = np.sin((yy + ondula * 18) / n * 2 * np.pi * 5)
	ruido = ruido_periodico(n, [8, 16, 32], rng)
	v = 0.5 + camada * 0.15 + (ruido - 0.5) * 0.35
	t.alt = camada * 0.2 + ruido * 0.3
	idx = _quant(np.clip(v, 0, 1), "paredao")
	t.pintar(np.ones((n, n), bool), "paredao", idx)
	# pedrinhas (2-4 px) com fresta embaixo
	for _ in range(26):
		cx, cy = rng.integers(0, n, 2)
		r = rng.uniform(1.2, 2.4)
		dx = np.abs(xx - cx)
		dx = np.minimum(dx, n - dx)
		dy = np.abs(yy - cy)
		dy = np.minimum(dy, n - dy)
		d = np.hypot(dx, dy * 1.2)
		m = d < r
		t.pintar(m, "pedra", np.where(d < r * 0.5, 1, 3))
		t.alt[m] += 0.4
	# raízes: curvas de 1 px descendo
	for _ in range(5):
		x, y = rng.integers(0, n, 2)
		for _ in range(int(rng.integers(10, 30))):
			t.cor[y % n, x % n] = _rgb(RAMPAS["raiz"][int(rng.integers(0, 2))])
			t.alt[y % n, x % n] += 0.3
			x += int(rng.choice([-1, 0, 0, 1]))
			y += 1
	return t


def beirada(semente=6):
	"""Grama densa da beira do barranco: tufos em várias camadas, sem emenda."""
	rng = np.random.default_rng(semente)
	t = Tex()
	n = t.n
	ruido = ruido_periodico(n, [4, 8, 16], rng)
	v = 0.45 + (ruido - 0.5) * 0.4
	t.alt = ruido * 0.3
	t.pintar(np.ones((n, n), bool), "grama", _quant(np.clip(v, 0, 1), "grama"))
	g = RAMPAS["grama"]
	for _ in range(260):  # folhas: traços de 1 px, 2-4 px de altura, ponta clara
		x, y = rng.integers(0, n, 2)
		alto = int(rng.integers(2, 5))
		for k in range(alto):
			yy = (y - k) % n
			t.cor[yy, x] = _rgb(g[0] if k == alto - 1 else g[2 if k else 4])
			t.alt[yy, x] = 0.4 + k * 0.15
		x2 = (x + int(rng.choice([-1, 1]))) % n
		t.cor[(y - alto + 1) % n, x2] = _rgb(g[1])
	return t


def tufo(nome, semente=7):
	"""Tufo de capim ou flores, 48×32 (base na última linha, fundo transparente)."""
	rng = np.random.default_rng(semente)
	w, h = 48, 32
	img = np.zeros((h, w, 4), np.uint8)
	alt = np.zeros((h, w))
	g = RAMPAS["grama"]
	for i in range(34):
		x0 = rng.normal(w / 2, 7)
		inc = rng.normal(0, 0.35) + (x0 - w / 2) * 0.03
		altura = rng.uniform(12, 28) * (1 - abs(x0 - w / 2) / w)
		for k in range(int(altura)):
			x = int(round(x0 + inc * k + np.sin(k * 0.3 + i) * 0.5))
			y = h - 1 - k
			if 0 <= x < w and 0 <= y < h:
				tom = 4 if k < altura * 0.3 else 2 if k < altura * 0.7 else 0
				img[y, x] = (*_rgb(g[min(5, tom + (i % 2))]), 255)
				alt[y, x] = k / h
	if nome == "flores":
		cores = RAMPAS["flor"]
		for _ in range(7):
			cx, cy = int(rng.normal(w / 2, 8)), int(rng.uniform(3, 14))
			c = cores[int(rng.integers(0, 4))]
			for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
				x, y = cx + dx, cy + dy
				if 0 <= x < w and 0 <= y < h:
					img[y, x] = (*_rgb(c), 255)
			if 0 <= cx < w and 0 <= cy < h:
				img[cy, cx] = (*_rgb(cores[4] if c != cores[1] else cores[3]), 255)
	nrm = np.zeros((h, w, 4), np.uint8)
	mask = img[..., 3] > 0
	yy, xx = np.mgrid[0:h, 0:w]
	# Curvatura volumétrica OpenGL (+X direita, +Y para cima, +Z câmera):
	# folhas inclinam para fora a partir do centro do tufo e apontam para cima nas pontas.
	gx = np.gradient(alt, axis=1)
	gy = np.gradient(alt, axis=0)
	nx = np.clip((xx - (w - 1) * 0.5) / (w * 0.45) * 0.45 - gx * 1.6, -0.75, 0.75)
	ny = np.clip(0.15 + alt * 0.45 + gy * 1.6, -0.75, 0.75)
	if nome == "flores":
		# Reaplica domo esférico nas pétalas (OpenGL +Y para cima)
		rng_f = np.random.default_rng(semente)
		for _ in range(34):
			rng_f.normal(w / 2, 7)
			rng_f.normal(0, 0.35)
			rng_f.uniform(12, 28)
		for _ in range(7):
			cx, cy = int(rng_f.normal(w / 2, 8)), int(rng_f.uniform(3, 14))
			rng_f.integers(0, 4)
			for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
				x, y = cx + dx, cy + dy
				if 0 <= x < w and 0 <= y < h:
					nx[y, x] = dx * 0.48
					ny[y, x] = -dy * 0.48 + 0.30
	nz = np.sqrt(np.clip(1.0 - nx * nx - ny * ny, 0.16, 1.0))
	nrm[mask, 0] = np.clip(np.round((nx[mask] * 0.5 + 0.5) * 255), 0, 255).astype(np.uint8)
	nrm[mask, 1] = np.clip(np.round((ny[mask] * 0.5 + 0.5) * 255), 0, 255).astype(np.uint8)
	nrm[mask, 2] = np.clip(np.round((nz[mask] * 0.5 + 0.5) * 255), 0, 255).astype(np.uint8)
	nrm[..., 3] = img[..., 3]
	return img, nrm


MATERIAIS = {"reboco": reboco, "madeira": madeira, "telha": telha, "pedra": pedra, "paredao": paredao, "beirada": beirada}


def main():
	OUT.mkdir(parents=True, exist_ok=True)
	for nome, fab in MATERIAIS.items():
		t = fab()
		assert set(np.unique(t.alfa)) <= {0, 255}
		Image.fromarray(t.rgba(), "RGBA").save(OUT / f"{nome}.png")
		Image.fromarray(t.normal(), "RGBA").save(OUT / f"{nome}_n.png")
		print(f"cenario/{nome}.png")
	for nome in ("capim", "flores"):
		img, nrm = tufo(nome)
		Image.fromarray(img, "RGBA").save(OUT / f"{nome}.png")
		Image.fromarray(nrm, "RGBA").save(OUT / f"{nome}_n.png")
		print(f"cenario/{nome}.png")


if __name__ == "__main__":
	main()
