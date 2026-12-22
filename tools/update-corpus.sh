#!/usr/bin/env bash
# tools/update-corpus.sh — writes the records of the sample models in tests/assets/gltf/, run on purpose (kyoten's
# rendering.md § Decided, 2026-12-21, the owner's "25 in the suite"). The tests never write one: a model file whose
# issues differ from its record, or that has none, is printed as one line, `corpus-record <file> <base64>`. This builds
# and runs the tests natively in debug, collects those lines, and hands them to tools/update-corpus.mjs, which holds each
# file's issues to glTF-Validator's npm build and writes its record, or refuses it, saying why. Then review the change in
# its diff and run tools/test.sh, which must pass, before committing.
#
#   GLTF_VALIDATOR=<the npm package gltf-validator 2.0.0-dev.3.10's directory> tools/update-corpus.sh
set -euo pipefail
. "$(dirname "$0")/legs.sh"
: "${GLTF_VALIDATOR:?name the directory of the npm package gltf-validator 2.0.0-dev.3.10 (npm install gltf-validator@2.0.0-dev.3.10)}"

work=tests/out/update-corpus
rm -rf "$work"
mkdir -p "$work"
echo "== native, debug"
buildNative debug
runNative debug "" "$work/native.log" > /dev/null || true
grep '^corpus-record ' "$work/native.log" > "$work/lines" || true
if [ ! -s "$work/lines" ]; then
    echo "update-corpus: every model file matched its record; nothing to write"
    exit 0
fi
node tools/update-corpus.mjs "$work/lines"
echo
git status --short -- tests/assets/gltf
