#!/usr/bin/env bash
set -euo pipefail

SERVICE="win-srv-01"
STATIC_IP="172.28.0.11"
WEB_PORT="8006"
WEB_URL="http://127.0.0.1:$WEB_PORT"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_FILE="$SCRIPT_DIR/compose.yaml"
ENV_FILE="$SCRIPT_DIR/.env"

if ! command -v docker >/dev/null 2>&1; then
  echo "Error: docker is not installed or not in PATH." >&2
  exit 1
fi

if ! docker info >/dev/null 2>&1; then
  echo "Error: Docker daemon is not reachable. Start it with: sudo systemctl enable --now docker" >&2
  exit 1
fi

if [[ ! -f "$ENV_FILE" ]]; then
  echo "Error: Missing $ENV_FILE. Run: cp \"$SCRIPT_DIR/.env.example\" \"$ENV_FILE\"" >&2
  exit 1
fi

echo "Starting $SERVICE..."
docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" up -d "$SERVICE"

if [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]] && command -v xdg-open >/dev/null 2>&1; then
  for _ in {1..15}; do
    if (echo >/dev/tcp/127.0.0.1/"$WEB_PORT") 2>/dev/null; then
      xdg-open "$WEB_URL" >/dev/null 2>&1 &
      break
    fi
    sleep 1
  done
fi

cat <<EOF

$SERVICE is running.
  Static IP:   $STATIC_IP (windows-net)
  Web Viewer:  $WEB_URL  (default Windows Server Core console & install progress)
  Logs:        docker compose -f "$COMPOSE_FILE" logs -f $SERVICE

Opening an interactive shell inside the Linux wrapper container ($SERVICE).
Note: This is the container's Linux shell (not Windows PowerShell/SConfig).
Use the Web Viewer at $WEB_URL (or optional RDP/OpenSSH) for the Windows CLI.
Typing 'exit' leaves $SERVICE running in the background.

EOF

exec docker exec -it "$SERVICE" sh -c 'if command -v bash >/dev/null 2>&1; then exec bash; else exec sh; fi'
