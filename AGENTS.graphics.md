# @kama/graphics — what is true in THIS repo

The two generated files carry the general rules: `AGENTS.md` is the language, and `AGENTS.package.md` is the half a
publishable library needs. `kama agents install` writes both, and a re-install rewrites them, so they are **not**
hand-edited. This file is the project-specific third, and it is the one to edit.

## What this is

**A fully featured graphics library on `@kama/gpu`, as easy to start with as Three.js and capable of the state of the
art:** scenes, meshes, materials, lights, cameras, loaders and passes. It names no engine concept, so a tool, an editor,
a product or a game can use it. In the owner's words:
- (2026-11-03) "I can see the light weight graphics library used by just about anything and doesn't need to be game
  engine / simulation or even real time."
- (2026-11-10) "a fully featured and easy to use library for general graphics applications much like how Three.js has
  become that for the web."

**The bar is two at once** (the owner, 2026-11-10): "I DO NOT want us to be limited by any decisions Three.js has made
or anything it can not do. We need to be able to do what Unreal and Unity and Godot can do graphics wise as well. AKA we
need to be able to do the state of the art in graphics."
- Three.js is a reference for how easy the library is to start with: a lit mesh in a few lines, in any browser and
  natively. It is never a reference for what the library can do.
- What it can do is measured against the state of the art, as Unreal, Unity and Godot reach it. Where the two differ,
  the state of the art wins, and the ease of use is kept on top of it.
- **The web is the floor, and native reaches the state of the art** (the owner, 2026-11-11): "web is probably lowest
  common denominator but output doesn't feed the simulation. so graphics fidelity can be better native if needed. or
  even on different machines". A technique the web cannot run yet (hardware ray tracing, mesh shaders, 64-bit atomics,
  bindless) is still in scope natively, and a machine's fidelity is its own. How it is offered is the design pass's
  question.

## Where things stand

**Seeded on 2026-11-03 with `kama seed` on kama 0.9.831. Nothing is built.** What came before any code is settled:

- **kama ruled it a first-party package** on 2026-11-04 (kama KR-309, closing kyoten's KY-9).
- **Its code starts from cosmic-forge's `render`** (kyoten's rendering question 1, 2026-11-07). That is glTF's core
  material, skins and clips, and a headless readback. the-mallow-man's techniques come over one at a time, as a
  measurement asks: shadows first, then instancing near 10⁴ draws.
- **The decided shape** (kyoten's `../kyoten/docs/design/rendering.md` § Decided):
  - three tiers (`@kama/gpu`, this library, an engine's render module);
  - a fixed pass list per view, with render targets first-class;
  - WGSL, with WESL a build-time format for a program's files; the library's own shader functions are typed-node
    functions in kama, emitted once each where a material reaches them (part 3's question, 2026-11-15);
  - materials as node graphs over the standard lit model's slots, with full WGSL as the escape;
  - compute for visuals.
- **The object model** (the design pass's area 1, 2026-11-11, kyoten's rendering.md § Decided):
  - two tiers: a flat core of packed instances, which an engine's render module drives, and a scene graph built on it;
  - assets (geometry, materials, textures, render targets) are shared handles: `copy` shares, the last drop frees,
    and `clone()` makes a separate one;
  - scene nodes are held through `Shared` by the program and the scene, with a `Weak` parent link;
  - typed node kinds (`Mesh`, `Group`, lights, cameras) behind one node contract, each embedding a node part.
- **The names** (area 2, 2026-11-11):
  - Three.js's type names where the concept is the same, and `Renderer` for every backend;
  - `make` takes what defines an object, and every other setting has Three.js's default and is changed afterwards. A
    second common way in is a named ctor (`withSegments`, `fromImage`), and a setting fixed at creation goes in an
    options value;
  - each property is a pair, `x()` and `xMut()`, the second marking its owner changed (both inline at `-O3`);
  - radians with the unit in the label (`fovRad:`), sRGB colors converted to linear, lux and candela, and Y up,
    right-handed, metres.
- **The renderer's core** (area 3, 2026-11-11):
  - clustered forward is the one lighting path, with a depth prepass (normals and motion vectors when an effect asks)
    and 4× MSAA by default. A visibility buffer comes later, natively, and deferred only if a measurement asks;
  - Three.js's mesh materials (`MeshStandardMaterial`, `MeshPhysicalMaterial` and the rest) are typed presets, each a
    node graph over the standard slots. Their settings are values, so a change never compiles a shader. Any slot can be
    replaced by a node expression or WGSL, keeping the rest of the preset. `MeshPhysicalMaterial`'s extras are glTF's
    extensions;
  - pipelines are cached and compiled off the frame, and an object draws a frame late rather than stall one, with
    `renderer.compile(scene:)` to compile ahead. Measured: about 24 ms per lit pipeline on one thread. wgpu-native's
    asynchronous call is unimplemented, so natively the ordinary call runs on worker threads (4.7× on 8 threads);
  - one storage buffer of per-object records, draws sorted by pipeline, material and mesh, and a mesh and material in
    common drawn as one instanced draw automatically;
  - linear HDR in a 16-bit float target, tone mapped at output, AgX by default (Neutral, ACES, Reinhard and none as
    options).
- **Beyond WebGPU** (area 4, 2026-11-11):
  - one API everywhere. Each technique is a ladder of methods, best first, each naming the GPU features it needs. Quality
    presets set them all, a program may set one, a missing feature takes the next method down and never stops the
    program, and every method has a golden image of its own;
  - hardware ray tracing natively by helping land wgpu-native's PR #630, which declares acceleration structures and mesh
    shaders in C. Until it merges, a build of its branch is pinned for the native ray-tracing leg, as a stopgap. The
    library's API sits above acceleration structures, so the web gains the method when browsers ship gpuweb's proposal;
  - virtualized geometry natively first, on wgpu-native v29's 64-bit atomics, and mesh shaders later, when measured;
  - our own temporal upscaler in WGSL everywhere, with DLSS, XeSS and FSR later as optional native packages of their
    own, which need a native handle from wgpu-native;
  - WebGPU is the web's only backend, with no WebGL 2 fallback.

- **The feature map** (area 5, 2026-11-11):
  - [FEATURES.md](FEATURES.md), one row per feature: what three.js and the engines call it, its methods best first with
    the GPU features each needs, its status, the example that first needs it, its test and its budget.
    `tools/check-features.sh` holds every row complete;
  - the order is by example, each a slice in [ROADMAP.md](ROADMAP.md): a lit cube, a level, a product viewer, a
    shooter's level, stereo on Quest 3 natively, an editor viewport, a data visualization, then the state of the art
    as programs ask. The owner: "sounds good so far and may change";
  - each feature's budget is its web code size and its GPU time on each reference machine, set by its first
    measurement. **A budget never limits what is built** (the owner: "I don't want to limit what we build"): a feature
    enters with what it measures, a ratchet fails only when something built gets costlier without a written reason, and
    a method's cost decides whether a preset turns it on, never whether it exists;
  - goldens are rendered on a software GPU in CI (WARP, lavapipe, and SwiftShader once verified) and compared tightly,
    checked perceptually on the reference machines, kept per GPU vendor for a method a software GPU cannot run, and
    changed only by an explicit command whose diff is reviewed;
  - the library holds rendering, its scene graph, render-format loaders (glTF, KTX2, HDR, EXR), clip playback with
    skinning and morphs, text, helpers and controls. Animation state machines, UI, physics, audio and build-time baking
    are elsewhere.

**The design pass is done** (kyoten's KYR-68, 2026-11-11). Next is GFX-1, a lit cube; `@kama/gpu`'s render pipeline
set (GPU-4) is built, and GFX-1's four questions are decided (2026-11-14, kyoten's rendering.md § Decided):
reversed depth, typed nodes with a public node contract, byte-for-byte software goldens, and FLIP on the reference
machines. Its first part's three are decided too (the same day): a `Renderer` gets its GPU both ways, the goldens are
PNGs through `@kama/image` (`../kama-image`, a package of its own, its design pass first), and each leg names its
software GPU while only `tools/update-goldens.sh` writes a golden. `@kama/gpu`'s fallback adapter (GPU-15) is built.
**Part 1 is built** (2026-11-14):
- **the gate and the golden harness** (§ Build): the tests program, `tools/test.sh` on every leg, and the harness held
  to frames made in memory and to its own scene drawn on WARP and SwiftShader;
- **a `Renderer` with no window** that clears a render target and reads it back. Its shape was decided the same day
  (part 1's questions 4 to 6):
  - a camera names the target it draws into, and with none the window;
  - a target's format decides what it holds, the default 8-bit sRGB target what the window would show;
  - a read hands back an `@kama/image` `Image`.

**Part 2 is built** (2026-11-15), its three questions decided that day (kyoten's rendering.md § Decided):
rotation held both ways, as an `Euler` with five safeguards and a `Quat`; `MeshBasicMaterial` with its WGSL by hand until
part 3; every shared object a `Shared<T>` made with `new`. Its question 4 was decided the same day: a misuse the types
cannot refuse is refused and reported, never ending the program, as `@kama/gpu`'s decision 9, built the next session
(SPEC § Misuse).
Then part 3, typed nodes compiled to WGSL and the lit box. Its question, how the library's shader functions reach a
material compiled at run time, was decided on 2026-11-15 (kyoten's rendering.md § Decided): typed-node
functions in kama, a WGSL function as text the escape, and no WESL linker at run time. **Part 3's first part is built**
(2026-11-15, SPEC § Typed nodes and § The compiler):
- typed nodes and typed functions;
- the material compiler, with its lets, varyings and refusals;
- `MeshBasicMaterial` rebuilt on them, part 2's golden matched byte for byte.

**Its second part is built** (2026-11-15, SPEC § Materials and § Typed nodes):
- normals in world space, each mesh's record carrying its normal matrix;
- `MeshStandardMaterial`'s values and `emissiveNode`;
- a material compiled again when its nodes change (`graphVersion()`).

Its third part, the lights, is built, its three questions decided (2026-11-16, kyoten's rendering.md § Decided): the lights
reach a shader as data, a storage buffer of any length, so a light's change compiles nothing; the direct light reads
three.js's DFG table through a texture node; a directional light points at a world-space point, `target()` then and a
`LightAim` since 2026-12-13, which can also point it along its own -Z. In four steps (SPEC § The renderer,
§ Materials, § The scene graph, § Typed nodes, § The compiler and § Tests):
- the DFG table and the texture-sample node, on `@kama/gpu`'s `writeTexture`;
- the lights as scene nodes and their buffer, and, as the owner decided at the step's start, a `LightingModel` contract
  that the compiler writes once inside a loop over the lights;
- three.js r187's physical model on it, lighting `MeshStandardMaterial`, with its three slots;
- the lit goldens, one for each feature the part built, named as FEATURES.md names its test.

**Part 4, the frame, is built** (2026-11-18): the depth prepass, 4x MSAA, the 16-bit float target and AgX. Its three
questions were decided on 2026-11-17 (kyoten's rendering.md § Decided): a ladder of MSAA resolves, the tone-mapped one best;
both AgXs, Blender's the default; exposure on each camera in EV100; and tone mapping, the owner added, on each camera
too. Its steps (SPEC § The renderer and § The camera): the depth prepass; the HDR frame with each camera's exposure;
tone mapping, Blender's AgX by default through a table the renderer makes, and r187's AgX, each with its golden;
natively on Windows the legs compile with `@kama/gpu`'s DXC, as Firefox does (2026-11-18); 4x MSAA resolved by the GPU;
and the anti-aliasing method on the renderer, one list of whole methods as the owner decided (2026-11-18), the
tone-mapped resolve the default.

**Part 5 is built** (2026-11-18 to 2026-11-19): its three questions were decided as revised (kyoten's rendering.md § Decided):
every way a draw takes while its pipeline compiles, the program's choice, the material's general form by default;
presets the game owns; shaders built ahead left to kyoten's question 11. Step 1 (SPEC § The renderer): pipelines
compiled off the frame, `General`, `Skip` and `Wait`, and `compile(scene:, camera:)`. Step 2 (SPEC § The renderer and §
The compiler): a material's general form, culling in the shader, which `General` draws while a mesh's own pipelines
compile. Step 3 (SPEC § The renderer and § The scene graph): `StandIn`, the renderer's stand-in, the library's lit grey
unless a program names its own, drawn by its general form, and a mesh's own way over the renderer's. Step 4 (SPEC §
The renderer): `Quality`, a value the game owns with the library's four presets as starting points, `applyQuality`
handing back the quality in effect, `quality()`, and `supportsAntialiasing(method:)`; the step-down comes with the
first method a device may lack (GFX-19).

**Part 6 is built** (2026-11-19 and 20): its first step's three questions were decided (kyoten's rendering.md § Decided), and step 1
is built (SPEC § The renderer, § The camera and § Reading the window back): `Renderer.make(window:, options:)`, a
renderer in a window requesting its own GPU, a camera's aspect following what it draws into, vsync as a property pair,
and `readWindowPixels()`, a read of the window by Bevy's way. Step 2 is built (SPEC § The example): `examples/cube`, a
lit cube in a window from one source on both legs, its last frame held to its golden on each software GPU, and
`renderer.adapterInfo()`, which says which GPU a renderer draws with. Step 3 is built: the cube on a player's GPU held
to its software golden by FLIP, from `@kama/imagediff` (`../kama-imagediff`), natively against WARP's and in Edge, at
Chrome for Testing's scale, against SwiftShader's, and both golden comparisons are that package's. Step 4 is built
(SPEC § The example and § Tests): the cube's web code as a player gets it (`--define CUBE_PLAYER`) held by a ratchet,
169.1 KB, a golden for each feature GFX-1 built that draws something of its own, and FEATURES.md saying what is built,
14 rows built and 9 partial. Next, kyoten's join draws the hello cube through the library, which closes GFX-1. GFX-20
holds the cube beside the same cube on three.js, 172.8 KB by three.js's own tools against its 189.0 KB, since
2026-12-05, when kyoten's owner retired the 150 KB gauge: three.js is a graphics library, this package's peer, never
an engine's.

**GFX-21, the flat core's engine surface, is built** (kyoten's rendering.md § Decided): its four questions on
2026-11-27, and on 2026-12-02 what holds the instances, a public `FlatRenderScene` that a `Scene` holds one of and each
view names (kyoten's owner, (A)). `@kama/gpu`'s compute (its GPU-5, parts 1 to 3) is built for its scatter. Its first
part is built (SPEC § The flat scene): `FlatRenderScene`, `Instance` and `Cell`, the 192-byte record with the previous
frame's matrix, and the scene graph as its client. Its part 2 is built (SPEC § Views): views as data, each with its
rectangle, order and clear. Its part 3 is built: lights and the environment as data in a flat scene, a `LightInstance`
each light and the flat scene's ambient light and background. kyoten's hello cube draws through it (kyoten's sixty-second
session). Its part 4 is built (SPEC § The flat scene): a frame's changed records scattered by a compute pass, the whole
buffer above the renderer's `scatterShare()`, 0.35, measured natively. Its part 5 is measured: at 10⁴, every instance
moved, a frame takes 12 ms where it took 40, and what is left is the 20,000 draws, GFX-2's batching and `@kama/gpu`'s
render bundles.

**GFX-1 and GFX-21 have left the ROADMAP** (kyoten's owner, 2026-12-05, (A)): what they built is the SPEC, how each part
was decided is kyoten's rendering.md § Decided and the git log, and the cube's row in FEATURES.md is `shipped`. The
level, GFX-2, is NOW, and takes what GFX-21 found and left: the flat scene's binding limit, and the 20,000 draws.
GFX-1 is built depth-first, and every example is a test: a headless readback and a golden image, on web and native. A
feature a program does not use drops out at link time. [SPEC.md](SPEC.md) is what is built so far, and grows with each
part.

## Where the truth is

- **This repository's documents, each to one purpose:** [ROADMAP.md](ROADMAP.md) is the order of work, with
  [ROADMAP_DETAIL.md](ROADMAP_DETAIL.md) its reasoning; [FEATURES.md](FEATURES.md) is every feature and where it stands;
  [SPEC.md](SPEC.md) is what is built.
- **kyoten's decisions on it** are in `../kyoten/docs/design/rendering.md` § Decided and
  `../kyoten/docs/design/architecture.md` § Decided: the graphics library under question 1, its name and scope under
  question 7, and how the libraries grow (2026-11-10).
- **It sits on `@kama/gpu`** (`../kama-gpu`), whose design keeps a renderer out.
- **kyoten builds it, as its first consumer** (kyoten's KYR-9 and KYR-68). kyoten's render module binds kyoten's
  components to it; nothing here knows about them.

## Rules

- **Never edit `../kama` from here.** A compiler or std gap goes in [KAMA_GAPS.md](KAMA_GAPS.md), with a minimal repro
  and the kama version.
- **Name no engine.** Nothing here names kyoten or a game: a tool, an editor and a game use it alike. The library's
  examples are its own, named by the kind of program they stand for.
- **Other products are named only to refer to them** (the owner asked, 2026-11-11, whether naming them is a legal
  issue): the words only, never a logo; never in a name of ours (a package, a type, a tool); nothing that suggests
  affiliation or endorsement, with FEATURES.md's notice saying so; and each name spelled as its owner spells it.
- **No code or text is copied from Unreal or Unity,** whose source is under their own licenses. Code adapted from an
  MIT or Apache project (three.js, Godot, Bevy) keeps its notice.
- **Three.js is a reference for ease of use, not a label and never a limit.** The published description and the README
  describe the library on its own terms, because how close its API sits to Three.js is the design pass's to decide and a
  registry entry cannot be changed.
- **Verify, don't trust.** Compile the snippet, run it, read the emitted C. A doc is not evidence, including this one.
- **Commit on the branch, and push only when the owner asks.**

## Build

    tools/test.sh             # the gate, before every commit: every leg present, each frame held to its golden
    tools/update-goldens.sh   # run on purpose: writes the goldens the legs print, for review in the diff
    tools/update-corpus.sh    # run on purpose: writes the sample models' records, held to glTF-Validator
    tools/check-roadmap.sh    # ROADMAP.md stays the short ordered list, each row's reasoning where it links
    tools/check-features.sh   # FEATURES.md stays complete: statuses, examples, tests and budgets

On Windows, drive kama from msys2 UCRT64 (kama's `docs/platforms/windows.md`), and run the gate from an interactive
shell (`bash -lic`) so the web leg finds emcc and node. Where `kama` is not on the `PATH`, set `KAMA`. The native leg
needs wgpu-native's SDK: `$KAMA_WGPU_DIR`, else `third_party/wgpu/<platform>`, else `@kama/gpu`'s beside this one.

**`@kama/gpu`, `@kama/window`, `@kama/image` and `@kama/imagediff` come from the registry** (gpu and window since their
0.1.0, 2026-12-12), named by their versions in every manifest here, as a consumer names them, and pinned by each
`kama.lock`. To build against a change in a checkout of one, put a `kama.local.json` beside each manifest that needs
it, which never ships and is not locked, `{ "overrides": { "@kama/gpu": { "path": "<the checkout>" } } }`, and run
`kama pkg install` on that manifest; a version of this library that needs the change is published after the version
of the dependency that has it.

**This library's own version runs ahead of the registry when a consumer builds on a change before it is published**
(kyoten's web-and-native.md § Decided, 2026-12-13, the Cargo book's "Working with an unpublished minor version"): the
manifest says the version `CHANGELOG.md`'s `[Unreleased]` is published as, and the consumer names that version and
builds on a checkout through kama's overrides until it is. On 2026-12-13 it said 0.1.1, since kyoten's engine calls
`Renderer::layout`, which 0.1.0 lacks; it says 0.2.0 since `DirectionalLight`'s `target()` gave way to `aim()` the same
day, a break, which kama's caret range admits only in the next minor before 1.0 (the owner's "0.2.0 now"), and kyoten
names `^0.2.0`. 0.2.0 is published (2026-12-28, tagged `v0.2.0`), from the Mac, its gate passed there on kama
0.9.1232 and its tests on 0.9.1331, with CI's Linux and Windows jobs. It says 0.3.0 since a getter hands back a
read-only handle and its `Mut` twin the writable one (2027-01-01, kama's KR-532), a break, and kyoten names `^0.3.0`.

**CI runs the gate** (`.github/workflows/ci.yml`) on GitHub's hosted runners, Linux, Windows and macOS, on `main`'s
newest commit, a newer push cancelling the run before it, and a change to docs alone, but the roadmap and `FEATURES.md`,
running nothing. It builds the kama `.kama-version` pins, and no other, cached by its commit; installs `@kama/gpu`,
`@kama/window` and `@kama/imagediff` from the registry at the versions `kama.lock` records, as a consumer does
(`.siblings` and `tools/siblings.sh` checked out commits of them until they were published, 2026-12-12); fetches
wgpu-native into this package's `third_party/`, and on Windows DXC by `@kama/gpu`'s `tools/fetch-dxc.sh`, from its
repository at the version named, which its package leaves out; and draws natively
on a software adapter, as wgpu's own CI does: Mesa's lavapipe on Linux, WARP on Windows, Metal on macOS's runners. The
pinned browsers are fetched by `tools/fetch-browsers.sh` (kyoten's), the pinned Firefox with a policy against updating
itself, written before its first launch: on macOS's runner a fresh 160.0 downloaded 162.0 during the tests' first
Firefox run and applied it at the cube's launch, relaunching itself, so on every run the cube's first Firefox leg
ended at exit 129 (2026-12-09). A Firefox there that is no longer the pinned version is refused, naming the folder to
remove, since a policy stops a download but undoes no update (kyoten's KYR-13, 2026-12-09: its Windows machine's had
become 161.0.1). Edge and Chrome as installed are left out
(`KAMA_BROWSERS_INSTALLED=0`), since they run on a real GPU, which a hosted runner has none of. The browser legs run on
macOS's runner alone (`KAMA_BROWSER_LEGS`: `0` on Linux's and Windows', each skip printed, `1` on macOS's, which fails
a leg it would skip; kyoten's web-and-native.md § Decided, 2026-12-08, question 14), and only there are the browsers
fetched. On Linux the gate runs under Xvfb, so a window opens and is drawn in, by `@kama/gpu`'s surface on X11 (0.1.4),
as on macOS by its surface on Metal, where the session must not be locked: a window the system shows none of gives no
frames there. Firefox names WARP on Windows alone, its fallback
adapter there; elsewhere it runs on its GPU, held by FLIP as Edge is. Every failure is a FAIL line, a crashed run's and
a refused build's included, and each is an annotation carrying the output after it (`.github/annotate.awk`, kyoten's). A
line is looked for in a log by reading the file itself (`hasLine`), never through a pipe into `grep -q`: that stops at
its first match and cuts the writer off, which `pipefail` read as a failure on macOS's runner once a log outgrew the
pipe. A bump is a commit of its own, made with the gate green on the new compiler, that moves the pin and raises every
manifest's `"kama"` minimum to it (kyoten's web-and-native.md § Decided, 2026-12-08).

**The tests are one program, `tests/`, and every frame in them is held to a golden** (kyoten's rendering.md § Decided,
GFX-1's part 1, question 3): a saved picture of what a test draws, rendered on a software GPU, which draws the same bytes
on every run, and compared byte for byte.
- **Each leg names its software GPU** (tools/legs.sh): `--golden warp` natively on Windows and in Firefox there,
  `--golden swiftshader` in the pinned Chrome for Testing. Edge and an installed Chrome, Firefox off Windows, macOS
  natively and Linux natively name none and compare no golden. Linux's software GPU is Mesa's lavapipe, at whatever
  version the system has, so its bytes may move with the system's update: natively there the cube's last frame is held
  by FLIP to WARP's golden, as a GPU's is (measured 2027-01-01 on Mesa 25.2.8: a mean of 0.0023 on lavapipe and 0.00096
  on an RTX 4090, under the limit of 0.005, and no pixel above 0.1). On macOS too, in a window at a scale of 1, the size
  of WARP's golden (a mean of 0.0001 on an Apple M4, the same day; a screen at a scale of 2 draws twice that size, and
  its golden is still to be chosen). The adapter is held to what it can say: its kind is CPU, and SwiftShader's
  architecture names it.
- **Every browser runs under `kama run`, started as `tools/browsers.mjs` says** (decided with the owner on 2026-11-14,
  kyoten's rendering.md § Decided). The pinned Chrome for Testing alone takes flags, on its own command line:
  `--enable-unsafe-webgpu` and `--enable-unsafe-swiftshader`, which offer WebGPU SwiftShader,
  `--disable-features=NetworkServiceSandbox`, without which an unzipped Chrome for Testing loads no page, and
  `--scale 1.5`. Edge runs as a player's does, on its real GPU: the web's hardware leg. The flags never go in the tests'
  `kama.json`, whose `chromiumArgs` would reach Edge too. The DevTools driver, `tools/webtest.mjs`, is retired. The
  gate fails a pinned Chrome for Testing that ran naming no software GPU. Built the same night: 32 cases in Chrome for
  Testing under `kama run`, both SwiftShader goldens matched. **Mutations: 5 of 6 caught** by the gate: either
  SwiftShader flag dropped, the network sandbox flag dropped, Chrome for Testing read as an installed Chrome, and it
  naming no golden. The sixth, Edge given Chrome for Testing's flags, passes here, since Edge's leg never asks for a
  fallback adapter; `@kama/gpu`'s gate catches it in the same `tools/browsers.mjs`, which this one copies unchanged.
- **Every leg runs a debug build and a release build,** natively and in every browser (kyoten's rendering.md § Decided,
  2026-11-17, the owner's "(A) Debug + release"): a wasm release runs Closure over the page's JS since kama 0.9.966
  (KR-289), and a game ships that build. Each run says its build first (`build: debug` or `build: release`), the gate
  fails a leg whose program says another, and the release page's JS is held to Closure (it names no `UTF8ToString`).
  The JS it runs over is `@kama/gpu`'s and `@kama/window`'s, whose gates hold its names. Red first on 0.9.966: no
  release web build linked until `@kama/gpu`'s glue stopped naming `GPUTextureUsage` (its AGENTS.gpu.md item 15).
  Every golden is held in both builds: 240 cases natively, in Firefox and in Chrome for Testing, 235 in Edge, each debug
  and release. **Mutations: 4 of 4 caught** (kyoten's `.scratch/s32/graphics-mutations/`): the release page built in
  debug, `kama run`'s release runs in debug, Closure turned off in the tests' manifest, and the program saying `debug`
  in a release build.
- **A browser run may take 300 s beside what its build just took** (`tools/legs.sh`' `runBound`): `kama run` builds the
  page again before it opens the browser, and kama compiles a debug web build's 197 files one after another and keeps
  none (kyoten's KY-102), 250 s on the Linux box once `@kama/image` brought Basis Universal's transcoder, near all of the
  300 s that both had. The browser's own 300 s is unchanged, and what the build takes is measured, not guessed.
- **A golden is `tests/assets/goldens/<test>/<gpu>.png`,** read through std::asset, preloaded beside the page on the
  web, and left out of the published package.
- **`examples/cube`'s golden is one per architecture** (decided by kyoten's owner on 2026-12-08, its sixty-seventh
  session, question 4: "4 A"). On macOS's arm64 runner, SwiftShader drew one texel of the lit cube a step from the
  golden written on x86-64, (446, 332) as 102 49 15 where the golden says 102 49 14, while every test's golden matched:
  SwiftShader compiles shaders for the CPU it runs on. So off x86-64 the cube's legs name its golden for the machine's
  architecture, `swiftshader-arm64.png` beside `swiftshader.png` (`tools/legs.sh`' `cubeGolden`, arm64 for Linux's
  aarch64 too, any other as `uname -m` names it), every comparison staying exact, as Chromium's and Skia's pixel tests
  keep a baseline per configuration. The tests' goldens stay one per GPU, and FLIP's reference is the GPU's own, its
  tolerance wider than a step. The Mac wrote `swiftshader-arm64.png` with `tools/update-goldens.sh`, whose records keep
  a golden's name whole (`collect`, now in `tools/legs.sh`), on 2026-12-09: x86-64's golden but for that one texel.
  Held by 13 crafted cases (the golden each leg names on x86-64, arm64 and another architecture, and
  `collect`'s records), red first on the committed `tools/legs.sh` (11 of them, the other two guards), and natively on
  WARP by `--golden swiftshader-arm64` refused on its adapter, `--golden warp-arm64` looked for as
  `goldens/warp-arm64.png` and its frame printed as that golden's, and six names refused (`warp-`, `warp-ARM64`,
  `warp-arm64-2`, `warpy`, `arm64`, `-arm64`). 8 of the 9 native ones were red on the committed cube, which refused
  every name but a GPU's own. Mutations: 13 of 13 caught, in `tools/legs.sh` the architecture dropped, a leg naming no
  GPU named for its architecture, aarch64 not read as arm64, x86-64 named, another architecture not, and `collect`
  cutting a golden's name at its dash; in the cube an empty architecture, an upper-case one, digits refused, a dash
  taken in one, the name before the dash not held to a GPU, the adapter held to the whole name, and a GPU's bare name
  alone known. The gate's cube legs taking `cubeGolden`'s name is equivalent on x86-64, where it is the GPU's own, and
  held by macOS's runner, where the plain golden fails by a texel.
- **The tests never write a golden.** A frame that differs, or has none, fails and is printed as one line,
  `golden-png <test> <gpu> <base64 PNG>`, at `@kama/image`'s `archival()`. `tools/update-goldens.sh` runs the legs that
  name a GPU, writes those lines, and refuses when the legs of one GPU disagree (`tools/goldens-agree.sh`, held by the
  gate on crafted records). Review the images in the diff, then run the gate.
- **The gate holds every leg that names a GPU to comparing and matching every golden there is for it,** from the run's
  last word, `goldens: <n> declared, <n> matched, on <gpu>`, so no leg passes by skipping one.
