#!/usr/bin/env bash
set -euo pipefail

config=${1:?Usage: verify-config.sh <.config>}
template="$(dirname "$0")/../config/r5s.config"
if [[ ! -s "$config" ]]; then
  echo "Missing configuration: $config" >&2
  exit 1
fi

# Check the requested settings after Kconfig resolves dependencies.
failed=0
while IFS= read -r entry; do
  case "$entry" in
    CONFIG_*=*) ;;
    "# CONFIG_"*" is not set")
      symbol=${entry#\# }
      symbol=${symbol% is not set}
      if grep -Eq "^${symbol}=(y|m)$" "$config"; then
        echo "Unexpected enabled option: $symbol" >&2
        failed=1
      fi
      continue ;;
    *) continue ;;
  esac
  if ! grep -Fxq "$entry" "$config"; then
    echo "Missing setting: $entry" >&2
    failed=1
  fi
done < "$template"
exit "$failed"
