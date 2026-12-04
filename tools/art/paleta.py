"""Paleta mestre v1 do Infinity Adventure, em rampas por material.

Cada rampa vai do tom mais claro (luz) ao mais escuro (sombra profunda), com leve
hue-shift: luz puxa para o amarelo/quente, sombra para o roxo/frio. As cores da paleta
dos placeholders (sprites.py) continuam aqui; as novas estão marcadas com "# novo".
"""
from __future__ import annotations

CONTORNO = "#1a1420"

RAMPAS: dict[str, list[str]] = {
	# pele
	"pele": ["#f2c9a0", "#d9a07a", "#a8664a", "#7a4038"],  # novo: sombra profunda
	"olho": ["#1a1420"],  # pupila e pálpebra
	"olho_branco": ["#f4ecdc"],  # novo
	"boca": ["#8a3a34"],  # novo
	# cabelo castanho
	"cabelo": ["#9a6236", "#7a4a2a", "#4f2e1c", "#36201a"],  # novo: luz e profunda
	# Vagante: capa de lã/couro, camisa, calça, botas
	"capa": ["#a8844a", "#8a6a3c", "#6a4e2a", "#463218"],  # novo: luz
	"camisa": ["#e0d0a4", "#c8b48a", "#9a8460", "#6e5c44"],  # novo: luz e profunda
	"tunica": ["#8ea05a", "#6c8044", "#4e5e34", "#363f2a"],  # novo: túnica verde-musgo do Vagante
	"calca": ["#62749a", "#4a5a7a", "#34405a", "#262c42"],  # novo: luz e profunda
	"couro": ["#a0683a", "#7a4a26", "#522f18", "#3a2014"],  # novo: profunda
	"aco_claro": ["#ffffff", "#dce6ec", "#a8b4bc", "#6a7480"],  # novo: fio de lâmina
	"metal": ["#e8eef0", "#a8b4bc", "#6a7480", "#464c5a"],  # novo: profunda
	"ouro": ["#f8e890", "#f0d060", "#c09030", "#80581e"],  # novo: luz, sombra, profunda
	# classes
	"madeira": ["#b07a44", "#8a5a30", "#5e3a20", "#40261a"],  # novo: cajados, arco
	"capa_vermelha": ["#d0504a", "#a83634", "#7a2430", "#521a2a"],  # novo: Guerreiro
	"manto": ["#6a7ad8", "#4452a8", "#2c3470", "#1e2250"],  # manto azul (Mago, Mestre)
	"roxo": ["#8a5ab0", "#663e8e", "#46286a", "#2e1a4a"],  # novo: Invocador
	"branco": ["#f4f0e6", "#d8d2c4", "#aaa498", "#7a766e"],  # novo: Curador
	"capuz_verde": ["#6a9a4a", "#4a7a36", "#345a2a", "#243e20"],  # novo: Arqueiro
	"orbe": ["#d8fff6", "#6ae0d8", "#2ea0a8", "#1a6a7a"],  # novo: brilho mágico azul
	"orbe_roxo": ["#f4d8ff", "#c07ae8", "#8a46c0", "#5a2a8a"],  # novo: brilho do Invocador
	"loiro": ["#f0d890", "#d0b060", "#a08040", "#6e5430"],  # novo: cabelo do Curador
	"grisalho": ["#f4f2ec", "#cfcdc6", "#9e9c98", "#6e6c6c"],  # novo: barba do Mestre
	"folha": ["#9ccf62", "#74a84a", "#548436", "#3a6228"],
	# cenário
	"pedra": ["#d0ccc0", "#a09c90", "#747066", "#4e4b46"],
	"reboco": ["#efe4c8", "#cdbd98", "#a89670", "#7a6a50"],  # novo: profunda
	"telhado": ["#d86a4c", "#b04a36", "#7e3028", "#542020"],  # ajustado
	"vidro": ["#9ac8e8", "#4a7aa8", "#2e4a74", "#1e2e4a"],  # novo
	"flor": ["#ff9aaa", "#e05072", "#a8324e"],  # novo
	"agua": ["#7ab8e8", "#4a86c8", "#2e5a94", "#1e3c6a"],
	"casca": ["#8a6a4a", "#6a4e34", "#4a3424", "#30221a"],  # novo: tronco
	"folha_clara": ["#b4dc6a", "#8cc04e", "#62963a", "#44702c"],  # novo: macieira
	"pinho": ["#5a9a5a", "#3e7a46", "#2a5a36", "#1c4028"],  # novo
	"maca": ["#ff7a6a", "#e0342c", "#a01e24"],  # novo
	"amora": ["#a070d0", "#6a3aa0", "#40206a"],  # novo
	"iris": ["#2a1e3a"],  # EYE_SOURCE: o jogo troca este tom pela cor de olho escolhida
	"sobrancelha": ["#4f2e1c"],
	"labio": ["#a85a4c"],
	"bochecha": ["#e8a88a", "#d08a6e", "#a8664a", "#7a4038"],
	# aldeões
	"vestido": ["#e08a8a", "#c05a64", "#8e3a4c", "#5e2638"],  # novo: camponesa
	"lenco": ["#f4ecd0", "#d8caa4", "#a8987a", "#786c58"],  # novo
	"avental": ["#9a7a5a", "#7a5a3e", "#54402c", "#3a2a1e"],  # novo: ferreiro
	"tunica_mercador": ["#d0a040", "#b07c28", "#80581c", "#563a14"],  # novo: mercador
	"tunica_crianca": ["#7ab0d8", "#5a8cb8", "#3e6a92", "#2a4a6a"],  # novo
	# animais da floresta (novos)
	"labio_animal": ["#e8a09a", "#c07a78", "#8e5458", "#5e3a40"],
	"veado": ["#d8a468", "#b47e48", "#875834", "#5a3a28"],
	"chifre": ["#ecdcb8", "#c8b088", "#94785a", "#645040"],
	"urso": ["#96684a", "#704a36", "#4e3228", "#33211e"],
	"urso_focinho": ["#d0a478", "#a87e58", "#7a5840", "#54402f"],
	"javali": ["#8e7464", "#68544a", "#483a36", "#302728"],
	"coelho": ["#e4d0b0", "#c0a684", "#927a60", "#665444"],
	"esquilo": ["#ee9850", "#c46c30", "#8e4624", "#5e2e20"],
	"penas": ["#8cc4f0", "#4e8cd0", "#345f9c", "#263f6c"],
	"peito_ave": ["#ffc070", "#ea8a40", "#b05a2c", "#783a24"],
	"bico": ["#f4c84c", "#c08a2c"],
	"cobra": ["#b8cc58", "#869c3a", "#5a6e2e", "#3a4a26"],
	"cobra_marca": ["#6a5a34", "#4e4028", "#382e20", "#28221a"],
	"penas_corvo": ["#5a5e6e", "#3a3c4a", "#262832", "#16171e"],  # novo: corvo (bestiário §3.5)
	"bico_corvo": ["#8a8690", "#5e5a66", "#403c48", "#2a2730"],  # bico e brilho do olho do corvo
	"penas_coruja": ["#b89a72", "#8e7252", "#66503a", "#443528"],  # novo: coruja
	"peito_coruja": ["#e6d6b6", "#c4ae8a", "#968266", "#6a5c4a"],
	"raposa": ["#e08a44", "#b8642c", "#864620", "#5a2e18"],  # novo: raposa
	# fauna definitiva em pseudo pixel art (fauna_px.py, 2026-12-04): naturais, um pouco
	# dessaturadas para o mundo de trincheira; o acento saturado é o olho da coruja
	"corvo": ["#646a86", "#3a3d4e", "#24252f", "#141419"],  # novo: luz puxada para o azul-violeta (brilho iridescente)
	"corvo_bico": ["#76767c", "#4e4e55", "#323238", "#1a1a1e"],  # novo: bico e patas
	"olho_corvo": ["#8a6c56", "#5a4436"],  # novo: íris castanho-escura
	"coruja": ["#b0905e", "#86683f", "#5c4529", "#3a2b1b"],  # novo: dorso e asas (bufo)
	"coruja_peito": ["#dcc596", "#bb9f6c", "#927a4f", "#655437"],  # novo: peito e pés emplumados
	"coruja_listra": ["#5a4229", "#3e2d1b", "#2a1e13", "#1b140d"],  # novo: estrias, barras e aro do disco
	"coruja_disco": ["#d4c09a", "#b09a74", "#887456", "#5e513e"],  # novo: disco facial
	"olho_coruja": ["#ec9426", "#c06212", "#86400c"],  # novo: acento saturado da coruja
	"raposa_pelo": ["#cf8c54", "#a6653a", "#774628", "#4c2d1b"],  # novo: raposa (dessaturada da `raposa`)
	"raposa_meia": ["#4e3e36", "#302622", "#1f1917", "#141010"],  # novo: meias, dorso das orelhas
	# lobo
	"pelo": ["#b4b2bc", "#8a8898", "#626074", "#444256"],  # ajustado: lobo cinzento, não branco
	"pelo_escuro": ["#5e5c6c", "#46445a", "#323044", "#232130"],
	"pelo_claro": ["#e0dccf", "#bdb8aa", "#948e82", "#6c675e"],
	"olho_lobo": ["#ffd25a"],
	"nariz": ["#2a2228"],
	"dente": ["#f4f0e4", "#c8c0ae"],
	"lingua": ["#d85a5a", "#a83a40"],
	# medieval + dieselpunk (2026-12-03): trincheira dessaturada (s 0,05-0,30 nas referências do Leonardo),
	# placas de ferro sobre lona, couro e latão gastos; só a Corrente (cristal) é saturada
	"oliva": ["#868468", "#66654d", "#4a4a39", "#32322a"],  # novo: capote de trincheira
	"caqui": ["#ab9b7e", "#877960", "#625746", "#433c31"],  # novo: calça de campanha
	"lona": ["#a8a08c", "#857e6c", "#615b4f", "#423e37"],  # novo: colete, perneiras
	"ferro": ["#9a9c98", "#6d706c", "#4a4c49", "#2e302e"],  # novo: ferro fosco rebitado
	"latao": ["#d8bc7c", "#a98a4c", "#76602f", "#4c3d20"],  # novo: fivelas, aros, rebites
	"couro_escuro": ["#7a5a40", "#5a402e", "#3e2c21", "#281d17"],  # novo: arreios, botas
	"capote": ["#a8977b", "#86735b", "#605142", "#3f352c"],  # novo: capote cáqui-areia (ref. pixel art do Leonardo)
	"azul_oficial": ["#5e6a7e", "#444e60", "#2f3746", "#1f242f"],  # novo: sobrecasaca da Academia (Mago)
	"creme": ["#d2c9b2", "#ada38a", "#807862", "#575245"],  # novo: jaleco de campanha (Curador)
	"roxo_escuro": ["#6e5c78", "#53445d", "#3b3045", "#271f30"],  # novo: manto do Invocador
	"preto_feltro": ["#58534f", "#3e3a37", "#2a2725", "#1a1817"],  # novo: cartola, couro preto
	"malha": ["#8e918e", "#646864", "#444744", "#2b2d2b"],  # novo: cota de malha
	"cristal_verde": ["#eaffd8", "#9ae07a", "#4fa84a", "#2a6a34"],  # novo: Corrente da cura
	"cristal_roxo": ["#f4dcff", "#c08ae8", "#8a4ec0", "#5a2e8a"],  # novo: Corrente dos sonhos
	"tinta_vermelha": ["#a85a44", "#874232", "#622f26", "#42201c"],  # novo: placa pintada, lascada
	"cristal": ["#e6fff8", "#7ef0e0", "#2fb8b4", "#1a6e78"],  # novo: acumulador de Corrente
}


def _meio(a: str, b: str) -> str:
	return "#" + "".join("%02x" % ((int(a[i:i + 2], 16) + int(b[i:i + 2], 16)) // 2) for i in (1, 3, 5))


def rampas_hd() -> dict[str, list[str]]:
	"""Rampas para sprites de 96 px: um tom intermediário entre cada par (4 -> 7 tons)."""
	saida = {}
	for nome, r in RAMPAS.items():
		hd = [r[0]]
		for a, b in zip(r, r[1:]):
			hd += [_meio(a, b), b]
		saida[nome] = hd
	return saida


def todas() -> list[str]:
	cores: list[str] = [CONTORNO]
	for r in RAMPAS.values():
		for c in r:
			if c not in cores:
				cores.append(c)
	return cores
