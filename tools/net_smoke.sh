#!/usr/bin/env bash
# Teste de fumaça de rede: sobe um servidor dedicado e conecta um cliente headless.
# O cliente sai com 0 quando recebe o próprio personagem e todos os lobos pela rede.
set -euo pipefail
GODOT="${GODOT:-godot}"
PORT="${PORT:-7791}"
cd "$(dirname "$0")/.."

"$GODOT" --headless --path . -- --server --port="$PORT" > server.log 2>&1 &
SERVER=$!
trap 'kill $SERVER 2>/dev/null || true' EXIT
sleep 2

set +e
timeout 30 "$GODOT" --headless --path . -- --client --connect=127.0.0.1 --port="$PORT" --smoke-test > client.log 2>&1
CODE=$?
set -e

echo "--- servidor"; cat server.log
echo "--- cliente"; cat client.log
if grep -E "SCRIPT ERROR|ERROR:" server.log client.log; then
	echo "Erros nos logs" >&2
	exit 1
fi
exit $CODE
