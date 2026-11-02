# Directories arrive as separate arguments; head limits output to 120 items per folder.
for root in "$@"; do
  [ -d "$root" ] || continue
  find "$root" -maxdepth 4 -ignore_readdir_race \
    \( -type d -name '.*' -prune \) -o \
    \( -type d \( -name node_modules -o -name build -o -name dist -o -name target -o -name result -o -name venv -o -name .venv -o -name __pycache__ -o -name .pytest_cache -o -name .mypy_cache -o -name .tox -o -name .next -o -name .turbo -o -name .gradle -o -name Trash -o -name 'Code Cache' -o -name GPUCache \) -prune \) -o \
    \( \( -type f -o -type d \) ! -name '.*' -printf '%y\t%p\0' \) 2>/dev/null | head -z -n 120
done
