#!/usr/bin/env bash
# tools/test.sh — @kama/graphics' gate: the roadmap and the feature map held to their rules, the library, its tests and
# its examples checked, and the tests program and the cube run natively, debug and release, and built for the web, debug
# and release, and run in every headless browser present, every frame held to its software GPU's golden where the leg
# names one (tools/legs.sh). The cube's is its window's last frame, read back from the window. examples/inspect is built
# natively with no webgpu, debug and release, and run on models.
#
#   tools/test.sh
#
# Run it from msys2 UCRT64 on Windows (bash -lic, so emcc and node are on PATH for the web leg), or any shell elsewhere.
# The web leg is built when `emcc` is on PATH and run, headless, under `kama run --target WASM` in every browser
# tools/browsers.mjs finds: Edge and Chrome as installed, the pinned Firefox and the pinned Chrome for Testing
# (KAMA_BROWSER names one). KAMA_BROWSER_LEGS=0 leaves the browser runs out, saying so, and =1 fails one it would skip, as
# CI's runners differ (kyoten's web-and-native.md § Decided, 2026-12-08, question 14). Each part is skipped, and says so,
# without what it needs. Every failure is a FAIL line.
#
# The goldens (tests/assets/goldens/<test>/<gpu>.png, and the cube's examples/cube/goldens/<gpu>.png) are never written
# here. A frame that differs from its golden, or has none, fails its leg and is printed as a `golden-png` line;
# tools/update-goldens.sh, run on purpose, writes those, and the change is reviewed in its diff.
set -euo pipefail
. "$(dirname "$0")/legs.sh"

# The gate's last word on itself: a run that printed a FAIL line fails, whatever its status, so a check that prints FAIL
# and forgets to set `failed` cannot pass (found by GFX-1's part 6, step 4's mutations, where the ratchet's status was
# dropped). A passing gate prints none. The gate runs itself once more under tee and holds its own output to that.
failLines() { grep -c '^FAIL' "$1" || true; }
if [ -z "${KG_GATE_INNER:-}" ]; then
    KG_GATE_INNER=1 bash "$ROOT/tools/test.sh" "$@" 2>&1 | tee tests/out/gate.log && status=0 || status=$?
    if [ "$status" = 0 ] && [ "$(failLines tests/out/gate.log)" != 0 ]; then
        echo "FAIL the gate printed $(failLines tests/out/gate.log) FAIL line(s) above, though its own status said it passed"
        echo "test: FAILED" >&2
        exit 1
    fi
    exit "$status"
fi

failed=0
step() { echo; echo "== $*"; }
rm -f tests/out/run-*.log   # this run's logs only, for the goldens' last word below

# Every failure the gate meets is a FAIL line, which CI annotates as it is printed (.github/annotate.awk): kama's own
# errors, a build's log and a program's crash print none. `must` runs a command the gate holds to pass and names it when
# it does not, a program's run included (tools/legs.sh's runners keep its output in a log as it comes); `quiet` drops a
# command's output but not must's FAIL line; `buildFailed` names a failed build after tools/legs.sh's builder has shown
# its log's last lines. From kyoten's tools/test.sh.
must() {
    local what="$1"; shift
    "$@" && return 0
    echo "FAIL $what: exit $?"
    failed=1
}
quiet() { "$@" > /dev/null; }
buildFailed() {
    echo "FAIL $1 did not build: its log is $2"
    failed=1
}
gateCase() {
    local name="$1" want="$2" got="$3"
    if [ "$got" = "$want" ]; then echo "ok   gate: $name"
    else echo "FAIL gate: $name: said '$got', where '$want'"; failed=1; fi
}
# `fetchCases <fetch-browsers.sh>`: the pinned Firefox never updates itself (KYR-13; kama-graphics bd42661). The script
# writes Firefox's enterprise policy DisableAppUpdate beside a pinned Firefox, fetched or already there, and refuses a
# Firefox there that is no longer the pinned version, read from its own application.ini, as this Windows machine's had
# updated itself (2026-12-09), naming the folder to remove. Held on crafted folders holding the pinned versions in each
# platform's layout (KAMA_BROWSERS_PLATFORM), so nothing is fetched; each browser's program is an empty file, which
# tools/browsers.mjs then names.
fetchCases() {
    local script="$1" root="$ROOT/tests/out/fetch-browsers" chrome firefox policy n=0
    chrome="$(sed -n 's/^CHROME=//p' "$script")"
    firefox="$(sed -n 's/^FIREFOX=//p' "$script")"
    policy='{ "policies": { "DisableAppUpdate": true } }'
    rm -rf "$root"
    # A crafted folder, its Firefox of the version given (the pin's unless one is named), each application.ini as Firefox
    # writes it, the Windows one with CRLF line endings, so its layout's case holds the version read without its CR.
    craft() {
        local d="$1" version="${2:-$firefox}" c="$1/chrome-$chrome" f="$1/firefox-$firefox"
        mkdir -p "$c/chrome-linux64" "$c/chrome-mac-arm64/Google Chrome for Testing.app/Contents/MacOS" "$c/chrome-win64" \
                 "$f/firefox" "$f/Firefox.app/Contents/Resources" "$f/Firefox.app/Contents/MacOS" "$f/core"
        : > "$c/chrome-linux64/chrome"; : > "$c/chrome-win64/chrome.exe"
        : > "$c/chrome-mac-arm64/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing"
        : > "$f/firefox/firefox"; : > "$f/Firefox.app/Contents/MacOS/firefox"; : > "$f/core/firefox.exe"
        printf '[App]\nVendor=Mozilla\nName=Firefox\nVersion=%s\n' "$version" > "$f/firefox/application.ini"
        printf '[App]\nVendor=Mozilla\nName=Firefox\nVersion=%s\n' "$version" > "$f/Firefox.app/Contents/Resources/application.ini"
        printf '[App]\r\nVendor=Mozilla\r\nName=Firefox\r\nVersion=%s\r\n' "$version" > "$f/core/application.ini"
    }
    # What a run on folder <d> as platform <p> says of itself, its exit status, then the policy beside the Firefox in the
    # layout <app>, or "no policy": the folder written as <dir>.
    fetched() {
        local d="$1" p="$2" app="$3" said status=0
        said="$(unset KAMA_BROWSER KAMA_BROWSER_LEGS; KAMA_BROWSERS_INSTALLED=0 KAMA_BROWSERS="$d" KAMA_BROWSERS_PLATFORM="$p" \
                "$script" 2>&1)" || status=$?
        grep '^fetch-browsers: ' <<< "$said" | tr -d '\r' | sed "s|$d|<dir>|g" || true
        echo "exit $status"
        cat "$d/firefox-$firefox/$app/distribution/policies.json" 2>/dev/null || echo "no policy"
    }
    local p app
    for p in Linux:firefox Darwin:Firefox.app/Contents/Resources MINGW64_NT-10.0:core; do
        app="${p#*:}"
        n=$((n + 1)); craft "$root/$n"
        gateCase "fetch-browsers writes Firefox's policy against updating itself beside a pinned Firefox, ${p%%:*}'s layout" \
            "fetch-browsers: Firefox $firefox never updates itself (<dir>/firefox-$firefox/$app/distribution/policies.json)"$'\n'"exit 0"$'\n'"$policy" \
            "$(fetched "$root/$n" "${p%%:*}" "$app")"
    done
    gateCase "fetch-browsers writes nothing beside a Firefox whose policy is there" "exit 0"$'\n'"$policy" \
        "$(fetched "$root/1" Linux firefox)"
    printf '{ "policies": {} }\n' > "$root/1/firefox-$firefox/firefox/distribution/policies.json"
    gateCase "fetch-browsers writes the policy again over one that says otherwise" \
        "fetch-browsers: Firefox $firefox never updates itself (<dir>/firefox-$firefox/firefox/distribution/policies.json)"$'\n'"exit 0"$'\n'"$policy" \
        "$(fetched "$root/1" Linux firefox)"
    n=$((n + 1)); craft "$root/$n" 161.0.1
    gateCase "fetch-browsers refuses a Firefox that updated itself, naming its version and the folder to remove, writing no policy" \
        "fetch-browsers: the Firefox in <dir>/firefox-$firefox is 161.0.1, not the pinned $firefox: it updated itself: remove <dir>/firefox-$firefox and run this again"$'\n'"exit 1"$'\n'"no policy" \
        "$(fetched "$root/$n" Linux firefox)"
    n=$((n + 1)); craft "$root/$n"; rm "$root/$n/firefox-$firefox/firefox/application.ini"
    gateCase "fetch-browsers refuses a Firefox with no application.ini, naming the folder to remove" \
        "fetch-browsers: Firefox $firefox has no <dir>/firefox-$firefox/firefox/application.ini to say its version: remove <dir>/firefox-$firefox and run this again"$'\n'"exit 1"$'\n'"no policy" \
        "$(fetched "$root/$n" Linux firefox)"
    n=$((n + 1)); craft "$root/$n"; : > "$root/$n/firefox-$firefox/firefox/distribution"
    gateCase "fetch-browsers refuses a Firefox whose policy it cannot write, naming the folder to remove" \
        "fetch-browsers: could not write <dir>/firefox-$firefox/firefox/distribution/policies.json, which keeps Firefox $firefox from updating itself: remove <dir>/firefox-$firefox and run this again"$'\n'"exit 1"$'\n'"no policy" \
        "$(fetched "$root/$n" Linux firefox)"
}
# Whether a log holds a line, as written or ending in a carriage return (Windows' programs print one), read from the file
# itself: through a pipe, `grep -q` stops at its first match and the writer is cut off, which pipefail reads as a failure
# where the log outgrows the pipe (macOS's runner; kyoten's KYR-13).
hasLine() { grep -qxF -e "$2" -e "$2"$'\r' "$1"; }
wasm=0
if command -v emcc >/dev/null 2>&1 && command -v node >/dev/null 2>&1; then wasm=1; fi
# @kama/window gives a macOS window no native handle yet (its WIN-12), so there a window has no surface (@kama/gpu's
# GPU-11): the cube's is held refused, in its words, so GPU-11 turns the hold red.
onDarwin=0
[ "$(uname -s)" != Darwin ] || onDarwin=1

# A leg that names a software GPU compares every golden tests/assets/goldens/ has for it, and each matches: the run's
# last word on its goldens must count exactly that many declared and matched, so a run that skipped one, or a golden no
# case compares any more, fails. A leg that names none must say it compared none.
goldensHeld() {
    local log="$1" gpu="$2" leg="$3" want printed said
    # Every leg, whether it names a GPU or not, runs its GPU cases to the end: one whose device never opened fails here.
    if grep -qx 'gpu cases: all run' "$log"; then
        echo "ok   every GPU case ran ($leg)"
    else
        echo "FAIL ($leg) its GPU cases did not all run"
        failed=1
    fi
    printed="$(grep -c '^golden-png ' "$log" || true)"
    said="$(grep '^goldens: ' "$log" || echo 'no goldens line')"
    if [ -z "$gpu" ]; then
        if [ "$said" = "goldens: none, this leg names no software GPU" ] && [ "$printed" = 0 ]; then
            echo "ok   this leg names no software GPU, and compared no golden ($leg)"
        else
            echo "FAIL ($leg) names no software GPU: $said, and $printed frame(s) printed"
            failed=1
        fi
        return
    fi
    want="$(find tests/assets/goldens -mindepth 2 -maxdepth 2 -name "$gpu.png" | wc -l | tr -d ' ')"
    if [ "$printed" = 0 ] && [ "$want" -gt 0 ] && [ "$said" = "goldens: $want declared, $want matched, on $gpu" ]; then
        echo "ok   every golden tests/assets/goldens/ has for $gpu, $want, compared and matched ($leg)"
    else
        echo "FAIL ($leg) --golden $gpu: $said; tests/assets/goldens/ has $want for $gpu," \
             "and $printed frame(s) were printed"
        failed=1
    fi
}

# Every sample model file in tests/assets/gltf/, each form of each model, is a case of the run, and passed
# (tests/src/gltf_corpus.kama; kyoten's rendering.md § Decided, 2026-12-21), so a model vendored and never read, or a
# case gone, fails; and every record there, <model>/<form>.txt, is beside its form's folder, so none outlives its model.
corpusHeld() {
    local log="$1" leg="$2" file record missing=0 stale=0 count=0
    while IFS= read -r file; do
        count=$((count + 1))
        if ! grep -qxF "ok   glTF corpus: ${file#tests/assets/}" "$log"; then
            echo "FAIL ($leg) ${file#tests/assets/} is no passing case of the run (tests/src/gltf_corpus.kama)"
            missing=$((missing + 1))
        fi
    done < <(find tests/assets/gltf -type f \( -name '*.gltf' -o -name '*.glb' \) | LC_ALL=C sort)
    while IFS= read -r record; do
        if [ ! -d "${record%.txt}" ]; then
            echo "FAIL ($leg) $record is the record of no form: ${record%.txt}/ is not there"
            stale=$((stale + 1))
        fi
    done < <(find tests/assets/gltf -mindepth 2 -maxdepth 2 -type f -name '*.txt' | LC_ALL=C sort)
    if [ "$count" -gt 0 ] && [ "$missing" = 0 ] && [ "$stale" = 0 ]; then
        echo "ok   every sample model file in tests/assets/gltf/, $count, a passing case, and every record a form's ($leg)"
    else
        [ "$count" -gt 0 ] || echo "FAIL ($leg) tests/assets/gltf/ holds no model file"
        failed=1
    fi
}

# A misuse the library refuses is printed by default (kyoten's rendering.md § Decided, GFX-1's part 2, question 4), which
# only the run's output can show: the tests' renderer that prints refuses one render, the one told not to print refuses
# 70 and must print none, the tree refuses ten adds (tests/src/boxes.kama and parts.kama), a renderer refuses one
# material, rendered twice (tests/src/shaders.kama), one directional light at its own target and one along its own -Z
# scaled to 0 along it, each drawn twice (tests/src/lights.kama), two light instances placed with no direction (tests/src/flatlights.kama), and one material's
# pipeline the device refuses, found by a render of the renderer that prints
# and never reads takeErrors() (tests/src/compiling.kama), and an InstancedMesh given two indices past its count, the
# count set between them, and one count below 0 (tests/src/instancedmesh.kama), and another one index for a colour
# (tests/src/instancecolors.kama). Each refusal printed once, on every leg. A mesh's two pipelines, shaded and
# depth-only, are refused as one, in the words of whichever is found first, since natively each answers on its own:
# either counts, once. The glTF loader prints what a file holds and the library does not draw yet (kyoten's rendering.md
# § Decided, 2026-12-14), then the rules of glTF's the file breaks (2026-12-16): the loader that prints reads a file of
# an orthographic camera, a LINES primitive, a BLEND material and a point light, whose POSITION has no min and max, five
# lines, each once, and every other loader the tests make, one told not to print and one reading a file it refuses among
# them, prints none (tests/src/gltf_not_drawn.kama). On the web alone, `late` 1, one more line, once: a JPEG the browser
# refuses after its file is read, which GLTF.imagesPending() finds (tests/src/gltf_jpegs.kama).
refusalsPrinted() {
    local log="$1" leg="$2" late="$3" renders adds materials lights scaled placed pipelines indices belows notices lines came
    renders="$(grep -c '@kama/graphics: render drew nothing' "$log" || true)"
    adds="$(grep -c '@kama/graphics: add refused' "$log" || true)"
    materials="$(grep -c '@kama/graphics: a material was refused' "$log" || true)"
    lights="$(grep -c '@kama/graphics: a directional light sits at its own target' "$log" || true)"
    scaled="$(grep -c '@kama/graphics: a directional light along its own -Z is scaled to 0 along it' "$log" || true)"
    placed="$(grep -c '@kama/graphics: a light was placed with a matrix whose Z column is zero or not finite' "$log" || true)"
    pipelines="$(grep -cE "@kama/graphics: a material's (depth-only )?pipeline was refused by the device" "$log" || true)"
    indices="$(grep -c '@kama/graphics: an InstancedMesh was given the index' "$log" || true)"
    belows="$(grep -c '@kama/graphics: an InstancedMesh was given a count below 0' "$log" || true)"
    notices="$(grep -c '^@kama/graphics: glTF: ' "$log" || true)"
    lines="$(grep -cxF -e '@kama/graphics: glTF: /cameras/0, an orthographic camera, is read but not drawn yet (FEATURES: camera-ortho)' \
        -e '@kama/graphics: glTF: /meshes/0/primitives/0, a LINES primitive, is read but not drawn yet (FEATURES: lines)' \
        -e '@kama/graphics: glTF: /materials/0, a material of alphaMode BLEND, is read but not drawn yet (FEATURES: alpha)' \
        -e '@kama/graphics: glTF: /extensions/KHR_lights_punctual/lights/0, a point light, is read but not drawn yet (FEATURES: light-point)' \
        -e '@kama/graphics: glTF: /meshes/0/primitives/0/attributes/POSITION, its accessor has no min and max, which glTF requires of a POSITION (glTF-Validator: MESH_PRIMITIVE_POSITION_ACCESSOR_WITHOUT_BOUNDS, Error)' \
        "$log" || true)"
    came="$(grep -cxF '@kama/graphics: glTF: /images/1, its JPEG does not decode: image data (glTF-Validator: IMAGE_DATA_INVALID, Error)' "$log" || true)"
    if [ "$renders" = 1 ] && [ "$adds" = 10 ] && [ "$materials" = 1 ] && [ "$lights" = 1 ] && [ "$scaled" = 1 ] && [ "$placed" = 2 ] && [ "$pipelines" = 1 ] \
            && [ "$indices" = 3 ] && [ "$belows" = 1 ] && [ "$notices" = $((5 + late)) ] && [ "$lines" = 5 ] && [ "$came" = "$late" ]; then
        echo "ok   each refused misuse was printed once, and none by the renderer told not to print, and the glTF loader's four notices and one issue once each, and none by a loader told not to ($leg)"
    else
        echo "FAIL ($leg) the refused misuses printed: ${renders} render line(s), not 1, ${adds} add line(s), not 10, ${materials} material line(s), not 1, ${lights} light line(s) at its target, not 1, ${scaled} light line(s) scaled to 0, not 1, ${placed} placed light line(s), not 2, ${pipelines} pipeline line(s), not 1, ${indices} index line(s) past an InstancedMesh's count, not 3, and ${belows} of a count below 0, not 1; and the glTF loader ${notices} line(s), not $((5 + late)), ${lines} of them the five it prints, not 5, and ${came} of a JPEG that failed late, not ${late}"
        failed=1
    fi
}

# Every leg runs a debug build and a release build, natively and on the web (kyoten's rendering.md § Decided,
# 2026-11-17): a wasm release runs Closure over the page's JS since kama 0.9.966 (KR-289), which renames every name it
# cannot prove the browser's, and a game ships that build. The JS it runs over is @kama/gpu's and @kama/window's, whose
# gates hold their names; this one holds the library to its goldens in both builds.
#
# A run's first line is what its program was built as (`build: debug` or `build: release`), so a leg that lost its
# `--release` fails here rather than passing as the leg it names.
builtAs() {
    local log="$1" mode="$2" leg="$3"
    if hasLine "$log" "build: $mode"; then
        echo "ok   $leg ran a $mode build"
    else
        echo "FAIL $leg: its program never said \"build: $mode\", so the leg ran another build"
        failed=1
    fi
}

# examples/cube's run (GFX-1's part 6, steps 2 and 3; tools/legs.sh): CUBE_FRAMES frames drawn into its window with no
# misuse, and its last frame read back from the window and held. On a leg naming a software GPU that frame is the golden's
# bytes, examples/cube/goldens/<gpu>.png, and no frame is printed; on a player's GPU held against a software GPU's golden
# by FLIP (`--flip-against`), it is within FLIP's two limits, and no frame is printed; on a leg naming neither, the frame
# reads back as drawn.
cubeHeld() {
    local log="$1" gpu="$2" leg="$3" flip="${4:-}" said
    said="$(grep -E '^FAIL|^cube: ' "$log" | grep -v "^cube: $CUBE_FRAMES frames drawn, 0 misuses reported$" | cut -c1-200 | head -3 || true)"
    if ! grep -qx "cube: $CUBE_FRAMES frames drawn, 0 misuses reported" "$log"; then
        echo "FAIL examples/cube ($leg) did not draw $CUBE_FRAMES frames with no misuse reported: ${said:-it said nothing}"
        failed=1
    elif [ -n "$gpu" ]; then
        if grep -q "^ok   golden cube on $gpu: " "$log" && ! grep -q '^golden-png ' "$log"; then
            echo "ok   examples/cube's last frame, read back from its window, is its $gpu golden ($leg)"
        else
            echo "FAIL examples/cube ($leg) --golden $gpu: its last frame is not its golden: ${said:-it said nothing}"
            failed=1
        fi
    elif [ -n "$flip" ]; then
        if grep -q "^ok   flip cube against $flip: " "$log" && ! grep -q '^frame-png ' "$log"; then
            echo "ok   examples/cube's last frame, read back from its window, is within FLIP's limits of its $flip golden ($leg)"
            grep "^info flip cube against $flip: mean " "$log" | cut -c1-160 || true
        else
            echo "FAIL examples/cube ($leg) --flip-against $flip: its last frame is not within FLIP's limits: ${said:-it said nothing}"
            failed=1
        fi
    elif grep -qx "cube: the window's last frame reads back as drawn" "$log"; then
        echo "ok   examples/cube's last frame, read back from its window, is as drawn ($leg)"
    else
        echo "FAIL examples/cube ($leg) did not read its last frame back as drawn: ${said:-it said nothing}"
        failed=1
    fi
}

# On macOS, examples/cube natively: its window has no surface yet, and the run says so in @kama/gpu's words.
CUBE_NO_SURFACE="cube: the first: the renderer draws nothing: no surface on its window: no surface for this window on this system"
cubeRefused() {
    local log="$1" leg="$2"
    if grep -qx "$CUBE_NO_SURFACE" "$log"; then
        echo "ok   on macOS, examples/cube's window has no surface yet, refused in its words, until GPU-11 ($leg)"
    else
        echo "FAIL on macOS, examples/cube ($leg) was not refused a surface as it is until GPU-11: its log is $log"
        failed=1
    fi
}

# `refusedHeld <program> <check's log>`: the lines `kama check` refused are exactly the program's lines marked `refused`
# (tests/refused/src/main.kama), so a read getter that hands out a writable handle again fails, and so does a twin that
# no longer does. A log with no refusal at all is a check that never reached them.
refusedHeld() {
    local marked found
    marked="$(tr -d '\r' < "$1" | grep -n '// refused$' | cut -d: -f1 | tr '\n' ' ')"
    found="$(tr -d '\r' < "$2" | grep -oE 'main\.kama:[0-9]+:[0-9]+: error' | cut -d: -f2 | sort -nu | tr '\n' ' ')"
    if [ -n "$marked" ] && [ "$marked" = "$found" ]; then
        echo "ok   each read getter refuses a writable handle, $(echo "$marked" | wc -w | tr -d ' ') lines, and each twin gives one"
    else
        echo "FAIL $1: kama check refused line(s) ${found:-none }and the lines marked refused are ${marked:-none }"
        failed=1
    fi
}

step "the gate's own verdicts, crafted"
mkdir -p tests/out
printf '%s\n' 'a = m.map();   // refused' 'b = copy m.mapMut();' 'c = m.aoMap();   // refused' > tests/out/crafted-refused.kama
printf '%s\n' 'src/main.kama:1:4: error: read-only' 'src/main.kama:3:4: error: read-only' > tests/out/crafted-refused.log
gateCase "each marked line refused, and no other, is held" \
    "ok   each read getter refuses a writable handle, 2 lines, and each twin gives one"$'\n'"failed=0" \
    "$(failed=0; refusedHeld tests/out/crafted-refused.kama tests/out/crafted-refused.log; echo "failed=$failed")"
printf '%s\n' 'src/main.kama:1:4: error: read-only' > tests/out/crafted-refused.log
gateCase "a marked line the compiler takes fails" \
    "FAIL tests/out/crafted-refused.kama: kama check refused line(s) 1 and the lines marked refused are 1 3 "$'\n'"failed=1" \
    "$(failed=0; refusedHeld tests/out/crafted-refused.kama tests/out/crafted-refused.log; echo "failed=$failed")"
printf '%s\n' 'src/main.kama:1:4: error: x' 'src/main.kama:2:4: error: x' 'src/main.kama:3:4: error: x' > tests/out/crafted-refused.log
gateCase "a twin the compiler refuses fails" \
    "FAIL tests/out/crafted-refused.kama: kama check refused line(s) 1 2 3 and the lines marked refused are 1 3 "$'\n'"failed=1" \
    "$(failed=0; refusedHeld tests/out/crafted-refused.kama tests/out/crafted-refused.log; echo "failed=$failed")"
gateCase "a command that passes says nothing" "failed=0" "$(failed=0; must "a pass" true; echo "failed=$failed")"
gateCase "a command that fails is named with its exit status, and the gate goes on" \
    "FAIL a refusal: exit 3"$'\n'"failed=1" "$(failed=0; must "a refusal" sh -c 'exit 3'; echo "failed=$failed")"
gateCase "a quiet command's output is dropped, and its failure still named" \
    "FAIL a quiet refusal: exit 4"$'\n'"failed=1" \
    "$(failed=0; must "a quiet refusal" quiet sh -c 'echo said; exit 4'; echo "failed=$failed")"
gateCase "a program's run that crashes is named with its own exit status, after its output" \
    "said"$'\n'"FAIL a crash: exit 134"$'\n'"failed=1" \
    "$(failed=0; crashed() { sh -c 'echo said; exit 134' | tr -d x | tee tests/out/crafted-run.log; }
       must "a crash" crashed; echo "failed=$failed")"
gateCase "a failed build is named with its log, and the gate goes on" \
    "FAIL the crafted program did not build: its log is tests/out/crafted-build.log"$'\n'"failed=1" \
    "$(failed=0; buildFailed "the crafted program" tests/out/crafted-build.log; echo "failed=$failed")"
printf '%s\n' "build: debug" "cube: 0 frames drawn, 1 misuses reported" "$CUBE_NO_SURFACE" > tests/out/crafted-cube.log
gateCase "on macOS, the cube refused a surface in its words is held" \
    "ok   on macOS, examples/cube's window has no surface yet, refused in its words, until GPU-11 (crafted)"$'\n'"failed=0" \
    "$(failed=0; cubeRefused tests/out/crafted-cube.log crafted; echo "failed=$failed")"
printf '%s\n' "build: debug" "cube: $CUBE_FRAMES frames drawn, 0 misuses reported" > tests/out/crafted-cube.log
gateCase "on macOS, a cube that drew fails the hold, GPU-11's to change" \
    "FAIL on macOS, examples/cube (crafted) was not refused a surface as it is until GPU-11: its log is tests/out/crafted-cube.log"$'\n'"failed=1" \
    "$(failed=0; cubeRefused tests/out/crafted-cube.log crafted; echo "failed=$failed")"
# A log far past any pipe's size, its build line first, as a run's is: read through a pipe, `grep -q` cut the writer
# off and pipefail failed the line found (macOS's runner).
{ echo "build: debug"; head -c 2000000 /dev/zero | tr '\0' x | fold -w 100; } > tests/out/crafted-long.log
gateCase "a long log's first line is found in it" "ok   crafted ran a debug build"$'\n'"failed=0" \
    "$(failed=0; builtAs tests/out/crafted-long.log debug crafted; echo "failed=$failed")"
printf 'build: release\r\n' > tests/out/crafted-cr.log
gateCase "a line a Windows program ends in a carriage return is found" "ok   crafted ran a release build"$'\n'"failed=0" \
    "$(failed=0; builtAs tests/out/crafted-cr.log release crafted; echo "failed=$failed")"
printf 'build: debugger\n' > tests/out/crafted-more.log
gateCase "a line holding the one wanted and more is not it" \
    "FAIL crafted: its program never said \"build: debug\", so the leg ran another build"$'\n'"failed=1" \
    "$(failed=0; builtAs tests/out/crafted-more.log debug crafted; echo "failed=$failed")"
gateCase "a line the log does not hold is not found" \
    "FAIL crafted: its program never said \"build: debug\", so the leg ran another build"$'\n'"failed=1" \
    "$(failed=0; builtAs tests/out/crafted-cr.log debug crafted; echo "failed=$failed")"
gateCase "a browser run is given twice the time its own page just took to build beside its 300 s, the cube's as the tests'" \
    "debug 802, release 300, the cube's 360 and 380, a player's 320" \
    "$(webSeconds_debug=251; webSeconds_release=0; webSeconds_cube_debug=30; webSeconds_cube_release=40; webSeconds_player=10
       echo "debug $(runBound debug), release $(runBound release), the cube's $(runBound cube_debug) and $(runBound cube_release), a player's $(runBound player)")"
gateCase "a page's build that fails says so, and one that does not keeps the seconds it took" "failed 1, built 0, 1 s or 2" \
    "$(webSeconds_crafted=0; no=0; timedBuild crafted false || no=$?; yes=0; timedBuild crafted sleep 1 || yes=$?
       took="$webSeconds_crafted s"; if [ "$webSeconds_crafted" = 1 ] || [ "$webSeconds_crafted" = 2 ]; then took="1 s or 2"; fi
       echo "failed $no, built $yes, $took")"
# The bound where there is no `timeout`, as on macOS (tools/legs.sh): `command` is a crafted function here that finds
# none, so a run is stopped by the other way, its children with it, and one that ends by itself keeps its status.
noTimeout() { (command() { [ "$2" = timeout ] && return 1; builtin command "$@"; }; boundedFor "$@"); }
gateCase "with no timeout on PATH, a run past its bound is stopped, what it started with it, and says 124" "status 124, in time, nothing left" \
    "$(began="$(date +%s)"; code=0; noTimeout 1 bash -c 'sleep 20 & echo $! > tests/out/bounded-child.pid; wait' || code=$?
       in="in time"; [ $(( $(date +%s) - began )) -lt 15 ] || in="late"
       left="nothing left"; ! kill -0 "$(cat tests/out/bounded-child.pid)" 2>/dev/null || left="its child left running"
       echo "status $code, $in, $left")"
gateCase "with no timeout on PATH, what a run started that does not stop when asked is killed, so it holds no pipe" "ended in time" \
    "$(began="$(date +%s)"; noTimeout 1 bash -c '(trap "" TERM; sleep 40; sleep 40) & wait' | cat > /dev/null
       [ $(( $(date +%s) - began )) -lt 25 ] && echo "ended in time" || echo "late")"
gateCase "with no timeout on PATH, a run that ends within its bound keeps its output and its status" "said it, status 7" \
    "$(code=0; said="$(noTimeout 20 bash -c 'echo said it; exit 7')" || code=$?; echo "$said, status $code")"
# TERM, not ABRT: a bash that aborts is a crash of one of the system's programs, which Ubuntu tells its user of.
gateCase "with no timeout on PATH, a run a signal ends says so as a shell does" "status 143" \
    "$(code=0; noTimeout 20 bash -c 'kill -TERM $$' 2>/dev/null || code=$?; echo "status $code")"
# The golden each browser's leg names, and the one a leg on its own GPU is held to by FLIP (tools/legs.sh), on each
# system: `uname` is a crafted function here, which runGolden and runFlip call in its place.
if command -v node >/dev/null 2>&1; then
    goldenOn() { local sys="$1" browser="$2"; (uname() { echo "$sys"; }; echo "$(runGolden "$browser")/$(runFlip "$browser")"); }
    ffPath=tests/out/browsers-fake/firefox-160.0/core/firefox.exe
    cftPath=tests/out/browsers-fake/chrome-157.0.8103.50/chrome-win64/chrome.exe
    gateCase "on Windows, Firefox's leg names WARP, its fallback adapter there" "warp/" "$(goldenOn MINGW64_NT-10.0 "$ffPath")"
    gateCase "on Linux, Firefox's names no software GPU, and is held by FLIP to SwiftShader's golden" "/swiftshader" \
        "$(goldenOn Linux "$ffPath")"
    gateCase "on macOS, Firefox's names no software GPU, and is held by FLIP to SwiftShader's golden" "/swiftshader" \
        "$(goldenOn Darwin "$ffPath")"
    gateCase "on Windows, the pinned Chrome for Testing names SwiftShader" "swiftshader/" "$(goldenOn MINGW64_NT-10.0 "$cftPath")"
    gateCase "on macOS, the pinned Chrome for Testing names SwiftShader" "swiftshader/" "$(goldenOn Darwin "$cftPath")"
    gateCase "Edge names no software GPU, and is held by FLIP to SwiftShader's golden" "/swiftshader" \
        "$(goldenOn MINGW64_NT-10.0 "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe")"
    # ...and natively, where the golden is the GPU's own on Windows alone.
    nativeOn() { local sys="$1"; (uname() { echo "$sys"; }; echo "$(nativeGolden)/$(nativeFlip)"); }
    gateCase "natively on Windows, the leg names WARP, and a GPU's cube is held by FLIP to its golden" "warp/warp" "$(nativeOn MINGW64_NT-10.0)"
    gateCase "natively on Linux, it names no software GPU, and the cube is held by FLIP to WARP's golden" "/warp" "$(nativeOn Linux)"
    gateCase "natively on macOS, it names none and is held to none, its window having no surface yet" "/" "$(nativeOn Darwin)"
    # Which browser's leg offers no fallback adapter (offersNoFallback, tools/legs.sh), on each system: the one a leg whose
    # device never opens is run on.
    fallbackOn() { local sys="$1" browser="$2"; (uname() { echo "$sys"; }; if offersNoFallback "$browser"; then echo none; else echo fallback; fi); }
    gateCase "on Windows, Firefox falls back to WARP" fallback "$(fallbackOn MINGW64_NT-10.0 "$ffPath")"
    gateCase "on Linux, Firefox falls back to Mesa's lavapipe" fallback "$(fallbackOn Linux "$ffPath")"
    gateCase "on macOS, Firefox offers no fallback adapter" none "$(fallbackOn Darwin "$ffPath")"
    racedOn() { local sys="$1" browser="$2"; (uname() { echo "$sys"; }; echo "says $(runRaced "$browser")"); }
    gateCase "on macOS, Firefox's leg says it races a pass's timestamps" "says --raced-times" "$(racedOn Darwin "$ffPath")"
    gateCase "on Linux, Firefox's says nothing of them" "says " "$(racedOn Linux "$ffPath")"
    gateCase "on macOS, the pinned Chrome for Testing's says nothing of them" "says " "$(racedOn Darwin "$cftPath")"
    gateCase "on Linux, the pinned Chrome for Testing falls back to SwiftShader" fallback "$(fallbackOn Linux "$cftPath")"
    gateCase "Edge, on its own GPU, offers no fallback adapter" none \
        "$(fallbackOn MINGW64_NT-10.0 "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe")"
    gateCase "on Linux, an installed Chrome, on its own GPU, offers no fallback adapter" none \
        "$(fallbackOn Linux /usr/bin/google-chrome)"
    # examples/cube's golden is one per architecture, x86-64's named for its GPU alone (tools/legs.sh' cubeGolden):
    # `uname` answers the system here and, under -m, the machine. A browser's leg, or natively ("" for the browser).
    cubeGoldenOn() {
        local sys="$1" machine="$2" browser="$3"
        (uname() { if [ "${1:-}" = -m ]; then echo "$machine"; else echo "$sys"; fi; }
         if [ -n "$browser" ]; then cubeGolden "$(runGolden "$browser")"; else cubeGolden "$(nativeGolden)"; fi)
    }
    gateCase "on x86-64 Windows, the pinned Chrome for Testing holds the cube to SwiftShader's golden" "swiftshader" \
        "$(cubeGoldenOn MINGW64_NT-10.0 x86_64 "$cftPath")"
    gateCase "on x86-64 Linux, the pinned Chrome for Testing holds the cube to SwiftShader's golden" "swiftshader" \
        "$(cubeGoldenOn Linux x86_64 "$cftPath")"
    gateCase "on Apple silicon, the pinned Chrome for Testing holds the cube to SwiftShader's arm64 golden" "swiftshader-arm64" \
        "$(cubeGoldenOn Darwin arm64 "$cftPath")"
    gateCase "on arm64 Linux, which uname calls aarch64, the cube is held to SwiftShader's arm64 golden" "swiftshader-arm64" \
        "$(cubeGoldenOn Linux aarch64 "$cftPath")"
    gateCase "on another architecture, the cube's SwiftShader golden is named for it as uname names it" "swiftshader-riscv64" \
        "$(cubeGoldenOn Linux riscv64 "$cftPath")"
    gateCase "on x86-64 Windows, Firefox holds the cube to WARP's golden" "warp" "$(cubeGoldenOn MINGW64_NT-10.0 x86_64 "$ffPath")"
    gateCase "on Apple silicon, Firefox names no software GPU, so the cube has no golden there" "" \
        "$(cubeGoldenOn Darwin arm64 "$ffPath")"
    gateCase "natively on x86-64 Windows, the cube is held to WARP's golden" "warp" "$(cubeGoldenOn MINGW64_NT-10.0 x86_64 "")"
    gateCase "natively on arm64 Windows, the cube is held to WARP's arm64 golden" "warp-arm64" \
        "$(cubeGoldenOn MINGW64_NT-10.0 aarch64 "")"
    gateCase "natively on Apple silicon, the cube names no software GPU" "" "$(cubeGoldenOn Darwin arm64 "")"
    # ...and each runs at its golden's scale: SwiftShader's 1.5 where FLIP holds a frame to it, WARP's 1 where a leg
    # names WARP (tools/browsers.mjs' kamaRunFlags, on each platform node names).
    flagsOn() {
        node --input-type=module -e "import { kamaRunFlags } from './tools/browsers.mjs';
            console.log(kamaRunFlags(process.argv[1], process.argv[2]).join(' '));" "$2" "$1" | tr -d '\r'
    }
    gateCase "on Windows, Firefox runs at a scale of 1, WARP's golden's" "" "$(flagsOn win32 "$ffPath")"
    gateCase "on macOS, Firefox runs at a scale of 1.5, SwiftShader's golden's" "--scale 1.5" "$(flagsOn darwin "$ffPath")"
    # On Linux, Firefox ships its WebGPU off, so it is turned on by pref; and Chrome for Testing's compositor runs on
    # Vulkan, without which its canvas gets no WebGPU (kyoten's rendering.md § Decided, 2026-12-13, the Linux box).
    gateCase "on Linux, Firefox runs at a scale of 1.5, SwiftShader's golden's, its WebGPU turned on" \
        "--scale 1.5 --firefox-pref dom.webgpu.enabled=true" "$(flagsOn linux "$ffPath")"
    cftFlags="--scale 1.5 --chromium-arg --enable-unsafe-webgpu --chromium-arg --enable-unsafe-swiftshader --chromium-arg --disable-features=NetworkServiceSandbox"
    gateCase "on Linux, the pinned Chrome for Testing composites on Vulkan, so its canvas gets WebGPU" \
        "$cftFlags --chromium-arg --enable-features=Vulkan --chromium-arg --use-angle=vulkan" "$(flagsOn linux "$cftPath")"
    gateCase "on Windows, the pinned Chrome for Testing takes no Vulkan flag" "$cftFlags" "$(flagsOn win32 "$cftPath")"
    gateCase "on macOS, the pinned Chrome for Testing takes no Vulkan flag" "$cftFlags" "$(flagsOn darwin "$cftPath")"
    gateCase "Edge runs at a scale of 1.5, SwiftShader's golden's" "--scale 1.5" \
        "$(flagsOn win32 "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe")"
fi

step "the roadmap"
must "tools/check-roadmap.sh" tools/check-roadmap.sh

step "the feature map"
must "tools/check-features.sh" tools/check-features.sh

step "update-goldens refuses when the legs of one software GPU disagree (tools/goldens-agree.sh, on crafted records)"
# One case: its name, what goldens-agree.sh must say and its status, then the records (ran, verdicts, lines; \n between).
agreeCase() {
    local name="$1" want="$2" dir="tests/out/agree/$1" got
    mkdir -p "$dir"
    printf '%b' "$3" > "$dir/ran"
    printf '%b' "$4" > "$dir/verdicts"
    printf '%b' "$5" > "$dir/lines"
    got="$(tools/goldens-agree.sh "$dir"; echo "exit $?")"
    if [ "$got" = "$want" ]; then
        echo "ok   update-goldens: $name"
    else
        echo "FAIL update-goldens: $name: said '$got', where '$want'"
        failed=1
    fi
}
ran='native warp\nfirefox warp\nchrome swiftshader\n'
agreeCase "two legs of WARP printing the same frame agree, and it is written" 'exit 0' "$ran" \
    'native FAIL harness warp\nfirefox FAIL harness warp\nchrome ok harness swiftshader\n' \
    'native harness warp AAAA\nfirefox harness warp AAAA\n'
agreeCase "two legs of WARP printing different frames are refused" \
    $'harness warp: native and firefox printed different frames\nexit 1' "$ran" \
    'native FAIL harness warp\nfirefox FAIL harness warp\n' \
    'native harness warp AAAA\nfirefox harness warp BBBB\n'
agreeCase "a frame printed on one leg of WARP while another matched the golden is refused" \
    $'harness warp: firefox matched the golden, and native printed a frame\nexit 1' "$ran" \
    'native FAIL harness warp\nfirefox ok harness warp\n' \
    'native harness warp AAAA\n'
agreeCase "a frame printed on one leg of WARP while another never reached the case is refused" \
    $'harness warp: firefox ran on warp and printed no frame for it\nexit 1' "$ran" \
    'native FAIL harness warp\n' \
    'native harness warp AAAA\n'
agreeCase "a line naming no golden's file is refused" \
    $'a line names "../x warp", not a golden\nexit 1' "$ran" '' 'native ../x warp AAAA\n'
agreeCase "two legs of SwiftShader's arm64 golden printing the same frame agree, and it is written" 'exit 0' \
    'chrome swiftshader-arm64\nchrome2 swiftshader-arm64\n' \
    'chrome FAIL cube swiftshader-arm64\nchrome2 FAIL cube swiftshader-arm64\n' \
    'chrome cube swiftshader-arm64 AAAA\nchrome2 cube swiftshader-arm64 AAAA\n'

# update-goldens' collect (tools/legs.sh) reads one leg's log into the records above: each frame printed and each golden
# case's verdict, a golden named for its architecture (`swiftshader-arm64`) kept whole, as one named for its GPU alone.
collectCases=0
collectCase() {
    local name="$1" want="$2" dir="tests/out/collect/$((++collectCases))" got
    rm -rf "$dir" && mkdir -p "$dir"
    : > "$dir/ran"; : > "$dir/verdicts"; : > "$dir/lines"
    printf '%b' "$3" > "$dir/log"
    collect "$dir" leg "$4" "$dir/log"
    got="$(cat "$dir/ran" "$dir/verdicts" "$dir/lines")"
    gateCase "update-goldens collects $name" "$want" "$got"
}
collectCase "a frame and its verdict on SwiftShader's golden" \
    $'leg swiftshader\nleg FAIL cube swiftshader\nleg cube swiftshader AAAA' \
    $'FAIL golden cube on swiftshader: 1 of its texels differ from the golden\'s\ngolden-png cube swiftshader AAAA\n' swiftshader
collectCase "a frame and its verdict on SwiftShader's arm64 golden, its name whole" \
    $'leg swiftshader-arm64\nleg FAIL cube swiftshader-arm64\nleg cube swiftshader-arm64 AAAA' \
    'FAIL golden cube on swiftshader-arm64: no golden yet\ngolden-png cube swiftshader-arm64 AAAA\n' swiftshader-arm64
collectCase "a match on SwiftShader's arm64 golden, a test's name holding a dash" \
    $'leg swiftshader-arm64\nleg ok cube swiftshader-arm64\nleg ok two-boxes swiftshader-arm64' \
    $'ok   golden cube on swiftshader-arm64: its golden\'s bytes\nok   golden two-boxes on swiftshader-arm64: its bytes\n' \
    swiftshader-arm64

step "the web-size ratchet holds a measurement to its record (tools/web-size.mjs, on crafted records)"
# examples/cube's web code as a player gets it is held to its record, examples/cube/web-size.json (GFX-1's part 6, step 4;
# kyoten's rendering.md § Decided, 2026-11-20). A build's bytes are its toolchain's as much as its source's, so each entry
# names the emcc that built it, and a build is held to the last entry for its own emcc, as a frame is held to its own
# software GPU's golden: a build above it fails, and one below it passes and says to lower it. One case: its name, what
# `check` must say and its status, the record ('-' for none), and the measurement, wasm and JS, in bytes of brotli, on
# emcc 6.0.13.
sizeCase() {
    local name="$1" want="$2" dir="tests/out/web-size/$((++sizeCases))" got
    rm -rf "$dir" && mkdir -p "$dir"
    [ "$3" = - ] || printf '%s' "$3" > "$dir/record.json"
    got="$(node tools/web-size.mjs check "$dir/record.json" "$4" "$5" 6.0.13 2>&1; echo "exit $?")"
    got="${got//$dir\//<dir>/}"
    if [ "$got" = "$want" ]; then
        echo "ok   web-size: $name"
    else
        echo "FAIL web-size: $name: said '$got', where '$want'"
        failed=1
    fi
}
if ! command -v node >/dev/null 2>&1; then
    echo "skip no node on PATH"
else
    sizeCases=0
    # An entry: wasm, JS, code, why, and its emcc (6.0.13 unless named).
    entry() {
        printf '{"date":"2026-11-20","kama":"0.9.978","emcc":"%s","wasm":%s,"js":%s,"code":%s,"why":"%s"}' \
            "${5:-6.0.13}" "$1" "$2" "$3" "$4"
    }
    one="{\"measures\":\"a build\",\"history\":[$(entry 100 50 150 'the first measurement')]}"
    lower='lower the record (tools/update-web-size.sh "<why>")'
    raise='raising the record takes a written reason (tools/update-web-size.sh "<why>")'
    sizeCase "a build its record's size passes" \
        $'ok   150 B of web code (wasm 100 B, JS 50 B) on emcc 6.0.13, as its record says\nexit 0' "$one" 100 50
    sizeCase "a build a byte over its record fails, saying by how much" \
        "FAIL 151 B of web code (wasm 101 B, JS 50 B) on emcc 6.0.13, 1 B over its record's 150 B: $raise"$'\nexit 1' \
        "$one" 101 50
    sizeCase "a build under its record passes, saying to lower the record" \
        "ok   140 B of web code (wasm 100 B, JS 40 B) on emcc 6.0.13, 10 B under its record's 150 B: $lower"$'\nexit 0' \
        "$one" 100 40
    sizeCase "the record is its last entry, not its largest" \
        "FAIL 160 B of web code (wasm 100 B, JS 60 B) on emcc 6.0.13, 10 B over its record's 150 B: $raise"$'\nexit 1' \
        "{\"measures\":\"a build\",\"history\":[$(entry 150 50 200 'before'),$(entry 100 50 150 'smaller')]}" 100 60
    sizeCase "the record is the last entry for the build's own emcc, not another's" \
        $'ok   150 B of web code (wasm 100 B, JS 50 B) on emcc 6.0.13, as its record says\nexit 0' \
        "{\"measures\":\"a build\",\"history\":[$(entry 100 50 150 'here'),$(entry 90 40 130 'another machine' 7.0.0)]}" 100 50
    sizeCase "a record with no entry for the build's emcc fails" \
        $'FAIL the record at <dir>/record.json has no entry for emcc 6.0.13 (it has 7.0.0): write one with tools/update-web-size.sh "<why>"\nexit 1' \
        "{\"measures\":\"a build\",\"history\":[$(entry 100 50 150 'another machine' 7.0.0)]}" 100 50
    sizeCase "a record with no entry at all fails" \
        $'FAIL the record at <dir>/record.json has no entry for emcc 6.0.13 (it has none): write one with tools/update-web-size.sh "<why>"\nexit 1' \
        '{"measures":"a build","history":[]}' 100 50
    sizeCase "no record fails" \
        $'FAIL no record at <dir>/record.json: write one with tools/update-web-size.sh "<why>"\nexit 1' - 100 50
    sizeCase "a record that is not JSON fails" $'FAIL the record at <dir>/record.json is not JSON\nexit 1' '{"history": [' 100 50
    sizeCase "a record whose entry gives no reason fails" \
        $'FAIL the record\'s last entry for emcc 6.0.13, of 2026-11-20, gives no reason\nexit 1' \
        "{\"measures\":\"a build\",\"history\":[$(entry 100 50 150 '')]}" 100 50
    sizeCase "a record whose code is not its wasm plus its JS fails" \
        $'FAIL the record\'s last entry for emcc 6.0.13, of 2026-11-20, says 151 B of code, where its wasm and JS are 150 B\nexit 1' \
        "{\"measures\":\"a build\",\"history\":[$(entry 100 50 151 'off by one')]}" 100 50
    sizeCase "a measurement with a part of nothing fails" \
        $'FAIL a part of the build measured nothing: wasm 100 B, JS 0 B\nexit 1' "$one" 100 0
    sizeCase "a measurement that is not two byte counts fails" \
        $'FAIL the measurement is not two byte counts: \'abc\' and \'50\'\nexit 1' "$one" abc 50
    # `record` writes the record: with a reason, an entry the check then holds; with none, nothing.
    dir="tests/out/web-size/record"
    rm -rf "$dir" && mkdir -p "$dir"
    said="$(node tools/web-size.mjs record "$dir/record.json" 100 50 0.9.978 6.0.13 '' 2>&1; echo "exit $?")"
    if [ "$said" = $'FAIL a record takes a written reason\nexit 1' ] && [ ! -e "$dir/record.json" ]; then
        echo "ok   web-size: a record with no reason is refused, and nothing is written"
    else
        echo "FAIL web-size: a record with no reason: said '$said', or wrote a record"; failed=1
    fi
    node tools/web-size.mjs record "$dir/record.json" 100 50 0.9.978 6.0.13 'the first measurement' > /dev/null 2>&1 || true
    node tools/web-size.mjs record "$dir/record.json" 90 50 0.9.978 6.0.13 'smaller' > /dev/null 2>&1 || true
    node tools/web-size.mjs record "$dir/record.json" 95 45 0.9.978 7.0.0 'another machine' > /dev/null 2>&1 || true
    said="$(node tools/web-size.mjs check "$dir/record.json" 90 50 6.0.13 2>&1; echo "exit $?")"
    entries="$(node -e 'const r = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")); console.log(r.history.map(e => e.emcc + ":" + e.code + ":" + e.why).join(","))' "$dir/record.json" 2>&1 || true)"
    if [ "$said" = $'ok   140 B of web code (wasm 90 B, JS 50 B) on emcc 6.0.13, as its record says\nexit 0' ] \
            && [ "$entries" = "6.0.13:150:the first measurement,6.0.13:140:smaller,7.0.0:140:another machine" ]; then
        echo "ok   web-size: a record with a reason is appended as the last entry for its emcc, which the check then holds"
    else
        echo "FAIL web-size: three records, then the check: said '$said', and the entries are '$entries'"; failed=1
    fi
    said="$(node tools/web-size.mjs record "$dir/record.json" 90 50 0.9.978 6.0.13 'again' 2>&1; echo "exit $?")"
    if [ "$said" = $'FAIL the record already says 140 B (wasm 90 B, JS 50 B) for emcc 6.0.13\nexit 1' ]; then
        echo "ok   web-size: a record that changes nothing is refused"
    else
        echo "FAIL web-size: a record that changes nothing: said '$said'"; failed=1
    fi
fi

step "kama check"
for manifest in kama.json tests/kama.json examples/cube/kama.json examples/inspect/kama.json examples/instances/kama.json; do
    must "kama pkg install $manifest" quiet "$KAMA" pkg install "$manifest"
    must "kama check $manifest" "$KAMA" check "$manifest"
done
must "kama pkg install tests/refused/kama.json" quiet "$KAMA" pkg install tests/refused/kama.json
"$KAMA" check tests/refused/kama.json > tests/out/refused.log 2>&1 || true   # refused is what it must be
refusedHeld tests/refused/src/main.kama tests/out/refused.log

gpu="$(nativeGolden)"
for mode in debug release; do
    step "native, $mode${gpu:+, --golden $gpu}"
    if buildNative "$mode"; then
        must "the tests program, native, $mode" runNative "$mode" "$gpu" "tests/out/run-$mode.log"
        goldensHeld "tests/out/run-$mode.log" "$gpu" "native, $mode"
        corpusHeld "tests/out/run-$mode.log" "native, $mode"
        refusalsPrinted "tests/out/run-$mode.log" "native, $mode" 0
        builtAs "tests/out/run-$mode.log" "$mode" "native, $mode"
    else
        buildFailed "the tests program, native, $mode," "tests/out/build-$mode.log"
    fi
done

step "a leg naming a software GPU the harness does not know is refused"
if [ -x "tests/out/native-debug/graphicstests$EXE" ]; then
    if "tests/out/native-debug/graphicstests$EXE" --golden nonesuch < /dev/null > tests/out/unknown-gpu.txt 2>&1; then
        echo "FAIL --golden nonesuch passed"
        failed=1
    elif grep -qx "FAIL --golden names a software GPU the harness knows (warp, swiftshader): it names 'nonesuch'" \
            tests/out/unknown-gpu.txt && grep -qx "goldens: none, this leg names no software GPU" tests/out/unknown-gpu.txt; then
        echo "ok   --golden nonesuch fails the run, and compares no golden"
    else
        tail -5 tests/out/unknown-gpu.txt
        echo "FAIL --golden nonesuch failed, but not as refused"
        failed=1
    fi
else
    echo "FAIL no native debug build to run"
    failed=1
fi

step "a leg naming a software GPU its adapter is not compares no golden and prints no frame"
# Natively on Windows the fallback adapter is WARP, so a run naming SwiftShader must fail on what the adapter says, and
# never hold WARP's frames to SwiftShader's goldens nor print one as SwiftShader's, which update-goldens.sh would write.
if [ "$(nativeGolden)" != warp ]; then
    echo "skip natively this platform's fallback adapter is not WARP"
elif [ -x "tests/out/native-debug/graphicstests$EXE" ]; then
    "tests/out/native-debug/graphicstests$EXE" --golden swiftshader < /dev/null > tests/out/wrong-gpu.txt 2>&1 && code=0 || code=$?
    tr -d '\r' < tests/out/wrong-gpu.txt > tests/out/wrong-gpu.log
    if [ "$code" != 0 ] \
            && grep -q "^FAIL --golden swiftshader: the adapter says SwiftShader exactly where the leg names it: " tests/out/wrong-gpu.log \
            && ! grep -q '^golden-png ' tests/out/wrong-gpu.log && grep -q '^goldens: [0-9]* declared, 0 matched, on swiftshader$' tests/out/wrong-gpu.log; then
        echo "ok   --golden swiftshader on WARP fails the run, compares no golden and prints no frame"
    else
        grep -E '^FAIL|^golden-png|^goldens:' tests/out/wrong-gpu.log | cut -c1-160
        echo "FAIL --golden swiftshader on WARP: the run's status is $code, or it compared or printed a frame"
        failed=1
    fi
else
    echo "FAIL no native debug build to run"
    failed=1
fi

step "examples/cube natively: a lit cube in a window, its last frame read back, on the GPU${gpu:+ and on $gpu}"
# GFX-1's done (ROADMAP_DETAIL § GFX-1): the example draws from one source on both legs, reaches the GPU only through
# the library, releases nothing by hand, and its golden passes on each software GPU's leg.
if ! ls examples/cube/src/*.kama > /dev/null 2>&1; then
    echo "FAIL examples/cube has no source"; failed=1
elif grep -nE '\.raw\(|adopt\(|wgpu[A-Z]|extern fn' examples/cube/src/*.kama; then
    echo "FAIL examples/cube releases or binds by hand (above)"; failed=1
else
    echo "ok   examples/cube releases nothing by hand"
fi
if [ -n "${KAMA_WINDOW_NO_DISPLAY:-}" ]; then
    echo "skip KAMA_WINDOW_NO_DISPLAY is set"
else
    # A machine with a software golden holds its GPU's frame to it by FLIP: a leg that held it to none would pass on the
    # frame being drawn alone.
    if [ -n "$(nativeGolden)" ] && [ -z "$(nativeFlip)" ]; then
        echo "FAIL natively the GPU's frame is held to no golden, though this machine has $(nativeGolden)'s"
        failed=1
    fi
    for mode in debug release; do
        if ! buildCube "$mode"; then
            buildFailed "examples/cube, native, $mode," "tests/out/build-cube-$mode.log"
        elif [ "$onDarwin" = 1 ]; then
            echo "-- examples/cube, native, $mode: on macOS its window has no surface yet (GPU-11)"
            runCube "$mode" "" "tests/out/run-cube-$mode.log" || true
            cubeRefused "tests/out/run-cube-$mode.log" "native, $mode"
            builtAs "tests/out/run-cube-$mode.log" "$mode" "examples/cube, native, $mode"
        else
            flip="$(nativeFlip)"
            echo "-- examples/cube, native, $mode, on the GPU${flip:+, --flip-against $flip}"
            must "examples/cube, native on the GPU, $mode" runCube "$mode" "" "tests/out/run-cube-$mode.log" "$flip"
            cubeHeld "tests/out/run-cube-$mode.log" "" "native on the GPU, $mode" "$flip"
            builtAs "tests/out/run-cube-$mode.log" "$mode" "examples/cube, native on the GPU, $mode"
            if [ -n "$gpu" ]; then
                cg="$(cubeGolden "$gpu")"
                echo "-- examples/cube, native, $mode, --golden $cg"
                must "examples/cube, native, $mode, --golden $cg" runCube "$mode" "$cg" "tests/out/run-cube-$cg-$mode.log"
                cubeHeld "tests/out/run-cube-$cg-$mode.log" "$cg" "native, $mode"
                builtAs "tests/out/run-cube-$cg-$mode.log" "$mode" "examples/cube, native, $mode, --golden $cg"
            fi
        fi
    done
    # Natively on Windows the fallback adapter is WARP, so the cube naming SwiftShader, or SwiftShader's golden on
    # another architecture, must fail on what its renderer says it draws with (renderer.adapterInfo()), and neither hold
    # WARP's frame to SwiftShader's golden nor print it.
    if [ "$(nativeGolden)" = warp ] && [ -x "tests/out/cube-native-debug/cube$EXE" ]; then
        for named in swiftshader swiftshader-arm64; do
            runCube debug "$named" tests/out/cube-wrong-gpu.log > /dev/null && code=0 || code=$?
            if [ "$code" != 0 ] \
                    && grep -q "^FAIL golden cube on $named: the run names $named, and the adapter says kind CPU" tests/out/cube-wrong-gpu.log \
                    && ! grep -q '^golden-png ' tests/out/cube-wrong-gpu.log && ! grep -q '^ok   golden cube' tests/out/cube-wrong-gpu.log; then
                echo "ok   examples/cube --golden $named on WARP fails on its adapter, and compares and prints no frame"
            else
                grep -E '^FAIL|^golden-png|^ok   golden|^cube: ' tests/out/cube-wrong-gpu.log | cut -c1-160
                echo "FAIL examples/cube --golden $named on WARP: the run's status is $code, or it compared or printed a frame"
                failed=1
            fi
        done
        # A golden named for an architecture is read by that name (tools/legs.sh' cubeGolden): WARP's arm64 golden,
        # which this machine has none of, is looked for as goldens/warp-arm64.png, not found, and the frame printed as
        # its, for tools/update-goldens.sh to write there.
        runCube debug warp-arm64 tests/out/cube-arch-golden.log > /dev/null && code=0 || code=$?
        if [ "$code" != 0 ] && grep -q '^FAIL golden cube on warp-arm64: no golden yet' tests/out/cube-arch-golden.log \
                && grep -q '^golden-png cube warp-arm64 ' tests/out/cube-arch-golden.log; then
            echo "ok   examples/cube --golden warp-arm64 looks for goldens/warp-arm64.png, finds none, and prints its frame as that golden's"
        else
            grep -E '^FAIL|^ok   golden|^cube: ' tests/out/cube-arch-golden.log | cut -c1-160
            echo "FAIL examples/cube --golden warp-arm64: the run's status is $code, or it did not look for that golden and print its frame as it"
            failed=1
        fi
        # ...and a name that is no software GPU's golden, on any architecture, is refused before anything is drawn.
        for named in warp- warp-ARM64 warp-arm64-2 warpy arm64 -arm64; do
            runCube debug "$named" tests/out/cube-bad-golden.log > /dev/null && code=0 || code=$?
            if [ "$code" != 0 ] \
                    && grep -qF "FAIL --golden names a software GPU's golden this example knows (warp or swiftshader, alone or with an architecture, as swiftshader-arm64): it names '$named'" tests/out/cube-bad-golden.log \
                    && ! grep -q '^golden-png ' tests/out/cube-bad-golden.log; then
                echo "ok   examples/cube --golden $named is refused, as no software GPU's golden"
            else
                grep -E '^FAIL|^golden-png|^cube: ' tests/out/cube-bad-golden.log | cut -c1-160
                echo "FAIL examples/cube --golden $named: the run's status is $code, or it was not refused as no software GPU's golden"
                failed=1
            fi
        done
    fi
    # FLIP's hold itself: the cube on the GPU stopped at half its frames, turned 30 degrees from its golden's, must fail
    # both of FLIP's limits, its mean and its share above the threshold, and print its frame, so a hold that passed every
    # frame, or held to one number alone, would fail here.
    flip="$(nativeFlip)"
    if [ -n "$flip" ] && [ -x "tests/out/cube-native-debug/cube$EXE" ]; then
        boundedCube "tests/out/cube-native-debug/cube$EXE" --frames $((CUBE_FRAMES / 2)) --flip-against "$flip" < /dev/null 2>&1 | tr -d '\r' \
            > tests/out/cube-flip-other.log && code=0 || code=$?
        if [ "$code" != 0 ] \
                && grep -q "^FAIL flip cube against $flip: its mean error, [0-9.e-]*, is above 0.005; and [0-9]* of its [0-9]* pixels, a share of [0-9.e-]*, err above 0.1, more than " tests/out/cube-flip-other.log \
                && grep -q "^frame-png cube $flip " tests/out/cube-flip-other.log; then
            echo "ok   examples/cube on the GPU turned 30 degrees from its $flip golden fails FLIP's limits, and prints the frame"
            grep "^info flip cube against $flip: mean " tests/out/cube-flip-other.log | cut -c1-160 || true
        else
            grep -E '^FAIL|^ok   flip|^info flip|^cube: ' tests/out/cube-flip-other.log | cut -c1-160
            echo "FAIL examples/cube on the GPU turned from its $flip golden: the run's status is $code, or it did not fail FLIP's limits and print the frame"
            failed=1
        fi
    fi
    # The comparison itself: a run whose last frame is another, the cube a degree short of the golden's, must fail it,
    # saying how its texels differ, and print the frame, so a comparison that passed every frame would fail here.
    if [ -n "$gpu" ] && [ -x "tests/out/cube-native-debug/cube$EXE" ]; then
        "tests/out/cube-native-debug/cube$EXE" --frames $((CUBE_FRAMES - 1)) --golden "$gpu" < /dev/null 2>&1 | tr -d '\r' \
            > tests/out/cube-other-frame.log && code=0 || code=$?
        if [ "$code" != 0 ] && grep -q "^FAIL golden cube on $gpu: [0-9]* of its texels differ from the golden's" tests/out/cube-other-frame.log \
                && grep -q "^golden-png cube $gpu " tests/out/cube-other-frame.log; then
            echo "ok   examples/cube a frame short of its $gpu golden fails it, saying how its texels differ, and prints the frame"
        else
            grep -E '^FAIL|^ok   golden|^cube: ' tests/out/cube-other-frame.log | cut -c1-160
            echo "FAIL examples/cube a frame short of its $gpu golden: the run's status is $code, or it did not fail by its texels and print the frame"
            failed=1
        fi
    fi
fi

step "examples/cube as a player gets it, natively: its harness left out (--define CUBE_PLAYER), it refuses a golden"
# The player's build is the one the web leg measures (below). It says it carries no harness, and a run naming a golden
# fails before it draws, so it can never pass as a golden leg holding nothing.
if buildCubePlayerNative; then
    "tests/out/cube-player-native/cube$EXE" --frames 2 --golden warp < /dev/null 2>&1 | tr -d '\r' \
        > tests/out/cube-player-golden.log && code=0 || code=$?
    if [ "$code" != 0 ] && grep -qx 'harness: out' tests/out/cube-player-golden.log \
            && grep -qx "FAIL this build leaves the harness out (--define CUBE_PLAYER), so it holds no golden: the run names 'warp'" tests/out/cube-player-golden.log \
            && grep -qx 'cube: 0 frames drawn, 0 misuses reported' tests/out/cube-player-golden.log \
            && ! grep -q '^golden-png ' tests/out/cube-player-golden.log; then
        echo "ok   examples/cube's player build says its harness is out, and refuses --golden warp before it draws"
    else
        grep -E '^FAIL|^harness|^golden-png|^cube: ' tests/out/cube-player-golden.log | cut -c1-160
        echo "FAIL examples/cube's player build with --golden warp: the run's status is $code, or it did not refuse before it drew"
        failed=1
    fi
else
    buildFailed "examples/cube's player build, native," tests/out/build-cube-player-native.log
fi

# examples/inspect: a model read as a document alone, with no GPU, as a build tool reads one (kyoten's
# content-delivery-tool.md § Decided, 2026-12-23, question 43). Its manifest names no webgpu, and its build compiles
# none of @kama/gpu's or @kama/window's files, its C kept and read: kama reaches a package's files by what each imports,
# so a document file that came to import a GPU type would bring the GPU's in, which a machine whose compiler finds
# webgpu.h anyway would build. It names NegativeScaleTest's eight meshes from its .glb and its .gltf as the loader builds
# them, and each scene's nodes under one another as the file's own JSON gives them, PointLightIntensityTest's eight lights
# and Cameras' two lenses as theirs does, refuses the Draco Box in the loader's words, and says how it is run when given no
# model.
step "examples/inspect natively, debug and release: a model read as a document alone, built with no webgpu"
if grep -q '"webgpu"' examples/inspect/kama.json; then
    echo "FAIL examples/inspect's manifest names webgpu, which a document's read needs none of"; failed=1
else
    echo "ok   examples/inspect's manifest names no webgpu"
fi
negativeScale="asset: glTF 2.0, generator 'Khronos glTF Blender I/O v3.3.32'
meshes: 8
mesh 0: 'NegativeScaleBackMesh'
mesh 1: 'BackgroundMesh'
mesh 2: 'LabelMesh'
mesh 3: 'PositiveScaleTestMesh'
mesh 4: 'NegativeScaleFrontMesh'
mesh 5: 'Icosphere'
mesh 6: 'Icosphere'
mesh 7: 'Icosphere'
lights: 0
cameras: 0
nodes: 14
scene 0: 'Scene', the default
  node 0: 'NegativeScaleBack', mesh 0
  node 1: 'BackgroundMesh', mesh 1
  node 2: 'Labels', mesh 2
  node 3: 'PositiveScaleTest', mesh 3
  node 4: 'NegativeScaleFront', mesh 4
  node 7: 'Not Shiny Parent'
    node 5: 'NotShiny1', mesh 5
    node 6: 'NotShinyMinus1', mesh 5
  node 10: 'Shiny Parent'
    node 8: 'Shiny1', mesh 6
    node 9: 'ShinyMinus1', mesh 6
  node 13: 'Dark Parent'
    node 11: 'Dark1', mesh 7
    node 12: 'DarkMinus1', mesh 7
exit 0"
lamps="lights: 8
light 0: 'Light White', point, (1, 1, 1) at 1, to 1.125
light 1: 'Light Red', point, (1, 0, 0) at 1, to 1.125
light 2: 'Light Blue', point, (0, 0, 1) at 1, to 1.125
light 3: 'Light Green', point, (0, 1, 0) at 1, to 1.125
light 4: 'Light Gray', point, (0.5, 0.5, 0.5) at 1, to 1.125
light 5: 'Light RGB - B', point, (0, 0, 1) at 1, to 1.125
light 6: 'Light RGB - G', point, (0, 1, 0) at 1, to 1.125
light 7: 'Light RGB - R', point, (1, 0, 0) at 1, to 1.125
cameras: 0
nodes: 15
scene 0: 'Scene', the default
  node 1: 'Test 4 - White', mesh 0
    node 0: 'Light 4 - White', light 0
exit 0"
lenses="asset: glTF 2.0, generator ''
meshes: 1
mesh 0: ''
lights: 0
cameras: 2
camera 0: '', perspective 0.7 rad, 1 to 1, from 0.01 to 100
camera 1: '', orthographic 1 by 1, from 0.01 to 100
nodes: 3
scene 0: '', the default
  node 0: '', mesh 0
  node 1: '', camera 0
  node 2: '', camera 1
exit 0"
dracoBox="inspect: tests/assets/gltf/Box/glTF-Draco/Box.gltf is refused: glTF, at /extensionsRequired/0: the file requires KHR_draco_mesh_compression, which this loader does not read
exit 1"
inspectUsage="usage: inspect <model.gltf or model.glb>
exit 2"
for mode in debug release; do
    mflag=""
    if [ "$mode" = release ]; then mflag="--release"; fi
    rm -rf "tests/out/inspect-$mode"
    exe="tests/out/inspect-$mode/inspect$EXE"
    if ! "$KAMA" build examples/inspect/kama.json $mflag --keep-c -o "$exe" > "tests/out/build-inspect-$mode.log" 2>&1; then
        tail -20 "tests/out/build-inspect-$mode.log"
        buildFailed "examples/inspect, native, $mode," "tests/out/build-inspect-$mode.log"
        continue
    fi
    # a file a module each in debug, one in release: either way, each name kama gives C carries its package's
    kept="$(find "tests/out/inspect-$mode" -name '*.c' -o -name '*.h' | sort)"
    if [ -z "$kept" ] || ! grep -q 'kama__graphics__loaders__gltf__readFile' $kept; then
        echo "FAIL examples/inspect, $mode: its kept C names no readFile of @kama/graphics', so what it compiled is not read"
        failed=1
    elif grep -q 'kama__gpu__\|kama__window__\|webgpu' $kept; then
        echo "FAIL examples/inspect, $mode, compiles @kama/gpu's or @kama/window's code: $(grep -l 'kama__gpu__\|kama__window__\|webgpu' $kept | tr '\n' ' ')"
        failed=1
    else
        echo "ok   examples/inspect, $mode, compiles @kama/graphics' document read and none of @kama/gpu's or @kama/window's files"
    fi
    for model in NegativeScaleTest/glTF-Binary/NegativeScaleTest.glb NegativeScaleTest/glTF/NegativeScaleTest.gltf; do
        said="$("$exe" "tests/assets/gltf/$model" < /dev/null 2>&1 | tr -d '\r'; echo "exit ${PIPESTATUS[0]}")"
        if [ "$said" = "$negativeScale" ]; then
            echo "ok   examples/inspect, $mode, names $model's asset, its eight meshes and its scene's nodes as the loader builds them"
        else
            echo "FAIL examples/inspect, $mode, on $model said: $(echo "$said" | tr '\n' '|' | cut -c1-300)"; failed=1
        fi
    done
    said="$("$exe" tests/assets/gltf/PointLightIntensityTest/glTF/PointLightIntensityTest.gltf < /dev/null 2>&1 | tr -d '\r'; echo "exit ${PIPESTATUS[0]}")"
    if [ "$(echo "$said" | sed -n '5,18p;$p')" = "$lamps" ]; then
        echo "ok   examples/inspect, $mode, gives PointLightIntensityTest's eight lights, and each at the node that names it"
    else
        echo "FAIL examples/inspect, $mode, on PointLightIntensityTest said: $(echo "$said" | tr '\n' '|' | cut -c1-900)"; failed=1
    fi
    said="$("$exe" tests/assets/gltf/Cameras/glTF/Cameras.gltf < /dev/null 2>&1 | tr -d '\r'; echo "exit ${PIPESTATUS[0]}")"
    if [ "$said" = "$lenses" ]; then
        echo "ok   examples/inspect, $mode, gives Cameras' two lenses, a perspective and an orthographic one"
    else
        echo "FAIL examples/inspect, $mode, on Cameras said: $(echo "$said" | tr '\n' '|' | cut -c1-600)"; failed=1
    fi
    said="$("$exe" tests/assets/gltf/Box/glTF-Draco/Box.gltf < /dev/null 2>&1 | tr -d '\r'; echo "exit ${PIPESTATUS[0]}")"
    if [ "$said" = "$dracoBox" ]; then
        echo "ok   examples/inspect, $mode, refuses the Draco Box in the loader's words, exiting 1"
    else
        echo "FAIL examples/inspect, $mode, on the Draco Box said: $(echo "$said" | tr '\n' '|' | cut -c1-300)"; failed=1
    fi
    said="$("$exe" < /dev/null 2>&1 | tr -d '\r'; echo "exit ${PIPESTATUS[0]}")"
    if [ "$said" = "$inspectUsage" ]; then
        echo "ok   examples/inspect, $mode, given no model says how it is run, exiting 2"
    else
        echo "FAIL examples/inspect, $mode, given no model said: $(echo "$said" | tr '\n' '|' | cut -c1-300)"; failed=1
    fi
done

# examples/instances: what a frame of many instances costs, the numbers each step of instancing is chosen by (kyoten's
# rendering.md § Decided, 2026-12-29). Here it is held to run, each of its five scenes from each of its three cameras at 60
# instances, so it cannot rot, and to no time, which a runner's load would decide. Its page is `kama check`ed above and
# run by hand.
step "examples/instances natively, debug and release: each scene drawn at 60 instances, no time held"
for mode in debug release; do
    if ! buildInstances "$mode"; then
        buildFailed "examples/instances, native, $mode," "tests/out/build-instances-$mode.log"
        continue
    fi
    log="tests/out/run-instances-$mode.log"
    boundedFor 120 "tests/out/instances-native-$mode/instances$EXE" --count 60 --frames 2 < /dev/null 2>&1 | tr -d '\r' > "$log" && code=0 || code=$?
    if [ "$code" = 0 ] && hasLine "$log" "instances: 18 views timed, 0 misuses reported"; then
        echo "ok   examples/instances, native, $mode, draws its six scenes from three cameras each, no misuse reported"
    else
        cut -c1-200 "$log"
        echo "FAIL examples/instances, native, $mode: the run's status is $code, or it did not time its 18 views with no misuse"
        failed=1
    fi
    builtAs "$log" "$mode" "examples/instances, native, $mode"
done

# The browsers the leg names (tools/browsers.mjs): KAMA_BROWSERS_INSTALLED=0 leaves Edge and Chrome as installed out,
# since they run as a player's, on a real GPU, which a hosted runner has none of (kyoten's web-and-native.md § Decided,
# 2026-12-08); the pinned browsers stay. Held with nothing pinned: it names none.
step "the browsers the leg names (tools/browsers.mjs)"
if command -v node >/dev/null 2>&1; then
    mkdir -p tests/out/browsers-none
    said="$(unset KAMA_BROWSER KAMA_BROWSER_LEGS
            KAMA_BROWSERS_INSTALLED=0 KAMA_BROWSERS=tests/out/browsers-none node tools/browsers.mjs run 2>/dev/null; echo "exit $?")"
    if [ "$said" = "exit 3" ]; then
        echo "ok   browsers: KAMA_BROWSERS_INSTALLED=0 names no browser as installed, so with none pinned it names none"
    else
        echo "FAIL browsers: KAMA_BROWSERS_INSTALLED=0 with none pinned said '$said', where 'exit 3'"
        failed=1
    fi
    if [ "${KAMA_BROWSERS_INSTALLED:-}" = 0 ]; then
        echo "skip Edge and Chrome as installed: KAMA_BROWSERS_INSTALLED=0, a runner with no GPU (kyoten's web-and-native.md § Decided, 2026-12-08)"
    fi
    # tools/fetch-browsers.sh fills the folder tools/browsers.mjs reads, $KAMA_BROWSERS unset: under msys2 its $HOME
    # is msys2's own, not the Windows profile node reads, and a fetch there was never found. $HOME is a crafted folder
    # here, so the case holds whatever home the shell was started with; elsewhere node reads $HOME too.
    samePath() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else printf '%s\n' "$1"; fi; }
    pinned="$(unset KAMA_BROWSERS; HOME="$ROOT/tests/out/home" node tools/browsers.mjs dir 2>/dev/null | tr -d '\r' || true)"
    gateCase "tools/browsers.mjs names the folder it reads the pinned browsers from" "a folder" "${pinned:+a folder}"
    gateCase "tools/fetch-browsers.sh fills the folder tools/browsers.mjs reads" "$(samePath "$pinned")" \
        "$(samePath "$(unset KAMA_BROWSERS; HOME="$ROOT/tests/out/home" tools/fetch-browsers.sh --dir 2>&1)")"
    if command -v cygpath >/dev/null 2>&1; then
        gateCase "under msys2, tools/fetch-browsers.sh writes that folder as msys2's tools take it" "/" \
            "$(unset KAMA_BROWSERS; tools/fetch-browsers.sh --dir 2>&1 | cut -c1)"
    fi
    fetchCases tools/fetch-browsers.sh
else
    echo "skip no node on PATH"
fi

# The browser legs, and what the gate says when they do not run (browserLegs, below): KAMA_BROWSER_LEGS=0 leaves them
# out, saying so, as CI's Linux and Windows runners run; =1 fails a leg that would be skipped, as CI's macOS runner runs,
# which holds them (kyoten's web-and-native.md § Decided, 2026-12-08, question 14); unset, each machine runs the
# browsers it has. From kyoten's tools/test.sh. Held on a crafted folder with one pinned Firefox in it, and on an empty
# one.
step "the browser legs switch (KAMA_BROWSER_LEGS, browserLegs), crafted"
LEGS_LEFT_OUT="KAMA_BROWSER_LEGS=0, left out on this runner (kyoten's web-and-native.md § Decided, 2026-12-08)"
# $browsers is what tools/browsers.mjs names, else empty, the gate saying why.
browserLegs() {
    local said status=0
    browsers=""
    if ! command -v node >/dev/null 2>&1; then
        if [ "${KAMA_BROWSER_LEGS:-}" = 1 ]; then echo "FAIL the browser legs: KAMA_BROWSER_LEGS=1, and there is no node on PATH"; failed=1
        else echo "skip the browser legs: no node on PATH"; fi
        return 0
    fi
    said="$(node tools/browsers.mjs run 2> tests/out/browsers-run.err)" || status=$?
    case "$status" in
        0)  if [ "$wasm" = 1 ]; then browsers="$(tr -d '\r' <<< "$said")"
            elif [ "${KAMA_BROWSER_LEGS:-}" = 1 ]; then
                echo "FAIL the browser legs: KAMA_BROWSER_LEGS=1, and there is no emcc on PATH to build their pages"; failed=1
            else echo "skip the browser legs: no emcc or node on PATH (run from an interactive UCRT64 shell, bash -lic)"; fi ;;
        3)  echo "skip the browser legs: tools/browsers.mjs finds no browser (pin one under ~/browsers, or set KAMA_BROWSER)" ;;
        4)  echo "skip the tests and examples/cube in a browser: $LEGS_LEFT_OUT" ;;
        5)  echo "FAIL the browser legs: KAMA_BROWSER_LEGS=1, and tools/browsers.mjs finds no browser"; failed=1 ;;
        *)  echo "FAIL tools/browsers.mjs run: exit $status: $(head -n 1 tests/out/browsers-run.err | tr -d '\r')"; failed=1 ;;
    esac
}
if command -v node >/dev/null 2>&1; then
    ff=tests/out/browsers-fake/firefox-160.0
    mkdir -p "$ff/core" "$ff/firefox" "$ff/Firefox.app/Contents/MacOS" tests/out/browsers-none
    : > "$ff/core/firefox.exe"; : > "$ff/firefox/firefox"; : > "$ff/Firefox.app/Contents/MacOS/firefox"
    # A case: its name, what the gate must say, then KAMA_BROWSER_LEGS (or "unset"), the pinned folder, $wasm, and the
    # browser KAMA_BROWSER names, if any.
    legsCase() {
        local name="$1" want="$2" legs="$3" pinned="$4" haswasm="$5" named="${6:-}"
        gateCase "$name" "$want" "$(failed=0; wasm="$haswasm"
            if [ -n "$named" ]; then export KAMA_BROWSER="$named"; else unset KAMA_BROWSER; fi
            export KAMA_BROWSERS_INSTALLED=0 KAMA_BROWSERS="$pinned"
            if [ "$legs" = unset ]; then unset KAMA_BROWSER_LEGS; else export KAMA_BROWSER_LEGS="$legs"; fi
            browserLegs > tests/out/legs-said.txt
            cat tests/out/legs-said.txt; echo "failed=$failed named=$(grep -c . <<< "$browsers" || true)")"
    }
    fake=tests/out/browsers-fake none=tests/out/browsers-none
    leftOut="skip the tests and examples/cube in a browser: $LEGS_LEFT_OUT"$'\n'"failed=0 named=0"
    legsCase "unset, a pinned browser is named" "failed=0 named=1" unset "$fake" 1
    legsCase "unset, none pinned: the legs are skipped, saying so" \
        "skip the browser legs: tools/browsers.mjs finds no browser (pin one under ~/browsers, or set KAMA_BROWSER)"$'\n'"failed=0 named=0" \
        unset "$none" 1
    legsCase "0 leaves every browser leg out though one is pinned, saying so" "$leftOut" 0 "$fake" 1
    legsCase "0 leaves them out with no emcc too, saying why" "$leftOut" 0 "$fake" 0
    legsCase "0 leaves out a browser KAMA_BROWSER names" "$leftOut" 0 "$none" 1 "$ff/core/firefox.exe"
    legsCase "unset, KAMA_BROWSER alone is named" "failed=0 named=1" unset "$none" 1 "$ff/core/firefox.exe"
    legsCase "1 with a pinned browser names it" "failed=0 named=1" 1 "$fake" 1
    legsCase "1 with none pinned fails" \
        "FAIL the browser legs: KAMA_BROWSER_LEGS=1, and tools/browsers.mjs finds no browser"$'\n'"failed=1 named=0" 1 "$none" 1
    legsCase "1 with no emcc fails, a skipped leg" \
        "FAIL the browser legs: KAMA_BROWSER_LEGS=1, and there is no emcc on PATH to build their pages"$'\n'"failed=1 named=0" \
        1 "$fake" 0
    legsCase "unset with no emcc skips, saying so" \
        "skip the browser legs: no emcc or node on PATH (run from an interactive UCRT64 shell, bash -lic)"$'\n'"failed=0 named=0" \
        unset "$fake" 0
    legsCase "another value is refused, never read as unset" \
        "FAIL tools/browsers.mjs run: exit 2: browsers: KAMA_BROWSER_LEGS is '2', where 0, 1 or unset"$'\n'"failed=1 named=0" \
        2 "$fake" 1
else
    echo "skip no node on PATH"
fi

step "the web leg: built debug and release, and run in every headless browser present"
browserLegs
webBuilt=0
if ! command -v emcc >/dev/null 2>&1; then
    echo "skip no emcc on PATH (run from an interactive UCRT64 shell, bash -lic)"
else
    webBuilt=1
    buildWeb debug || { buildFailed "the tests program for the web, debug," tests/out/build-web-debug.log; webBuilt=0; }
    buildWeb release || { buildFailed "the tests program for the web, release," tests/out/build-web-release.log; webBuilt=0; }
    buildCubeWeb debug || { buildFailed "examples/cube for the web, debug," tests/out/build-cube-web-debug.log; webBuilt=0; }
    buildCubeWeb release || { buildFailed "examples/cube for the web, release," tests/out/build-cube-web-release.log; webBuilt=0; }
    echo "info the pages took, in seconds, debug and release: the tests program's $webSeconds_debug and $webSeconds_release, examples/cube's $webSeconds_cube_debug and $webSeconds_cube_release"
fi
if [ "$webBuilt" = 1 ] && ! command -v node >/dev/null 2>&1; then
    echo "ok   built the tests and examples/cube for the web, debug and release"
    echo "skip no node on PATH, so no browser run"
elif [ "$webBuilt" = 1 ]; then
    # A release build's JS that still names emscripten's `UTF8ToString` was never run through Closure: a root manifest's
    # `"release": { "closure": false }` would do that, and the release legs would test nothing of what a game ships.
    for js in tests/out/web-release/graphicstests.js tests/out/cube-web-release/cube.js; do
        if grep -q 'UTF8ToString' "$js"; then
            echo "FAIL $js still names UTF8ToString, so Closure never ran over it"
            failed=1
        else
            echo "ok   Closure ran over $js"
        fi
    done
    if [ -n "$browsers" ]; then
        n=0
        cft=0
        while IFS= read -r browser; do
            n=$((n + 1))
            name="${browser##*[/\\]}"
            gpu="$(runGolden "$browser")"
            flip="$(runFlip "$browser")"
            flags="$(browserFlags "$browser" | tr '\n' ' ')"
            # Every web leg holds the cube to a golden: its software GPU's byte for byte, or, on its own GPU, one by FLIP.
            if [ -z "$gpu" ] && [ -z "$flip" ]; then
                echo "FAIL $name runs on its own GPU and holds the cube to no golden"
                failed=1
            fi
            # Each browser runs a debug build, then a release build, each held to the same goldens.
            for mode in debug release; do
                echo "-- kama run, $browser, $mode${flags:+ ${flags% }}${gpu:+, --golden $gpu}"
                must "kama run, $name, $mode" runKama "$browser" "$gpu" "tests/out/run-web-$n-$mode.log" "$mode"
                goldensHeld "tests/out/run-web-$n-$mode.log" "$gpu" "$name, $mode"
                corpusHeld "tests/out/run-web-$n-$mode.log" "$name, $mode"
                refusalsPrinted "tests/out/run-web-$n-$mode.log" "$name, $mode" 1
                builtAs "tests/out/run-web-$n-$mode.log" "$mode" "kama run, $name, $mode"
                cg="$(cubeGolden "$gpu")"
                echo "-- kama run, $browser, $mode: examples/cube on #canvas for $CUBE_FRAMES frames${cg:+, --golden $cg}${flip:+, --flip-against $flip}"
                must "examples/cube, kama run, $name, $mode" runCubeKama "$browser" "$cg" "tests/out/run-cube-web-$n-$mode.log" "$mode" "$flip"
                cubeHeld "tests/out/run-cube-web-$n-$mode.log" "$cg" "$name, $mode" "$flip"
                builtAs "tests/out/run-cube-web-$n-$mode.log" "$mode" "examples/cube, kama run, $name, $mode"
            done
            # The pinned Chrome for Testing is the web's SwiftShader leg (decided with the owner on 2026-11-14): one that
            # ran naming no software GPU passed on its hardware, comparing nothing.
            if [ "$(browserKind "$browser")" = chrome-for-testing ]; then
                cft=1
                if [ "$gpu" = swiftshader ]; then
                    echo "ok   the pinned Chrome for Testing compared SwiftShader's goldens"
                else
                    echo "FAIL the pinned Chrome for Testing ran naming '$gpu', not swiftshader, so it compared no SwiftShader golden"
                    failed=1
                fi
            fi
        done <<< "$browsers"
        if [ "$cft" = 1 ]; then :
        elif [ "${KAMA_BROWSER_LEGS:-}" = 1 ]; then
            echo "FAIL no Chrome for Testing pinned under ~/browsers, so no leg compared SwiftShader's goldens, which KAMA_BROWSER_LEGS=1 holds to run"
            failed=1
        else echo "skip no Chrome for Testing pinned under ~/browsers, so no leg compared SwiftShader's goldens"; fi

        # A leg whose device never opens ends as a failed run that says why, with its last lines, never a panic: a browser
        # that offers no fallback adapter (offersNoFallback: Edge, an installed Chrome, Firefox on macOS) asked for WARP
        # refuses the adapter, so no device opens.
        echo
        echo "== a leg whose device never opens fails cleanly, saying why"
        bare=""
        while IFS= read -r browser; do
            if offersNoFallback "$browser"; then bare="$browser"; break; fi
        done <<< "$browsers"
        if [ -z "$bare" ]; then
            echo "skip no browser here offers no fallback adapter: Firefox falls back to WARP on Windows and to lavapipe on Linux, Chrome for Testing to SwiftShader, and neither Edge nor Chrome is installed"
        else
            echo "-- kama run, $bare, debug, --golden warp: its page built again first, which took $webSeconds_debug s above, and the run stopped after $(runBound debug) s"
            runKama "$bare" warp tests/out/no-device.log debug > /dev/null && code=0 || code=$?
            if [ "$code" != 0 ] \
                    && grep -q '^FAIL an adapter for the GPU cases: refused: ' tests/out/no-device.log \
                    && grep -qx 'FAIL a device for the GPU cases: none was opened, so no GPU case ran' tests/out/no-device.log \
                    && grep -qx 'goldens: 0 declared, 0 matched, on warp' tests/out/no-device.log \
                    && grep -q '^graphics tests: [0-9]* cases, [0-9]* failed$' tests/out/no-device.log \
                    && ! grep -qx 'gpu cases: all run' tests/out/no-device.log \
                    && ! grep -q '^golden-png ' tests/out/no-device.log; then
                echo "ok   ${bare##*[/\\]} asked for WARP opens no device, and the run fails saying so, with its last lines"
            else
                grep -E '^FAIL|^goldens:|^graphics tests:|^gpu cases|panic' tests/out/no-device.log | cut -c1-160 | tail -8
                echo "-- its last lines, of $(wc -l < tests/out/no-device.log | tr -d ' ')"
                tail -8 tests/out/no-device.log | cut -c1-160
                echo "FAIL ${bare##*[/\\]} asked for WARP: the run's status is $code, or it did not end saying why with its last lines"
                failed=1
            fi
        fi
    fi
fi

step "examples/cube as a player gets it: its harness left out (--define CUBE_PLAYER), run, and its web code held to its record"
# The ratchet (GFX-1's part 6, step 4; kyoten's rendering.md § Decided, 2026-11-20): the player's web build, release, its
# wasm plus its JS at brotli quality 11, held to examples/cube/web-size.json (tools/web-size.mjs). Above the record it
# fails, and raising the record takes a written reason (tools/update-web-size.sh "<why>"); below it, it passes and says to
# lower it. The build measured is run once in a player's browser, so it is one that draws.
if ! command -v emcc >/dev/null 2>&1 || ! command -v node >/dev/null 2>&1; then
    echo "skip no emcc or node on PATH, so the player's build is neither built nor measured"
elif ! buildCubePlayerWeb; then
    buildFailed "examples/cube's player build for the web" tests/out/build-cube-player-web.log
else
    if grep -q 'UTF8ToString' tests/out/cube-player-web/cube.js; then
        echo "FAIL tests/out/cube-player-web/cube.js still names UTF8ToString, so Closure never ran over it"
        failed=1
    else
        echo "ok   Closure ran over tests/out/cube-player-web/cube.js"
    fi
    if sizes="$(measureCubePlayer)"; then
        read -r wasmBytes jsBytes <<< "$sizes"
        said="$(node tools/web-size.mjs check "$CUBE_RECORD" "$wasmBytes" "$jsBytes" "$(emccVersion)")" && code=0 || code=$?
        echo "${said:0:5}examples/cube as a player gets it: ${said:5}"
        if [ "$code" != 0 ]; then
            [ "${said:0:4}" = FAIL ] || echo "FAIL tools/web-size.mjs check: exit $code"
            failed=1
        fi
    else
        echo "FAIL examples/cube's player build could not be measured: $sizes"
        failed=1
    fi
    # A player's browser: Edge or Chrome as installed, else the first browser the web leg named (browserLegs).
    player=""
    if [ -n "$browsers" ]; then
        while IFS= read -r browser; do
            case "$(browserKind "$browser")" in edge|chrome) player="$browser"; break ;; esac
        done <<< "$browsers"
        [ -n "$player" ] || player="$(head -1 <<< "$browsers")"
    fi
    if [ -z "$player" ]; then
        echo "skip no browser for kama run, so the player's build is measured and not run"
    else
        echo "-- kama run, $player, release, --define CUBE_PLAYER: examples/cube on #canvas for $CUBE_FRAMES frames"
        must "examples/cube's player build, kama run, ${player##*[/\\]}" runCubePlayerKama "$player" tests/out/run-cube-player.log
        cubeHeld tests/out/run-cube-player.log "" "the player's build, ${player##*[/\\]}" ""
        builtAs tests/out/run-cube-player.log release "examples/cube's player build, ${player##*[/\\]}"
        if grep -qx 'harness: out' tests/out/run-cube-player.log; then
            echo "ok   examples/cube's player build, run, says its harness is out"
        else
            echo "FAIL examples/cube's player build, run, never said \"harness: out\", so the run was another build"
            failed=1
        fi
    fi
fi

if grep -qs '^golden-png ' tests/out/run-*.log; then
    echo
    echo "FAIL some frames differ from their goldens, or have none: run tools/update-goldens.sh, then review the diff"
    failed=1
fi
if grep -qs '^frame-png ' tests/out/run-*.log; then
    echo
    echo "FAIL some frames drawn on a player's GPU are past FLIP's limits: their frame-png lines show them"
    failed=1
fi

echo
if [ "$failed" = 0 ]; then echo "test: all passed"; else echo "test: FAILED" >&2; fi
exit "$failed"
