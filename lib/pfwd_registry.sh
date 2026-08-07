#!/usr/bin/env bash
# Registry operations for pfwd.
#
# Every mutation is a read-modify-write through python3's json module, so a
# failed command never leaves a half written registry behind.

pfwd_die() {
  printf 'pfwd: %s\n' "$1" >&2
  exit "${2:-1}"
}

pfwd_require_registry() {
  [ -f "$PFWD_REGISTRY" ] || pfwd_die "registry not found: $PFWD_REGISTRY (run: pfwd init)"
}

pfwd_init() {
  local file="${1:-$PFWD_REGISTRY}"
  mkdir -p -- "$(dirname -- "$file")"
  python3 - "$file" <<'PY'
import json, os, sys

path = sys.argv[1]
if os.path.exists(path):
    try:
        with open(path, encoding='utf-8') as fh:
            json.load(fh)
    except json.JSONDecodeError as exc:
        sys.stderr.write('pfwd: invalid registry: ' + str(exc) + '\n')
        raise SystemExit(1)
    print('registry ok: ' + path)
    raise SystemExit(0)
with open(path, 'w', encoding='utf-8') as fh:
    json.dump({'version': 1, 'forwards': []}, fh, indent=2)
    fh.write('\n')
print('created ' + path)
PY
}

pfwd_add() {
  local name="${1:-}" local_port="${2:-}" remote="${3:-}" note="${4:-}"
  [ -n "$name" ] || pfwd_die 'usage: pfwd add NAME LOCAL REMOTE [--note TEXT]' 2
  pfwd_require_registry
  python3 - "$PFWD_REGISTRY" "$name" "$local_port" "$remote" "$note" <<'PY'
import json, sys

path, name, local_port, remote, note = sys.argv[1:6]


def fail(message, code=1):
    sys.stderr.write('pfwd: ' + message + '\n')
    raise SystemExit(code)


if not local_port.isdigit():
    fail('invalid local port: ' + local_port, 2)
port = int(local_port)
if not 1 <= port <= 65535:
    fail('local port out of range: ' + local_port, 2)
if ':' not in remote:
    fail('remote must look like host:port, got ' + remote, 2)
with open(path, encoding='utf-8') as fh:
    data = json.load(fh)
entries = data.setdefault('forwards', [])
for entry in entries:
    if entry['name'] == name:
        fail('name already registered: ' + name)
    if entry['local'] == port:
        fail('local port ' + local_port + ' already used by ' + entry['name'], 3)
entries.append({'name': name, 'local': port, 'remote': remote, 'note': note})
entries.sort(key=lambda item: item['local'])
with open(path, 'w', encoding='utf-8') as fh:
    json.dump(data, fh, indent=2)
    fh.write('\n')
print('registered ' + name + ' ' + local_port + ' -> ' + remote)
PY
}

pfwd_remove() {
  local name="${1:-}"
  [ -n "$name" ] || pfwd_die 'usage: pfwd rm NAME' 2
  pfwd_require_registry
  python3 - "$PFWD_REGISTRY" "$name" <<'PY'
import json, sys

path, name = sys.argv[1], sys.argv[2]
with open(path, encoding='utf-8') as fh:
    data = json.load(fh)
entries = data.setdefault('forwards', [])
kept = [entry for entry in entries if entry['name'] != name]
if len(kept) == len(entries):
    sys.stderr.write('pfwd: no entry named ' + name + '\n')
    raise SystemExit(1)
data['forwards'] = kept
with open(path, 'w', encoding='utf-8') as fh:
    json.dump(data, fh, indent=2)
    fh.write('\n')
print('removed ' + name)
PY
}

pfwd_list() {
  local mode="${1:-table}"
  pfwd_require_registry
  python3 - "$PFWD_REGISTRY" "$mode" <<'PY'
import json, sys

path, mode = sys.argv[1], sys.argv[2]
with open(path, encoding='utf-8') as fh:
    data = json.load(fh)
entries = sorted(data.get('forwards', []), key=lambda item: item['local'])
if mode == '--json':
    json.dump(entries, sys.stdout, indent=2)
    sys.stdout.write('\n')
    raise SystemExit(0)
if not entries:
    print('no forwards registered')
    raise SystemExit(0)
width = max(len(entry['name']) for entry in entries)
print('LOCAL'.ljust(6) + 'NAME'.ljust(width + 2) + 'REMOTE')
for entry in entries:
    note = '  # ' + entry['note'] if entry.get('note') else ''
    print(str(entry['local']).ljust(6) + entry['name'].ljust(width + 2) + entry['remote'] + note)
PY
}

pfwd_check() {
  local port="${1:-}"
  [ -n "$port" ] || pfwd_die 'usage: pfwd check LOCAL' 2
  pfwd_require_registry
  python3 - "$PFWD_REGISTRY" "$port" <<'PY'
import json, sys

path, port = sys.argv[1], sys.argv[2]
if not port.isdigit():
    sys.stderr.write('pfwd: not a port: ' + port + '\n')
    raise SystemExit(2)
with open(path, encoding='utf-8') as fh:
    data = json.load(fh)
for entry in data.get('forwards', []):
    if entry['local'] == int(port):
        print(port + ' taken by ' + entry['name'] + ' -> ' + entry['remote'])
        raise SystemExit(3)
print(port + ' free')
PY
}

pfwd_show() {
  local name="${1:-}"
  [ -n "$name" ] || pfwd_die 'usage: pfwd show NAME' 2
  pfwd_require_registry
  python3 - "$PFWD_REGISTRY" "$name" <<'PY'
import json, sys

path, name = sys.argv[1], sys.argv[2]
with open(path, encoding='utf-8') as fh:
    data = json.load(fh)
for entry in data.get('forwards', []):
    if entry['name'] == name:
        for key in ('name', 'local', 'remote', 'note'):
            print(key + ': ' + str(entry.get(key, '')))
        raise SystemExit(0)
sys.stderr.write('pfwd: no entry named ' + name + '\n')
raise SystemExit(1)
PY
}
