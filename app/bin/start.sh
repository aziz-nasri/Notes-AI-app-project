#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PYTHONPATH="$PWD/vendor"
exec python3 -m gunicorn --bind "0.0.0.0:${APP_PORT:-8080}" --workers 1 --threads 8 app:app