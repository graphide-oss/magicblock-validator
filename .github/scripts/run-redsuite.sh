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
elif [ -n "${REDSUITE_SHARD_INDEX:-}" ] && [ -n "${REDSUITE_SHARD_TOTAL:-}" ] && [ "${REDSUITE_SHARD_TOTAL}" -gt 1 ]; then
  mapfile -t all_scenarios < <(./redsuite-dist/redsuite "$family" list | grep -v '(explicit only)' | awk '{print $1}')
  shard_scenarios=()
  idx=$((REDSUITE_SHARD_INDEX - 1))
  total=${REDSUITE_SHARD_TOTAL}
  for i in "${!all_scenarios[@]}"; do
    if (( i % total == idx )); then
      shard_scenarios+=("${all_scenarios[$i]}")
    fi
  done
  echo "RedSuite shard ${REDSUITE_SHARD_INDEX}/${REDSUITE_SHARD_TOTAL}: ${#shard_scenarios[@]} of ${#all_scenarios[@]} scenarios: ${shard_scenarios[*]}"
  if [ "${#shard_scenarios[@]}" -eq 0 ]; then
    echo "No scenarios assigned to shard ${REDSUITE_SHARD_INDEX}/${REDSUITE_SHARD_TOTAL}; exiting."
    exit 0
  fi
  args+=("${shard_scenarios[@]}")
fi
exec ./redsuite-dist/redsuite "${args[@]}"
