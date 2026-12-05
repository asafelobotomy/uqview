#!/usr/bin/env bash
# Writes packaging/flatpak/cargo-sources.json from the Cargo.lock files named below, so that
# flatpak-builder (which builds offline, as Flathub does) has every crate. CI runs this before the
# build; the file is generated, not committed. Needs git, python3 with aiohttp and tomlkit.
set -eu
cd "$(dirname "$0")/../.."
rev=9d86d336a39b9af38b86f114b6ce5820fe260f91 # flatpak-builder-tools
tools=${FLATPAK_BUILDER_TOOLS:-${TMPDIR:-/tmp}/flatpak-builder-tools}
if [ ! -d "$tools/.git" ]; then
    git init -q "$tools"
    git -C "$tools" fetch -q --depth 1 https://github.com/flatpak/flatpak-builder-tools "$rev"
    git -C "$tools" checkout -q FETCH_HEAD
fi
python3 -c 'import aiohttp, tomlkit' 2>/dev/null || python3 -m pip install -q --user aiohttp tomlkit
locks=${CARGO_LOCKS:-Cargo.lock}
n=0
for lock in $locks; do
    python3 "$tools/cargo/flatpak-cargo-generator.py" "$lock" -o "packaging/flatpak/cargo-sources.$n.json"
    n=$((n + 1))
done
# One file: every crate once (lockfiles share many).
python3 - packaging/flatpak/cargo-sources.*.json <<'PY'
import json, sys
seen, out = set(), []
for f in sorted(sys.argv[1:]):
    for s in json.load(open(f)):
        k = json.dumps(s, sort_keys=True)
        if k not in seen:
            seen.add(k); out.append(s)
json.dump(out, open("packaging/flatpak/cargo-sources.json", "w"), indent=1)
PY
rm -f packaging/flatpak/cargo-sources.*.json
echo "prepare: packaging/flatpak/cargo-sources.json from $locks"
