"""LEGADO (placeholders v1). A arte atual sai de arte_v2.py; este script só roda com --legado
para não sobrescrever os assets v2.

Envia os sprites de sprites.py ao canvas Paprika e exporta as spritesheets para assets/art.

Uso (com o Paprika rodando em http://localhost:4777/mcp):
	python3 tools/art/paprika_sync.py            # envia tudo e exporta
	python3 tools/art/paprika_sync.py lobo casa  # só esses sprites

O canvas é a fonte editável: dá para retocar os sprites lá e reexportar com --export-only.
Os sprites ficam no workspace "Infinity Adventure · sprites" (criado se não existir),
sem trocar o workspace ativo do canvas.
"""
from __future__ import annotations

import base64
import json
import sys
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import sprites  # noqa: E402

URL = "http://localhost:4777/mcp"
WORKSPACE = "Infinity Adventure · sprites"
ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets" / "art"


class Paprika:
	def __init__(self) -> None:
		self.sid: str | None = None
		self.next_id = 1
		self._post({"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {
			"protocolVersion": "2025-06-18", "capabilities": {},
			"clientInfo": {"name": "infinity-adventure-art", "version": "1"}}})
		self._post({"jsonrpc": "2.0", "method": "notifications/initialized"})

	def _post(self, body: dict) -> dict:
		headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
		if self.sid:
			headers["Mcp-Session-Id"] = self.sid
		req = urllib.request.Request(URL, json.dumps(body).encode(), headers)
		with urllib.request.urlopen(req, timeout=120) as resp:
			self.sid = resp.headers.get("Mcp-Session-Id") or self.sid
			raw = resp.read()
		return json.loads(raw) if raw else {}

	def call(self, name: str, args: dict) -> dict:
		self.next_id += 1
		res = self._post({"jsonrpc": "2.0", "id": self.next_id, "method": "tools/call",
			"params": {"name": name, "arguments": args}})
		if "error" in res:
			raise RuntimeError(f"{name}: {res['error']}")
		result = res["result"]
		if result.get("isError"):
			raise RuntimeError(f"{name}: {result['content'][0].get('text')}")
		return result


def workspace_id(p: Paprika) -> str:
	data = p.call("list_workspaces", {"includeArchived": True})["structuredContent"]
	for ws in data["workspaces"]:
		if ws["name"] == WORKSPACE:
			return ws["id"]
	return p.call("create_workspace", {"name": WORKSPACE})["structuredContent"]["workspace"]["id"]


def find_sprite(p: Paprika, ws: str, name: str) -> str | None:
	res = p.call("find_nodes", {"workspaceId": ws, "name": name, "exact": True})
	for node in res.get("structuredContent", {}).get("nodes", []):
		if node.get("name") == name and node.get("type") == "sprite":
			return node["id"]
	return None


def push(p: Paprika, ws: str, page: str, item: dict) -> str:
	old = find_sprite(p, ws, item["name"])
	if old:
		p.call("delete_nodes", {"workspaceId": ws, "ids": [old]})
	palette = [{"color": hex_, "name": name} for _, hex_, name in sprites.PALETTE]
	legend = {ch: hex_ for ch, hex_, _ in sprites.PALETTE}
	created = p.call("create_sprite", {
		"workspaceId": ws, "parentId": page, "name": item["name"],
		"gridWidth": item["w"], "gridHeight": item["h"], "palette": palette,
		"frames": len(item["frames"]), "duration": item["duration"],
		"tags": [{"name": n, "from": a, "to": b} for n, a, b in item["tags"]],
		"layers": ["Base"], "batch": f"sprite {item['name']}",
	})["structuredContent"]
	sprite_id = created["spriteId"]
	layer = created["layerIds"][0]
	for i, rows in enumerate(item["frames"]):
		p.call("paint_pixels", {"workspaceId": ws, "id": layer, "frame": i, "rows": rows,
			"legend": legend, "unlink": True, "batch": f"sprite {item['name']}"})
	return sprite_id


def export(p: Paprika, ws: str, sprite_id: str, item: dict) -> Path:
	res = p.call("export_sprite", {"workspaceId": ws, "id": sprite_id, "format": "sheet",
		"layout": "rows", "json": "paprika", "name": item["name"]})
	out = ASSETS / item["out"]
	out.parent.mkdir(parents=True, exist_ok=True)
	for block in res["content"]:
		if block["type"] == "image":
			out.write_bytes(base64.b64decode(block["data"]))
		elif block["type"] == "text" and block["text"].lstrip().startswith("{"):
			meta = json.loads(block["text"])
			if "frames" in meta:
				out.with_suffix(".json").write_text(json.dumps(meta, indent="\t", ensure_ascii=False) + "\n")
	return out


def main(argv: list[str]) -> None:
	if "--legado" not in argv:
		sys.exit("paprika_sync.py gera os placeholders v1 e sobrescreveria a arte v2. Use tools/art/arte_v2.py (ou passe --legado).")
	argv = [a for a in argv if a != "--legado"]
	export_only = "--export-only" in argv
	names = [a for a in argv if not a.startswith("--")]
	p = Paprika()
	ws = workspace_id(p)
	page = p.call("create_page", {"workspaceId": ws, "name": "Sprites", "ensure": True})["structuredContent"]["page"]
	for item in sprites.catalog():
		if names and item["name"] not in names:
			continue
		sprite_id = find_sprite(p, ws, item["name"]) if export_only else push(p, ws, page, item)
		if not sprite_id:
			print(f"! {item['name']} não está no canvas")
			continue
		out = export(p, ws, sprite_id, item)
		print(f"{item['name']}: {out.relative_to(ROOT)}")


if __name__ == "__main__":
	main(sys.argv[1:])
