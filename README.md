# pfwd-registry

Track local port forwards in one JSON registry so two shells never grab
the same local port.

```console
$ pfwd init
created /home/you/.config/pfwd/registry.json
$ pfwd add api 8080 db.internal:5432 --note "staging tunnel"
registered api 8080 -> db.internal:5432
$ pfwd list
LOCAL NAME  REMOTE            NOTE
8080  api   db.internal:5432  staging tunnel
$ pfwd check 8080
8080 taken by api -> db.internal:5432
```

## Commands

| Command | What it does |
| --- | --- |
| `pfwd init [--file PATH]` | Create the registry, or validate an existing one |
| `pfwd add NAME LOCAL REMOTE [--note TEXT]` | Register a forward after conflict checks |
| `pfwd rm NAME` | Drop an entry |
| `pfwd list [--json]` | Table output, or the raw entry array |
| `pfwd check LOCAL` | Exit 3 when the port is claimed |
| `pfwd show NAME` | Print one entry as key: value lines |

## Exit codes

| Code | Meaning |
| --- | --- |
| 0 | success |
| 1 | registry or entry error |
| 2 | usage error |
| 3 | local port conflict |

`PFWD_REGISTRY` overrides the default `~/.config/pfwd/registry.json`.

## Registry format

```json
{
  "version": 1,
  "forwards": [
    {
      "name": "api",
      "local": 8080,
      "remote": "db.internal:5432",
      "note": "staging tunnel"
    }
  ]
}
```

Entries are sorted by local port on every write, so diffs stay small.

## How it works

Each command is a read-modify-write through python3's json module. A failed
command leaves the registry untouched, and a conflict exits before anything
is written.

## Project layout

```text
bin/pfwd                  command dispatch and help
lib/pfwd_registry.sh      registry reads, writes, conflict checks
config/registry.example.json
tests/test_pfwd.sh        regression suite
```

## Development & Tests

```console
git clone https://github.com/aynet08723/pfwd-registry
tests/test_pfwd.sh
bash -n bin/pfwd lib/pfwd_registry.sh
```

## Limitations

- Conflict checks are lexical; a port held by a process outside the registry
  is not detected.
- The registry is a plain file, so concurrent writers can still race.
