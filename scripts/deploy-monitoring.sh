#!/usr/bin/env bash
# Sync monitoring/ to the monitoring host and start it with Docker Compose.
#
# Safe to rerun. ~/.config/homelab/monitoring.env (see monitoring/env.example)
# is the source of truth for secrets: when present it replaces the host's .env.
# Configs are bind mounts read at start, so any changed file restarts the stack.
#
# Usage: scripts/deploy-monitoring.sh user@<host> [remote dir, default /opt/monitoring]
#
# The SSH user needs Docker access (docker group), and sudo on the first run to
# create the remote dir.
set -euo pipefail

host=${1:?usage: $0 user@<host> [remote dir]}
dir=${2:-/opt/monitoring}
repo=$(cd "$(dirname "$0")/.." && pwd)
env_file=${MONITORING_ENV_FILE:-$HOME/.config/homelab/monitoring.env}

ssh -t "$host" "test -w $dir || sudo install -d -m 0750 -o \"\$(id -un)\" -g \"\$(id -gn)\" $dir"

# Content-only comparison (-c, no times), so -i lists real changes only.
# --delete mirrors monitoring/ but keeps the host's .env.
changed=$(rsync -rlpci --delete --exclude .env "$repo/monitoring/" "$host:$dir/")
if [ -f "$env_file" ]; then
  changed+=$(rsync -pci --chmod=F600 "$env_file" "$host:$dir/.env")
fi

ssh "$host" DIR="$dir" CHANGED="${changed:+1}" bash -s <<'REMOTE'
set -euo pipefail
cd "$DIR"
if [ ! -f .env ]; then
  echo "$DIR/.env is missing: put monitoring.env in ~/.config/homelab and rerun." >&2
  exit 1
fi
docker compose pull --quiet
docker compose up -d --remove-orphans
if [ -n "$CHANGED" ]; then docker compose restart; fi
docker compose ps
REMOTE
