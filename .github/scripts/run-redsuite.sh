#!/usr/bin/env bash
set -euo pipefail
family=${1:-}
shift || true
case "$family" in
  redshift|redhat|redline) ;;
  *) echo "Usage: $0 {redshift|redhat|redline} [selections...]" >&2; exit 1 ;;
esac
sudo prlimit --pid $$ --nofile=1048576:1048576
sudo sysctl -q fs.inotify.max_user_instances=1280
sudo sysctl -q fs.inotify.max_user_watches=655360
[ -n "${REDSUITE_CLONE_URL:-}" ] || unset REDSUITE_CLONE_URL
args=("$family" run)
if [ "$family" = redshift ] || [ "$family" = redhat ]; then
  args+=(--fresh-concurrency "${REDSUITE_FRESH_CONCURRENCY:-4}" --shared-concurrency "${REDSUITE_SHARED_CONCURRENCY:-8}")
fi
if [ "$family" = redline ]; then
  args+=(--profile lite --duration 30s)
fi
if [ "$#" -gt 0 ]; then
  args+=("$@")
fi
exec ./redsuite-dist/redsuite "${args[@]}"
