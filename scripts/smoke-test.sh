#!/bin/sh
# Smoke test: validate compose, import the app's modules in the image, start the Streamlit app
# and check its health endpoint and non-root user. Needs no model download and no Ollama.
set -eu

IMG="${IMG:-rag-app:local}"
PROJECT="${PROJECT:-rag-smoke}"
PORT="${RAG_PORT:-8502}"
export RAG_PORT="$PORT"
dc() { docker compose -p "$PROJECT" "$@"; }
cleanup() { dc down -v >/dev/null 2>&1 || true; }
trap cleanup EXIT

[ "${SKIP_BUILD:-0}" = "1" ] || docker build -t "$IMG" .
dc config -q

docker run --rm --entrypoint python "$IMG" -c \
  "import config.settings as s, src.chains.rag_chain, src.ingestion.ingest; assert s.CHROMA_DIR and s.EMBEDDING_MODEL; print('imports ok')" \
  | grep -q "imports ok" || { echo "FAIL: application modules do not import"; exit 1; }

dc up -d --wait --wait-timeout 120 app

body="$(curl -s "http://127.0.0.1:$PORT/_stcore/health")"
[ "$body" = "ok" ] || { echo "FAIL: health endpoint returned: $body"; dc logs app | tail -20; exit 1; }

uid="$(dc exec -T app id -u)"
[ "$uid" != "0" ] || { echo "FAIL: app runs as root"; exit 1; }

echo "PASS: smoke test (uid=$uid)"
