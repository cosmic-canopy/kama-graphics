# tools/legs.sh — the legs @kama/graphics' tests run on, sourced by tools/test.sh and tools/update-goldens.sh, so a
# golden is written from exactly the runs the gate then holds it to.
#
# Each leg names its software GPU (kyoten's rendering.md § Decided, GFX-1's part 1, question 3), since the adapter cannot
# say which it is: WARP natively on Windows and as Firefox's fallback adapter there (`--golden warp`), SwiftShader in the pinned
# Chrome for Testing (`--golden swiftshader`), which Chromium offers WebGPU only when its command line asks: every browser
# runs under `kama run`, and tools/browsers.mjs says what each is started with (decided with the owner on 2026-11-14).
# A leg with no software GPU names none, and compares no golden:
#   - Edge and an installed Chrome, which run as a player's do, on their real GPU: the web's hardware leg;
#   - Firefox off Windows: WARP is Direct3D 12's, and Firefox has offered no other fallback adapter, so it runs on the
#     machine's GPU there, held by FLIP as Edge and Chrome are;
#   - natively on macOS, where Metal has none;
#   - natively on Linux: Mesa's lavapipe, which a hosted runner draws with, is whatever Mesa the system has, so a byte of
#     its frames may move with the system's update. Its frames are held by FLIP, as a GPU's are.
#
# It needs kama ($KAMA, else `kama` on PATH, else ../kama's build) and, natively, wgpu-native's SDK: $KAMA_WGPU_DIR, else
# this package's third_party/wgpu/<platform>, else @kama/gpu's beside it (../kama-gpu, a checkout of its repository).
# On Windows it also needs DXC's dxcompiler.dll, found the same way ($KAMA_DXC_DIR, else third_party/dxc/<platform> here
# or in ../kama-gpu, which @kama/gpu's tools/fetch-dxc.sh fills): with it Direct3D 12 compiles shaders with DXC, as
# Firefox's WebGPU does, so WARP draws one picture on both its legs (kyoten's rendering.md § Decided, DXC; @kama/gpu's
# AGENTS.gpu.md item 16).

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) PLAT="${MSYSTEM:-$(uname -s)}-$(uname -m)"; EXE=.exe ;;
    *) PLAT="$(uname -s)-$(uname -m)"; EXE= ;;
esac
if [ -n "${KAMA:-}" ]; then :
elif command -v kama >/dev/null 2>&1; then KAMA=kama
elif [ -x "$ROOT/../kama/out/$PLAT/kama$EXE" ]; then KAMA="$ROOT/../kama/out/$PLAT/kama$EXE"
else echo "legs: no kama (set KAMA)" >&2; exit 1
fi
if [ -z "${KAMA_WGPU_DIR:-}" ]; then
    if [ -d "$ROOT/third_party/wgpu/$PLAT/lib" ]; then KAMA_WGPU_DIR="$ROOT/third_party/wgpu/$PLAT"
    else KAMA_WGPU_DIR="$ROOT/../kama-gpu/third_party/wgpu/$PLAT"
    fi
fi
export KAMA_WGPU_DIR
[ -d "$KAMA_WGPU_DIR/lib" ] || {
    echo "legs: no wgpu-native SDK at $KAMA_WGPU_DIR (set KAMA_WGPU_DIR, or fetch one with ../kama/tools/fetch-webgpu.sh)" >&2
    exit 1
}
# the native leg links wgpu_native dynamically: the loader finds it on PATH (Windows) or the rpath kama sets
export PATH="$KAMA_WGPU_DIR/lib:$PATH"
case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*)
        if [ -z "${KAMA_DXC_DIR:-}" ]; then
            if [ -f "$ROOT/third_party/dxc/$PLAT/dxcompiler.dll" ]; then KAMA_DXC_DIR="$ROOT/third_party/dxc/$PLAT"
            else KAMA_DXC_DIR="$ROOT/../kama-gpu/third_party/dxc/$PLAT"
            fi
        fi
        [ -f "$KAMA_DXC_DIR/dxcompiler.dll" ] || {
            echo "legs: no dxcompiler.dll at $KAMA_DXC_DIR (set KAMA_DXC_DIR, or fetch it with ../kama-gpu/tools/fetch-dxc.sh)" >&2
            exit 1
        }
        export KAMA_DXC_DIR
        export PATH="$KAMA_DXC_DIR:$PATH"
        ;;
esac
mkdir -p tests/out

# A run, bounded, `boundedFor <seconds> <command>...`: `kama run` ends one whose browser never asks for the page (kyoten's
# KY-53, kama 0.9.938), and has no limit on a program that never ends. `timeout` where there is one. macOS has none, so
# there perl, which macOS has, does as it does: the run in a process group of its own, all of it stopped at the bound,
# whatever of it is still there 10 s later killed, since a browser left holding the log's pipe holds the gate as well, and
# status 124.
boundedFor() {
    local secs="$1"; shift
    if command -v timeout >/dev/null 2>&1; then timeout "$secs" "$@"
    else perl -e '
        my $secs = shift; my $late = 0;
        my $pid = fork; defined $pid or die "bounded: no fork: $!\n";
        if (!$pid) { setpgrp(0, 0); exec { $ARGV[0] } @ARGV or do { print STDERR "bounded: $ARGV[0]: $!\n"; exit 127 } }
        setpgrp($pid, $pid);
        $SIG{ALRM} = sub { if ($late++) { kill "KILL", -$pid } else { kill "TERM", -$pid; alarm 10 } };
        $SIG{$_} = sub { kill "TERM", -$pid; exit 130 } for qw(INT TERM HUP);
        alarm $secs;
        1 while waitpid($pid, 0) != $pid;
        my $status = $?;
        if ($late) { for (1 .. 20) { last unless kill 0, -$pid; select undef, undef, undef, 0.5 } kill "KILL", -$pid; exit 124 }
        exit($status & 127 ? 128 + ($status & 127) : $status >> 8);
    ' "$secs" "$@"
    fi
}

# What a browser is (firefox, chrome-for-testing, edge or chrome), and what `kama run` starts it with, one word a line
# and nothing for most (tools/browsers.mjs).
browserKind() { node tools/browsers.mjs kind "$1" | tr -d '\r'; }
browserFlags() { node tools/browsers.mjs flags "$1" | tr -d '\r'; }

# The software GPU each leg names, "" for none. The pinned Chrome for Testing names SwiftShader, which its flags offer;
# a run whose flags do not offer it fails on the adapter, never comparing a hardware frame.
onWindows() { case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) return 0 ;; *) return 1 ;; esac; }
nativeGolden() { if onWindows; then echo warp; fi; }
runGolden() {
    case "$(browserKind "$1")" in
        firefox) if onWindows; then echo warp; fi ;;
        chrome-for-testing) echo swiftshader ;;
        *) ;;
    esac
}

# The software golden a leg on a player's GPU holds examples/cube's frame to by FLIP (GFX-1's part 6, step 3; kyoten's
# rendering.md § Decided, 2026-11-20): natively on Windows and Linux, WARP's, at the same 640 x 400; a Chromium on its own GPU
# (Edge, an installed Chrome, Firefox off Windows), at Chrome for Testing's scale of 1.5, SwiftShader's, the web's, so
# every web leg on every operating system can be held to it. "" for a leg with none: natively on macOS, whose
# window has no surface yet, and a browser's leg already on a software GPU.
nativeFlip() { if [ "$(uname -s)" != Darwin ]; then echo warp; fi; }

# The architecture a software GPU's frame is drawn on, as a golden's name carries it: "" on x86-64, whose goldens are
# named for their GPU alone, having been written there first; arm64 on arm64, which Linux's uname calls aarch64; and any
# other as uname names it. SwiftShader and WARP draw on the CPU, and on macOS's arm64 runner SwiftShader drew one of
# examples/cube's texels a step from x86-64's golden (kyoten's sixty-seventh session, question 4).
goldenArch() {
    case "$(uname -m)" in
        x86_64) ;;
        arm64|aarch64) echo arm64 ;;
        *) uname -m ;;
    esac
}

# examples/cube's golden on a leg naming software GPU `$1`: one per architecture, `swiftshader-arm64` beside `swiftshader`
# (decided by kyoten's owner on 2026-12-08, its sixty-seventh session, question 4: "4 A"), "" for none. The tests' goldens
# each matched on arm64, so they stay one per GPU; FLIP's reference is the GPU's own, its tolerance wider than a step.
cubeGolden() {
    local gpu="$1" arch
    arch="$(goldenArch)"
    if [ -n "$gpu" ] && [ -n "$arch" ]; then echo "$gpu-$arch"; else echo "$gpu"; fi
}
runFlip() {
    case "$(browserKind "$1")" in
        edge|chrome) echo swiftshader ;;
        firefox) if ! onWindows; then echo swiftshader; fi ;;
        *) ;;
    esac
}

# What a browser's leg says of its GPU times (tests/src/main.kama's --raced-times), "" for nothing: on macOS Firefox, whose
# WebGPU is wgpu's, reads a pass's timestamps before the GPU has written them (wgpu's #11237), as @kama/gpu's gate tells
# its own tests there.
runRaced() {
    if [ "$(browserKind "$1")" = firefox ] && [ "$(uname -s)" = Darwin ]; then echo --raced-times; fi
}

# Whether a browser's leg offers WebGPU no fallback adapter, so a run on it asked for WARP opens no device: Edge and an
# installed Chrome, on their own GPU, and Firefox on macOS, as Metal offers none natively. Firefox falls back to WARP on
# Windows and to Mesa's lavapipe on Linux (kyoten's rendering.md § Decided, 2026-12-13: with NVIDIA's Vulkan driver
# alone it offers no fallback adapter, and with lavapipe's alone it offers lavapipe), and the pinned Chrome for Testing
# to SwiftShader, which its flags offer.
offersNoFallback() {
    case "$(browserKind "$1")" in
        edge|chrome) return 0 ;;
        firefox) [ "$(uname -s)" = Darwin ] ;;
        *) return 1 ;;
    esac
}

buildNative() {
    local mode="$1" flag=""
    [ "$mode" = release ] && flag="--release"
    if ! "$KAMA" build tests/kama.json $flag -o "tests/out/native-$mode/graphicstests$EXE" > "tests/out/build-$mode.log" 2>&1; then
        tail -20 "tests/out/build-$mode.log"
        return 1
    fi
}

# The web build, debug unless the first argument says release: a wasm release runs Closure over the page's JS since kama
# 0.9.966 (KR-289), and the gate runs both (kyoten's rendering.md § Decided, 2026-11-17).
#
# Each page's build keeps the seconds it took, webSeconds_<page>, for its run: `kama run` builds the page again before it
# opens the browser, and kama hands emcc a debug build's every file at once and keeps none (kyoten's KY-101 and KY-102),
# 197 of them one after another, 250 s on the Linux box and near all of a run's 300.
webSeconds_debug=0
webSeconds_release=0
webSeconds_cube_debug=0
webSeconds_cube_release=0
webSeconds_player=0
timedBuild() {
    local page="$1" began; shift
    began="$(date +%s)"
    "$@" || return 1
    eval "webSeconds_$page=$(( $(date +%s) - began ))"
}
buildWeb() {
    local mode="${1:-debug}" flag=""
    [ "$mode" = release ] && flag="--release"
    if ! timedBuild "$mode" "$KAMA" build tests/kama.json $flag --target WASM -o "tests/out/web-$mode/graphicstests.html" \
            > "tests/out/build-web-$mode.log" 2>&1; then
        tail -20 "tests/out/build-web-$mode.log"
        return 1
    fi
}
# How long a run of a page may take: 300 s for the browser, and twice what the same build took above, since it is made
# again on a machine that may be busier by then (the Linux box's took 373 s where it had taken 200, 2026-12-28).
runBound() { local took="webSeconds_${1:-debug}"; echo $((300 + 2 * ${!took:-0})); }

# Each run prints the program's output and keeps it in a log; its status is the program's.
runNative() {
    local mode="$1" gpu="$2" log="$3" args=()
    [ -n "$gpu" ] && args=(--golden "$gpu")
    "tests/out/native-$mode/graphicstests$EXE" ${args[@]+"${args[@]}"} < /dev/null 2>&1 | tr -d '\r' | tee "$log"
}

runKama() {
    local browser="$1" gpu="$2" log="$3" mode="${4:-debug}" args=() flags=() f build="" raced
    while IFS= read -r f; do [ -n "$f" ] && flags+=("$f"); done < <(browserFlags "$browser")
    raced="$(runRaced "$browser")"
    [ -n "$gpu$raced" ] && args=(--)
    [ -n "$gpu" ] && args+=(--golden "$gpu")
    [ -n "$raced" ] && args+=("$raced")
    [ "$mode" = release ] && build="--release"
    KAMA_BROWSER="$browser" boundedFor "$(runBound "$mode")" "$KAMA" run tests/kama.json $build --target WASM --headless ${flags[@]+"${flags[@]}"} \
        ${args[@]+"${args[@]}"} < /dev/null 2>&1 | tr -d '\r' | tee "$log"
}

# examples/cube (GFX-1's part 6, step 2): a lit cube in a window, its last frame read back after CUBE_FRAMES frames and,
# on a leg naming a software GPU, held to its golden, examples/cube/goldens/<golden>.png, which cubeGolden names: the
# GPU's, as the tests name it, and off x86-64 its architecture's.
CUBE_FRAMES=60

buildCube() {
    local mode="$1" flag=""
    [ "$mode" = release ] && flag="--release"
    if ! "$KAMA" build examples/cube/kama.json $flag -o "tests/out/cube-native-$mode/cube$EXE" > "tests/out/build-cube-$mode.log" 2>&1; then
        tail -20 "tests/out/build-cube-$mode.log"
        return 1
    fi
}

buildCubeWeb() {
    local mode="$1" flag=""
    [ "$mode" = release ] && flag="--release"
    if ! timedBuild "cube_$mode" "$KAMA" build examples/cube/kama.json $flag --target WASM -o "tests/out/cube-web-$mode/cube.html" \
            > "tests/out/build-cube-web-$mode.log" 2>&1; then
        tail -20 "tests/out/build-cube-web-$mode.log"
        return 1
    fi
}

runCube() {
    local mode="$1" gpu="$2" log="$3" flip="${4:-}" args=(--frames "$CUBE_FRAMES")
    [ -n "$gpu" ] && args+=(--golden "$gpu")
    [ -n "$flip" ] && args+=(--flip-against "$flip")
    boundedCube "tests/out/cube-native-$mode/cube$EXE" "${args[@]}" < /dev/null 2>&1 | tr -d '\r' | tee "$log"
}

# A native run of examples/cube, in a window, bounded as a browser run is (kyoten's docs/design/rendering.md § Decided,
# 2026-12-05, its owner's word): a window whose display goes away waits for frames that never come (GPU-18's machine
# with no display; one gate stalled 2 h 20 min on it), so a run still going after CUBE_BOUND seconds is stopped and fails
# its leg, saying why. A run takes seconds, WARP's the longest.
CUBE_BOUND="${CUBE_BOUND:-300}"
boundedCube() {
    local code=0
    boundedFor "$CUBE_BOUND" "$@" || code=$?
    if [ "$code" = 124 ]; then
        echo "FAIL examples/cube natively: still running after $CUBE_BOUND s, so stopped: a native window waits for frames for ever once its display is lost"
    fi
    return "$code"
}

runCubeKama() {
    local browser="$1" gpu="$2" log="$3" mode="${4:-debug}" flip="${5:-}" args=(-- --frames "$CUBE_FRAMES") flags=() f build=""
    while IFS= read -r f; do [ -n "$f" ] && flags+=("$f"); done < <(browserFlags "$browser")
    [ -n "$gpu" ] && args+=(--golden "$gpu")
    [ -n "$flip" ] && args+=(--flip-against "$flip")
    [ "$mode" = release ] && build="--release"
    KAMA_BROWSER="$browser" boundedFor "$(runBound "cube_$mode")" "$KAMA" run examples/cube/kama.json $build --target WASM --headless \
        ${flags[@]+"${flags[@]}"} "${args[@]}" < /dev/null 2>&1 | tr -d '\r' | tee "$log"
}

# examples/instances, the instancing benchmark, natively.
buildInstances() {
    local mode="$1" flag=""
    [ "$mode" = release ] && flag="--release"
    if ! "$KAMA" build examples/instances/kama.json $flag -o "tests/out/instances-native-$mode/instances$EXE" > "tests/out/build-instances-$mode.log" 2>&1; then
        tail -20 "tests/out/build-instances-$mode.log"
        return 1
    fi
}

# examples/cube as a player gets it (GFX-1's part 6, step 4; kyoten's rendering.md § Decided, 2026-11-20): the same source
# at --release with --define CUBE_PLAYER, which leaves its harness out (src/check.kama's goldens, PNG and FLIP). Its web
# build is what the ratchet measures (tools/web-size.mjs): its wasm plus its JS at brotli quality 11, held to the record
# CUBE_RECORD, which tools/update-web-size.sh writes. The goldens stay in it as assets, and emscripten's file packager
# with them, since kama packs a manifest's assets into every build (kyoten's KY-63); the record says so.
CUBE_RECORD=examples/cube/web-size.json

buildCubePlayerWeb() {
    if ! timedBuild player "$KAMA" build examples/cube/kama.json --release --target WASM --define CUBE_PLAYER \
            -o tests/out/cube-player-web/cube.js > tests/out/build-cube-player-web.log 2>&1; then
        tail -20 tests/out/build-cube-player-web.log
        return 1
    fi
}

buildCubePlayerNative() {
    if ! "$KAMA" build examples/cube/kama.json --define CUBE_PLAYER -o "tests/out/cube-player-native/cube$EXE" \
            > tests/out/build-cube-player-native.log 2>&1; then
        tail -20 tests/out/build-cube-player-native.log
        return 1
    fi
}

# "<wasm> <js>", each in bytes after brotli.
measureCubePlayer() { node tools/web-size.mjs measure tests/out/cube-player-web/cube.wasm tests/out/cube-player-web/cube.js; }

# The player's build run once in a browser under kama run, as a player's page runs it, naming no golden.
runCubePlayerKama() {
    local browser="$1" log="$2" flags=() f
    while IFS= read -r f; do [ -n "$f" ] && flags+=("$f"); done < <(browserFlags "$browser")
    KAMA_BROWSER="$browser" boundedFor "$(runBound player)" "$KAMA" run examples/cube/kama.json --release --target WASM --define CUBE_PLAYER \
        --headless ${flags[@]+"${flags[@]}"} -- --frames "$CUBE_FRAMES" < /dev/null 2>&1 | tr -d '\r' | tee "$log"
}

# The emcc a web build is made with: a build's bytes are its toolchain's as much as its source's, so the record keeps an
# entry per emcc.
emccVersion() { emcc -dumpversion 2>/dev/null | tr -d '\r'; }

# tools/update-goldens.sh's records, from one leg's run into `records`: what it printed and what its golden cases said,
# a golden's name kept whole, a GPU's alone or with its architecture (`swiftshader-arm64`). A leg whose run fails is
# expected here (a frame that differs fails), so its status is not this script's.
collect() {
    local records="$1" leg="$2" gpu="$3" log="$4"
    echo "$leg $gpu" >> "$records/ran"
    grep '^golden-png ' "$log" | awk -v leg="$leg" '{ print leg, $2, $3, $4 }' >> "$records/lines" || true
    grep -E '^(ok   |FAIL )golden [a-z0-9-]+ on [a-z0-9]+' "$log" \
        | sed -E 's/^(ok|FAIL) +golden ([a-z0-9-]+) on ([a-z0-9]+(-[a-z0-9]+)*).*/\1 \2 \3/' | awk -v leg="$leg" '{ print leg, $0 }' \
        >> "$records/verdicts" || true
}
