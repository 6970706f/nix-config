# app-index [--max-depth N] [--max-entries N] DIRECTORY...
# the limits come from the launcher settings; anything that isn't a positive integer falls back
# to the default
positive() { [[ "$1" =~ ^[1-9][0-9]*$ ]]; }

depth=4
entries=120
while [[ $# -gt 0 ]]; do
  case "$1" in
    --max-depth) depth=$2; shift 2 ;;
    --max-entries) entries=$2; shift 2 ;;
    *) break ;;
  esac
done
positive "$depth" || { printf 'app-index: ignoring max depth %q\n' "$depth" >&2; depth=4; }
positive "$entries" || { printf 'app-index: ignoring max entries %q\n' "$entries" >&2; entries=120; }

# per-directory entry limits (my.fileIndex.entriesPerDirectory), one "LIMIT<TAB>PATH" per line
declare -A limit_for=()
while IFS=$'\t' read -r limit path; do
  [ -n "$path" ] || continue
  if positive "$limit"; then
    limit_for["$path"]=$limit
  else
    printf 'app-index: ignoring limit %q for %s\n' "$limit" "$path" >&2
  fi
done <<< "${APP_INDEX_LIMITS:-}"

for root in "$@"; do
  [ -d "$root" ] || continue
  find "$root" -maxdepth "$depth" -ignore_readdir_race \
    \( -type d -name '.*' -prune \) -o \
    \( -type d \( -name node_modules -o -name build -o -name dist -o -name target -o -name result -o -name venv -o -name .venv -o -name __pycache__ -o -name .pytest_cache -o -name .mypy_cache -o -name .tox -o -name .next -o -name .turbo -o -name .gradle -o -name Trash -o -name 'Code Cache' -o -name GPUCache \) -prune \) -o \
    \( \( -type f -o -type d \) ! -name '.*' -printf '%y\t%p\0' \) 2>/dev/null | head -z -n "${limit_for[$root]:-$entries}"
done
