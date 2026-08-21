#!/usr/bin/env bash
# Regression tests for bin/pfwd. Run: tests/test_pfwd.sh
set -uo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
PFWD="$ROOT/bin/pfwd"
WORK=$(mktemp -d)
trap 'rm -rf -- "$WORK"' EXIT

export PFWD_REGISTRY="$WORK/registry.json"
failures=0

check() {
  local label="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    printf 'ok   %s\n' "$label"
  else
    printf 'FAIL %s (expected %s, got %s)\n' "$label" "$expected" "$actual"
    failures=$((failures + 1))
  fi
}

"$PFWD" init >/dev/null 2>&1
check 'init creates registry' 'yes' "$([ -f "$PFWD_REGISTRY" ] && echo yes || echo no)"

"$PFWD" add api 8080 db.internal:5432 --note 'staging tunnel' >/dev/null 2>&1
check 'add exits zero' '0' "$?"

"$PFWD" add other 8080 host.internal:22 >/dev/null 2>&1
check 'duplicate port exits three' '3' "$?"

"$PFWD" add api 9090 host.internal:22 >/dev/null 2>&1
check 'duplicate name exits one' '1' "$?"

"$PFWD" add bad notaport host.internal:22 >/dev/null 2>&1
check 'non numeric port exits two' '2' "$?"

count=$("$PFWD" list --json | python3 -c 'import json, sys; print(len(json.load(sys.stdin)))')
check 'list json reports one entry' '1' "$count"

"$PFWD" check 8080 >/dev/null 2>&1
check 'check taken port exits three' '3' "$?"

"$PFWD" check 9999 >/dev/null 2>&1
check 'check free port exits zero' '0' "$?"

out=$("$PFWD" show api)
check 'show prints name' 'name: api' "$(printf '%s\n' "$out" | head -n 1)"

"$PFWD" rm api >/dev/null 2>&1
check 'rm exits zero' '0' "$?"

out=$("$PFWD" list)
check 'empty registry message' 'no forwards registered' "$out"

if [ "$failures" -gt 0 ]; then
  printf '%d check(s) failed\n' "$failures"
  exit 1
fi
printf 'all checks passed\n'
