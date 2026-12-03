class_name MapPalette
extends RefCounted
## Paleta fechada das camadas PNG do mapa (ADR 0003). 1 pixel = 1 tile.
##
## Documentação para quem pinta: assets/mapa/PALETA.md. Mudou aqui, mude lá também.
## Cada cor vira o caractere usado por WorldLayout (o mesmo do antigo mapa ASCII).

## chao.png: todo pixel opaco e com uma destas cores.
const CHAO: Dictionary = {
	"74a84a": ".",  # grama
	"3e6630": ",",  # chão da floresta
	"c8a064": "=",  # trilha de terra
	"b8b4a8": "#",  # calçamento
	"4a86c8": "~",  # água (bloqueia)
}

## objetos.png: transparente (alfa 0) = sem objeto.
const OBJETOS: Dictionary = {
	"2e5a2a": "O",  # carvalho (bloqueia)
	"1e4a2a": "T",  # pinheiro (bloqueia)
	"8a5a2a": "F",  # árvore frutífera (bloqueia)
	"6a9a3a": "b",  # arbusto
	"a04a7a": "B",  # arbusto frutífero
	"2a4a8a": "P",  # poço (bloqueia)
	"b04a36": "H",  # casa: bloco 2×2 alinhado (o compilador marca H no canto e h no resto)
}

## marcas.png (ADR-0003 adendo A; cenario-e-mapa §3.3): transparente = nada.
## cor -> [tipo, bloqueia, elemento alto]. Tipos têm id = índice + 1 em MARCA_TIPOS.
const MARCAS: Dictionary = {
	"8a6a40": ["carroca", true, false],
	"a08a60": ["estaca", false, false],
	"6a5040": ["cerca_espinho", true, false],
	"4a4038": ["cratera", false, false],
	"c04040": ["estandarte", false, true],
	"b0a070": ["amuleto", false, false],
	"909090": ["marco_cemiterio", false, false],
	"143a20": ["pinheiro_gigante", true, true],
	"5a4a3a": ["trincheira", false, false],
	"7a6a5a": ["torre_vigia", true, true],
}
const MARCA_TIPOS: Array[String] = ["carroca", "estaca", "cerca_espinho", "cratera", "estandarte",
	"amuleto", "marco_cemiterio", "pinheiro_gigante", "trincheira", "torre_vigia"]
## Cor que força a cicatriz do tile: vermelho 255, verde 0, azul = cicatriz × 255.
const FORCA_CICATRIZ_RG: Array[int] = [255, 0]
## Caractere de célula para marca que bloqueia (WorldLayout.BLOCKING).
const MARCA_BLOQUEIA: String = "X"

## zonas.png: id de zona. Preto = sem zona.
const ZONAS: Dictionary = {
	"000000": 0,
	"e0c060": 1,  # vila (zona segura)
	"90d070": 2,  # Orla das Raízes (era Orla da Mata)
	"407030": 3,  # Floresta das Bruxas (era Mata dos Lobos)
	"204030": 4,  # Pinheiral das Cinzas (era Pinheiral Velho), junto ao antigo front
	"d0b070": 5,  # Campos e Rio Claro
	"a09080": 6,  # Colinas do Norte
}

## Nomes no universo Magicless (docs/design/regiao-inicial.md, seção 0; provisórios).
const ZONE_NAMES: Dictionary = {
	0: "", 1: "Vila de Pedravale", 2: "Orla das Raízes", 3: "Floresta das Bruxas",
	4: "Pinheiral das Cinzas", 5: "Campos e Rio Claro", 6: "Colinas do Norte",
}

## altura.png: cinza puro (R = G = B) = nível × ALTURA_PASSO, níveis 0 a 7.
const ALTURA_PASSO: int = 32
const MAX_LEVEL: int = 7

## densidade.png: canal vermelho 0–255 (máscara do diretor de spawn).


static func hex(c: Color) -> String:
	return c.to_html(false).to_lower()


static func color_of(table: Dictionary, value: Variant) -> Color:
	for key: String in table:
		if table[key] == value:
			return Color.html(key)
	return Color(0, 0, 0, 0)
