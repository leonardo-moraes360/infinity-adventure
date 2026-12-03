"""Renderizador de billboards em pixel art a partir de um boneco 3D simples (SDF).

Cada personagem é um conjunto de peças (esferas, elipsoides, cones arredondados,
caixas) presas a ossos. Para cada uma das 8 direções e cada frame de animação o
boneco é girado, visto pela câmera do jogo (ortográfica, inclinada ~30°) e cada pixel
recebe o tom da rampa do material conforme a luz (alto-esquerda), a oclusão nas
junções e as bordas internas. O resultado já sai quantizado na paleta mestre.

Assim as 8 direções e os frames de caminhada ficam coerentes entre si: a forma é uma
só e muda apenas o ângulo. O modelo 3D é só a base; detalhes de rosto e acabamento
são materiais do próprio modelo (olhos, cinto, alça), não pintura por cima.

Convenções:
- unidades = pixels do sprite; y para cima; o personagem olha para +z no modelo;
- pés em y = 0; o pivô do sprite é o centro da linha de baixo;
- direções relativas à tela: s = para baixo (de frente para a câmera), l = direita.
- normal maps na convenção OpenGL (Y+ para cima), a mesma do Godot.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field
from typing import Callable

import numpy as np

# Ordem das direções nas sheets e o ângulo (graus) para onde o boneco olha na tela.
DIRECOES: list[tuple[str, float]] = [
	("s", 0.0), ("sl", 45.0), ("l", 90.0), ("nl", 135.0),
	("n", 180.0), ("no", 225.0), ("o", 270.0), ("so", 315.0),
]

ELEVACAO = math.radians(30.0)  # inclinação da câmera usada no desenho
LUZ = np.array([-0.55, 0.70, 0.45])  # alto-esquerda, um pouco de frente
LUZ = LUZ / np.linalg.norm(LUZ)


# ---------------------------------------------------------------------------
# Primitivas SDF (P: array (N, 3))
# ---------------------------------------------------------------------------

def sphere(c, r):
	c = np.asarray(c, float)
	return lambda P: np.linalg.norm(P - c, axis=1) - r


def ellipsoid(c, rad):
	c = np.asarray(c, float)
	rad = np.asarray(rad, float)

	def f(P):
		q = (P - c) / rad
		k0 = np.linalg.norm(q, axis=1)
		k1 = np.linalg.norm(q / rad, axis=1)
		return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)
	return f


def round_cone(a, b, ra, rb):
	"""Cilindro afunilado com pontas arredondadas entre a (raio ra) e b (raio rb)."""
	a = np.asarray(a, float)
	b = np.asarray(b, float)
	ba = b - a
	l2 = float(ba @ ba)

	def f(P):
		pa = P - a
		h = np.clip((pa @ ba) / l2, 0.0, 1.0)
		r = ra + (rb - ra) * h
		return np.linalg.norm(pa - np.outer(h, ba), axis=1) - r
	return f


def box(c, half, r=0.0):
	c = np.asarray(c, float)
	half = np.asarray(half, float)

	def f(P):
		q = np.abs(P - c) - (half - r)
		out = np.linalg.norm(np.maximum(q, 0.0), axis=1)
		inside = np.minimum(np.max(q, axis=1), 0.0)
		return out + inside - r
	return f


def intersect(*fs):
	return lambda P: np.max(np.stack([f(P) for f in fs]), axis=0)


def subtract(f, g):
	return lambda P: np.maximum(f(P), -g(P))


def union(*fs):
	return lambda P: np.min(np.stack([f(P) for f in fs]), axis=0)


def halfspace(n, d):
	"""Região n·P >= d (distância com sinal: negativa dentro)."""
	n = np.asarray(n, float)
	k = np.linalg.norm(n)
	n = n / k
	d = d / k  # d vale para a normal como foi escrita (n·P >= d)
	return lambda P: d - P @ n


def transformed(f, pivot=(0, 0, 0), rot_x=0.0, rot_y=0.0, rot_z=0.0, offset=(0, 0, 0)):
	"""Aplica à peça uma rotação (graus) em torno de pivot e depois um deslocamento."""
	pivot = np.asarray(pivot, float)
	offset = np.asarray(offset, float)
	R = rot_matrix(rot_x, rot_y, rot_z)

	def g(P):
		q = (P - offset - pivot) @ R  # inversa de R (R ortonormal): P @ R == R^T P
		return f(q + pivot)
	return g


def rot_matrix(rx=0.0, ry=0.0, rz=0.0):
	ax, ay, az = (math.radians(v) for v in (rx, ry, rz))
	Rx = np.array([[1, 0, 0], [0, math.cos(ax), -math.sin(ax)], [0, math.sin(ax), math.cos(ax)]])
	Ry = np.array([[math.cos(ay), 0, math.sin(ay)], [0, 1, 0], [-math.sin(ay), 0, math.cos(ay)]])
	Rz = np.array([[math.cos(az), -math.sin(az), 0], [math.sin(az), math.cos(az), 0], [0, 0, 1]])
	return Rz @ Ry @ Rx


# ---------------------------------------------------------------------------
# Cena
# ---------------------------------------------------------------------------

@dataclass
class Peca:
	nome: str
	sdf: Callable
	material: str
	grupo: str = ""  # peças do mesmo grupo se fundem (pele com pele, etc.)
	vies: float = 0.0  # clareia (+) ou escurece (-) a peça: rosto com sombra mais curta
	textura: Callable | None = None  # f(P_modelo) -> deslocamento de valor (pelo, tecido)
	pintura: Callable | None = None  # f(P_modelo) -> material de cada ponto ("" = o da peça)
	camada: str = "corpo"  # corpo, cabeca ou arma (visual em camadas)


@dataclass
class Boneco:
	pecas: list[Peca] = field(default_factory=list)
	fusao: float = 0.8  # raio de fusão suave entre peças do mesmo grupo

	def add(self, nome, sdf, material, grupo="", vies=0.0, textura=None, pintura=None, camada=None):
		self.pecas.append(Peca(nome, sdf, material, grupo or nome, vies, textura, pintura, camada or self.camada_atual))

	camada_atual: str = "corpo"

	def so(self, camadas) -> "Boneco":
		"""Cópia só com as peças dessas camadas."""
		return Boneco([p for p in self.pecas if p.camada in camadas], self.fusao)

	def avaliar(self, P):
		"""Distância da união e índice da peça mais próxima."""
		D = np.stack([p.sdf(P) for p in self.pecas])  # (k, N)
		idx = np.argmin(D, axis=0)
		d = D[idx, np.arange(D.shape[1])]
		# fusão suave dentro de cada grupo: suaviza a junção (axila, pescoço)
		if self.fusao > 0:
			grupos = {}
			for i, p in enumerate(self.pecas):
				grupos.setdefault(p.grupo, []).append(i)
			k = self.fusao
			best = d.copy()
			for ids in grupos.values():
				if len(ids) < 2:
					continue
				g = D[ids]
				# smooth-min exponencial
				m = np.min(g, axis=0)
				s = -k * np.log(np.sum(np.exp(-(g - m) / k), axis=0)) + m
				best = np.minimum(best, s)
			d = best
		return d, idx


def _camera_basis(phi_deg: float, elev: float = ELEVACAO, orto: bool = False):
	"""Converte coordenadas da tela (sx, sy, profundidade) em coordenadas do modelo."""
	e = elev
	# espaço da câmera (x direita, y cima, z para a câmera) -> mundo (antes do giro)
	X = np.array([1.0, 0.0, 0.0])
	# projeção oblíqua "3/4": alturas preservadas, topo das formas visível
	U = np.array([0.0, 1.0, 0.0])                    # cima da tela
	if orto:  # câmera ortográfica de verdade (cenário: casas, árvores)
		U = np.array([0.0, math.cos(e), -math.sin(e)])
	V = np.array([0.0, math.sin(e), math.cos(e)])   # raio para a câmera
	phi = math.radians(phi_deg)
	# o boneco gira phi; levamos o ponto do mundo para o modelo girando -phi em y
	c, s = math.cos(phi), math.sin(phi)
	# modelo->mundo: x' = x c + z s ; z' = -x s + z c  (olhar +z vira (sin, cos))
	M = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
	Minv = M.T
	Uo = np.array([0.0, math.cos(e), -math.sin(e)])  # cima ortonormal (para a luz)
	return X, U, V, Minv, M, Uo


@dataclass
class Render:
	mat: np.ndarray      # (H, W) índice da peça, -1 vazio
	tom: np.ndarray      # (H, W) 0=luz 1=base 2=sombra 3=sombra profunda
	prof: np.ndarray     # (H, W) profundidade (maior = mais perto da câmera)
	normal: np.ndarray   # (H, W, 3) normal em espaço da câmera
	pos: np.ndarray      # (H, W, 3) posição no modelo


def _marcha_esfera(boneco, sx, sy, X, U, V, M, escala, passo, alcance, folga=0.6):
	"""Sphere tracing: anda max(d·folga, passo) por raio; devolve (dentro, último fora) ou NaN.

	O passo mínimo é o mesmo da marcha fixa, então nada mais fino que `passo` é pulado
	a mais do que na marcha antiga; longe do boneco o raio anda pela distância do SDF.
	"""
	n = sx.size
	t = np.full(n, float(alcance))
	ant = np.full(n, float(alcance) + passo)
	lo = np.full(n, np.nan)
	hi = np.full(n, np.nan)
	ativo = np.arange(n)
	while ativo.size:
		ta = t[ativo]
		Pw = np.outer(sx[ativo], X) + np.outer(sy[ativo], U) + np.outer(ta, V)
		d, _ = boneco.avaliar(Pw @ M)
		dentro = d < 0
		acertou = ativo[dentro]
		lo[acertou] = ta[dentro]
		hi[acertou] = ant[acertou]
		segue = ~dentro
		a = ativo[segue]
		ant[a] = t[a]
		t[a] = t[a] - np.maximum(d[segue] * escala * folga, passo)
		ativo = a[t[a] >= -alcance]
	return lo, hi


def render(boneco: Boneco, phi_deg: float, W: int, H: int, base_y: int,
		chao_y: float = 0.0, passo: float = 0.25, alcance: float = 40.0,
		limiares=(0.80, 0.50, 0.30), ao_forca: float = 0.9, escala: float = 1.0, elevacao: float | None = None, orto: bool = False,
		luz_pintada: bool | float = True, esfera: bool = False) -> Render:
	"""Renderiza o boneco virado para phi_deg na tela.

	base_y: linha (de cima para baixo) onde fica o chão do modelo (y=0) no pé.
	"""
	X, U, V, Minv, M, Uo = _camera_basis(phi_deg, ELEVACAO if elevacao is None else math.radians(elevacao), orto)
	M = M / escala  # pontos do mundo encolhem para o modelo: o boneco aparece escala vezes maior
	ys, xs = np.mgrid[0:H, 0:W]
	sx = xs + 0.5 - W / 2.0
	# o ponto (0, y, 0) cai em sy = y; a linha base_y é o chão
	sy = (base_y + 0.5 - ys)  # unidades de tela acima do chão (pixel center)
	sx = sx.ravel()
	sy = sy.ravel()
	n = sx.size
	if esfera:
		lo_all, hi_all = _marcha_esfera(boneco, sx, sy, X, U, V, M, escala, passo, alcance)
		ok = ~np.isnan(lo_all)
		ii = np.nonzero(ok)[0]
		lo = lo_all[ii]
		hi = hi_all[ii]
	else:
		ts = np.arange(alcance, -alcance, -passo)
		hit_t = np.full(n, np.nan)
		# marcha de frente (perto da câmera) para trás
		for t in ts:
			todo = np.isnan(hit_t)
			if not todo.any():
				break
			ii = np.nonzero(todo)[0]
			Pw = np.outer(sx[ii], X) + np.outer(sy[ii], U) + np.outer(np.full(ii.size, t), V)
			Pm = Pw @ M  # mundo -> modelo (M ortonormal: P @ M == Minv @ P)
			d, _ = boneco.avaliar(Pm)
			dentro = d < 0
			hit_t[ii[dentro]] = t
		ok = ~np.isnan(hit_t)
		ii = np.nonzero(ok)[0]
		lo = hit_t[ii].copy()
		hi = lo + passo
	# refina por bissecção entre o ponto dentro (lo) e o último fora (hi)
	largura = float(np.max(hi - lo)) if ii.size else passo
	for _ in range(max(6, int(math.ceil(math.log2(max(largura, passo) / passo * 64))))):
		mid = (lo + hi) / 2
		Pw = np.outer(sx[ii], X) + np.outer(sy[ii], U) + np.outer(mid, V)
		d, _ = boneco.avaliar(Pw @ M)
		dentro = d < 0
		lo = np.where(dentro, mid, lo)
		hi = np.where(dentro, hi, mid)
	t = lo
	Pw = np.outer(sx[ii], X) + np.outer(sy[ii], U) + np.outer(t, V)
	Pm = Pw @ M
	_, idx = boneco.avaliar(Pm)
	# normal por diferenças centrais em espaço do modelo
	eps = 0.3
	grad = np.zeros_like(Pm)
	for k in range(3):
		o = np.zeros(3)
		o[k] = eps
		grad[:, k] = boneco.avaliar(Pm + o)[0] - boneco.avaliar(Pm - o)[0]
	nm = grad / np.maximum(np.linalg.norm(grad, axis=1, keepdims=True), 1e-6)
	nw = nm @ (M.T * escala)  # modelo -> mundo
	ncam = np.stack([nw @ X, nw @ Uo, nw @ V], axis=1)
	# oclusão ambiente por SDF
	ao = np.zeros(ii.size)
	for j, h in enumerate((0.8, 1.6, 2.6, 3.6)):
		d, _ = boneco.avaliar(Pm + nm * h)
		ao += (h - np.clip(d, -h, h)) / h * (0.5 ** j)
	ao = np.clip(ao / 1.875, 0, 1)
	# sem luz pintada: cor só com oclusão e textura; o volume vem do normal map e da luz do jogo
	# luz_pintada: True = luz inteira, False = sem luz, número = força (0..1) da luz de forma
	k = float(luz_pintada)
	lam = 0.36 + (ncam @ LUZ - 0.36) * k
	vies = np.array([p.vies for p in boneco.pecas])[idx]
	for k, p in enumerate(boneco.pecas):
		if p.textura is not None:
			sel = idx == k
			if sel.any():
				vies = vies.copy()
				vies[sel] += p.textura(Pm[sel])
	v = 0.5 + 0.5 * lam - ao_forca * ao * 0.35 + vies
	tom = np.sum([v <= lim for lim in limiares], axis=0)  # 0 = luz; um tom por limiar

	mat = np.full(n, -1)
	mat[ii] = idx
	tom_full = np.full(n, -1)
	tom_full[ii] = tom
	prof = np.full(n, -np.inf)
	prof[ii] = t
	nrm = np.zeros((n, 3))
	nrm[ii] = ncam
	pos = np.zeros((n, 3))
	pos[ii] = Pm
	return Render(mat.reshape(H, W), tom_full.reshape(H, W), prof.reshape(H, W),
		nrm.reshape(H, W, 3), pos.reshape(H, W, 3))


# ---------------------------------------------------------------------------
# Composição final: rampa por material, bordas internas e contorno
# ---------------------------------------------------------------------------

def compor(r: Render, boneco: Boneco, rampas: dict[str, list[str]], contorno: str,
		borda_interna: float = 2.5, contorno_luz: bool = True, tom_borda: int = 2) -> np.ndarray:
	"""Devolve imagem (H, W) de strings hex ('' = transparente)."""
	H, W = r.mat.shape
	img = np.full((H, W), "", dtype=object)
	mats = [p.material for p in boneco.pecas]
	tom = r.tom.copy()
	# borda interna: pixel atrás de uma peça mais próxima escurece um degrau
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		viz = np.roll(np.roll(r.prof, dy, 0), dx, 1)
		vm = np.roll(np.roll(r.mat, dy, 0), dx, 1)
		with np.errstate(invalid="ignore"):
			dif = np.nan_to_num(viz - r.prof, nan=0.0, neginf=0.0, posinf=0.0)
		atras = (r.mat >= 0) & (vm >= 0) & (dif > borda_interna)
		tom = np.where(atras, np.maximum(tom, tom_borda), tom)
	troca = np.full((H, W), "", dtype=object)
	for k, p in enumerate(boneco.pecas):
		if p.pintura is not None:
			sel = r.mat == k
			if sel.any():
				troca[sel] = p.pintura(r.pos[sel])
	for y in range(H):
		for x in range(W):
			m = r.mat[y, x]
			if m < 0:
				continue
			rampa = rampas[troca[y, x] or mats[m]]
			img[y, x] = rampa[min(tom[y, x], len(rampa) - 1)]
	# contorno externo de 1 px (fora da silhueta)
	sil = r.mat >= 0
	out = np.zeros_like(sil)
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		out |= np.roll(np.roll(sil, dy, 0), dx, 1)
	out &= ~sil
	# np.roll dá a volta no quadro: refaz as bordas sem o vizinho do lado oposto
	out[:, 0] = ~sil[:, 0] & sil[:, 1]
	out[:, -1] = ~sil[:, -1] & sil[:, -2]
	out[0, :] = ~sil[0, :] & (sil[1, :] | np.roll(sil[0, :], 1) | np.roll(sil[0, :], -1))
	out[-1, :] = ~sil[-1, :] & (sil[-2, :] | np.roll(sil[-1, :], 1) | np.roll(sil[-1, :], -1))
	img[out] = contorno
	return img


def normal_map(r: Render, contorno_img: np.ndarray) -> np.ndarray:
	"""Normal map RGBA (OpenGL, Y+ cima) no mesmo recorte do sprite."""
	H, W = r.mat.shape
	out = np.zeros((H, W, 4), np.uint8)
	n = r.normal.copy()
	n[..., 1] = n[..., 1]
	rgb = np.clip((n * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8)
	op = r.mat >= 0
	out[op, :3] = rgb[op]
	out[op, 3] = 255
	# contorno: normal voltada para a câmera
	borda = (contorno_img != "") & ~op
	out[borda] = (128, 128, 255, 255)
	return out


def para_rgba(img: np.ndarray) -> np.ndarray:
	H, W = img.shape
	out = np.zeros((H, W, 4), np.uint8)
	for y in range(H):
		for x in range(W):
			h = img[y, x]
			if h:
				out[y, x] = (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)
	return out


def recortar_camada(img: np.ndarray, r: Render, boneco: Boneco, camada: str, contorno: str,
		borda: float = 4.0) -> np.ndarray:
	"""Da imagem composta (corpo + camada), fica só o que é da camada, mais o contorno dela.

	O contorno entra fora da silhueta e também sobre o corpo, onde a camada está na frente.
	"""
	H, W = r.mat.shape
	da_camada = np.array([p.camada == camada for p in boneco.pecas] + [False])
	m = da_camada[r.mat]  # r.mat == -1 cai no último (False)
	out = np.full((H, W), "", dtype=object)
	out[m] = img[m]
	anel = np.zeros_like(m)
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		viz = np.zeros_like(m)
		pv = np.full((H, W), -np.inf)
		ys = slice(max(dy, 0), H + min(dy, 0))
		yd = slice(max(-dy, 0), H + min(-dy, 0))
		xs = slice(max(dx, 0), W + min(dx, 0))
		xd = slice(max(-dx, 0), W + min(-dx, 0))
		viz[yd, xd] = m[ys, xs]
		pv[yd, xd] = np.where(m[ys, xs], r.prof[ys, xs], -np.inf)
		with np.errstate(invalid="ignore"):
			atras = (r.mat < 0) | (pv - r.prof > borda)
		anel |= viz & ~m & atras
	out[anel] = contorno
	return out
