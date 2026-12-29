#!/bin/sh
# vendor-meshoptimizer.sh — meshoptimizer's tangent generator, vendored (AGENTS.package.md, "Vendoring a C library";
# kyoten's rendering.md § Decided, 2026-12-28, the owner's on which generator).
#
# It owns third_party/meshoptimizer/ and third_party/VENDORED.md. Nothing it writes is hand-edited: moving the pin is a
# change to VERSION and SHA below, a run, a read of the diff, the tests, whose curved grid holds the generator to
# mikktspace.c's own numbers (tests/src/tangents.kama), and a version bump of the package.
#
# The files are the ones csrc/tangentseam.cpp includes, as the compiler lists them, so a pin that includes another one is
# copied whole or does not compile. They are upstream's to the byte.
#
#   tools/vendor-meshoptimizer.sh            # fetch, copy
#   tools/vendor-meshoptimizer.sh --check    # do it aside and compare, changing nothing
set -eu

VERSION=v1.3
SHA=9e1f07b159d3cb777f1c67ed31fc11fd117986f4
REPO=https://github.com/zeux/meshoptimizer

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
fail() { echo "vendor-meshoptimizer: $1" >&2; exit 1; }
for t in git clang++; do command -v "$t" >/dev/null 2>&1 || fail "needs $t on PATH"; done

git init -q "$WORK/up"
git -C "$WORK/up" fetch -q --depth 1 --filter=blob:none "$REPO" "$SHA" || fail "could not fetch $REPO at $SHA"
git -C "$WORK/up" -c core.autocrlf=false checkout -q FETCH_HEAD -- src LICENSE.md
[ "$(git -C "$WORK/up" rev-parse FETCH_HEAD)" = "$SHA" ] || fail "what was fetched is not $SHA"

# Beside a copy of the seam, so the compiler can say what the seam includes of it.
mkdir -p "$WORK/pkg/csrc" "$WORK/pkg/third_party/meshoptimizer"
cp "$ROOT/csrc/tangentseam.cpp" "$ROOT/csrc/tangentseam.h" "$WORK/pkg/csrc/"
cp -R "$WORK/up/src" "$WORK/pkg/third_party/meshoptimizer/"
( cd "$WORK/pkg" && clang++ -std=gnu++17 -MM csrc/tangentseam.cpp ) | tr ' \\' '\n\n' | sed -n 's#^.*third_party/meshoptimizer/##p' | sort -u > "$WORK/files"
grep -q '^src/tangentspace.cpp$' "$WORK/files" || fail "csrc/tangentseam.cpp does not include the generator"

OUT="$WORK/out/meshoptimizer"
mkdir -p "$OUT/src"
while read -r f; do cp "$WORK/up/$f" "$OUT/$f"; done < "$WORK/files"
cp "$WORK/up/LICENSE.md" "$OUT/"
cat > "$WORK/out/VENDORED.md" <<EOF
# Vendored by tools/vendor-meshoptimizer.sh. Do not edit: run the script.

- \`meshoptimizer/\`: meshoptimizer $VERSION ($REPO, commit $SHA), MIT
  (\`meshoptimizer/LICENSE.md\`): its tangent generator, the $(wc -l < "$WORK/files" | tr -d ' ') files \`csrc/tangentseam.cpp\` includes, as they are. The rest of it
  is not here.
EOF

# third_party/ also holds the wgpu-native and DXC a gate may fetch, which git ignores and this leaves alone.
if [ "${1:-}" = --check ]; then
  { diff -r "$OUT" "$ROOT/third_party/meshoptimizer" && diff "$WORK/out/VENDORED.md" "$ROOT/third_party/VENDORED.md"; } > "$WORK/diff" 2>&1 \
    || { head -20 "$WORK/diff"; fail "third_party/ is not what $SHA gives"; }
  echo "vendor-meshoptimizer: third_party/ is what $SHA gives"
  exit 0
fi
rm -rf "$ROOT/third_party/meshoptimizer"
mkdir -p "$ROOT/third_party"
cp -R "$OUT" "$ROOT/third_party/meshoptimizer"
cp "$WORK/out/VENDORED.md" "$ROOT/third_party/VENDORED.md"
echo "vendor-meshoptimizer: $(wc -l < "$WORK/files" | tr -d ' ') files at $SHA"
