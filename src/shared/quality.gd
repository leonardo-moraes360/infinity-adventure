class_name Quality
extends RefCounted
## Nível de qualidade gráfica: --qualidade=baixa|media|alta na linha de comando (depois
## de `--`). Padrão: alta. Afeta só o cliente.
##
##   baixa: sem SSAO, sem névoa volumétrica, sem glow, metade do capim, sombras curtas
##   media: SSAO e glow, sem névoa volumétrica
##   alta:  tudo

enum Level { BAIXA, MEDIA, ALTA }

static var _level: int = -1


static func level() -> int:
	if _level < 0:
		_level = Level.ALTA
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--qualidade="):
				match arg.get_slice("=", 1):
					"baixa":
						_level = Level.BAIXA
					"media", "média":
						_level = Level.MEDIA
	return _level


static func at_least(l: int) -> bool:
	return level() >= l


static func grass_density() -> float:
	return 0.5 if level() == Level.BAIXA else 1.0
