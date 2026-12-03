#!/usr/bin/env bash
# Teste de fumaça de rede: sobe um servidor dedicado (com banco descartável) e conecta
# clientes headless. Cada cliente sai com 0 quando recebe o próprio personagem e todos
# os lobos pela rede.
#   1. conta nova (criada no primeiro login)
#   2. mesma conta de novo (confere a senha gravada)
#   3. senha errada: o cliente precisa ser recusado
set -euo pipefail
GODOT="${GODOT:-godot}"
PORT="${PORT:-7791}"
cd "$(dirname "$0")/.."

DATA_DIR="$(mktemp -d)"
"$GODOT" --headless --path . -- --server --port="$PORT" --data-dir="$DATA_DIR" > server.log 2>&1 &
SERVER=$!
trap 'kill $SERVER 2>/dev/null || true; rm -rf "$DATA_DIR"' EXIT
sleep 2

client() {
	timeout 30 "$GODOT" --headless --path . -- --client --connect=127.0.0.1 --port="$PORT" \
		--smoke-test --account=fumaca --password="$1" >> client.log 2>&1
}

: > client.log
set +e
client segredo-123; FIRST=$?
client segredo-123; SECOND=$?
client senha-errada; WRONG=$?
set -e
kill $SERVER 2>/dev/null || true
wait $SERVER 2>/dev/null || true

echo "--- servidor"; cat server.log
echo "--- clientes"; cat client.log
if grep -E "SCRIPT ERROR|ERROR:" server.log client.log; then
	echo "Erros nos logs" >&2
	exit 1
fi
[ "$FIRST" -eq 0 ] || { echo "Cliente com conta nova falhou ($FIRST)" >&2; exit 1; }
[ "$SECOND" -eq 0 ] || { echo "Cliente na mesma conta falhou ($SECOND)" >&2; exit 1; }
[ "$WRONG" -ne 0 ] || { echo "Senha errada foi aceita" >&2; exit 1; }
grep -q "login recusado: Nome ou senha incorretos." client.log || { echo "Recusa não chegou ao cliente" >&2; exit 1; }
grep -q "conta nova: fumaca" server.log || { echo "Servidor não criou a conta" >&2; exit 1; }
echo "net_smoke ok"
