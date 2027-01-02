# @kama/graphics — the specification

What this library **is**, written after each piece lands. Never speculative: what is described here exists and is
tested. What comes next is [ROADMAP.md](ROADMAP.md), every feature it will have is [FEATURES.md](FEATURES.md), the
decided design and the library's departures from kama's are [AGENTS.graphics.md](AGENTS.graphics.md), and its history
is the git log and [CHANGELOG.md](CHANGELOG.md).

**Where it stands** (0.3.0, kama 0.9.1523): GFX-1's six parts, GFX-21's first three, the flat scene, views, and lights
and the environment as data, GFX-24 to GFX-26, and GFX-2's loader and its textures: a glTF model drawn, its PNG, JPEG
and KTX2 images decoded off the frame (§ Textures, § Loaders). A `Renderer` draws a scene of boxes, a program's own
geometry or a glTF model's through a perspective camera into a window or a render target, with reversed depth, and reads
either back as an `@kama/image` `Image`: natively on wgpu-native v29.0.1.1, into a window on Windows and into a render
target on Linux and macOS, which have no surface until `@kama/window` answers their handles; and on the web, in headless
Edge, Chrome for Testing and Firefox. `examples/cube`, a lit cube spun in a window, draws from one source on both legs,
its last frame held to its golden on each software GPU byte for byte, and on the GPU natively and in Edge by FLIP. Its
web code as a player gets it is held by a ratchet (`examples/cube/web-size.json`). A box is lit by directional and
ambient lights through three.js r188's physical model (`MeshStandardMaterial`), or drawn unlit (`MeshBasicMaterial`). A
material's shader is typed nodes compiled to WGSL at run time. A misuse the types cannot refuse is refused and reported,
never ending the program. Every frame in the tests is held to its software GPU's golden.

## Using it

A program sets `"webgpu": true` in its own `kama.json` (kama reads that key from the root manifest only) and names
`@kama/graphics` by its version, with `@kama/window`, `@kama/gpu` and `@kama/image` beside it when it names their types
itself, each by its version too. Natively kama finds wgpu-native's SDK at `$KAMA_WGPU_DIR` (`@kama/gpu`'s README says
which). Everything is `import { graphics::… }`.

```kama
Window window = …;   // @kama/window's, opened by the program, natively or on the page's canvas
Renderer renderer = Renderer.make(window: window, options: RendererOptions.defaults());

Shared<Scene> scene = new Scene.make();
Shared<BoxGeometry> geometry = new BoxGeometry.make(width: 1.0, height: 1.0, depth: 1.0);
Shared<MeshBasicMaterial> material = new MeshBasicMaterial.make();
material.colorMut() = Color.fromHex(hex: 0x00ff00);
Shared<Mesh> cube = new Mesh.make(geometry: geometry, material: material);
scene.add(object: cube);

Shared<PerspectiveCamera> camera = new PerspectiveCamera.make(fovRad: radians(deg: 75.0), near: 0.1, far: 1000.0);
camera.positionMut().z = 5.0;   // it names no target, so it draws into the window, taking its aspect

// each frame:
window.pump();
cube.rotationMut().x += 0.01;
cube.rotationMut().y += 0.01;
renderer.render(scene: scene, camera: camera);   // draws nothing until the renderer's GPU has answered
```

A program with a device of its own hands it over instead, `Renderer.withDevice(device: copy device, queue: copy queue)`,
and a camera names a render target, `camera.targetMut() = Optional::Some(value: shot)`, read back with
`renderer.readRenderTargetPixels(target: shot)`, a `PixelRead` polled each frame until it answers `Pending`,
`Ready(image:)` or `Failed(error:)`.

**Every object the library shares is a `Shared<T>` made with `new`** (kyoten's rendering.md § Decided, GFX-1's part 2,
question 3): nodes, geometries, materials and render targets. Handing one on keeps a reference, so one material serves
many meshes, and the last drop frees it. Colours, vectors, `Euler` and render info are plain values, and a `Renderer` is
a resource the program owns.

**A getter reads, and its `Mut` twin writes.** `x()` hands back a read-only handle, `Shared<const T>`, and `xMut()` the
writable one: `mesh.material()` is read, `mesh.materialMut()` written through or replaced. kama holds it: nothing makes
a read-only handle writable, so a program that writes takes the twin, from an object it holds writable itself. A
function that only reads takes a `Shared<const T>`, which either gives. **Take a twin's handle once, and keep it.** A
twin that hands out the place itself, as `mapMut()`, `geometryMut()` and `materialMut()` do, marks its owner changed at
each call, since the program may replace what is there, and for a material's map that compiles its nodes again. Writing
through a handle kept marks what it is written to alone: a map's `offsetMut()` moved each frame compiles nothing.

## Colour

- **`Color` is written in sRGB and held linear** (kyoten's rendering.md § Decided, area 2, item 4), by three.js's sRGB
  curve. `Color.fromHex(hex: 0x336699)` takes `0xRRGGBB`. `Color.make(r:, g:, b:)` takes sRGB numbers, 0 to 1 for a
  displayable colour and beyond for a brighter one. `Color.fromLinear(r:, g:, b:)` takes numbers already linear, as
  three.js's `setRGB(r, g, b, LinearSRGBColorSpace)`: what glTF gives a material's factors in.
- `hex()` reads it back as sRGB, each channel rounded and held to 0 to 255. Every 8-bit value written reads back
  unchanged.
- `linearR()`, `linearG()` and `linearB()` are the linear working space a shader computes in. Black is exactly 0 and white
  exactly 1.
- It is a `type value`: assigning it copies it.

## The renderer

- **A renderer gets its GPU both ways** (part 1's question 1):
  - **`Renderer.withDevice(device:, queue:)` takes a device the program already has.** Each is a handle of its own, so
    a program passes `copy device` to keep its own, and several renderers share one device. It has no window: a camera
    names a target.
  - **`Renderer.make(window:, options:)` draws into `window` and requests its own GPU** (kyoten's rendering.md §
    Decided, GFX-1's part 6, step 1): it makes a surface on the window, which holds it, and asks for an adapter that
    can present to it. `RendererOptions`, a `type value` made by `defaults()`, holds the request alone: `power`
    (`PowerPreference::HighPerformance`), `forceFallbackAdapter` (false) and `device`, `@kama/gpu`'s `DeviceOptions`.
    Every drawing setting is a property pair on the renderer. **Each render polls the request,** then reads what the
    window's surface offers the adapter and asks for the device, and once the device answers makes what it draws with;
    until then a render draws nothing and reports nothing, where three.js r187's `render()` throws before `init()`. A
    request that fails is reported once, at a render (§ Misuse), and the renderer then draws nothing for good. Nothing
    else drives the request: `clear` does nothing before the GPU answers, a target's read fails, and a compile waits
    for the render that finds the GPU (below). `info()` shows when it has: a render's `calls`.
- **`adapterInfo()` says which GPU it draws with** (kyoten's rendering.md § Decided, GFX-1's part 6, step 2's question):
  an `Optional<AdapterInfo>`, `@kama/gpu`'s type (vendor, architecture, device, description, backend and kind), read
  from its device's `adapterInfo()`. It is `None` until the renderer's GPU has answered: a renderer made with a window
  says it once a render has found its device, and never when the device was refused; one made `withDevice` says its
  device's at once. A program held to a software GPU, as `examples/cube` under `--golden` is, checks it before trusting
  a frame, as Bevy's `RenderAdapterInfo` and Godot's `get_video_adapter_*` let a program.
- **`textureOptions()` says which compressed textures its GPU takes** (kyoten's rendering.md § Decided, 2026-12-27): an
  `Optional<TextureOptions>`, `@kama/image`'s, BC, ETC2 and ASTC, as a KTX2's request takes them, `None` until the
  renderer's GPU has answered. A renderer made with a window asks its device for each of the three its adapter has
  beside what the program's `DeviceOptions` ask, as WebGPU gives every adapter BC, or both ETC2 and ASTC; one made
  `withDevice` takes those the program's device was given.
- **`gpuState()` says where its GPU is** (kyoten's rendering.md § Decided, 2026-12-03, the drawing part): a
  `GpuState`, `Waiting` while a renderer made with a window has asked and nothing has answered, `Ready` once it has a
  device, as one made `withDevice` has at once, and `Refused` once the request failed, which is reported once (§ Misuse)
  and after which it draws nothing for good. An engine reads it to end a run that would draw nothing, as Bevy's
  "Unable to find a GPU!" ends one and three.js r187's `init()` rejects; a render moves it from `Waiting`.
- **A camera naming no target draws into the window** (part 1's question 4; part 6, step 1). At each such render:
  - **the window's surface is configured** at the window's `framebufferSize()`, as of the program's last `pump()`, and
    the present mode in effect, and again whenever either differs from what it was configured with, or an acquire says
    the surface is out of date or lost, as Bevy and Godot resize, where three.js waits for the program's `setSize`. Its
    format is the first the surface offers with an 8-bit sRGB view, RGBA or BGRA, drawn through that view, as Bevy
    takes one, so the output pass writes the window as it writes an 8-bit target. The window is opaque where the surface
    offers it, and its frames are render attachments alone. A frame the surface calls suboptimal is drawn: Vulkan says
    so of a frame whose size is not its window's client area's, and configuring again would do so every frame;
  - **a window of no area (minimised) or a closed one draws nothing and reports nothing;**
  - **the frame is acquired only when the output pass will write it,** so the window is never shown a frame nothing was
    written into: while the output pass compiles, the window keeps the frame it showed last;
  - **the frame is drawn as a target is,** with the window's own scene, samples and depth, a target's textures without
    its colour, made at the frame's size and again at a new one, and presented. The frame's size is the window's in
    device pixels: natively the size configured, and on the web the canvas's own, which the window sets;
  - **a camera with no aspect of its own takes the frame's** (§ The camera).
- **Vsync is a property pair, `presentMode()` and `presentModeMut()`, `@kama/gpu`'s `PresentMode`, `Fifo` by default**
  (kyoten's rendering.md § Decided, GFX-1's part 6, step 1's question 2), every peer's default. A change takes effect at
  the next render into the window, which configures the surface again, and compiles nothing.
  `supportsPresentMode(mode:)` answers from what the surface offers the adapter, once it has answered; before then, and
  on a renderer with no window, `Fifo` alone, which every surface offers. On the web it is `Fifo` alone: a WebGPU
  canvas has no present mode, and the browser paces its frames. A mode the surface does not offer is reported once, at
  a render, and the window presents with `Fifo`; `presentMode()` still says what was set, as `antialiasing()` does.
- **The clear colour is a property pair,** `clearColor()` and `clearColorMut()`, black by default. Its alpha is
  `clearAlpha()` and `clearAlphaMut()`, 1 by default (three.js's defaults). The alpha is never sRGB-encoded: 0.4 is 102.
- **`clear(target:)` fills a target with the clear colour.** On the default target it reads back as written: a target
  cleared to `#336699` reads `0x33 0x66 0x99`. A 16-bit float target holds it linear, as it is: no camera, so no
  exposure.
- **`render(scene:, camera:)` draws the scene as the camera sees it into the target the camera names** (part 1's
  question 4; part 2), as one view of the scene's flat scene (§ Views), which `renderViews(views:)` draws in the same
  passes:
  - the scene's walk makes the world matrices that changed and writes its meshes' records and its lights' slots (§ The
    scene graph);
  - **a depth prepass draws every mesh into depth first** (kyoten's rendering.md § Decided, area 3 and GFX-1's part 4):
    the depth is cleared to 0, since depth is reversed (near is 1, far is 0, GFX-1's question 1), and each mesh keeps its
    nearest depth, the greater. Each material's pipeline has a depth-only twin, its own vertex stage with no fragment
    stage, culling the same faces;
  - **then the shaded pass draws the scene in linear HDR, into a 16-bit float texture** (area 3; part 4): cleared to the
    clear colour, linear and scaled by the camera's exposure as every material's light is (§ The camera), its alpha as
    set, and each mesh shaded where its depth is what the prepass kept, the depth tested Equal and read only, so each
    texel is shaded once, as Godot's Forward+. A 16-bit float target is that texture; an 8-bit target has one of its
    own, made beside its colour.
  - **Both passes draw at the samples a texel of the renderer's anti-aliasing method** (area 3; part 4's question 1; the
    owner's (A) of 2026-11-18, one list of whole methods on the renderer): every pipeline, the scene and the depth.
    `antialiasing()` and `antialiasingMut()` are a property pair, an `Antialiasing`, which is `@nonExhaustive`, so a
    program's `match` on it has a `case _:`:
    - **`Antialiasing::Msaa4ToneMapped`, the default:** 4 samples a texel, the one count above 1 WebGPU guarantees on
      every device, resolved by the tone-mapped resolve, the ladder's best rung. The shaded pass keeps its samples, and a
      pass of its own, one full-screen triangle reading them as a `texture_multisampled_2d<f32>`, writes the scene's
      texture: each sample's colour, at most the largest half float (65504), over 1 + its brightest channel, the four
      averaged, then the mean over 1 − its brightest channel, each brightest channel taken at 0 or above; alpha averaged
      plainly (Lottes' reversible weight, as Filament's `customResolve`). The scene stays linear, and a highlight's edge
      keeps its coverage after tone mapping: a texel one sample of four on a box of (20, 4, 1) over a dark clear holds a
      red of 0.38, where the GPU's resolve holds 5.04, which a curve shows nearly as bright as the box itself, so one
      sample of four reads as most of the edge (kyoten's rendering.md § Decided, part 4's question 1, measures it under
      r187's AgX: 242, 250 and 254 of 255 for 1, 2 and 3 samples, the tone-mapped resolve 162, 202 and 231). A sample
      stored as infinity resolves as 65504, never NaN, and a negative clear colour is weighed by 1 and given back as it
      was;
    - **`Antialiasing::Msaa4`:** 4 samples a texel, resolved by the GPU as the shaded pass ends, averaging the linear
      scene into the scene's texture; the samples are not kept. So an edge's texel holds the coverage of k of its 4
      samples, and an 8-bit target encodes it after the resolve: white on black reads 137, 188 or 225 where 1, 2 or 3
      samples are covered. It costs a tiled GPU least;
    - **`Antialiasing::None`:** one sample a texel, the shaded pass drawing the scene's texture itself.

    A change takes effect at the next render: its pipelines are made at the method's count, and kept per count, so a
    method set back compiles nothing; a target's multisampled scene and depth are made again at it (§ Render targets).
    The resolve pass is the frame's, as the output pass is, so `info()` does not count it. Every method is core WebGPU,
    so none falls back yet; later methods join the list, each naming the GPU features it needs: 8x natively where the
    adapter has it, TAA, SMAA and FXAA. A quality sets the method with every other technique, and steps down where the
    device lacks one (below). The clip position is `@invariant` (§ The compiler), so both passes compute it bit for bit: naga and
    Tint write it as HLSL's `precise` and SPIR-V's `Invariant`, and a prepass and a shaded pass shade exactly the texels
    one pass does on every leg (kyoten's part 4 check 1);
  - what shares a geometry and a material is one draw in each pass (§ The flat scene), of its geometry's triangles, with
    back faces not drawn (three.js's `FrontSide`), its vertex shader reading its world matrix, moved by its cell's
    offset from the camera's (§ The flat scene), and its normal matrix from the scene's records by its number in the
    list of what the view shows, which each view writes into a buffer of its own, and each vertex's position and normal
    from the geometry's buffers;
  - a mirrored mesh, whose world matrix's 3x3 has a negative determinant (its record's mirrored flag, found when the
    matrix is written), is drawn with its winding flipped, as three.js r187 flips it (`WebGPUPipelineUtils.js`), so its
    front faces stay its front. Its pipelines are its material's other ones;
  - **then, into an 8-bit target, the output pass:** one full-screen triangle reading the scene's texture at each texel
    and writing it through the camera's tone mapping (§ The camera), Blender's AgX by default, with its table bound beside
    the scene when the curve reads it. The target's format clamps each channel to 0 to 1
    and encodes sRGB as it stores, so the pass writes linear light, its alpha the scene's. A 16-bit float target holds
    the scene itself, so it has no output pass;
  - sorting draws, and drawing a geometry and material in common as one instanced draw, come with automatic instancing
    (GFX-2).
- **A quality sets every technique at once** (kyoten's rendering.md § Decided, GFX-1's part 5, question 2, and step 4's
  three questions, the owner's (A) of 2026-11-19). `Quality` is a `type value` with one public field per technique, its
  whole setting: today one, `antialiasing`. Two qualities are equal when every setting is (`@generate(Equatable)`).
  - `Quality.of(antialiasing:)` builds one from nothing. It gains a parameter with each technique, so a program building
    one that way states every technique.
  - `Quality.make(preset:)` is one of the library's four, `QualityPreset::Low`, `Medium`, `High` or `Ultra`, which is
    `@nonExhaustive`: `Low` takes `Antialiasing::Msaa4`, the rest `Msaa4ToneMapped`, and none turns anti-aliasing off.
    Their contents are provisional until measured (`@kama/gpu`'s timestamp queries; a tiled GPU at GFX-5). They are
    starting points: a game changes any field of one, or builds its own, and names as many as it likes.
  - **`renderer.applyQuality(quality:)` writes every technique and hands back the quality in effect,** which a program
    compares with what it asked for. A change takes effect at the next render, as each technique's own pair's does.
    Nothing is printed: a weaker device stepping down is no misuse.
  - **`renderer.quality()` is the quality in effect,** made from the settings at each call, so a technique set directly,
    as by `antialiasingMut()`, reads back there too. Each technique's own getter says what was set: the two are the
    same until a method a device may lack exists.
  - **`renderer.supportsAntialiasing(method:)` says whether the device can draw with a method,** by the rule
    `applyQuality` steps down by. Each technique gets a query of its own as it arrives, named for it, since kama has no
    overloading. Every method today is core WebGPU, so it answers true for each, and nothing steps down yet. The first
    method a device may lack, 8x MSAA natively (GFX-19, on `@kama/gpu`'s GPU-17), brings the step-down: `applyQuality`
    then takes the next method down where the device lacks one, the quality it hands back shows it, and the query says
    why. The raw features stay `@kama/gpu`'s `device.features()`.
- **Every pipeline is compiled off the frame** (kyoten's rendering.md § Decided, GFX-1's part 5, question 1, the
  owner's (A) of 2026-11-18): asked for with `@kama/gpu`'s `createRenderPipelineAsync`, which the browser compiles on
  the web and `@kama/gpu`'s own threads natively. Every request is polled once, at the start of each render, of
  `compile(scene:, camera:)` and of `takeErrors()`, and never while a render gathers its draws, so a render never uses a
  pipeline it asked for itself, even natively, where `@kama/gpu`'s threads may answer before a later draw sharing it.
  What a render draws does not hang on a race. What a draw does while its pipelines compile is the program's,
  `whileCompiling()` and `whileCompilingMut()`, a property pair, a `WhileCompiling`, which is `@nonExhaustive`. It is
  every draw's, unless a mesh names its own (§ The scene graph; kyoten's rendering.md § Decided, GFX-1's part 5, step
  3's question 1):
  - **`WhileCompiling::General`, the default:** the material's general form (§ The compiler), the same pixels drawn more
    slowly, once it is compiled; where none is ready, or the device refused it, the draw is skipped. Its two pipelines
    cull nothing, since the shader culls, so one serves mirrored meshes and others. A draw that misses asks for it, and
    so does `compile(scene:, camera:)`, so a variant new at run time, such as a mirrored copy, finds it ready. A general
    form is drawn only at the samples a texel it was compiled at;
  - **`WhileCompiling::StandIn`:** the renderer's stand-in, as Unreal's default material (step 3's question 2):
    `standIn()` and `standInMut()`, a property pair, a `Shared<Material>`. By default it is the library's lit grey, a
    `MeshStandardMaterial` of #808080, roughness 1 and metalness 0, lit by the scene so a shape still reads; a
    program names its own, and a change takes effect at the next render. It is drawn by its general form with the
    mesh's geometry and record, so one pair of pipelines serves every mesh of one vertex layout (§ Geometry), mirrored
    or not: it is compiled for each layout it draws, as any material is. A draw that misses asks
    for it, and so does `compile(scene:, camera:)` where any mesh's way is `StandIn`; until it is ready, or where the
    device refused it, the draw is skipped. A material refused outright is not drawn by the stand-in: it is not
    compiling, and never draws;
  - **`WhileCompiling::Skip`:** nothing until the mesh's own pipelines are ready, as Bevy and Unreal's default;
  - **`WhileCompiling::Wait`:** the pipelines compiled during the render that needs them, as three.js r187's, a hitch
    the program chose, for a tool, a test or a cutscene. On the web the page does not freeze, but the browser's GPU
    process waits at the submit.

  The frame's own passes take the renderer's way, never a mesh's: while the tone-mapped resolve compiles, the GPU
  resolves, the ladder's next rung, and while the output pass compiles it is left out, the target left as it was and
  the window showing its last frame; under `Wait` they are made during the render. A refused pipeline of the
  renderer's own is handled alike, and reported (§ Misuse).
- **`compile(scene:, camera:)` asks for every pipeline a scene needs, off the frame,** as three.js's `compileAsync` and
  Unreal's precaching: each mesh's two at the anti-aliasing method's samples a texel, and, where its way (its own, else
  the renderer's) is `General`, its material's general form's two, so a mesh added later as another variant draws by
  it; the stand-in's general form's two, once, where any mesh's way is `StandIn`; the tone-mapped resolve's when
  the method takes it; and the output pass's for the camera's tone mapping when its target is 8-bit, or, for a camera
  drawing into the window, at the window's format, with the window read's pass onto the window (§ Reading the window
  back). It places the scene as a render does. It hands back a `CompileRequest`, polled to a `CompileStatus`: `Pending` while any pipeline it asked
  for compiles, `Ready` once each has answered, made or refused. A render then draws everything with no miss, while
  nothing new joins the scene and the method and the camera's tone mapping stay as they were, but a mesh one of whose
  images is still on its way (§ Textures), which it does not wait for. A loading screen polls
  it, and so does a test before it renders. Dropping it while it is pending is safe: the renderer keeps what it asked
  for. **A compile asked before a renderer made with a window has its GPU is asked for by the first render that finds
  the GPU,** and is `Pending` until then, so a loading screen that renders while it polls is ready with no miss. On a
  renderer whose GPU never came it is `Ready` at once, having asked for nothing.
- **`info()` says what the last render did,** as three.js's `renderer.info`: `render`, its number, one more at each
  render, 0 while the GPU has not answered, which a frame's GPU times are matched by (below); `calls` and `triangles`, every draw of the
  scene's instances the GPU was asked for, both passes' (as three.js counts a shadow pass's draws): the instances of one
  geometry and material in view are two calls, however many there are, and `triangles`, an `int64`, counts each one's;
  `objects` (the meshes and instances the scene holds a record for), `matrices` (the world matrices its walk made: 0
  when nothing in the scene changed), `records` (the records it uploaded: 0 when nothing moved, every record when the
  buffer was written whole, § The flat scene), `scattered` (of those, the records its compute pass placed: 0 when the
  buffer was written whole), `lights` (the directional lights it wrote: 0 when none changed) and `culled` (the
  instances its views left out as out of view, § Views, each view's counted; an instance that is skipped is counted
  as skipped, never as culled). The output pass is the frame's, not the scene's, so it is not counted. Then what its pipelines
  compiling cost it: `misses`, what it drew other than as asked, each mesh skipped, drawn by its material's general
  form or drawn by the stand-in, each skipped while an image its material samples is on its way (§ Textures), and each
  frame pass not run as asked, 0 when the render is the one asked for, which a loading screen or a test waits for; `skipped`, the meshes skipped; `general`, the meshes drawn by their material's
  general form; `standIn`, the meshes drawn by the stand-in; and `waited`, the pipelines it compiled itself under
  `Wait`, each a hitch. A refused material is no miss, since it
  never draws, so a program waiting for none is never held by one.
- **`memory()` says what the renderer holds on the GPU now,** a `MemoryInfo` (`src/memory.kama`), as three.js r187's
  `info.memory`: a count of each kind and its bytes under r187's names, `attributes` and `attributesSize`,
  `indexAttributes`, `storageAttributes`, `uniformBuffers`, `textures`, `readbackBuffers` and `programs`; `geometries`
  and `renderTargets`, a count each, their bytes in the kinds above, the window's textures a render target; and `total`,
  every size's sum. It is the same after a hundred renders of an unchanged scene, so a count that grows is a leak, and
  the difference of two is what a load took: sizes are signed, `int64`.
  - It is counted by the library from what it asks the GPU for, so it is the same on the web, where a browser says
    nothing of its memory, and natively. A size is what was asked for: each mip level at its own size, each sample of a
    multisampled texture, each compressed block, where r187 takes 1.333 of the first level for mip levels and one byte
    for a compressed texture. What a driver adds is not in it, nor are the window's own frames.
  - Each buffer and texture is counted from when it is made to when its holder lets it go: a geometry's with the
    geometry, a material's settings with the material, a texture's with its source, a target's with the target, a read's
    with the `PixelRead`. The driver may keep one a little longer, while a frame in flight or a bind group uses it. A
    program is a shader module's WGSL, in UTF-8 bytes, held while a pipeline made from it is; one the device refuses is
    let go as its refusal is found.
  - What two renderers of one device both draw is uploaded once, and counted by the one that uploaded it.
  - r187's `indirectStorageAttributes` joins when the library makes one.
- **`gpuTimes()` says what a frame cost the GPU, pass by pass** (`src/gpu_times.kama`; kyoten's rendering.md § Decided,
  2026-12-31, the owner's two answers), once `trackTimestampMut()` is set, three.js's `trackTimestamp`, off by default
  and set at any time. It is an `Optional<GpuTimes>`: the newest frame the GPU has finished, none until one has, some
  frames behind `info()`, how many nobody promises. It waits for nothing and takes nothing away, so any number of
  readers see it; a frame is skipped where a newer one finished before the read.
  - **`render()` is that frame's number,** `info()`'s `render`, so a time is matched to the counts of its own frame.
  - **`passes()` is each of its passes in the order they ran,** a `GpuPassTime` each: `pass`, a `GpuPass`; `view`, the
    view's place in the list handed to `renderViews`, 0 for `render(scene:, camera:)`'s one, and -1 for a pass that is
    no one view's; and `nanos`, its nanoseconds. The passes are `Scatter`, a flat scene's changed records placed; a
    view's `Depth`, `Scene`, `Resolve` under the tone-mapped resolve, and `Output`; `Window`, the window filled where no
    view drew; and `WindowRead`, a window read's pass onto the window. A `match` on it has a `case _:`, since later
    passes join. `clear(target:)` is no render, and is not timed.
  - **`nanos()` is the frame's,** from its first pass's beginning to its last one's end, never the passes' sum, which
    passes that overlap would count twice.
  - **A time is what the GPU wrote,** and WebGPU promises little of one: a pass that ends before it began took 0; one
    that wrote no time took 0 and is no part of the frame's. In a player's Chrome each is rounded to 100
    microseconds, so a shorter pass is read there over many frames (`--enable-unsafe-webgpu`, which the pinned Chrome for
    Testing runs with, lifts that); and natively on Vulkan wgpu before 31 can read a pass as almost no time, so a
    measurement takes the middle of many frames, never one alone or the least. A GPU with little to do lowers its
    clock, so a frame held to a display's rate reads longer than the same one drawn flat out: a page is timed over a few
    hundred frames, where 40 can read a light scene at several times what it takes natively.
  - **It costs what it uses:** nothing while it is off, no query and no buffer. On, two queries a pass, in sets of 64
    made as a frame first needs them, and a buffer for each frame on its way, used again, in `memory()`'s
    `readbackBuffers`. Turned off there is no time to read at once, all of it is let go, and a frame on its way never
    comes back. No pixel changes.
  - **`supportsTimestamp()` says whether its device can,** false until its GPU has answered: a renderer that asks for
    its own GPU asks for timestamps wherever its adapter has them, and one made `withDevice` has them where its device
    was given `Feature::TimestampQuery`. Turned on where it cannot, that is reported once (§ Misuse).
  - **Natively a Mac has none:** `@kama/gpu` 0.1.2 offers no timestamps there, since wgpu reads them before the GPU has
    written them (its #11237; `@kama/gpu`'s GPU-22 offers them again). Chrome on a Mac has them and they are right.
    Firefox's WebGPU is wgpu's too, so on a Mac it offers them and a pass can take 0 or a wrong time.
- **A renderer makes three.js r187's DFG table once** (part 3's third part, question 2): `dfgTable()`, 16 x 16 texels of
  two half floats, a surface's specular scale and bias, written as they are into an RG16Float texture and read through a
  linear sampler that clamps to the edge, as r187's. Each frame binds them in group 0 (§ The compiler). The table is
  three.js's data, under its MIT notice (THIRD-PARTY-NOTICES.md).
- **The scene's lights reach every material as data, in group 0** (kyoten's rendering.md § Decided, part 3's third part,
  question 1). Each render writes into the frame block the ambient lights' sum and the number of directional lights, and
  binds the scene's directional lights' buffer (§ The scene graph). Adding, removing, moving, aiming, recolouring or
  dimming a light compiles nothing, and no number of lights is too many.
- **Each render writes the camera's position in world space into the frame block too,** its parents' moves included,
  which a physical model's view direction reads (`cameraPosition()`, § Typed nodes). Moving the camera compiles nothing.
- **And the camera's cell and the scene's cell size** (§ The flat scene): a view's own cell (§ Views), and for a camera
  the origin's, so a world with no cells draws as before, byte for byte.

## Misuse

**A misuse the types cannot refuse is refused and reported, and never ends the program** (kyoten's rendering.md §
Decided, GFX-1's part 2, question 4), as `@kama/gpu` reports every misuse of WebGPU as a validation error (its decision
9), and as three.js, Godot and Unity report theirs.

- **A camera naming no target, rendered by a renderer with no window, draws nothing.** The renderer records the error,
  of kind `GraphicsErrorKind::NoTarget`, and the scene's walk still runs, so `info()` says 0 calls.
- **A renderer made with a window that gets no GPU draws nothing, for good,** reported once, at the render that finds
  it: of kind `GraphicsErrorKind::Device` when no adapter answered or the device was refused, such as one asking for a
  limit past the adapter's; of kind `GraphicsErrorKind::Window` when the window has no surface, or the adapter cannot
  draw into it. Its window reads then fail, and its compiles answer `Ready`, having asked for nothing.
- **What the window refuses is reported, of kind `GraphicsErrorKind::Window`,** and nothing is drawn into it that
  render: its surface refusing a configuration (larger than the device allows), or giving no frame, or offering no
  8-bit sRGB format. A refusal is reported once until a frame is shown again, never each frame. A present mode the
  surface does not offer is reported once, until another mode is set, and the window presents with `Fifo`. An acquire
  that finds the surface out of date or lost is no misuse: the surface is configured again, and the frame drawn.
- **`renderer.takeErrors()` hands back what was recorded since the last call,** as `@kama/gpu`'s `device.takeErrors()`
  does: a `RendererErrors`, with `reports()` (each a `GraphicsErrorReport`, its `kind()` and `message()`), `dropped()`
  and `isEmpty()`. It keeps the oldest 64, since the first is usually the cause, and counts the rest in `dropped()`.
  `GraphicsErrorKind` is `@nonExhaustive`, so a later misuse joins it and a program's `match` has a `case _:`.
- **Each misuse is also printed to stderr as it happens,** one line beginning `@kama/graphics:`, so a misuse nobody reads
  is never silent. `printErrors()` and `printErrorsMut()` are a property pair, true by default, as `@kama/gpu`'s
  `DeviceOptions.printErrors`. A program that reads `takeErrors()` itself turns it off. It is a property of the renderer
  rather than an option at its making, since a renderer's own misuses never arise while it is made.
- **A node added under itself or one of its own children is refused** (§ The scene graph): `add` changes nothing,
  prints the refusal and says `false`.
- **An `InstancedMesh`'s index at or past its count, or below 0, is refused** (§ The scene graph): `setMatrixAt` and
  `setColorAt` change nothing and say `false`, `getMatrixAt` hands back the identity and `getColorAt` white, and it is
  printed once a mesh until its count is set again, so a loop past the end says so once. `setCount` of a count below 0
  changes nothing, is printed and says `false`.
- **A material whose compile is refused draws nothing** (§ The compiler): every mesh using it is skipped, and the renderer
  records the error once, of kind `GraphicsErrorKind::Material`, in the compile's words. It never compiles the material
  again, so it is reported once, however many frames draw.
- **A material that reads a vertex attribute a geometry it draws does not have is drawn all the same,** a constant
  read in its place (§ The compiler), and the renderer records it once for each such layout, of kind
  `GraphicsErrorKind::Material`, in the compile's words ("a material reads the vertex attribute `normal`, which a
  geometry it draws does not have: it reads (0, 1, 0) in its place"), where three.js r187 warns. The vertex colour
  alone is read as white with no report, as r187's. A material lit by `normalWorld()`, as the library's are, reads no
  normal of a geometry with none, which it shades flat (§ Materials), so it reports nothing.
- **A material with a texture whose image the renderer does not upload yet draws nothing** (§ Textures), one of 32-bit
  floats: every mesh using it is skipped, and the renderer records it once, of kind `GraphicsErrorKind::Material` ("a
  texture's image is of 32-bit floats, which the renderer does not upload yet, so nothing draws with it"), and again
  only once the image changes. So does one whose texture data the renderer cannot upload (§ Textures): a cube map's, an
  array's or a 3D texture's; blocks its device does not take ("a texture's data is ASTC, which this device does not
  take, so nothing draws with it: Renderer.textureOptions() says what it does, for the request that makes one"); blocks
  of a size that is not a multiple of 4; and one whose rows are to be flipped. So does one whose image was let go once
  it was uploaded, which a renderer would upload again ("a texture's image was let go once it was uploaded, so it is not
  uploaded again and nothing draws with it: keep it with keepsImageMut() = true, or give it a new image"). A program's
  own material whose settings declare another number of textures than its WGSL, having moved neither number, draws
  nothing, said once a version.
- **A texture whose image was on its way and failed is drawn as one white texel** (§ Textures), and the renderer records
  it once for each source, of kind `GraphicsErrorKind::Material`, in its error's words ("a texture's image did not
  decode, so it is drawn as one white texel: truncated at byte 7").
- **A material whose pipeline the device refuses draws nothing,** such as one passing more values from its vertex
  stage to its fragment stage than the device's `maxInterStageShaderVariables`: every mesh drawing its WGSL is skipped,
  the meshes beside it draw, and the renderer records the error once, of kind `GraphicsErrorKind::Material`, its words
  the device's, whole, then its stages' first error each where they say more. A mesh's two pipelines fail together, so
  they are one report, in the words of whichever is found first ("a material's pipeline was refused by the device" or
  "a material's depth-only pipeline…"): each answers on its own, natively on `@kama/gpu`'s threads, so one may be found
  a poll before the other, and the other is then never reported. The same holds for a general form's two. It is
  recorded by the render that finds it, or by `takeErrors()` when a compile request found it
  first. A pipeline of the renderer's own that the device refuses, the output pass's, the tone-mapped resolve's or the
  window read's pass onto the window, is a fault below the program, recorded as `GraphicsErrorKind::Pipeline`; the
  window reads held then fail.
- **A material whose general form alone the device refuses draws by its own pipelines,** and while they compile its
  draws are skipped. A general form takes two more of the values a device passes between the stages than its material
  (§ The compiler), so a material passing 15 or 16 of the 16 a device takes has none. The renderer records it once, of kind `GraphicsErrorKind::Material`, its words
  beginning "a material's general form was refused by the device", once the material's own pipeline is made: a material
  the device refuses outright is reported once, as its own pipeline's refusal.
- **A stand-in the compiler or the device refuses draws nothing,** and the draws that would take it are skipped. Its
  compile's refusal is reported once, as any material's; its general form's, which the device refuses for a stand-in
  passing 15 or 16 values, once, of kind `GraphicsErrorKind::Material`, its words beginning "a material's general form
  was refused by the device", whether or not any pipeline of its own is made, since the stand-in is drawn by it
  alone.
- **A view naming no target, on a renderer with no window, draws nothing** (§ Views), refused as `NoTarget` in a view's
  words, as a camera's is in its own.
- **A view whose rectangle holds a number that is not finite, or a span not above 0, draws nothing** (§ Views), refused
  as `GraphicsErrorKind::View` once until its rectangle changes, and its `drawn()` is 0 by 0. A rectangle that rounds to
  no pixel is no misuse.
- **A view of a flat scene whose cell size is not a finite number above 0 draws nothing,** refused once, of kind
  `GraphicsErrorKind::View`, when a view first names it, whatever renders follow: a scene's cell size is fixed when it
  is made.
- **A directional light at its own target, or along its own -Z scaled to 0 along it, lights nothing** (§ The scene
  graph): it has no direction, so its direction is the zero vector, never a NaN, and the renderer records the error, of
  kind `GraphicsErrorKind::Light`, when the light is written so. That is once each time it changes, never each frame.
- **A `LightInstance` placed with a matrix whose Z column is zero or not finite lights nothing** (§ The flat scene): its
  direction is the zero vector, and the renderer records the error, of kind `GraphicsErrorKind::Light`, at its next
  render, once until it is placed again.

- **A renderer told to time its passes on a device given no timestamps times none** (§ The renderer), and draws every
  frame as before, recorded once, of kind `GraphicsErrorKind::Device`, at the render that finds it, and again only once
  it was turned off and on.

## Render targets

- **A target's format decides what it holds** (part 1's question 5), `TargetFormat`, named as WebGPU names the texture
  formats:
  - **`new RenderTarget.make(width:, height:)` is a target that size, `Rgba8UnormSrgb`,** which holds what the window
    would show: the scene tone mapped, clamped and sRGB-encoded;
  - **`new RenderTarget.withFormat(width:, height:, format: TargetFormat::Rgba16Float)`** holds the linear HDR scene,
    exposed by its camera and unclamped, for a program that processes it further.

  `format()` says which, and `holdsScene()` whether it is the scene itself.
- **It is shared:** every holder of its `Shared` names the same target, and the last drop frees it.
- **It is made with no device.** A renderer makes its textures the first time it uses it, on its own device: the colour;
  for an 8-bit target, the 16-bit float texture its scene is resolved into; and at the samples a texel of the renderer's
  anti-aliasing method, the multisampled 16-bit float scene a render draws, which at one sample is the scene's texture
  itself, and a 32-bit float depth. A render at another count makes those two again at it and lets the old ones go, so
  a method changed for good costs no memory for the one it left. A target used by renderers on two devices
  has textures on each, as three.js keeps one per renderer. A target never cleared reads back as WebGPU makes a
  texture, every byte 0.

## The scene graph

- **`Scene`, `Group`, `Mesh`, `PerspectiveCamera`, `DirectionalLight` and `AmbientLight` are typed kinds behind one
  contract, `Object3D`** (kyoten's rendering.md § Decided, area 1, item 4), three.js's base class's name. A tree holds
  `Shared<Object3D>`; a program holds a typed `Shared<Mesh>` to the same object. Each kind embeds a `NodePart` (its
  transform, three.js's API over it, and its place in the tree), reached through the contract as `node()` and
  `nodeMut()`.
- **`add(object:)` adds a child, taking it from any parent it had, and `remove(object:)` takes one out,** as three.js's;
  removing a node that is not a child leaves everything as it was. `childCount()` and `child(index:)` read the
  children, and `childMut(index:)` hands one back writable. A node is held by every holder of its `Shared`, the tree included, and freed with the last.
- **`add` says whether it added.** A node added under itself or one of its own children would make a loop the scene
  could never walk or free, so `add` refuses it: it changes nothing (each node keeps its children, its parent and its
  marks), prints the refusal and says `false`, which a program may ignore (§ Misuse). Godot's `add_child` and three.js's
  `add` refuse and print the same way.
- **`isAncestorOf(object:)` says whether a node is above another,** its parent, its parent's parent and so on, as
  Godot's `is_ancestor_of`; a node is not its own ancestor. `parent.add(object: child)` is refused exactly when `child`
  is `parent` or `child.isAncestorOf(object: parent)`, so a program that must not print, such as an editor refusing a
  drag, asks first.
- **Every node has three.js's `name`,** `name()`/`nameMut()`, a `string`, `""` until a program names it (kyoten's
  rendering.md § Decided, 2026-12-13). Nothing is drawn by it, so naming a node marks nothing. The glTF loader names the
  nodes it makes as three.js's `GLTFLoader` does.
- **`getObjectByName(name:)` gives the first node below this one with that name,** an
  `Optional<Shared<const Object3D>>`, and `getObjectByNameMut(name:)` the same node writable:
  its children in order, each before its own children, as three.js's. An unnamed node answers `""`. **Departure:**
  three.js's checks the node itself first and can answer `this`; a kama method cannot hand back the `Shared` that holds
  its object (kyoten's KY-58, kama's KR-395), so the node itself is left out, and a program holding it compares its
  `name()`. When KR-395 lands the self check joins, and a node named like one of its children then answers itself.
- **The transform is three.js's, through property pairs** (area 2, item 3): `position()`/`positionMut()` and
  `scale()`/`scaleMut()` are std::math `F32Vec3`s, Y up, right-handed, metres. A write marks the node changed, so a program
  never sets a needs-update flag. `matrixWorld()` is the node's world matrix as of the last render.
- **Change marks:** a write marks the node and each ancestor up to the first already marked, and the render walk enters
  only a subtree that moved or holds a mark, so an unchanged scene costs nothing to walk. A node is made again where it,
  or a node above it, changed.
- **A mesh may name its own way while its pipelines compile** (kyoten's rendering.md § Decided, GFX-1's part 5, step
  3's question 1): `whileCompiling()` and `whileCompilingMut()`, an `Optional<WhileCompiling>`, `None` by default,
  the renderer's. A hero beside the camera may wait while fifty of its material in the distance skip, which a way on
  the material could not say. A write marks the mesh changed, as a transform's does, so the next render writes its
  record again, and takes effect there. An `InstancedMesh` carries the same pair, and so will a later drawable kind.
- **A mesh has three.js's `frustumCulled`,** `frustumCulled()` and `frustumCulledMut()`, a `bool`, `true` by default
  (kyoten's rendering.md § Decided, 2026-12-28): whether a view may leave it out when it is out of view (§ Views). A
  write marks the mesh changed and takes effect at the next render. An `InstancedMesh` carries the same pair.
- **An `InstancedMesh` is many instances of one geometry and one material as one node** (kyoten's rendering.md §
  Decided, 2026-12-29), three.js's name: `InstancedMesh.make(geometry:, material:, count:)`. Meshes that share both are
  one draw already (§ The flat scene), so it is a convenience, one node to move and one list of matrices, and draws no
  faster than as many meshes.
  - **`setMatrixAt(index:, matrix:)` and `getMatrixAt(index:)`,** an instance's matrix within the node, an `F32Mat4`,
    the identity until it is set. It is drawn at the next render at the node's world matrix times it.
  - **`count()` and `setCount(count:)`,** how many are drawn. More start at the identity. Those a lower count leaves out
    keep their matrices and colours, as three.js's do, and are drawn there once the count takes them in again.
  - **`setColorAt(index:, color:)` and `getColorAt(index:)`,** an instance's own colour, a `Color`, white until it is
    set, as an `Instance`'s `setColor` (§ The flat scene). Once one is set each has one, so they are still one draw.
  - **Each is a full instance of the scene:** it has a record of its own, is left out of a view by its own box, may be
    mirrored by its own matrix, and is drawn with whatever else shares its geometry and material. **Departure:**
    three.js culls the whole by one sphere, which a program computes again itself once a matrix changes.
  - **A render places the instances whose matrix was set, and no other,** or every one where the node moved.
    **Departure:** there is no `needsUpdate`, since the library knows what was set.
  - `geometry()`, `material()`, `whileCompiling()` and `frustumCulled()` are a `Mesh`'s property pairs, each for every
    instance. Its children are placed by the node, by none of its instances.
- **The flat core:** a scene holds a `FlatRenderScene` (§ The flat scene), `flat()`, and each mesh in it owns an
  instance there, placed in the cell at the origin through the calls an engine's `Instance` makes, so the scene graph is
  a client of the same surface. A mesh's record is written when it moved, and given up when the mesh leaves the scene. A
  mesh moved back where it was marks nothing, since the flat scene compares what it is handed.
- **Lights are scene nodes** (kyoten's rendering.md § Decided, part 3's third part, questions 1 and 3), as three.js's,
  each made with `new …make()` and added where any node is:
  - **`DirectionalLight`** is light from far away, its rays parallel, as the sun's. `aim()`/`aimMut()` say where it
    points, a `LightAim` (kyoten's rendering.md § Decided, 2026-12-13):
    - **`LightAim::AtPoint(target:)`,** from its world position towards a `F32Vec3` in world space, as three.js's target,
      with no target object to add to the scene, as three.js's needs. Turning it changes nothing. A program that tracks
      an object writes the object's world position to it.
    - **`LightAim::AlongNegZ`,** along its own -Z in world space, wherever it is, as glTF's `KHR_lights_punctual` lights
      point and Unity's, Godot's and Bevy's are aimed: turning it or a parent turns it, and moving it changes nothing. The
      glTF loader aims a light it reads so, and its node's transform aims it.

    Its defaults are three.js r187's: `color()` white, `intensity()` 1, its position (0, 1, 0) and its aim
    `AtPoint` the origin, so it shines straight down.
  - **`AmbientLight`** lights every surface alike: `color()` white and `intensity()` 1 by default. Where it is changes
    nothing, and a scene's ambient lights are summed. A `MeshStandardMaterial` diffuses it and reflects it, as three.js
    r188's does, so a metal under it alone shows its colour, where r187's is black.
  - `colorMut()`, `intensityMut()` and `aimMut()` mark the light changed, as a transform's write does.
- **Each light in a scene owns a slot in the scene's lights table,** written when the light, a parent, its colour, its
  intensity or its aim changed, and given up when it leaves the scene, as a mesh's record is.
  - A directional light's slot holds its direction, towards the light and of length 1, and its linear colour ×
    intensity: aimed at a point, its world position minus the point, normalized; aimed along its -Z, its world matrix's
    +Z column, normalized. An ambient light's holds its linear colour × intensity.
  - The directional lights reach the GPU as one storage buffer, written again when one changed: 32 bytes each, the
    direction and the colour each a vec3f padded to 16. It holds 4 at first and doubles as it grows, so it is never empty,
    and a frame says how many are live.

## The flat scene

**An engine that already has its world matrices draws through a `FlatRenderScene`** (kyoten's rendering.md § Decided,
2026-11-27, GFX-21's four questions, and 2026-12-02, its container): a flat container of instances, each a geometry drawn
with a material at a world matrix within a cell, for drawing alone. It is no tree, as Filament's `Scene`, Godot's
scenario and Unreal's `FScene` are none. A `Scene` holds one and hands it out, `flat()`, so an engine's instances draw
beside the tree's meshes, and its lights; a view draws any flat scene (§ Views).

- **`new FlatRenderScene.make(cellSize:)`,** held through `Shared`, `cellSize` a cell's edge in world units, with
  `cellSize()` and `instanceCount()`. A `Scene`'s cells are 64 wide, and every mesh of its tree sits in the cell at the
  origin.
- **`Cell`,** a cell of the grid: three `int32`s, `Cell.of(x:, y:, z:)`, and `Cell.origin()`, the default. A large world
  keeps each position as a cell and a place within it, so a float32 keeps its precision wherever an instance is (kyoten's
  rendering.md § Decided, 2026-11-27, step 9's kyoten half, question 2). World space in a shader is relative to the
  camera's cell: the GPU moves a record's matrix by its cell's offset from the camera's, (cell − the camera's cell) ×
  the cell size. Until views name their own, the camera's cell is the origin's. `Cell` is a type of its own, as Bevy's
  `big_space` keeps a `CellCoord`, so a texel or a voxel coordinate cannot be passed for one.
- **`Instance`,** an instance in a flat scene, `Instance.make(scene:, geometry:, material:)`, at the identity in the cell
  at the origin. It owns its record, freed when it is dropped, so a record is neither leaked nor freed twice (question 1,
  (A)), and it holds its scene, which outlives it. Each of these takes effect at the next render:
  - `place(world:, cell:)`, its matrix within its cell;
  - `teleport()`: drawn where it is with no motion, its previous matrix made its world, as Godot's `instance_teleport`,
    for a move that is a cut (a teleport, a respawn), called after the `place` that moved it;
  - `setGeometry(geometry:)`, `setMaterial(material:)` and `setWhileCompiling(way:)`, its own way while its pipelines
    compile (§ The renderer), `None` the renderer's;
  - `setFrustumCulled(on:)`, whether a view may leave it out when it is out of view (§ Views), on by default, as
    three.js's `Object3D.frustumCulled`: off for an instance whose vertex stage moves it outside its geometry's bounds;
  - `setColor(color:)`, a colour of its own, an `Optional<Color>`, `None` by default, read back with `color()`: its
    material's colour is multiplied by it, as three.js's `instanceColor` (kyoten's rendering.md § Decided, 2026-12-29).
    It is linear, its record holds it, and one set uploads that record alone.
  - read back with `world()`, `cell()`, `previousWorld()`, `geometry()`, `material()`, `whileCompiling()` and
    `frustumCulled()`.
- **A write that changes nothing marks nothing** (question 4, (A)): `place` compares the matrix and the cell it is handed
  with those it holds, bit for bit, and marks the record only when either differs, as Godot's `instance_set_transform`
  returns when they are equal.
- **Each record keeps the previous frame's matrix,** for motion vectors (kyoten's rendering.md § Decided, area 3,
  question 4), as Godot's forward renderer keeps it (`GeometryInstanceForwardClustered::set_transform`,
  `reset_motion_vectors` and `_fill_render_list`, at master):
  - an instance's first move in a frame keeps the matrix it moved from, and its later moves that frame keep it still;
  - the frame after it stops, the previous matrix becomes its world, and its record is uploaded once more;
  - `teleport()` makes it the world at once;
  - an instance not yet drawn shows no motion, whatever record it was made in;
  - a move into another cell re-expresses it in the new cell, so a crossing shows only the true move.

  A frame is one upload of the scene's records, one render of it. A material reads it through
  `modelPreviousWorldMatrix()` (§ Typed nodes).
- **The mirrored flag is found when a matrix is written,** as Godot's `set_transform` finds it: the matrix's 3x3 has a
  negative determinant, so its triangles wind the other way.
- **What shares a geometry and a material is one draw a pass,** with nothing asked for (kyoten's rendering.md § Decided,
  2026-11-11 and 2026-12-29, GFX-2's third part): the instances whose geometry, material, mirroring and
  `whileCompiling` are the same, and that all have a colour of their own or all have none, are a group, drawn by one
  instanced draw of those in view. Their colours may all differ.
  - **The groups are kept from frame to frame** (`src/groups`), as Unity's `BatchRendererGroup` and Unreal's cached mesh
    draw commands are. An instance leaves its group the moment one of these changes and joins its new one at the next
    render, so a scene that only moves regroups nothing, and one that changes nothing sorts nothing. A geometry and a
    material no instance draws any more are let go at once.
  - **Records stay where they are:** each view writes the numbers of the records it shows into a buffer of its own, 4
    bytes each, the instances of each draw one after another, and the vertex stage finds its record through it (§ The
    compiler, `shown`). Both passes read one list. A view's buffer has room for 64 at first and doubles as it needs to.
  - **A group is known by the buffers its geometry hands over and by its material,** not by their values: two materials
    of one colour are two draws. A program's own `Geometry` that hands over other buffers from one render to the next is
    drawn with them, its bounds with it.
  - **The draws are sorted by pipeline, then material, then geometry,** each in the order the renderer or the scene
    first met it, so it is the same on every run and each is bound once for the draws that share it. Of surfaces at
    exactly one depth, the last drawn shows.
- **Each group keeps its pipeline** (kyoten's rendering.md § Decided, 2026-11-27, GFX-21's draw path): a renderer keeps,
  for each flat scene it draws, each group's pipeline, found again only when what it was found for changed: the group,
  one made in an ended one's place being another; its material's graph version; the renderer's samples a texel; and its
  geometry's vertex layout (§ Geometry), which an attribute set or deleted moves. A render that changes nothing copies
  no WGSL and compares none. Each renderer keeps its own, so two drawing one scene keep theirs apart, and it holds the
  scene weakly, so a scene dropped is let go.
- **`LightInstance`, a light in a flat scene, as an engine places one** (kyoten's rendering.md § Decided, 2026-12-03,
  GFX-21's part 3, questions 1 and 2, (A)): `LightInstance.make(scene:, kind:)`, an owned handle holding a slot in its
  scene's lights, freed when it is dropped, so a light is neither leaked nor freed twice; white, intensity 1, at the
  identity in the cell at the origin. Each change is drawn at the next render.
  - **`LightKind` carries each kind's own settings in its case,** so no setting a kind ignores can be written, as it can
    under one light type with setters some kinds ignore (Filament's, Godot's, Unity's): `Directional`, light from far away
    whose rays are parallel, as the sun's. Point and spot lights join as cases of their own with GFX-4.
  - **`place(world:, cell:)`, as an `Instance` and a `View` are placed:** it shines along its −Z. A directional light reads
    only the matrix's Z column, normalized in float64, so where it is and its scale change nothing, as Godot's
    `basis.xform(Vector3(0, 0, 1)).normalized()` and Bevy's `transform.back()` read a light's transform. The cell is kept
    for the kinds that have a place.
  - `setColor(color:)` and `setIntensity(intensity:)`, lux for a directional light; read back with `kind()`, `world()`,
    `cell()`, `color()` and `intensity()`.
  - **A write that changes nothing marks nothing:** a light's slot, the scene graph's lights' too, is marked only when its
    kind, its direction or its colour × intensity differs, bit for bit, and `RenderInfo.lights` counts the directional
    lights a render wrote. A place equal to the last, bit for bit, does nothing at all.
  - **A place whose Z column is zero or not finite gives no direction** (§ Misuse): the light lights nothing.
- **A flat scene holds its environment** (kyoten's rendering.md § Decided, 2026-12-03, GFX-21's part 3, question 3, (A)):
  what surrounds everything in it, as Filament's `Skybox` and indirect light sit on its `Scene`, Godot's `Environment` on
  its scenario and three.js's `scene.background` on its `Scene`. Each is read at every render, so a change shows at the
  next.
  - **Its ambient light,** `ambientColor()`/`ambientColorMut()`, white by default, and `ambientIntensity()`/
    `ambientIntensityMut()`, 0 by default, so none: its linear colour × intensity lights every surface alike, added to a
    `Scene`'s tree's `AmbientLight`s.
  - **Its background,** `background()`/`backgroundMut()`, a `Background`: `None`, the default, so its views show the
    renderer's clear colour, as three.js's `scene.background` of null does; or `Color(color:)`, opaque, the scene's
    light, so scaled by each view's exposure as every material's light is. GFX-3's HDR background and GFX-12's sky join
    as cases of their own, and every view of the scene draws them with no wiring a view.
- **The scene keeps each record as the GPU reads it, and no other copy of its matrices** (kyoten's rendering.md §
  Decided, 2026-12-30): a typed value of 192 bytes, written where it lies as its instance is placed or coloured, so a
  render packs nothing and sends the records as they are, as Bevy keeps its `MeshInputUniform`s and three.js an
  `InstancedMesh`'s `instanceMatrix`. `world()` and `previous()` read it back, bit for bit as written.
- **The records reach the GPU as one storage buffer** (kyoten's rendering.md § Decided, 2026-11-27, GFX-21's question 2,
  (A), and its part 4):
  - **written whole** when it is new, grown or another device's, and when more of its records changed than the
    renderer's share of them (below);
  - **otherwise the frame's changed records are scattered,** as Bevy's `sparse_buffer_update` and Unity's Entities
    Graphics `SparseUploader` do: one write holds their count, their slots and the records, in the slots' order, and a
    compute pass places them, one thread a word, 256 a workgroup, before any pass reads the records. A dispatch too large
    for one row of 65,535 workgroups is split into rows, so no frame is too large to scatter, where Bevy's one row writes
    the whole buffer instead;
  - **while the scatter's pipeline is not ready they go whole,** so no frame waits for it. The first render that draws a
    flat scene asks for it, off the frame, and so does `compileViews(views:)`, whose request is `Ready` only once it is
    made, so a program that compiled first scatters at once. A device refusing it is reported once, of kind
    `GraphicsErrorKind::Pipeline`, and every frame's records then go whole;
  - **the share is the renderer's property pair, `scatterShare()`/`scatterShareMut()`, 0.35 by default,** the largest
    share of a flat scene's records a frame scatters: above it, strictly, the whole buffer goes up. Bevy's is 0.15,
    "obtained experimentally" on its own upload; 0.35 is where a scatter costs what the whole buffer does, measured
    natively at 100,000 records, about 0.4 at 10,000 (kyoten's research/graphics.md § 11). 1 scatters every change, as
    Unity's always does, 0 writes the whole buffer whenever a record changed, and a share that is not a number scatters,
    as 1 does. Each draws the same frame.

  A record is 192 bytes, as
  WGSL's `Object` reads it: the world matrix within its cell, a mat4x4f at 0; the previous frame's, a mat4x4f at 64; the
  normal matrix, a mat3x3f at 128, its three columns 16 bytes each (kyoten's rendering.md § Decided, GFX-1's part 3, its
  second part's question 1), and in the 4 bytes after each column its instance's own colour's red, green and blue, an
  f32 each, 0 where it has none (2026-12-29); the cell, a vec3i at 176; and the flags, a u32 at 188, bit 0 set when the
  matrix is mirrored.
- **The normal matrix** is the inverse transpose of the world matrix's 3x3, made on the CPU when the world matrix is
  written, as three.js's `modelNormalMatrix`, so a normal stays at right angles to its surface under any scale, shear or
  mirror. A world matrix with no inverse (a scale of 0) gives zeros, as three.js's `invert` does.

## Views

**A view is the one thing a renderer draws** (kyoten's rendering.md § Decided, 2026-11-27, GFX-21's question 3, and
2026-12-03, its part 2): a camera as data, placed in a cell, with a projection, its exposure and tone mapping, the target
it draws into, a rectangle of it, an order and a clear. An engine keeps one for each camera it draws, as Filament's `View`, Godot's viewport
and Bevy's camera are kept, and draws every view of a frame in one render.

- **`new View.make(scene:, fovRad:, near:, far:)`,** held through `Shared`, a view of a `FlatRenderScene`, `scene()`/`sceneMut()`; and
  `View.withInfiniteFar(scene:, fovRad:, near:)`. Its camera is at the identity in the cell at the origin, drawing into
  the window, until set.
- **Its camera is data:** `place(world:, cell:)`, a world matrix within a cell, as an `Instance` is placed, read back with
  `world()` and `cell()`. It looks down its −Z, its view the matrix inverted with its scale taken out, as
  `PerspectiveCamera`'s. World space in a shader is relative to its cell (§ The flat scene), so a camera far from the
  origin keeps its precision: one at x = −64 in cell (1, 0, 0) draws, byte for byte, what one at x = 0 in the origin's
  cell draws.
- **Its projection and look are `PerspectiveCamera`'s property pairs** (§ The camera): `fovRad`, `near`, `far`, `aspect`
  (`None` by default, following its rectangle's own width over height, in pixels), `exposure` and `toneMapping`. `projectionMatrix()` is
  made from them when asked.
- **`target()`/`targetMut()`,** an `Optional<Shared<RenderTarget>>`, `None` for the renderer's window.
- **`rectangle()`/`rectangleMut()`, a `ViewRect`,** in fractions of its target from its bottom-left corner, y up (question
  1): `at`, its bottom-left corner, and `span`, its width and height, as kyoten's `DrawnView` names them, and
  `ViewRect.whole()` by default. A resize or a display's scale changes nothing. Each render rounds each edge to the
  target's pixels on its own, so views side by side meet with no gap and no overlap (the halves of 63 are 32 and 31
  wide), and clamps the edges to the target, so a rectangle partly off it draws in what remains. One that rounds to no
  pixel draws nothing and reports nothing, as a minimised window.
- **`order()`/`orderMut()`,** an `int32`, 0 by default: a frame's views are drawn in ascending order, views of one order
  in the list's order, as Bevy sorts its cameras.
- **`clear()`/`clearMut()`, a `ViewClear`** (question 2, and part 3's question 3): `Background`, the default, its flat
  scene's background, or the renderer's `clearColor()` and `clearAlpha()` where it has none, as three.js's `Background.js`
  reads `scene.background`; `Renderer`, the renderer's whatever the scene's; `Custom(color:, alpha:)`, its own; each the
  scene's light, scaled by the view's exposure. Or `None`:
  what an earlier view drew stays where this one draws nothing, and it draws over it, opaque, its edges blended by their
  coverage. **A view's depth is always cleared,** so a far box a later view draws shows over a near one an earlier view
  drew. Layering with transparency is screen layers'.
- **`drawn()`, a `ViewDrawn`,** what it drew at the last render: `width` and `height`, its rectangle's pixels, and
  `projection`, its aspect resolved, which kyoten's `DrawnView` inverts. 0 by 0, with the identity, when it drew nothing.
- **`Renderer::layout(view:, width:, height:)`, a `ViewDrawn`,** what a render of the view into a target `width` by
  `height` would say it drew, with nothing drawn, no renderer and no GPU: the same pixels and the same projection, bit
  for bit, an aspect of the view's own kept. 0 by 0 where a render would draw nothing of it: a rectangle no view can
  draw by, one that rounds to no pixel, or a flat scene whose cell size no view can draw by. It reports nothing and
  leaves the view as it is, its `drawn()` too. For a program with no frame to show that still turns a pointer through
  its views.

**`renderer.renderViews(views:)` draws a frame's views, every one in one render:**
- **One upload a frame:** each flat scene the views name has its records and its lights uploaded once, whatever views
  draw it, so a frame stays one upload (§ The flat scene) and a moved instance shows its move in every view. Its draws
  are gathered once.
- **A frame block for each view,** in a buffer of its own: its view-projection, its scene's lights, its camera's position
  within its cell, its exposure, its cell and its scene's cell size.
- **A view draws what is in its view** (kyoten's rendering.md § Decided, 2026-12-28, frustum culling on the CPU): each
  view leaves out, of both its passes, each instance whose box is wholly outside one of its own camera's planes: left,
  right, bottom, top, near and, where the view has one, far, its rectangle's aspect or its own. Each view tests by its
  own camera, whatever the others drew.
  - **An instance's box** is the box lined up with its cell's axes around its geometry's bounding box (§ Geometry) as
    its matrix places it, its scale and a mirror with it, as Godot, Filament and Unity test a world box. The scene
    keeps it for each instance, made again when the instance is placed or its geometry's bounds change, so a view's
    test reads one array. Which shape is kept is the library's own, named by no API.
  - **It never removes a pixel:** the test is made in float64, relative to the view's cell as a shader's world space
    is, on a box rounded outward, and a box that touches a plane is drawn. A frame is, byte for byte, the frame drawn
    with every instance's `frustumCulled` off. It may draw an instance that is out of view, since a box is tested and
    not the triangles: a long shape turned off the axes is drawn while the box around it reaches into view.
  - **The bounds are the geometry's as of the render:** after its positions change, a box of the program's own is set
    or cleared (§ Geometry), or the instance is given another geometry, the next render tests the new ones. An
    instance made in a record a dropped one had is tested as itself.
  - **Never left out:** an instance whose `frustumCulled` is off; one whose geometry has no bounds, having no
    positions or one that is not finite; one whose geometry's own box is not finite, or holds nothing, its `min` past
    its `max` on an axis; and one whose matrix is not finite.
  - **An instance out of view is still loaded:** its geometry is uploaded and its pipelines are compiled, as Godot
    and Bevy upload what a scene holds, so turning the camera hitches on neither, and one still compiling is counted
    in `info()`'s `skipped` and `misses`, in view or not.
  - **`info()`'s `culled`** counts the instances the render's views left out, an instance two views left out twice.
  - Frustum culling in a compute pass and occlusion culling are FEATURES' next rungs (GFX-2, GFX-11); this is the one
    every device runs.
- **The window** is configured and acquired once for every view that draws into it, and presented once; a window read is
  the frame after the last view.
- **Where a view draws** (question 4, (A), as Filament, Godot and Unity URP do): over the whole of its target, into the
  target's own textures, as a camera always drew; over part of it, into textures of its own, its scene, multisampled
  scene and depth, sized to its rectangle, so each clear is a load op on what it owns, since WebGPU's covers a whole
  texture. The renderer keeps those by size and samples a texel, views of one size taking them in turn within a render,
  and lets a set go once three renders have not used it, as Bevy's `TextureCache` does. Its output pass then writes its
  rectangle of the target or the window, one full-screen triangle under a scissor, reading its scene at the rectangle's
  corner.
- **Under `ViewClear::None`** the view's own scene is cleared to transparent, and its output pass blends it premultiplied
  over what is there, ONE and ONE_MINUS_SRC_ALPHA, as Filament's `TRANSLUCENT` view: the curve maps the colour over its
  alpha, its coverage, clamped to 0 to 1 for an 8-bit target, and the result is scaled by the alpha again. So an edge
  texel lies on the line, in linear light, from what is beneath to what the view drew, and what is beneath keeps its own
  camera's tone mapping.
- **A 16-bit float target** holds the scene: a view over the whole of it with a clear of its own draws into it
  directly; any other is drawn into textures of its own and passed onto its rectangle as it is, through no curve, blended
  under `None`.
- **What no view of a render covers is the renderer's clear colour, as `clear(target:)` writes it:** the first pass into
  a target or the window's frame in a render fills it, as Bevy's first camera clears its output; a later one keeps what is
  there. A window frame acquired for views that draw no pixel is filled too.
- **`info()` sums the render's views:** `calls`, `triangles`, `culled` and what compiling cost, over every view; `objects`, each
  flat scene's instances once; `records` and `scattered`, each flat scene's upload.
- **A flat scene's lights are its own:** its `LightInstance`s and, for a `Scene`'s, its tree's lights, so a view of a
  `Scene`'s flat scene is lit by the scene's lights.
- **`render(scene:, camera:)` is one view of the scene's flat scene:** the scene walked first, then the camera's settings
  and target, its world matrix in the cell at the origin, cleared to the renderer's colour; a camera with no aspect then
  follows what it drew. Every golden drawn before views draws the same, byte for byte.
- **`compileViews(views:)`** asks for every pipeline the views need, as `compile(scene:, camera:)` asks for one camera's,
  which is one view: each flat scene's instances', the tone-mapped resolve's and each view's output pass as it will draw
  it, blended or onto a float target's rectangle, with the window read's pass onto the window. Asked before a renderer made with a window has its GPU, it is asked by the first
  render that finds it.
- **A `Scene` drawn in several views waits for GFX-6** (an editor's several views at once): its walk must run once for
  every view.

## Rotation

- **A node holds its rotation both ways, under three.js's names** (GFX-1's part 2, question 1): `rotation()` and
  `rotationMut()` an `Euler`, `quaternion()` and `quaternionMut()` a std::math `F32Quat`. The last written wins, and the
  other is made from it when it is next read or handed out.
- **`Euler` is three angles in radians and an order** (`EulerOrder`: `XYZ`, `YXZ`, `ZXY`, `ZYX`, `YZX`, `XZY`). An order
  names the axes as three.js's do: `XYZ` is the matrix Rx Ry Rz. A node's starts at `XYZ`. Its safeguards:
  - **the order is part of its meaning:** `Euler.make(xRad:, yRad:, zRad:, order:)` takes it, `reordered(order:)` keeps
    the turn in another order, and nothing changes the order of the same numbers;
  - **turns go through the quaternion,** so no turn meets gimbal lock: `rotateX/Y/Z(rad:)` and
    `rotateOnAxis(axis:, rad:)` about the node's own axes (any length of axis), `rotateOnWorldAxis(axis:, rad:)` about a
    world axis under any turned parent, and `lookAt(target:)`, which turns a node's +Z to a point, and a camera's -Z;
  - **no Euler is blended:** the library has no Euler interpolation;
  - **the Euler made from a quaternion is the one nearest the node's last:** a node spun to 3.1 radians and turned 0.1
    through its quaternion reads 3.2, never -3.08, and a node keeps its own triple of the two that make any turn;
  - **degrees come in only through `Euler.fromDegrees(x:, y:, z:, order:)`;** every other angle is radians.
  - `Euler.fromQuaternion(q:, order:)` is three.js's `setFromQuaternion`: the middle angle within a quarter turn.
- `rotateOnWorldAxis` and `lookAt` read the parent's world matrix as of the last render.

## Geometry

- **`Geometry` is the contract a mesh's shape implements:** its `buffers()`, a `BufferGeometry`.
- **`BufferGeometry` holds the vertices and their order, as three.js's:** `BufferGeometry.make()` is empty, and a
  program gives it its own vertices.
  - **An attribute is named, each a `BufferAttribute` of `itemSize` values a vertex, 1 to 16 as a matrix's is, kept in
    the type its array came in,** as three.js's typed arrays: `ofInt8`, `ofUint8`, `ofInt16` and `ofUint16`, each with
    its `normalized` flag, and `ofFloat32` and `ofUint32`, never normalized, as glTF forbids it and WebGPU has no format
    for it. Each takes `array:` and `itemSize:`, and is refused with a `GeometryError` when the size is outside 1 to 16
    or the array is not a whole number of items. It is `count()` items, `normalized()` is its flag, and `array()` is an
    `AttributeArray`, its values in their own type for code that matches on it. `getComponent(index:, component:)`
    reads any of an item's values as a float, as three.js's, and `getX` to `getW` its first four, 0 past its size: a
    normalized value over its type's maximum, a signed one never below -1, and a 32-bit integer past 2^24 rounded to the
    nearest float.
  - **`setAttribute(name:, attribute:)` sets one, taking the place of one so named.** `hasAttribute`, `getAttribute`
    (which must be there), `deleteAttribute` and `attributeNames()`, in the order each was first set, read and remove
    them. `vertexCount()` is the position's count, 0 with none.
  - **`setIndex(index:)` gives the order the triangles take the vertices in:** a `BufferAttribute` of one unsigned
    integer an item, uint8, uint16 or uint32, not normalized, kept in its type. Anything else is refused with
    `GeometryError::NotAnIndex`, and the index held is kept. `clearIndex()` takes it away, as three.js's
    `setIndex(null)`, the vertices then drawn in order. `hasIndex()`, `indexCount()` (0 with none) and `indexAt`, exact
    in each of the three types, read it, and `getIndex()` is the attribute itself, as three.js's, which must be there.
    It is written at 16 bits when every vertex fits, as three.js chooses.
  - **A group is a run of the index a material draws,** or with no index, of the vertices: `addGroup(start:, count:,
    materialIndex:)`, `clearGroups()`, `groupCount()` and `groupAt`.
  - **`computeVertexNormals()` is three.js's:** each vertex's normal is the sum of the normals of the faces that meet at
    it, each weighted by its area, normalized. With no index no vertex is shared, so each triangle takes its own face's.
  - **`toNonIndexed()` copies every attribute out in the index's order,** each in its own type with its flag, 0 where
    the index reaches past a shorter attribute's end, its groups kept.
  - **`clone()` is three.js's:** another geometry of the same attributes, each in its type, index and groups, and of a
    program's own bounding box.
  - **`boundingBox()` and `boundingSphere()` are what its positions lie within, in its own space,** under three.js's
    names (kyoten's rendering.md § Decided, 2026-12-28, the owner's entry on a geometry's bounds): a `Box3`, its `min`
    and `max` corners, with `center()` and `size()`, and a `Sphere`, its `center` and `radius`.
    - The box is from the least of the positions to the greatest on each axis, each as it is drawn: a normalized one
      over its type's maximum, one of two values a vertex at z 0, and whether the index reaches it or not, as
      three.js's. The sphere is centred in the box and out to the farthest position, its radius never rounded below
      it, so it is smaller than the box's own where no position is at a corner.
    - **The library keeps them right.** They are made when the positions are set, and again whenever they are set, so
      nothing is called after an edit, where three.js's stay as they were until `computeBoundingBox()` is called again.
    - **Neither is there,** `None`, with no positions, with none in them, and where a position is not a finite number.
    - **`setBoundingBox(box:)` gives a program's own box,** where it knows better than the positions do: a material
      that moves the vertices in its shader draws outside them. It is the bounding box, and the sphere is that box's,
      centred in it and out to its corners. It stays, whatever the positions are set to, until `clearBoundingBox()`,
      after which both are the positions' as they then are.
  - **`computeMikkTSpaceTangents(geometry:, uv:, negateSign:)` gives a geometry its `tangent`, by MikkTSpace,** as
    three.js r187's `BufferGeometryUtils.computeMikkTSpaceTangents`, whose generator the program hands in, where this
    library's is meshoptimizer's, vendored (kyoten's rendering.md § Decided, 2026-12-28, the owner's on which). A normal
    map is baked for these tangents, so it is drawn on them as its tool showed it.
    - They are worked from its positions, its normals and the texture coordinate set `uv`, the one its normal map is
      sampled at, where r187's is always the first. One it has not is a `TangentError`, `NoPositions`, `NoNormals` or
      `NoCoordinates`, and the geometry is left as it was.
    - `negateSign` negates each w: true where the coordinates' v runs down the image, glTF's way and r187's default, and
      false where it runs up it, as over a texture whose `flipY` is on.
    - A vertex is split, every attribute with it, where the triangles that share it need different tangents, as along a
      mirrored seam, and stays one where they do not. r187's leaves the geometry with no index, each corner a vertex.
    - Each corner of a triangle with area is within 0.05° of `mikktspace.c`'s, the algorithm's reference, but on
      slivers. A triangle with two corners at one point draws nothing and is left out, as is one with a corner past the
      vertices; a vertex no triangle uses takes +x and 1.
  - **`toTrianglesDrawMode(geometry:, drawMode:)` makes a strip or a fan triangles, in place,** as three.js r187's
    `BufferGeometryUtils.toTrianglesDrawMode` ("The conversion only rewrites the index, so the geometry is modified in
    place"; kyoten's rendering.md § Decided, 2026-12-14). `drawMode` is a `TrianglesDrawMode`, three.js's draw modes
    and glTF's primitive modes 4, 5 and 6: `Triangles`, `TriangleStrip` or `TriangleFan`. The renderer draws triangles
    alone, as WebGPU has no fan, so a geometry read as a strip or a fan is converted before it is drawn.
    - With no index, one is made of its vertices in order.
    - A fan's triangles are its first vertex and each next two, (0, i, i + 1). A strip's are each three in a row,
      (i, i + 1, i + 2), and for an odd i (i + 2, i + 1, i), so each keeps the winding of the first and none is culled.
    - Its groups are cleared, since they named the strip's or the fan's vertices, and its `version()` moves.
    - Fewer than three vertices leave an empty index, and no triangle. `Triangles` leaves the geometry as it is, and
      so does a geometry with no position and no index, which r187 returns with an error logged. One with an index
      and no position is converted through its index, as r187's.
    - An index keeps the type it came in, every value being one it held, where three.js's becomes uint16 or uint32 by
      its largest value. One made here is uint16, or uint32 where a vertex's number is 65,535 or more, as r187's
      `setIndex` of an array (`arrayNeedsUint32`).
  - **Every change moves its `version()`,** and a renderer writes its buffers again before the next draw on each device
    that drew it.
  - **A renderer binds its position, its normal, its colour, its tangent and its texture coordinate sets for now, each
    read as floats through `getComponent`;**
    every attribute is drawn in its own WebGPU format with GFX-2's next step. `positionAt`, `normalAt` and `uvAt` read
    a vertex.
  - **`vertexLayout()` says which of them it has beside its positions, a `VertexLayout`** (kyoten's rendering.md §
    Decided, area 3, item 3; 2026-12-14, the owner's entry on vertex colours): `normal()`, when its `normal` is three
    values for each vertex, `color()`, when its `color` is three or four for each, `tangent()`, when its `tangent` is
    four for each (2026-12-28, the owner's on tangents), and `uv(set:)` and `uvSets()`, its texture coordinate sets,
    three.js's `uv` for set 0 and `uv<n>` for set n, each two values for each vertex, any set, in the order of their
    numbers, where a material samples its textures at their channels (§ Textures; kyoten's rendering.md § Decided,
    2026-12-22, the texture path's first four questions, and 2026-12-25, a texture's `channel`). A `uv0`, or a set's
    number written with a leading zero, is no set, as TSL's `uv( 0 )` reads `uv`. One of another size, or for another
    number of vertices than the positions', is none the renderer can bind. `VertexLayout.of(normal:, color:, uvs:)`
    makes one with no tangent, its sets given in any order and each held once, and `VertexLayout.withTangent(normal:,
    color:, uvs:)` one with; `sameAs(other:)` says whether two are one layout. A material is compiled for each layout it
    draws (§ Materials), and a geometry uploads only what its layout has: its colours as four floats a vertex, a colour
    of three values taking an alpha of 1, as three.js binds an RGB colour to a `vec4` input, each set as two and its
    tangents as four, each a buffer of its own.
- **`BoxGeometry.make(width:, height:, depth:)` is three.js's box,** centred on the origin, and
  `BoxGeometry.withSegments(…)` cuts each face into a grid, a count below 1 taken as 1. Its faces are +X, -X, +Y, -Y,
  +Z, -Z, a group each with material indices 0 to 5, each vertex's UV 0 to 1 across its face, every triangle wound
  counter-clockwise seen from outside, as three.js r187's `buildPlane`. It keeps what made it (`width()`, …,
  `depthSegments()`).

## Materials

- **`Material` is the contract a mesh's look implements;** three.js's mesh materials are typed presets over it (area 3,
  item 2). It has six members:
  - `state()`, how it is drawn besides its nodes, its `MaterialState` (below);
  - `settings(into:)`, its settings declared with their values now, its textures among them, no `const fn`, since the
    renderer keeps each texture it declares and writes it, uploading it and letting its image go;
  - `shade(builder:)`, its typed nodes (§ Typed nodes);
  - `version()`, which moves whenever a setting changes;
  - `graphVersion()`, which moves whenever its nodes change, a slot set or cleared. A material whose nodes never change
    answers 0;
  - `gpuMut()`, what a renderer keeps of it.
- **A material's state is one value, `MaterialState`** (kyoten's rendering.md § Decided, 2026-12-14, a material's
  state): how it is drawn besides its nodes, each field holding three.js r187's default, as three.js's `Material` holds
  `side`, `blending`, `depthTest` and the rest for every material. `MaterialState.defaults()` is three.js's defaults. It
  holds `side`, `vertexColors` and `flatShading` now; a later state is a field added with three.js's default, so a
  program's own material, which answers `state()` with `MaterialState.defaults()` or a `MaterialState` it holds, takes
  it unchanged. A library material keeps three.js's property pair for each it has, `side()`/`sideMut()`,
  `vertexColors()`/`vertexColorsMut()` and `flatShading()`/`flatShadingMut()`, over the one it holds.
- **Which faces a material draws is its state's `side`, a `Side`, three.js's `side`** (kyoten's rendering.md § Decided,
  2026-12-13, what GFX-2's loader core draws): `Side::Front`, the faces wound counter-clockwise as seen, three.js's `FrontSide` and the
  default; `Side::Back`, the others, `BackSide`; `Side::Double`, both, `DoubleSide`. Each pipeline culls as three.js
  r187's WebGPU backend does: none under `Double`, else the back faces, a front face's winding flipped to clockwise under
  `Back` and for a mirrored mesh, the two flipping it back. On the face drawn the surface's normal faces the camera
  (`normalWorld()`, § Typed nodes). Each library material has `side()`/`sideMut()`. A change moves `graphVersion()`, since
  three.js keys a pipeline on `side`, and its WGSL and pipelines are the side's. A program's own material answers its
  side through `state()` and moves its `graphVersion()` when that changes.
- **Whether a material's colour takes the geometry's vertex colours is its state's `vertexColors`, three.js's
  `vertexColors`, off by default** (kyoten's rendering.md § Decided, 2026-12-14, the owner's entry on vertex colours).
  On, a library material multiplies its colour, the setting or the program's `colorNode`, by the geometry's `color`,
  linear, where the geometry has one, as three.js r187's `NodeMaterial` (`this.vertexColors === true &&
  geometry.hasAttribute( 'color' )`, then `colorNode.mul( vertexColor() )`) and glTF's `COLOR_0`, "an extra multiplier
  for the base color value"; a geometry with no `color` is drawn as with it off. Off, a geometry's colours are not read.
  An opaque material draws the colour's first three values; the fourth multiplies the material's alpha with its
  transparency. Each library material has `vertexColors()`/`vertexColorsMut()`, and a change moves `graphVersion()`. A
  program's own material reads `vertexColor()` (§ Typed nodes) where it wants it.
- **A library material's colour is multiplied by its instance's own,** `Instance.setColor`'s or `InstancedMesh`'s
  `setColorAt`'s, with no switch, as three.js r187's is by an object's `instanceColor` (`NodeMaterial.js:849-852`), over
  vertex colours by the two's product. It is compiled for such instances apart, so the WGSL of a material whose
  instances have none is what it was before any could. A program's own material reads `instanceColor()` (§ Typed nodes).
  The stand-in, drawn while a pipeline compiles, shows its own colour.
- **Whether each face is lit by its own normal is its state's `flatShading`, three.js's `flatShading`, off by default,
  and a geometry with no normals is shaded so whatever it says** (kyoten's rendering.md § Decided, 2026-12-14, the
  owner's entry on flat normals), as three.js r187's `isFlatShading()` (`material.flatShading === true ||
  geometry.hasAttribute( 'normal' ) === false`) and glTF's "implicit flat normals". The normal is worked out while the
  mesh is drawn, from how the surface's position changes across the screen (`normalFlat()`, § Typed nodes): the mesh's
  vertices and its index stay as they are, and no normal is read of it or bound. It faces the camera on either face, so
  `Side::Back` and `Side::Double` light a face seen from behind as one seen from the front, and a mirrored mesh as a
  plain one. `MeshStandardMaterial` has `flatShading()`/`flatShadingMut()`, and a change moves `graphVersion()`;
  `MeshBasicMaterial`, which reads no normal, has none, as three.js's has none. A program's own material lit by
  `normalWorld()` is shaded flat by its `state()`'s `flatShading` and over a geometry with no normals, as the
  library's.
- **A setting is a value, so changing one never compiles a shader,** and every mesh using the material draws with the
  change. The settings are declared apart from the nodes, so writing them after a change builds no node.
- **A renderer compiles a material once for each graph and each vertex layout it draws** (§ Geometry; kyoten's
  rendering.md § Decided, area 3, item 3, a pipeline keyed on the vertex layout, as three.js r187 keys a compile on the
  geometry's attributes): the first time a mesh of that layout draws with it, and again before its next draw once its
  `graphVersion()` has moved. It keeps the WGSL, and a program never says a material needs compiling. Two layouts it
  compiles to the same WGSL for, as a material that reads neither the normal nor the colour does for every layout, share
  one pair of pipelines. A material whose compile is refused draws nothing (§ Misuse).
- **`MeshBasicMaterial` is unlit:** every fragment its `color()`/`colorMut()`, white by default, opaque, times its map
  where it has one, times its occlusion where it has an `aoMap` or an `aoNode` (below), as three.js r187's
  `BasicLightingModel.indirect` multiplies it. Its nodes are three.js's: the colour setting as the fragment's colour, on
  every mesh's vertex stage. Part 2's golden holds them to the bytes its hand-written WGSL drew. Its settings are its
  colour, then its `aoMapIntensity` where its `aoMap` is drawn, then each map's matrix just before the map, `map`, then
  `aoMap`.
- **A library material's colour map is `map()`/`mapMut()`, three.js's `map`, an `Optional<Shared<Texture>>`, `None` by
  default** (§ Textures; kyoten's rendering.md § Decided, 2026-12-22). It is sampled at its texture's channel, through
  its texture's transform (§ Textures), by its texture's own sampler, and its colour multiplies the material's `color`, as three.js r187's
  `MaterialNode` (`colorNode.mul( this.getTexture( 'map' ) )`); a `colorNode` takes the place of both, as r187's
  `NodeMaterial`, and the map is then not bound; the vertex colours multiply what that gives. A colour map's
  `colorSpace` is `ColorSpace::SRGB`, as three.js's loaders set one. A change moves `version()` and `graphVersion()`,
  since the WGSL samples it; another texture in the place of one compiles to the same WGSL, and draws by the same
  pipelines.
- **A library material's ambient occlusion map is `aoMap()`/`aoMapMut()`, three.js's `aoMap`, an
  `Optional<Shared<Texture>>`, `None` by default, with `aoMapIntensity()`/`aoMapIntensityMut()`, 1 by default, and
  `aoNode()`/`aoNodeMut()`, an `Optional<FloatNode>`** (kyoten's rendering.md § Decided, 2026-12-25), on
  `MeshStandardMaterial` and `MeshBasicMaterial` alike. The occlusion, how much of the indirect light reaches the
  surface, is the map's red less 1, times `aoMapIntensity`, plus 1, sampled at its texture's channel by its texture's
  own sampler, as r187's `MaterialNode` (`this.getTexture( scope ).r.sub( 1.0 ).mul( this.getFloat( 'aoMapIntensity' )
  ).add( 1.0 )`); an `aoNode` takes the place of the map and its intensity, as r187's
  `NodeMaterial.setupAmbientOcclusion`, the map then neither bound nor its intensity declared. The map is declared
  after the colour map, as r187's `NodeMaterial.setup` builds the diffuse colour, then the occlusion, then the
  variants. An occlusion map's `colorSpace` is `ColorSpace::None`, as three.js's loaders set one. A change to the map
  moves `version()` and `graphVersion()`, to the intensity `version()` alone, and to the node `graphVersion()`.
- **`MeshStandardMaterial` is three.js's, glTF's metal-roughness.**
  - Its five values are property pairs with three.js r187's defaults: `color` white, `roughness` 1, `metalness` 0,
    `emissive` black and `emissiveIntensity` 1.
  - Its settings are those five, in that order, in 48 bytes: `color` at 0, `roughness` at 12, `metalness` at 16,
    `emissive` at 32 and `emissiveIntensity` at 44, and `aoMapIntensity` after them where its `aoMap` is drawn, and
    `normalScale` and `normalMapTurn` where its `normalMap` is; then its maps, each where it has one and no slot's node
    takes its place, in the order three.js r187 builds them, its `NodeMaterial.setup` the colour and then the occlusion,
    then `MeshStandardNodeMaterial.setupVariants` the metalness before the roughness
    (`MeshStandardNodeMaterial.js:149-162`): `map`, `aoMap`, `metalnessMap`, `roughnessMap`, `normalMap` and
    `emissiveMap`, each map's matrix, `<map>Transform`, just before it.
  - **Its roughness and metalness maps are `roughnessMap()`/`roughnessMapMut()` and
    `metalnessMap()`/`metalnessMapMut()`, three.js's, each an `Optional<Shared<Texture>>`, `None` by default** (kyoten's
    rendering.md § Decided, 2026-12-22, "the other maps following one at a time under three.js' names"). Each is sampled
    at its texture's channel by its texture's own sampler, as `map` is: its `roughness` times the roughness map's green,
    and its `metalness` times the metalness map's blue, as three.js r187's `MaterialNode`
    (`roughnessNode.mul( this.getTexture( scope ).g )`, `metalnessNode.mul( this.getTexture( scope ).b )`). glTF's
    metallic-roughness texture is both, one texture, as r187's loader assigns it, and each is bound on its own, as r187
    binds a texture node a map: one texture named by both is two bindings of one view and one sampler. A data map is
    read as it is, its `colorSpace` `ColorSpace::None`. A `roughnessNode` takes the place of the roughness and its map,
    and a `metalnessNode` of the metalness and its, as r187's `MeshStandardNodeMaterial.setupVariants`, the map then not
    bound. A change moves `version()` and `graphVersion()`, as `map`'s does.
  - **Its emissive map is `emissiveMap()`/`emissiveMapMut()`, three.js's, an `Optional<Shared<Texture>>`, `None` by
    default** (kyoten's rendering.md § Decided, 2026-12-22, "the other maps following one at a time under three.js'
    names"). It is sampled at its texture's channel by its texture's own sampler, as `map` is, and its colour multiplies
    `emissive` × `emissiveIntensity`, as three.js r187's `MaterialNode` (`emissiveNode.mul( this.getTexture( scope ) )`),
    added after the lights, as r187's `NodeMaterial.setupLighting` adds it. An emissive map's `colorSpace` is
    `ColorSpace::SRGB`, as three.js's loaders set one. An `emissiveNode` takes the place of the emissive, its intensity
    and its map, the map then not bound. A change moves `version()` and `graphVersion()`, as `map`'s does.
  - **Its normal map is `normalMap()`/`normalMapMut()`, three.js's, an `Optional<Shared<Texture>>`, `None` by default,
    with `normalScale()`/`normalScaleMut()`, an `F32Vec2`, 1 and 1 by default** (kyoten's rendering.md § Decided,
    2026-12-28, the owner's on tangents). It is sampled at its texture's channel, through its texture's transform, by
    its texture's own sampler, as `map` is: its red, green and blue, 0 to 1 for -1 to 1, are the surface's normal there
    in tangent space, x the way u grows, y up the image and z out of the surface, its x and y times `normalScale`, and
    a negative y for a map whose green points down its image. Up the image is the way v grows where the texture's
    `flipY` is on, and the way it falls where off, as a glTF's is, with tangents or none; r187 draws the latter upside
    down over a geometry with none, but for a mesh its glTF loader made (`GLTFLoader.js:3642-3646`). A normal map's
    `colorSpace` is `ColorSpace::None`, as three.js's loaders set one.
    - **Over a geometry with normals and tangents it is drawn on them, in MikkTSpace's frame** (`tangentSpaceNormal`, §
      Typed nodes), as glTF says and its tools bake; else by how its coordinates change across the screen, three.js
      r187's estimate, which needs no tangents and gives each triangle one frame.
    - **Its texture's transform turns the normal with the image.** Over tangents, which are the untransformed
      coordinates', the turn is worked once for the material, from the texture's matrix, and is exact where the
      coordinates are laid on the surface with no stretch; Khronos' renderer measures it on the surface at each pixel,
      and r187 does not turn it. The estimate reads the coordinates already transformed.
    - **Shaded flat** (`flatShading`), it is drawn on the geometry's tangents and the face's normal, as r187's.
    - A change to the map moves `version()` and `graphVersion()`, and to the scale `version()` alone.
  - Five slots replace a value with a node of the program's, as three.js's do, each an `Optional`, `None` giving the
    value back, and setting or clearing one moving `graphVersion()`:
    - `colorNode()`/`colorNodeMut()`, a `Vec3Node`, its diffuse colour, linear;
    - `roughnessNode()`/`roughnessNodeMut()` and `metalnessNode()`/`metalnessNodeMut()`, each a `FloatNode`;
    - `emissiveNode()`/`emissiveNodeMut()`, a `Vec3Node`, in place of emissive × emissiveIntensity × its `emissiveMap`;
    - `normalNode()`/`normalNodeMut()`, a `Vec3Node`, the normal it is lit by, in place of its `normalMap`, in world
      space and of length 1, where three.js's is in view space, since this renderer lights in world space.
  - **It is lit by three.js r188's physical model,** `PhysicalLightingModel` (§ Typed nodes), at its normal map's normal
    or its `normalNode`, else the surface's, in world space, its occlusion handed to the model's `indirect`, so it
    darkens the ambient light alone, a light surface less than a dark one, and never a directional light's, plus its
    emissive, opaque: as r188's
    `MeshStandardNodeMaterial`. With no light it draws its emissive alone, as three.js's does with none.

## Textures

kyoten's rendering.md § Decided, 2026-12-22, the texture path's first four questions, each as three.js r187 has it.

- **A `Texture` is an image and how a material samples it, three.js's `Texture`.** It is an asset, shared: a program
  makes it with `new`, every material holding its `Shared` samples it, and changing a setting changes them all.
  `Texture.make(image:)` holds an `@kama/image` `Image` in a source of its own; `Texture.sharing(source:)` one another
  texture holds, so one image sampled two ways is one GPU texture and two samplers.
- **Its settings are on it, with three.js r187's defaults** (`Texture.js`), each a property pair, and a change moves its
  `version()`:
  - `wrapS()`/`wrapSMut()` and `wrapT()`/`wrapTMut()`, a `Wrapping`, `Repeat`, `ClampToEdge` (the default) or
    `MirroredRepeat`;
  - `magFilter()`/`magFilterMut()`, a `MagnificationTextureFilter`, `Nearest` or `Linear` (the default), and
    `minFilter()`/`minFilterMut()`, a `MinificationTextureFilter`, `Nearest`, `NearestMipmapNearest`,
    `NearestMipmapLinear`, `Linear`, `LinearMipmapNearest` or `LinearMipmapLinear` (the default). `linear()`,
    `mipmapped()` and `betweenLevelsLinear()` read one as r187's WebGPU backend does;
  - `anisotropy()`/`anisotropyMut()`, 1 by default, which a sampler takes only where all three filters are linear, as
    WebGPU requires;
  - `colorSpace()`/`colorSpaceMut()`, a `ColorSpace`, `None` (the default), `SRGB` or `LinearSRGB`;
  - `flipY()`/`flipYMut()`, true by default: its image's rows flipped as it is uploaded, so the image's top is at v = 1
    on three.js's uvs. glTF's loader turns it off, since glTF's v = 0 is an image's top. False on a texture made of
    texture data, whose blocks cannot be flipped, so its top is at v = 0, as three.js's `CompressedTexture`;
  - `channel()`/`channelMut()`, a `uint32`, 0 by default: the texture coordinate set a library material samples it at,
    the geometry's `uv` at 0 and its `uv<n>` at n, any set, as r187's `Texture.channel` (`Texture.js:114-118`) and
    `TextureNode.getDefaultUV()` (`return uv( this.value.channel );`) (kyoten's rendering.md § Decided, 2026-12-25).
    Each map follows its own texture's. A material is compiled again before its next draw once one of its textures'
    channels moved, as r187's `RenderObject.getMaterialCacheKey` holds each texture's `channel`; r187 reads that key
    only once the material's version moved (`RenderObjects.js:156-158`), where here the channel moving is enough, as a
    texture's other settings are for its group. A program's own `texture(name:, at:)` samples where `at` says;
  - **its transform, as r187's** (`Texture.js:193-240`; kyoten's rendering.md § Decided, 2026-12-25):
    `offset()`/`offsetMut()`, (0, 0) by default, `repeat()`/`repeatMut()`, (1, 1), `center()`/`centerMut()`, (0, 0),
    the point it turns about, and `rotation()`/`rotationMut()`, 0, in radians, counter-clockwise, each an `F32Vec2` but
    the rotation; `matrixAutoUpdate()`/`matrixAutoUpdateMut()`, true; and `matrix()`/`matrixMut()`, an `F32Mat3`, the
    identity, which `updateMatrix()` makes from the four as r187's `Matrix3.setUvTransform` makes it, each number as
    r187 computes it. A library material samples each of its maps at its channel's coordinates times that matrix, as
    r187's `TextureNode.getTransformedUV` (`this._getMatrixUniform().mul( vec3( uvNode, 1 ) ).xy`), always, as every
    map of r187's library materials goes through it: the matrix the four make where `matrixAutoUpdate` is on, else
    `matrix()` as written. Where r187's renderer writes the matrix it makes into `matrix` as each object is drawn, a
    renderer here writes no texture's settings, so `matrix()` moves only when a program moves it. A program's own
    `texture(name:, at:)` samples at `at` alone, as r187's texture node given its coordinates does;
  - `generateMipmaps()`/`generateMipmapsMut()`, true by default: its mip levels made where its `minFilter` reads them
    (below); `name()`/`nameMut()`, "" by default, which moves nothing.
- **Its image is its `TextureSource`, three.js's `Source`:** `source()`/`sourceMut()`, the one source of every
  texture made `sharing` it; `image()`, an `Optional<Image>`, and
  `imageMut()`, which moves the source's `version()`, so a renderer uploads it again before its next draw, as three.js's
  `needsUpdate`, the image changed in place or replaced; `width()` and `height()`.
- **An image may still be on its way as its source is made,** a JPEG the browser is decoding (kyoten's rendering.md
  § Decided, 2026-12-26):
  - `TextureSource.decoding(request:)` takes `@kama/image`'s own `DecodeRequest`, `image::jpeg::request`'s, and
    `TextureSource.awaiting(request:)` an `Owned<ImageRequest>`, a contract of one method, `poll()`, giving a
    `DecodeStatus`, for anything else, such as a file fetched and then decoded;
  - `isPending()` says whether it still is, as it was last asked; `image()` is then None and `width()` and `height()` 0.
    A renderer asks as it draws, once a render however many materials sample it, so a program need not. One that waits
    before it draws calls `poll()`, true while the image is on its way;
  - **a mesh whose material samples an image on its way draws nothing until it is in,** then appears whole, where
    three.js r187 draws an empty texel in its place. It is counted in `info()`'s `skipped` and `misses`, whatever its
    `whileCompiling()`, which is about pipelines alone, and its pipelines are asked for meanwhile, so the two waits
    overlap. A material waiting for several images asks for all of them at each render;
  - **one that fails** leaves one white texel in its place, so what it is a map of draws as with no map, since every map
    of a library material multiplies. `failure()` says why, and a renderer names it once (§ Misuse);
  - `imageMut()` gives up an image on its way, and forgets a failure: the program's stands.
- **A source may hold texture data in place of an image:** `@kama/image`'s `TextureData`, what a KTX2 decodes to, in a
  format a GPU takes as it is, a quarter or an eighth of an image's memory (kyoten's rendering.md § Decided,
  2026-12-27). It is three.js's `CompressedTexture`, on the one `Texture`:
  - `TextureSource.holding(data:)`, and `Texture.holding(data:)` over it; `textureData()`, an `Optional<TextureData>`,
    and `textureDataMut()`, which moves the version as `imageMut()` does, each giving up what the other held;
    `isData()`. A texture made of it starts with `flipY` and `generateMipmaps` off, as `CompressedTexture`'s;
  - **its levels are its own,** each uploaded as it is, and none is made: one of a single level is sampled at that level
    whatever its `minFilter`. In `ColorSpace::SRGB` it is uploaded in its format's sRGB form, so its colour is read
    linear;
  - **its formats** are RGBA8, BC7, ETC2's RGB and RGBA, and ASTC 4x4. A cube map, an array or a 3D texture is not
    uploaded yet, blocks the device does not take are refused, and so is a size that is not a multiple of 4, of which
    WebGPU makes no compressed texture (§ Misuse). `image::ktx2::request` gives RGBA8 for that size, so a KTX2 never
    meets the last;
  - **`TextureSource.transcoding(request:)`** takes `@kama/image`'s `TextureRequest`, on its way as an image's request
    is;
  - a program with its renderer at hand asks for a KTX2 itself, `TextureSource.transcoding(request:
    image::ktx2::request(bytes:, options:))` with the renderer's `textureOptions()`. The texture is one device's choice:
    a renderer on another that does not take it refuses it.
- **`TextureSource.ofFile(file:, workers:)` keeps an image's file, a PNG's, a JPEG's or a KTX2's, until a renderer draws
  it** (GFX-27; kyoten's rendering.md § Decided, 2026-12-30, question 61), for a program that has the file before it has
  a renderer, or reads it on another thread. The three are told apart by their first bytes, and any other is refused as
  a PNG is, at its signature.
  - **The first renderer that draws it asks for it:** a PNG and a JPEG are decoded, at `@kama/image`'s default limits,
    and a KTX2 is transcoded for that renderer's own device; on the workers where it was handed some, natively, its mesh
    appearing once it is in. With none, a PNG on every leg and the other two natively are in at that render. On the web
    the browser decodes a JPEG and a worker of the page's transcodes a KTX2.
  - `file()` is its bytes, none once it was asked for, so a program can carry them to where they are drawn.
    `isUnasked()` says it waits for a renderer, and `isPending()` is true meanwhile: `poll()` asks for nothing.
  - One that does not decode is found then, and is drawn as one white texel, as any that fails.
    `TextureSource.tellsFailureMut() = false`, of any source, leaves saying so to the program, which asks `failure()`
    and can name the file, where a renderer cannot.
  - `TextureSource.ktx2(file:, workers:)` is the same of a KTX2's, by the name it had before `ofFile` took the others.
  - A program that makes no source of a file, and loads no glTF, links none of the decoders.
- **A source keeps its image once uploaded by default, and `keepsImageMut() = false` lets it go** (kyoten's rendering.md
  § Decided, 2026-12-22, the texture path's second question), so a program that does not read, change or upload it again
  halves what it costs, as Bevy's image without `RenderAssetUsages::MAIN_WORLD`. The switch is the source's, as Bevy's
  is its image's, since textures share a source. Its image goes once a renderer has it uploaded, or, the switch turned
  off after that, at the next render that draws with it, and `image()` is then None, `width()` and `height()` keeping
  its size; a renderer that would upload it again, laid out another way or on another device, draws nothing with it and
  says so once (§ Misuse), until `imageMut()` gives it a new image, which is uploaded and let go in turn.
- **A renderer uploads a source the first time it draws with it, on its own device, and again once its image changed,**
  one texture for each way it is laid out: its rows flipped or not, read as sRGB or not, and with mip levels or not. An
  image of bytes in `ColorSpace::SRGB` is uploaded as `rgba8unorm-srgb`, so it is read linear, filtered in linear light,
  as r187's `getFormat`; any other as `rgba8unorm`, read as it is. An image of 16 bits, a unorm's or half floats, is
  uploaded as `rgba16float`, core WebGPU's one filterable format of 16 bits, on every leg (kyoten's rendering.md
  § Decided, 2026-12-22): in `ColorSpace::SRGB` its colour made linear as it is uploaded, since a float format has no
  sRGB form, so it too is filtered and its levels made in linear light, its alpha as it is; otherwise as it is. A
  unorm's samples go through a table of their 65,536 values made once an upload, and a half float's in sRGB through
  one of every half. An image of one channel is grey and of two grey and alpha, as `@kama/image` holds them, and each
  is laid out as four, as a browser decodes one for three.js, since WebGPU has no swizzle on every device; its rows are
  flipped and widened in one pass over its samples. An image of 32-bit floats is not uploaded yet, and draws nothing
  (§ Misuse).
- **Its mip levels are made on the GPU where `generateMipmaps()` holds and its `minFilter` reads mip levels** (any but
  `Nearest` and `Linear`), as r187's (`GLTFLoader.js:3383`; `WebGPUTexturePassUtils.generateMipmaps`): levels down to
  1 x 1, floor(log2(max(width, height))) + 1 of them, as r187's `getMipLevels`, each after the first made by a render
  pass from the one above it, one triangle sampling it linearly at each of its texels' centres, through the texture's own
  format, so an sRGB texture's levels are made in linear light. The passes go in an encoder of their own, submitted
  after the upload, before any render samples them, and are made again with the texture once its image changed. A
  renderer makes their pipeline once for each format a texture made its levels in.
- **Each texture is sampled by its own sampler, made from its settings and shared by every texture of the same,** as
  r187's WebGPU backend keys them: its wrapping, its filters, the mip levels' filter read from its `minFilter`, and its
  anisotropy; the third coordinate clamped to the edge.
- **A material's group binds its textures as its WGSL declares them** (§ The compiler), its `i`th at 1 + 2i and its
  sampler at 2 + 2i. A renderer makes group 1's layout and the pipeline layout over it once for each number of textures
  a material binds, and makes a material's group again on its device when its version moved, when one of its textures'
  settings or images changed, or when the number it binds did. Its settings are then read and written again too, since
  they hold each texture's matrix, so a texture's transform moved after a draw draws at the next.

## Typed nodes

What a material's shader is written in (kyoten's rendering.md § Decided, GFX-1's question 2 and part 3's question).

- **One node type per WGSL type:** `FloatNode` (f32), `Vec2Node` (vec2f, a texture coordinate or two numbers read
  together), `Vec3Node` (vec3f, a colour or a direction), `Vec4Node` (vec4f), `Mat3Node` (mat3x3f) and `Mat4Node`
  (mat4x4f). Each implements the public node contract, `Node<T is This>`: `expr()`, `wgslType()` and
  `over(e:)`. So a program's own node type goes wherever the library takes a node, and a function generic over `Node`
  serves every type.
- **A node is a reference, as TSL's are.** Handing one on shares it, since each is `Copyable(bare: copy)` over a shared
  expression, so a node used twice is one expression.
- **A graph of any depth is freed,** from a to-do list and never a level of the stack a node, so a chain built in a loop
  is as long as memory takes: what a node holds, and a shader function's values and body, are taken out of it before
  its handle is let go.
- **Operators by operand type, as WGSL's:**
  - `+ - * /` between two nodes of a type;
  - a vector with a float, a float times a vector, and a number less a vec3;
  - a matrix times a matrix or a vec4;
  - a mat3 times a mat3 or a vec3;
  - unary `-`;
  - a number on either side (`0.5 * x`, `x + 1.0`).

  A float in a colour's place, or a vec4 used as a vec3, does not compile.
- **Parts:** a vector's `x()`, `y()` and `z()`, a vec3's `xy()`, and a vec4's `xy()`, `xyz()` and `w()`.
- **Made from numbers and parts:** `constant(value:)`, `vec2(x:, y:)`, `vec3(x:, y:, z:)` and `vec4(xyz:, w:)`.
- **WGSL's built-ins, typed:**
  - `dot(a:, b:)`, `cross(a:, b:)` and `normalize(v:)` on vectors;
  - `dFdx(v:)` and `dFdy(v:)` on any float type, how a value changes from a fragment to the next one to its right and
    to the next one up, as TSL's and GLSL's: WGSL's `dpdx(v)` and `-dpdy(v)`, since WGSL counts down the screen, as
    three.js r187's WGSL builder writes them. In the fragment stage alone, as WGSL's derivatives are;
  - on any float type, the result its type: `max(a:, b:)`, `min(a:, b:)`, `saturate(x:)`, `sqrt(x:)`, `exp2(x:)`,
    `pow(x:, power:)`, and `mix(from:, to:, by:)`, whose `by` is a float.
- **What the renderer gives every material,** as TSL's:
  - `positionLocal()` and `normalLocal()`, the vertex's position and normal in its mesh; over a geometry with no
    normal, `normalLocal()` reads (0, 1, 0), as r187's, which the renderer reports (§ Misuse);
  - `vertexColor()`, the vertex's colour, TSL's: the geometry's `color`, linear, a `Vec4Node`, its alpha 1 where the
    geometry holds three values a vertex; white over a geometry with none, as r187's `VertexColorNode`;
  - `instanceColor()`, the instance's own colour (§ The flat scene), TSL's: linear, a `Vec3Node`, the same over all its
    triangles, and white, `vec3f(1.0)`, for an instance with none. `builder.hasInstanceColor()` says whether it has one.
  - `uv(index:)`, one of the geometry's texture coordinate sets, TSL's `uv( index )`: its `uv` at 0 and its `uv<n>` at
    n, any set, a `Vec2Node`; zeros over a geometry without it, as r187's `AttributeNode`, which the renderer reports (§
    Misuse). kama has no default parameter values, so TSL's `uv()` is `uv(index: 0)`;
  - `texture(name:, at:)`, a texture the material declares (§ The compiler) sampled at `at` by its own sampler, as TSL's
    `texture( map, uv() )`: a `Vec4Node`, linear where the texture is in sRGB, in the fragment stage alone;
  - `modelWorldMatrix()` and `modelNormalMatrix()`, the object's world matrix, relative to the camera's cell (§ The flat
    scene), and its normal matrix, read in the vertex stage alone;
  - `modelPreviousWorldMatrix()`, the object's world matrix as of the previous frame, in the same space, read in the
    vertex stage alone: where a motion vector starts. An object that did not move, or was teleported, reads its world
    matrix;
  - `cameraViewProjectionMatrix()`, `cameraViewMatrix()`, world space to the camera's view space, and `cameraPosition()`,
    the camera's position in world space, each read by either stage from the frame;
  - `normalWorld()`, the surface's normal in world space: the normal matrix times the vertex's normal, through a varying,
    normalized, then negated on the face drawn where that is a back face, as TSL's `normalWorld` through three.js's
    `negateOnBackSide`: under `Side::Back` always, under `Side::Double` by `faceDirection()`, under `Side::Front` never.
    In the vertex stage it is negated under `Back` alone. In the fragment stage of a material shaded flat (§
    Materials) it is `normalFlat()`, which is not negated, as r187's `normalView` reads `builder.isFlatShading()`; in
    the vertex stage, and handed to a shader function there, it stays the vertex's;
  - `normalFlat()`, the normal of the face being drawn, in world space and of length 1, as TSL's `normalFlat`:
    `normalize(cross(dFdx(positionWorld()), dFdy(positionWorld())))`, one normal a triangle whatever normals its
    vertices hold, facing the camera whichever way the triangle is wound and whether or not its mesh is mirrored. TSL
    takes it from the position in view space and turns it to world space, which is the same vector, a rotation keeping
    a cross product;
  - `tangentGeometry()`, the vertex's tangent, as TSL's: a `Vec4Node`, the way the surface goes as u grows, and w, 1 or
    -1, the side its bitangent is on, `cross(normal, tangent) * w`; zeros over a geometry without one, which the
    renderer reports (§ Misuse);
  - `normalMap(map:, scale:, coordinates:)`, the normal a tangent-space normal map gives the surface, in world space and
    of length 1, as TSL's `normalMap( texture( map ), scale )`, for a `normalNode`: `map` its texel as sampled, `scale`
    a `Vec2Node`, and `coordinates` where it was sampled, a `Vec2Node`. TSL's reads the geometry's first set whatever
    the map is sampled at, which turns a map on another set wrong, and is in view space;
  - `tangentSpaceNormal(byTangent:, byEstimate:, coordinates:)`, what `normalMap` is made of, a normal in tangent space
    taken to world space, on a back face the front's negated, as r187's:
    - over a geometry with normals and tangents (`byTangents(with:, without:)`), `byTangent` in MikkTSpace's frame: the
      vertices' normal and tangent as they are interpolated, not of length 1, their cross product at the pixel times w,
      turned about where the object is mirrored, and only the sum made of length 1, as Khronos' renderer, Bevy and
      Filament do. r187 makes each of length 1 first, which skews a baked map where the vertices' normals diverge.
      Shaded flat, the face's normal takes the vertices' place;
    - else `byEstimate` in the frame `coordinates` give across the screen, r187's `TangentUtils.js`: how the position
      and the coordinates change to the next pixel across and down, u's and v's directions at a right angle to
      `normalWorld()` and of one scale; the surface's normal where the coordinates do not change. A geometry with
      tangents and no normals is drawn by it, as glTF says ("The provided tangents are ignored in this case");
  - `bySurface(smooth:, flat:)`, a number where the surface is shaded by its vertices' normals and another where each
    face is by its own, and `negateOnBackSide(v:)`, a vector negated on a back face, as TSL's;
  - `faceDirection()`, 1 on a front face and -1 on a back face, as TSL's `faceDirection`: -1 throughout under
    `Side::Back`, whose faces drawn are back faces, as three.js's `frontFacing` is false there, and 1 in the vertex
    stage, as it is true there. A shader function is handed it, refused otherwise. Where a module's fragment stage reads
    it, `fs` takes `@builtin(front_facing) facing: bool` and begins `let faceDirection = select(-1.0, 1.0, facing);`, so
    such a module passes one more value between its stages (below);
  - `positionWorld()`, the surface's position in world space through a varying, as TSL's `positionWorld`;
  - `dfg(roughness:, dotNV:)`, the DFG table at that point, its scale and bias, as three.js r187's `DFGLUT`: a typed
    function, `DFGLUT`, that samples the table. In the fragment stage alone, since WGSL samples a texture there only.
- **`varying(value:)` hands a vertex stage's value to the fragment stage,** interpolated, as TSL's `varying()`. A vertex
  attribute read in the fragment stage passes through a varying by itself. Two reads of a value written alike, every part
  of it, such as two calls of `normalWorld()`, share one varying, since a stage passes few; two `lit()` sums whose terms
  differ are two.
- **Three.js r188's physically based lighting** (kyoten's rendering.md § Decided, part 3's third part, and 2027-01-01 for
  the ambient light; its sources under three.js's MIT notice, THIRD-PARTY-NOTICES.md), the direct light's the same in
  r187:
  - its BSDFs, typed functions under three.js's names: `brdfLambert(diffuseColor:)` (`BRDF_Lambert`), `fSchlick(f0:, f90:,
    dotVH:)` (`F_Schlick`, Epic's spherical-Gaussian form), `vGgxSmithCorrelated(alpha:, dotNL:, dotNV:)`
    (`V_GGX_SmithCorrelated`, at least r187's `EPSILON`, 1e-6, below its fraction), `dGgx(alpha:, dotNH:)` (`D_GGX`) and
    `brdfGgx(lightDirection:, viewDirection:, normal:, f0:, f90:, roughness:)` (`BRDF_GGX`, its roughness at least 0.045);
  - `environmentBrdfMultiScattering(specularColor:, specularF90:, scaleBias:)` (`EnvironmentBRDF_MultiScattering`): how much
    of the light around it a surface's specular lobe reflects, scattered once and many times, `scaleBias` being `dfg`'s.
    **The average reflectance its bounces are multiplied by is held at 1,** which r188's is not: the same up to a colour of
    1, and past it a rough metal reflects the light times its colour, where r188's reflects 15 times the light at 1.5,
    without end at 1.55, and less than none at 2;
  - `reflectedDirection(normal:, toCamera:, roughness:)`, the way a surface's specular lobe looks, which a model asks
    `IndirectInputs.radiance` along: the view mirrored about the normal, leaning to it by the roughness to the fourth, of
    length 1, as r188's model and its `EnvironmentNode` have it;
  - `getRoughness(roughness:)` (`getRoughness`): at least 0.045, the geometry's own roughness added, and at most 1;
  - `getGeometryRoughness()` (`getGeometryRoughness`): how far the vertices' normal turns within a pixel, the largest change
    of it in view space, on any axis, from the pixel to the next across or down, so a highlight narrower than a pixel is
    spread to it and does not flicker. 0 where each face is shaded by its own normal, its material flat or its geometry
    with no normals, as r187's is but for rounding. On a flat face whose vertices have normals it is what rounding
    leaves, under 0.0000001 on SwiftShader, which can move a texel on the border between two levels by one;
  - `PhysicalLightingModel.make(diffuseColor:, roughness:, metalness:, normal:)`, a `LightingModel`, as r187's
    `PhysicalLightingModel` lights its standard material:
    - the roughness through `getRoughness`, the view direction towards `cameraPosition()`, and the DFG table read at the
      roughness and the view's angle;
    - `direct`: the light's irradiance at its angle, Lambert's diffuse less what the dielectric's Fresnel (F0 0.04)
      reflects, and GGX's specular with F0 mixed from 0.04 toward the colour by metalness, compensated for the energy
      multiple scattering loses;
    - `indirect`, diffused: the ambient irradiance through Lambert, less what the dielectric's specular lobe reflects,
      singly and multiply scattered;
    - `indirect`, reflected: the radiance along the mirrored view, leaning to the normal as the surface is rougher, times
      what a dielectric's lobe and a metal's reflect, mixed by the metalness. An environment's image joins it there;
    - its occlusion, where the material gives one: the diffused part's through r188's `multiBounceOcclusion` by the colour
      it diffuses, and the reflected part's own, `computeSpecularOcclusion` by its angle and roughness, through the same
      by its colour at normal incidence, so a light surface darkens less. Two things differ from r188: **an occlusion below
      0,** which an `aoMapIntensity` above 1 makes, is raised to no power, since WGSL defines none of a negative number;
      and where the material gives no occlusion the arithmetic is not written, r188's coming to between 1 and 1.0001.

    It lights in world space, where the lights are; r187 lights in view space, and the two agree but for rounding. A
    program's own material lights with it too. In the fragment stage alone, since it reads the DFG table.
- **A typed function is a `ShaderFunction`,** as TSL's `Fn(…).setLayout(…)`. It is written into a material's WGSL once,
  where the material reaches it:
  - a kama function makes one with `new ShaderFunction.make(name:)`;
  - it declares each parameter with the argument this call passes, `param(function:, name:, value:)`, which hands back
    a node of the argument's type to build the body from;
  - it returns `called(function:, body:)`, a node of the body's type.

  So a call cannot pass the wrong number or type of arguments, and the kama signature always matches the WGSL. The
  library's own shader functions (the BSDFs, the lights) are written so (part 3's question).
- **A lighting model says how light reaches a surface** (kyoten's rendering.md § Decided, part 3's third part: the owner's
  (A) of 2026-11-16), as three.js r187's `LightingModel` and Godot's `light()`. `LightingModel` is a public contract of
  two members, each giving a `ReflectedLight`, a diffuse and a specular `Vec3Node` (`ReflectedLight.of(diffuse:,
  specular:)`):
  - `direct(lightDirection:, lightColor:)`, what ONE directional light gives: its direction, towards the light and of
    length 1 in world space, and its linear colour × intensity;
  - `indirect(inputs:)`, what the indirect light gives, from one `IndirectInputs` (kyoten's rendering.md § Decided,
    2026-12-25, "One typed input"), as r188's lighting context hands each model its indirect inputs:
    - `irradiance()`, the scene's ambient lights' sum;
    - `radiance(direction:, roughness:)`, the light arriving along `direction`, away from the surface and of length 1 in
      world space, spread as a surface of `roughness` sees it: what a surface reflects, as r188's
      `radianceAt( direction, roughness )`. An ambient light's is its irradiance over π, whatever the two are;
    - `occlusion()`, how much of the indirect light reaches the surface, 1 unless the material sets `occlusionMut()`, and
      `occluded()`, whether it has.

    Each later indirect input, a light map's irradiance, joins the type, and an environment's image joins `radiance()`, so
    a model that does not read one is unchanged. `IndirectInputs.make()` makes one.

  `lit(model:, inputs:)` is the light leaving the surface under the scene's lights, as r187's `LightsNode` sums it: the
  direct and indirect diffuse parts, plus the direct and indirect specular parts, the direct ones summed over the
  scene's directional lights and the indirect ones from `inputs`. The compiler writes `direct` once, inside a loop over them (§ The compiler), so the number of
  lights is the scene's, read as the shader runs. A program's own model, a toon look or a vertex-lit one, is checked
  exactly as the library's, and `MeshStandardMaterial`'s physical model is built on it.
- **Programs write nodes in safe kama.** Only the compile is `unsafe`, since it tells nodes apart by where their
  expressions live.

## The compiler

`NodeBuilder` compiles a material, and a renderer runs it. It is made with the material's `MaterialSettings` and given
the material's nodes: `vertexPosition(node:)` and `fragmentColor(node:)`, as TSL's `vertexNode` and `outputNode`. Its
`wgsl()` is the whole shader module:

- **group 0, what the renderer gives:**
  - `frame`, at binding 0, read by both stages: the view-projection, `ambient` (the ambient lights' sum),
    `directionalCount`, `cameraPosition`, `exposure`, what the scene's light is scaled by, `cameraCell`,
    `cellSize` and `view`, 176 bytes;
  - `objects`, at binding 1: each record's `Object`, its `world`, `previous` and `normal` matrices, its `cell` and its
    `flags` (§ The flat scene); compiled for instances with colours of their own, the normal matrix's three columns,
    each with the colour's `red`, `green` or `blue` after it, handed to the fragment stage `@interpolate(flat)`;
  - `shown`, at binding 5, read by the vertex stage: the numbers of the records the view shows, a u32 each. A draw's
    `instance_index` is a place in it, and the stage's first line, `let object = shown[instance];`, is the record it
    draws, so one draw takes records wherever they lie (kyoten's rendering.md § Decided, 2026-12-29);
  - `objectShift`, `objectWorld` and `objectPrevious`, the functions that read a record's matrices relative to the
    camera's cell, which `modelWorldMatrix()` and `modelPreviousWorldMatrix()` call;
  - to a material that reads it, the DFG table, `dfgTable` (a `texture_2d<f32>` at binding 2), and its sampler,
    `dfgTable_sampler` (binding 3), which a sample is written with: `textureSample(dfgTable, dfgTable_sampler, uv)`;
  - to a material that reads the lights, `directionalLights` (binding 4, read by both stages), each a
    `DirectionalLight`, its `direction` and `color`.

  A material that samples nothing, or reads no light, declares neither;
- **the vertex's inputs:** its `position` at location 0, and its `normal` at location 1, its `color`, a vec4f, at
  location 2, and each texture coordinate set, a vec2f named as the geometry's attribute, at the next location from 3 in
  the order of their numbers, so a material reading `uv1` and `uv5` takes them at 3 and 4, then its `tangent`, a vec4f,
  at the next, each only where the vertex stage reads it and the geometry compiled for has it (§ Geometry's layout), as
  r187 takes an attribute where a node uses it. The sets have no bound of the library's: the device's
  `maxVertexBuffers`, 8 by default, is theirs, a pipeline past it refused by the device and reported (§ Misuse). A
  library material passes it only with vertex colours, tangents and its maps on five sets or more: its position, normal,
  colour and tangent take four. `reads()` says which, a `VertexLayout`, once `wgsl()` has run: what a pipeline of it
  binds;
- **the state and the geometry compiled for:** the renderer makes a builder for each layout a material draws,
  `NodeBuilder.drawing(settings:, state:, layout:)`, the material's `MaterialState` and the geometry's `VertexLayout`;
  `NodeBuilder.make(settings:)` is one for three.js's default state over a geometry with a position and a normal, and no
  colour. `isFlatShading()` says whether the surface is shaded flat, as TSL's `builder.isFlatShading()`: the state's
  `flatShading` is on, or the layout has no normal. `hasGeometryAttribute(name:)` answers for the layout, as TSL's, of
  the attributes the renderer binds: `position` always, `normal`, `color`, `tangent`, `uv` and each `uv<n>` by the
  layout. An attribute read that the geometry does not have is written as a constant in either stage, as r187's:
  `vec4f(1.0)` for the colour; `vec3f(0.0, 1.0, 0.0)` for the normal; zeros for the tangent and a texture coordinate
  set; and zeros of its type for one the renderer binds of no geometry, which a program's own `Expr` is. All but the
  colour are said in `warnings()`, each once, where r187 warns, and the WGSL is still the material's;
- **group 1, the material's settings and its textures:** one uniform block, `material`, which both stages may read, and
  each texture with its sampler, which a fragment stage samples.
  - `MaterialSettings` declares each setting with its value: `addFloat`, `addVec3`, `addColor` (linear) and `addMat3`.
  - It lays the block out by WGSL's rules for the uniform address space: an f32 on 4 bytes, a vec3f on 16, a mat3x3f on
    16 and 48 long, each column a vec3f and 4 bytes of padding, the block a multiple of 16 and never empty.
  - A material's nodes read a setting with `uniformFloat(name:)`, `uniformVec3(name:)` and `uniformMat3(name:)`.
  - A library material declares each map's texture's matrix (§ Textures) as `<map>Transform`, a mat3x3f, the name
    r187's `WebGLRenderer` gives it (`mapTransform`, `aoMapTransform`), just before the map itself.
  - `addTexture(name:, texture:)` declares a texture, a `Shared<Texture>` (§ Textures), and `textureCount()`,
    `textureNameAt(i:)` and `textureAt(i:)` read them back. The `i`th declared is written after the block,
    `@group(1) @binding(1 + 2i) var <name>: texture_2d<f32>;`, and its sampler, `<name>_sampler`, at `2 + 2i`, every one
    declared whether a node samples it or not, so the renderer's group of them is the module's. Which textures a
    material declares is part of its graph: one added or taken away moves its `graphVersion()`, and another in a place
    it declared its `version()` alone.
  - A texture and its sampler take two names of the module's own: a texture named as another, as another's sampler,
    with a sampler named as another texture, as a name the compiler writes, as a shader function, or as a WGSL built-in the shader calls, the compiler's own `max`,
    `select` and `textureSample` among them, is refused, and so is a sample of a texture the material does not
    declare.
- **each typed function the stages reach, once, its callees first;**
- **the varyings,** one location each, in the order the fragment stage reads them, after the clip position, which is
  `@invariant`: the depth prepass runs the vertex stage with no fragment stage, and the shaded pass tests Equal against
  what it wrote (§ The renderer);
- **the two entry points,** `vs` and `fs`:
  - a material that sets no vertex position has every mesh's: the view-projection, times the world matrix, times the
    vertex;
  - a material that sets no colour draws white;
  - **the fragment stage's output is kept at 0 or above and its light exposed:** `let shaded = max(colour, vec4f(0.0));`
    as three.js r187's (`vec4( outgoingLight, diffuseColor.a ).max( 0 )`, "force unsigned floats"), which the 16-bit
    float scene would otherwise keep, then `return vec4f(shaded.rgb * frame.exposure, shaded.a);`. `shaded` is a name
    the compiler writes, so a setting or a function may not take it.

**Its `generalWgsl()` is the material's general form** (kyoten's rendering.md § Decided, GFX-1's part 5, question 1,
Godot 4.7.2's): the same module with every option a pipeline would otherwise compile in read by the shader instead, so
one pipeline draws every variant, the same pixels more slowly, while a variant's own pipeline compiles (§ The renderer).
Today's one option is the cull flip of a mirrored mesh, by the material's side. Both are written in one pass, the first
time either is asked for, and its module differs from `wgsl()`'s in four places:
- one more varying after the material's own, `@location(n) @interpolate(flat) mirrored: u32`. With `front_facing`,
  which WebGPU counts as one of the values passed between the stages (`maxInterStageShaderVariables`, 16), a general
  form takes two more than its material, so a material passing 15 or 16 has none. Measured on wgpu-native and on Dawn,
  in Edge and in Chrome for Testing: 14 values have a general form, 15 and 16 none;
- the vertex stage's last write: `v.mirrored = objects[object].flags & 1u;`, its record's mirrored flag, the one the
  renderer reads;
- `fs` takes `@builtin(front_facing) facing: bool` and, after its `let shaded`, discards a face its material does not
  draw, so a texture sample stays in uniform control flow: under `Side::Front` a face that faces away,
  `if (facing == (v.mirrored != 0u)) { discard; }`, under `Side::Back` one that faces the camera, the test reversed, and
  under `Side::Double` none. Where it reads `faceDirection`, its let is `select(-1.0, 1.0, facing != (v.mirrored !=
  0u))`, the object's own winding. The depth prepass already leaves only the nearest faces, so the test decides only
  where a face and one facing away lie on one another;
- `fsCull`, the same test alone, the depth prepass's fragment stage with no colour target, so a face the material does
  not draw writes no depth.

`facing`, `faceDirection` and `fsCull` are names the compiler writes, so each is refused whichever form is asked for. A general form
calls no built-in of its own, so a program's function may be named `determinant`.

**A node used more than once in a function or a stage is written once, as a `let`** (`n0`, `n1`, …), so the WGSL reads
as written by hand. A number, a name, a parameter, an attribute and a varying read in the fragment stage are written where
they are used.

**A node used once is written inside the one that reads it, and a `let` once its WGSL would nest past 32 levels,** as
WebKit's parser counts them: a parenthesis, an index and a unary operator one level each, and a call two, its argument
list and the argument in it. Each browser refuses a statement nested past a depth of its own, WebKit's past 128, Tint's
(Chromium's) past 127 and naga's (Firefox's) about 200, and a graph read once all the way down would nest as deep as
it is. Past 32 so counted the node is a `let`, ThreeNative's rule and number, so no statement the compiler writes nests
near any browser's limit, however deep the graph: 300 rounds of `x + 0.25` are a `let` each 33 rounds, 99 nested
calls one each 17. A shader function's body and the lets inside the loop over the lights are written by the same rule.

**A graph is walked on lists the compiler keeps, never on the program's stack,** so a graph is as deep as the heap
takes: counting a scope's uses, taking a node's shape, asking whether a node reads a light, takes a derivative or
samples a texture, and writing the WGSL each keep the nodes still to do on a list of their own. A graph 200,000
operations deep, and 30,000 shader functions each calling the next in its body, compile in every build, a debug web
build on its 256 KiB stack too (§ Tests).

**Each node is looked into once, however many read it, and a shader function is written once,** so a compile's work
is counted in a graph's nodes and never in the ways through it: a graph whose every node is read twice by the next
compiles as fast as a chain. **A compile's time grows with its graph's size, never its square:** what it has met, a
node or a function by its identity, a shape or a name by its text, it finds in a hash map, and it writes its lets and
its functions into one text that grows in place. A graph of 32,000 parts compiles in under 6 times as long as 32 of
1,000 (§ Tests).

**A stage that reads the lights is written with one loop over the scene's directional lights,** for every light sum it
reads (the owner's (A) of 2026-11-16), in either stage:
- first a `let` for each part of the sums' terms that depends on no light, such as the surface's normal or a setting, so
  it is computed once whatever the number of lights; a leaf is written where it is read;
- then a `var` for each sum, and `for (var i = 0u; i < frame.directionalCount; i = i + 1u)`, whose own lets are the
  parts that depend on the light, each term added to its sum;
- then the rest of the stage, which reads each sum by its `var`. The lets, the sums and the index are named as lets are.

**A number is written as kama's shortest float32 digits,** a whole number with its `.0`. A WGSL compiler reads a literal
as an abstract float (a float64) and then rounds it to f32, and for one float32 in all 2,139,095,040 positive finite ones,
`7.038531e-26` (and its negative), those digits round to its neighbour that way. That one is written with its float64
digits, which a float64 holds exactly. Measured over every float32 (kyoten's `.scratch/gfx1-part3/numbers/`).

**What the compile refuses,** in `problems()`, each said once. A material with a problem draws nothing (§ Misuse):
- a value only the vertex stage has, read in the fragment stage;
- a texture sampled in the vertex stage, itself or by a function the vertex stage calls, where WGSL's `textureSample`
  cannot run;
- a derivative taken in the vertex stage, itself or by a function the vertex stage calls, where WGSL's `dpdx` and
  `dpdy` cannot run;
- a texture the renderer does not bind, and a sample with no coordinate, which a program's own `Expr` is;
- a program's own node of any other kind that takes arguments, made with `Expr.make`, which can give it none (an
  operator, a member, a varying, a derivative, a normal turned to the face drawn, a surface's normal and a sum over the
  lights), and a call of a shader function made so, which names none, each refused in words wherever the compile meets
  it first, where its arguments would have been read past their end;
- a function's parameter read outside its function;
- a vertex attribute or a varying read inside a function;
- two different functions of one name;
- a function that would hide a WGSL built-in the shader calls, a node's or the compiler's own, `max`, `select` and
  `textureSample`, whatever the nodes call, and one named `color`, `uv` or `uv<n>`, which the vertex stage's inputs
  would hide;
- a function, parameter or setting name that is not a WGSL name (a letter, then letters, digits and `_`), is a WGSL
  keyword, or is a name the compiler writes;
- a setting read that the material never declared, or read as another type, and a setting declared twice;
- a number WGSL cannot write (an infinity or a NaN);
- a light's direction or colour read outside the loop over the lights, as a model that keeps one from `direct` for later
  would, or a program's own light value made with `Expr.make`;
- the lights summed inside a model's `direct()`, by `lit()` called there or an earlier `lit()`'s result read there, and
  the lights read inside a shader function;
- a module a browser would refuse for its nesting: its first line nesting past 128 levels as Chrome's parser (Tint)
  counts them or as Safari's (WebKit) does, named with both counts and its first 48 characters. Both count a level at
  each open brace and at each statement. Inside a statement Tint counts one at each parenthesis, call, index, template
  list and unary operator, and WebKit one at each parenthesis, index and unary operator, two at a call, and one at an
  `array`'s count, every other template argument being a type to it. The module is read as both parsers read it, its
  comments and blank space counting nothing and its template lists found as WGSL's spec finds them. Since a node the
  compiler writes is a `let` past 32 levels (above), only a program's own name can nest so deep. The general form's
  deep lines are the module's own, so the module alone is counted.

WGSL's reserved words beyond its keywords are refused by the GPU's own compile, reported as every WGSL error is.

## The camera

- **`PerspectiveCamera.make(fovRad:, near:, far:)` is three.js's four but its aspect,** the vertical field of view in
  radians. Each is a property pair (`fovRadMut()`, …), and the projection follows a change with no update call.
- **Its aspect follows what it draws into, unless the program fixes it** (kyoten's rendering.md § Decided, GFX-1's part
  6, step 1's question 1): `aspect()` and `aspectMut()` are an `Optional<float32>`, `None` by default, when each render
  hands the camera the width over height of the target or window frame it draws into, as Bevy, Godot and Unity follow.
  Before its first render it is 1, three.js's default. A program that wants a fixed shape, a 2.39 letterbox or a split
  screen's half, sets one, which every render keeps, and `None` follows again, as Unity's `ResetAspect()`.
- **Depth is reversed, always** (GFX-1's question 1): `projectionMatrix()` is three.js r187's `makePerspective` with
  `reversedDepth`, mapping the near plane to 1 and the far plane to 0. `PerspectiveCamera.withInfiniteFar(fovRad:,
  near:)` sees to infinity: its far is +infinity, and its projection the limit.
- **It names the target it draws into,** `target()`/`targetMut()`, an `Optional<Shared<RenderTarget>>`. It looks down
  its -Z, and its view is its world matrix inverted with its scale taken out, as three.js's.
- **Its exposure is in EV100,** `exposure()`/`exposureMut()` (kyoten's rendering.md § Decided, part 4's question 3), as
  Filament, Bevy, Unreal and Unity HDRP set it: the scene's light is scaled by 2^−EV100 / 1.2.
  - **The default is `ev100For(exposure: 1.0)`, three.js's exposure of 1** (−log2 1.2, about −0.263), so a default
    light of intensity 1 looks as it does there. `ev100For(exposure:)` turns three.js's `toneMappingExposure` into EV100.
  - Named values, Bevy's: `ev100Sunlight()` 15, `ev100Overcast()` 12, `ev100Indoor()` 7 and `ev100Blender()` 9.7, Bevy's
    calibration to Blender's implicit exposure.
  - **The light is scaled before it is stored** (pre-exposure, as Filament, Bevy and Unreal): every material's output is
    scaled in its shader (§ The compiler), and so is the clear colour, so sunlight's 100,000 lux at EV100 15 stays well
    within a half float. It is the camera's, whatever its tone mapping, where three.js's `toneMappingExposure` is applied
    by the tone mapping alone.
- **Its tone mapping is its own,** `toneMapping()`/`toneMappingMut()` (the owner's (A), 2026-11-17), so two views of one
  scene can look different with nothing on the renderer to set and reset. A camera drawing into a 16-bit float target
  ignores it. `ToneMapping` (part 4's question 2):
  - **`BlenderAgX`, the default:** Blender's AgX view as Blender 5.3 shows it on an sRGB display, "AgX Base Rec.1886".
    The scene goes from linear Rec.709 into Linear FilmLight E-Gamut and an lg2 allocation over −12.47393 to
    12.5260688117 (Blender's `config.ocio`), is read from a 57³ table interpolated tetrahedrally, as OpenColorIO reads
    `AgX_Base_sRGB.cube`, and its value, Rec.1886-encoded, is decoded with its 2.4 power, so the target's sRGB encoding
    shows what Blender's display shows. A renderer makes the table the first time a camera uses it, `blenderAgxTable()`:
    the formulas of the script that made Blender's (EaryChow's AgX_LUT_Gen at `ab7415e`), worked in float64, each value
    stored as a half float, 1.48 MB in a 3D texture. They reproduce Blender's 185,193 entries to their 7-decimal
    rounding. Interpolating, rather than computing the formulas at each texel, is what Blender shows: between entries the
    two part by up to 22 steps on saturated colours with a channel near zero;
  - **`AgX`:** three.js r187's (`agxToneMapping`, from Filament), its exposure the scene's;
  - **`Neutral`:** Khronos's PBR Neutral, which shows a colour as it is painted: the 4 % a surface reflects head on is
    taken off, what is under 0.76 is then left as it is, and what is brighter is brought under 1, whiter the brighter it
    is. A pale surface in strong light goes white sooner than under Blender's AgX, and a strong colour keeps its strength
    longer;
  - **`None`:** the scene as it is, each channel clamped, as three.js's `NoToneMapping`.

## Reading a target back

- **`readRenderTargetPixels(target:)` starts a read and hands back a `PixelRead`** (part 1's question 6). kama has no
  promises, so the program polls it, as `@kama/gpu`'s requests are polled. `poll()` moves the device on itself, so a
  program never polls the device.
- **`poll()` says `PixelStatus::Pending`, `Ready(image:)` or `Failed(error:)`.**
  - The image is the target's size, straight alpha, top row first: `Rgba8Unorm` in sRGB from an 8-bit target, and
    `Rgba16Float` in linear sRGB from a 16-bit float target, its texels the scene's half floats as they are.
  - A read polled again after its image was handed over says `Failed(GpuError::Taken)`.
  - A read the device could not finish says the device's words.
- **Dropping a read while it is pending is safe,** and leaves the next read whole.
- Before a renderer made with a window has its GPU there is nothing to read, and the read fails.

## Reading the window back

**`readWindowPixels()` starts a read of what the window shows, a `PixelRead`** (kyoten's rendering.md § Decided,
GFX-1's part 6, step 1's third question, Bevy's way), polled as a target's is, until it hands back the image of the next
frame a render draws into the window: the window's size in device pixels, `Rgba8Unorm` in sRGB, straight alpha, top row
first, a BGRA frame's channels put in RGBA's order.
- **A render that draws nothing into the window leaves it pending:** the GPU not yet answered, a window of no area, or
  the output pass still compiling. Reads asked before one render each hand back that frame.
- **The frame read is drawn into a texture of the renderer's own, as Bevy's screenshot is:** the output pass writes it,
  in the window's size and view format, instead of the frame; it is copied into a buffer for each read held, and a
  full-screen pass draws it onto the frame, each texel read with `textureLoad` through the sRGB view both share, before
  the present. The window's frames stay render attachments alone, so a frame not read costs nothing, and no surface fails
  a read. A frame read costs that texture, made for the frame, and one pass. **The pass changes no byte:** an sRGB view
  decodes and encodes every 8-bit value back to itself, measured on every leg, hardware and software, for both formats
  (kyoten's `.scratch/s40/probe-roundtrip`), and on the web the page's canvas reads as the window read (§ Tests). While
  that pass compiles, the frame is drawn into the window directly and the reads wait, and `compile(scene:, camera:)`
  asks for it for a camera drawing into the window.
- **The renderer holds each read weakly,** so a read dropped before its frame costs nothing.
- **A read fails, at its first poll, on a renderer with no window** ("the renderer has no window"), on one whose GPU
  never came, and on one dropped before it drew the read's frame, which fails the reads it holds as it is dropped.

## Loaders

`graphics::loaders` holds the render-format loaders. A loader builds through the library's public API alone, so
whatever it does, a program can do too. Its JSON schema is a child module no program imports.

- **A loader never fetches.** A file a model names is read through the `Resolver` the program hands in: its
  `read(uri:)` gives the file's bytes or an `IoError`. The URI is relative to the model, and read as glTF's IRI, as
  three.js r187 reads it (kyoten's rendering.md § Decided, 2026-12-17): each `%XX` decoded, so `sub%20dir/a.bin` is
  asked for as `sub dir/a.bin`, and every other byte standing for itself, so a name in UTF-8, `Unicode❤♻Binary.bin`,
  or one with a space, `a b.bin`, is asked for as it is written, as the URL Standard's parser escapes such a byte
  rather than refusing it. A `%` without two hex digits after it is refused, and so is a name that does not decode to
  UTF-8. A data URI, its scheme in any case (`data:`, `DATA:`), is never asked for, since the loader decodes it.
  `NoFiles` refuses every read, for a model that names no file. `AssetFiles.beside(model:)` reads each through
  `std::asset`, beside the model `model`, an asset's name, as `resolveBeside` names it, and a URI that names no asset
  is `Unsupported`.
- **`resolveBeside(model:, uri:)` names the asset a URI names beside its model,** as three.js r187's
  `LoaderUtils.resolveURL` leaves it to the browser: the URI resolved against the model's name by RFC 3986 § 5.2, the
  assets' root its root (kyoten's rendering.md § Decided, 2026-12-21). A path from the root, `/g`, starts at the
  assets' root; dot segments are removed, one above the root left at it (§ 5.2.4); and an empty URI names the model
  itself. A URI with a scheme (§ 3.1: `https:`, `file:`, `C:`) or an authority (`//host`, § 3.2) names none, so it
  gives `None`. The URI is the one a resolver is asked for, its percent-escapes decoded, so its `?` and `#` are its
  name's own, as its spaces are, and a first segment with a `:` after its first character reads as a scheme: RFC 3986
  has such a file written `./a:b`.
- **`GLTFLoader.load(path:)` reads the model the asset `path` holds, as three.js's `load` but synchronous,** through
  `std::asset`, which reads a file packed with the program the same way on every host, natively beside the program and
  on the web preloaded with the page, its files read beside it through `AssetFiles`, then as `parse` reads it. It is
  for a one-shot program; a program that reads its models another way, as kyoten reads its content layer, calls
  `parse`. A model `std::asset` cannot read, one it does not have or a name it does not take, is refused as a `File`,
  naming it.
- **`GLTFLoader.parse(bytes:, resolver:)` reads glTF 2.0, as three.js's `parse`,** from a `.gltf`'s JSON or a `.glb`.
  It gives a `GLTF` or the `GLTFError` that says why not:
  - **a `.glb`'s chunks:** the first is the JSON and a BIN chunk may follow, which is the first buffer when that buffer
    has no `uri`. A chunk of any other type is skipped;
  - **the JSON, read into a typed schema.** What the loader does not read (`extras`, an unknown extension or member)
    is skipped;
  - **the asset's version:** glTF 2, of any minor version, with no `minVersion` past 2.0;
  - **`extensionsRequired`:** each must be one the loader reads: `KHR_lights_punctual`, `KHR_materials_unlit`,
    `KHR_materials_emissive_strength`, `KHR_texture_transform` and `KHR_texture_basisu` so far, as three.js r187 and
    Godot read a required one (kyoten's rendering.md § Decided, 2026-12-24, the owner's entry on unlit);
  - **its buffers,** each from the BIN chunk, a data URI (base64, or its text with each `%XX` decoded) or a file
    through the resolver,
    and each at least its `byteLength`;
  - **its images' files,** each image's that keeps no extension glTF-Validator keeps, through the resolver, for the
    rules its bytes break (`issues()`, below), and kept with a data URI's bytes as the buffers are, each read once,
    its decode reading them from there (kyoten's rendering.md § Decided, 2026-12-22). A file the resolver cannot give
    is named there, and refuses nothing.
- **`GLTFDocument.read(bytes:, resolver:)` reads a file as a document alone, with no GPU** (kyoten's
  content-delivery-tool.md § Decided, 2026-12-23), for a program that only needs to know what a model holds, such as a
  build tool checking the mesh a record names, as gltf-rs's `Gltf::from_slice` and glTF-Transform's `NodeIO.read` read
  one. It reads the file as `parse` does before building anything: its `.glb`'s chunks, its JSON, its version,
  `extensionsRequired` and its buffers, as above, then each reference and bound the file is held to before it is built,
  its nodes' and scenes', its meshes', cameras', lights', skins', animations', textures' and metadata's references, and
  each bufferView and accessor held to what it points into. A file it refuses `parse` refuses in the same words, since
  `parse` is this read, then its images' files, then the build. It reads none of the file's images, prints nothing and
  lists no issue. A `GLTFDocument` gives `asset()`, as `GLTF.asset()` gives it, and `meshNames()`, each mesh's name in
  the file's order, "" where it gives none, mesh i's at i as `GLTF.meshes()[i].name()` gives the mesh `parse` builds from
  it, a name two meshes give at each. **`nodes()` gives each node of the file, node i at i,** in a scene or in none
  (GFX-25; kyoten's components.md § Decided, 2026-12-28, questions 53 and 54): a `GLTFNode`'s `name()` as the file
  writes it, "" where it gives none, neither cleaned nor numbered as a built object's is; its `parent()` and its
  `children()`; the `mesh()`, `camera()`, `light()` and `skin()` it names, each by its index in the file; and its
  `position()`, `quaternion()` and `scale()` as `parse` places the object it builds, a matrix taken apart alike.
  **`scenes()` gives each scene,** a `GLTFScene`'s `name()` and its root `nodes()`, and `defaultScene()` the one
  `GLTF.scene()` gives, `None` for a file with none. So a tool names a model's parts, places them and refuses one the
  file does not hold, with no GPU. **`lights()` gives each `KHR_lights_punctual` light, light i at i, and `cameras()`
  each camera,** whether a node names it or none does (GFX-26; kyoten's components.md § Decided, 2026-12-28, question
  54), with glTF's defaults where the file leaves one out: a `GLTFLight`'s `name()` as the file writes it, its `kind()`,
  `Directional`, `Point` or `Spot` with its cone, its `color()`, linear, its `intensity()`, and its `range()`, `None`
  where it reaches to infinity and for a directional light, whatever the file writes; and a `GLTFCamera`'s `name()` and
  its `projection()`, a `GLTFPerspective`, its aspect ratio and its far plane `None` where the file gives none, or a
  `GLTFOrthographic`. Each is what `parse` builds, or names in `notDrawn()`. **`files()` lists each file the document
  names** (GFX-24; kyoten's content-delivery-tool.md § Decided, 2026-12-25, question 49): each buffer's and each image's
  path as `parse` asks its resolver for it, its uri percent-decoded, its buffers' first, each path once, where it is
  first named, for a program to resolve beside the model as `resolveBeside` does, such as a build that lists and hashes
  a model's files with no GPU. A data URI, an image held in a buffer view and a `.glb`'s BIN chunk name none, nor an
  image `parse` never reads from a file: one whose uri does not parse or decode, or that keeps an extension
  glTF-Validator keeps; an image the resolver cannot give is listed, since `parse` asks for it. A program that reads
  documents alone builds with no `webgpu`: the read and every file it imports name no GPU type, since kama reaches a
  package's files by what each imports (`examples/inspect`).
- **`GLTF` is what `parse` gives:** `asset()`, the asset's `version()`, `generator()`, `copyright()` and `minVersion()`
  as three.js's `gltf.asset`, "" where the file gives none; and `parser()`, the `GLTFParser` that read it.
  `loadBuffer(bufferIndex:)` gives a copy of a buffer's `byteLength` bytes, as three.js's gives its buffer.
- **`GLTFParser.loadAccessor(accessorIndex:)` gives an accessor as a `BufferAttribute`, as three.js's `loadAccessor`,**
  in its own component type (5120 int8 to 5126 float32), its item size its type's (SCALAR 1, VEC2 to VEC4 2 to 4,
  MAT2 4, MAT3 9, MAT4 16), normalized as it says:
  - **its bufferView's values,** read an element a `byteStride` when the view gives one, so an interleaved neighbour
    is skipped, else tightly packed. A byte or short matrix's columns start on 4 bytes, as glTF lays them out, and its
    padding is skipped. The values are copied out, so the attribute holds its own;
  - **zeros with no bufferView,** refused when the allocator has no room for them;
  - **its sparse values written over them,** each at its index.
  Every bufferView, then every accessor, each in the file's order, is checked as the file is read, whether or not
  anything reads it, as glTF-Validator and glTF-Transform check every one (kyoten's rendering.md § Decided, 2026-12-18),
  so whether a file loads does not depend on what the library draws yet, and the same checks hold an accessor
  `loadAccessor` reads. A value glTF forbids is refused as `Invalid` at its pointer:
  - a `componentType` or `type` that is none of glTF's;
  - a float or 32-bit integer accessor that is `normalized`;
  - a `count` below 1;
  - a `byteOffset` that is negative, past its bufferView's end, or, with its bufferView's own, not a multiple of its
    component's bytes;
  - elements that run past the bufferView's end;
  - a bufferView whose buffer is not there, whose `byteOffset` and `byteLength` run past the buffer's end, or whose
    `byteStride` is not a multiple of 4 from 4 to 252 or is less than the accessor's element;
  - a sparse `count` outside 1 to the accessor's;
  - sparse indices that are not unsigned, or that do not increase, or that reach past the accessor's count;
  - sparse indices or values that run past their bufferView's end.
- **`GLTF` gives the file's scenes, as three.js's `gltf.scene` and `gltf.scenes`.** `scenes()` gives each scene in the
  file's order as a `Group` holding its root nodes, since three.js's `loadScene` gives a `Group`, not a `Scene`, each
  the file's own. `scene()` gives the scene the file's `scene` names, or with none the first, and `None` for a file with
  no scenes. Both are read, and `scenesMut()` and `sceneMut()` hand back the same `Group`s writable, to change or to add
  to a program's own `Scene`. Only nodes a scene reaches are built, as in three.js. A node is built as
  three.js's `_loadNodeShallow` builds it, its children under it in the file's order, of its objects in three.js's
  order: its mesh's object, its camera and its `KHR_lights_punctual` light, each where it has one. A node of one object
  is that object; of several, a `Group` of them, each at the `Group`'s origin and keeping its own name; and of none, a
  `Group`, where three.js makes an `Object3D`. A perspective camera is a `PerspectiveCamera` of glTF's `yfov`, `znear`
  and `zfar`, its far plane at infinity where the file gives no `zfar`, and its `aspect()` the file's `aspectRatio`,
  `None` where it gives none, so it follows its target (kyoten's rendering.md § Decided, 2026-12-14). A directional
  light is a `DirectionalLight` along its own -Z (`LightAim::AlongNegZ`), its node's transform aiming it, of the file's
  linear colour and its intensity as given, white at 1 where the file gives none, at its node's origin, as three.js's
  `_loadLight` makes it. An orthographic camera and a point or spot light are a `Group` standing in for three.js's
  `OrthographicCamera`, `PointLight` and `SpotLight`, placed and named as it is, until the renderer draws them. A mesh's
  object is three.js's
  `loadMesh`'s: for one primitive its `Mesh`, and for several an unnamed `Group` of their `Mesh`es in order, each
  drawing its primitive's `geometry()` and `material()`. A point or line primitive is a `Group` standing in for
  three.js's `Points`, `LineSegments`, `LineLoop` or `Line`, placed and named as it is, so its node keeps its place and
  its children, until the renderer draws points and lines. A mesh, camera or light more than one of the file's nodes
  uses, reached or not, as three.js's `_markDefs` counts them, is a copy at each, as its `_getNodeRef` makes it, a
  mesh's copies sharing its geometries and materials. Each node is:
  - **placed as three.js places it:** by its `translation`, `rotation` and `scale`, with glTF's defaults where it gives
    none; or by its `matrix`, taken apart as three.js's `Matrix4.decompose` takes it, a negative determinant negating
    the x scale, and the rotation taken as its `Quaternion.setFromRotationMatrix` takes it, sign and all. A rotation is
    made unit, where three.js keeps one within the validator's slack as written;
  - **named as three.js names it,** through its `createUniqueName`. The name is sanitized as
    `PropertyBinding.sanitizeNodeName` does: each whitespace character, as JavaScript's `\s` matches it, becomes `_`,
    and each of `[`, `]`, `.`, `:` and `/` is dropped. A repeat gains `_1`, `_2` and on, counted for each sanitized
    name. A scene is named before its nodes, and a node before its children. A node or scene with no name, or the name
    "", is named "" and takes nothing from the count. A node's camera is named after the node, where the file names
    the camera, at the first node that uses it, as three.js's `loadCamera` names it; then its light, by its name, or
    `light_` and its index where the file gives none, as `_loadLight`; and each camera no scene reaches once the walk
    ends, as three.js's `getDependencies( 'camera' )` loads them. A mesh's objects are named once every scene's, node's
    and camera's name is taken, as three.js names them once the mesh loads, the meshes in the order the walk first
    meets them: each primitive's object by the mesh's name, or `mesh_` and its index where the file gives none, made
    unique. A copy's top object, a camera's and a light's too, gains `_instance_` and its use, counted in the walk's
    order, as `_getNodeRef` names it, and a `Group`'s `Mesh`es keep their names. A node the file names is named so over
    its object's name where it is one object;
  - **built in each scene that lists it,** under the name it was first given, as three.js clones a node into a second
    scene.
- **`GLTFLoader.loadCameras()` and `loadLights()` say whether a file's cameras and lights are built,** true by
  default, as Bevy's `load_cameras` and `load_lights` and glTFast's `InstantiationSettings.Mask` (kyoten's rendering.md
  § Decided, 2026-12-16). Off, for a model placed in a program's own scene such as a prop, a node is built as if it had
  no camera, or no light: `cameras()` or `directionalLights()` is empty and no camera or light takes a name. The file's
  cameras and lights are checked either way, so a file loads alike with them on or off.
- **`GLTFLoader.loadTextures()` says whether a file's texture maps are made,** each map's image decoded and set on its
  material as a `Texture`: true by default, as every peer draws them, and off (`loadTexturesMut() = false`) for a read
  that draws none, a server's or one for colliders alone (kyoten's rendering.md § Decided, 2026-12-26). Off, no image
  is decoded and no material holds a map, as Godot's `HANDLE_BINARY_IMAGE_MODE_DISCARD_TEXTURES` leaves a material
  none, and each map the library would have drawn is in `notDrawn()` as `NotLoaded`. The file is checked alike, its
  images' headers read, but an image that does not decode is not found, since no decode reads it.
- **`GLTF.imagesPending()` says how many of the file's images are still on their way,** each asked for as it is called: 0
  once every one a map samples is in (kyoten's rendering.md § Decided, 2026-12-26). `load` and `parse` give the model at
  once, as Filament's `asyncBeginLoad` does, where three.js r187, Babylon.js and PlayCanvas give it once every texture is
  in. A PNG is decoded inside them on every leg, and a JPEG natively, so natively it is 0 unless the loader was handed
  workers; on the web the browser decodes a JPEG a frame or more later. A renderer asks for each as it draws (§ Textures), a mesh appearing once its
  maps are in, so a program that keeps the scene and drops the `GLTF` still gets them, and only one that waits for the
  whole, a loading screen or one that adds the model to its scene at 0, calls this. An image the browser refuses, or a
  worker finds does not decode, is found here: `IMAGE_DATA_INVALID` at it joins `issues()`, printed as the loader prints
  the others, and it draws as no map. A KTX2 that waits for a renderer to draw it (below) is not counted, since nothing
  has asked for it, so a program that waits for 0 before it adds the model to its scene waits for no such one.
- **`GLTFLoader.detectSupport(renderer:)` tells the loader which compressed textures the renderer's GPU takes,** as
  three.js's `KTX2Loader.detectSupport` (kyoten's rendering.md § Decided, 2026-12-27, the owner's "Both: told, else
  first draw"). Told, each KTX2 a map samples is transcoded from the load on, as any image is decoded: natively before
  `load` and `parse` return, or on the loader's workers, and on the web by a worker of the page's, `imagesPending()`
  counting it. False where the renderer's GPU has not answered yet, and then nothing changes. Told nothing, a file loads
  alike, where three.js throws: each KTX2 waits for the first renderer that draws it (§ Textures, `TextureSource.ofFile`),
  which has it transcoded for its own device, and one that does not decode is found by `imagesPending()` once it was
  drawn.
- **`GLTFLoader.decodeImages()`, true by default, says whether a file's images are decoded as it is read** (GFX-27;
  kyoten's rendering.md § Decided, 2026-12-30, question 61). Off, every map is made as with it on, its settings, its
  sharing and its mesh's tangents, and each image's source keeps its file (§ Textures, `TextureSource.ofFile`), on the
  loader's workers once it is asked for. So a program reads a model on a thread with no renderer and carries each
  image's `file()` to the one that draws, as Filament's gltfio hands an image's bytes to a `TextureProvider`.
  `imagesPending()` counts none of them, `detectSupport` changes nothing, and an image that does not decode is found by
  `imagesPending()` once it was drawn.
- **`GLTFLoader.setWorkers(workers:)` hands the loader threads to decode a file's images on,** natively (kyoten's
  frame-phases.md § Decided, 2026-12-27, question 11). It is opt-in: this package starts no thread by itself, and a loader
  handed none decodes each image before `load` and `parse` return, so a program that loads a model and draws one frame has
  its maps in that frame. Handed some, each image a map samples, a JPEG or a PNG, is a job of its own, and the model is
  given with all of them on their way, whatever a thread has already done, so what `issues()` says as the file is read
  hangs on no thread's speed. `imagesPending()` counts them, and one that does not decode is found there. The loader and
  the program may let go of the workers at once: each image holds them until it is in. On the web they are not used, since
  the browser decodes a JPEG off the page's thread, and a PNG is decoded as the file is read.
  - The workers are any type that implements `@kama/image`'s `Workers`, so a program with threads of its own, as kyoten
    has, hands those over, one set for every package.
  - **`WorkerThreads` is a set ready made** for a program with none, `Shared<WorkerThreads> w = new WorkerThreads.make();`:
    a quarter of the cores and at least one, as Bevy's pool for work that spans frames, or `of(threads:)`, at least one.
    Its threads start at its first job. `run(job:)` never waits, however many jobs are queued, and each is run once, in the
    order they came. Dropping the set drops the jobs no thread has begun, whose images then fail as "not run", and waits
    for those that are running. `threads()` says how many it has and `started()` how many have started, both 0 on the web,
    where `run` runs the job at once. They are not kama's job pool, whose threads a frame's own parallel work waits for.
- **`GLTF.cameras()` and `directionalLights()` list the cameras and the suns the file's scenes hold,** one for each node
  that uses one, a copy included, in each scene that holds the node, in the walk's order, as glTFast's
  `SceneInstance.Cameras` and `Lights` and Filament's `getCameraEntities()` and `getLightEntities()` list them. Each
  entry is the scene's own object, and `camerasMut()` and `directionalLightsMut()` give a list of writable handles to
  them, so a program draws through a loaded camera or changes a loaded sun. `cameraIndexOf(object:)` and `lightIndexOf(object:)` give the file's camera or light an
  object was built from, a stand-in's too, and `None` for any other, as `nodeIndexOf` gives its node. **Departure:**
  three.js's `gltf.cameras` holds one camera for each of the file's, so for a camera two nodes use its entry is in no
  scene, and it lists no light.
- **`GLTF.nodeIndexOf(object:)` gives the glTF node an object was built from,** as three.js's `parser.associations`
  give its `nodes`, and **`meshIndexOf(object:)` and `primitiveIndexOf(object:)` the mesh and the primitive,** as they
  give `meshes` and `primitives`: a mesh's `Group` has its mesh and no primitive, and a primitive's object both, so a
  program reaches a scene object's geometry and material through `meshes()`. Each gives `None` for a scene's own
  `Group` or an object the file did not make. **Departure:** each answers for every scene's objects, clones included. three.js keeps the last scene's alone, since each `loadScene`
  replaces `parser.associations` with its own scene's, and keeps none for a node it cloned. It searches the objects
  built, since kama has no map key for a handle's identity.
- **`GLTF` gives the file's meshes and materials, each at the file's index,** as Bevy's `Gltf.meshes` and
  `Gltf.materials`, Godot's `GLTFState.get_meshes()` and `get_materials()`, and glTFast's `GetMeshes()` and
  `GetMaterial(index)` give them:
  - **`materials()`:** material i at i, each the file's own material, which a program changes through
    `materialsMut()`, as `camerasMut()` gives its cameras; a `GLTFMaterial`, typed, as `AttributeArray` holds a typed array, so a reader takes each case and
    none draws an unlit file lit (kyoten's rendering.md § Decided, 2026-12-24, the owner's entry on unlit):
    `Standard(material:)`, a `MeshStandardMaterial`, or `Basic(material:)`, the `MeshBasicMaterial` an unlit material is
    drawn as. Its `material()`/`materialMut()` is the material it draws with, as a `Mesh` holds it. **A material giving
    `KHR_materials_unlit`** (`{}` included, whether or not `extensionsUsed` lists it, as its other extensions are read)
    is `Basic`, as r187's `GLTFMaterialsUnlitExtension` makes it (`GLTFLoader.js:821-855`): its `color` the
    `baseColorFactor`, linear, its `map` its base color texture as below, its side as `doubleSided` says and its
    `vertexColors` as below; the rest of the material, which the extension's spec makes "only fallbacks", is read for
    its refusals and issues alone, and its metallic-roughness, normal, occlusion and emissive textures are not decoded,
    nor its occlusion's `strength` its `aoMapIntensity`, as r187 gives a `MeshBasicMaterial` no `aoMap`. **Every other
    is `Standard`,** a `MeshStandardMaterial` of its factors as three.js's `loadMaterial` makes it. Each is the one
    object every primitive naming it draws, so a change to it reaches each. `baseColorFactor` is its `color` and
    `emissiveFactor` its `emissive`, both linear, as `Color.fromLinear` takes them; `metallicFactor` and
    `roughnessFactor` are its `metalness` and `roughness`, 1 each where the file gives none; its occlusion texture's
    `strength` is its `aoMapIntensity`, 1 where it gives none, set whether or not the map is drawn, as r187 sets it
    beside the map it assigns (`GLTFLoader.js:3788-3796`; kyoten's rendering.md § Decided, 2026-12-25); its normal
    texture's `scale` is its `normalScale`, along x and y alike, 1 where it gives none, and set the same way; its
    `KHR_materials_emissive_strength`'s `emissiveStrength` is its `emissiveIntensity`, 1 where it gives none, as r187's
    extension reads it (`GLTFLoader.js:877-891`), whether or not `extensionsUsed` lists it, as r187's
    `getMaterialExtension` reads one (kyoten's rendering.md § Decided, 2026-12-23); `doubleSided` makes its side
    `Double`, else `Front`. Each is read as it is written, one outside its range an issue and drawn. Its alpha,
    `alphaMode` and `alphaCutoff` are read and not yet drawn: every material draws opaque until the renderer draws
    transparency. **`vertexColors` is on** for a material a primitive with `COLOR_0` draws, where three.js draws a copy
    of it made for that primitive's flags (`assignFinalMaterial`). A geometry with no `color` draws as with it off, so
    one material serves both. **Its base color texture is its `map`** where the texture's image is a PNG, a JPEG or a
    KTX2 (below), as its bytes say, as three.js r187's `loadTexture` and `assignTexture` make it (kyoten's rendering.md
    § Decided, 2026-12-22): the image decoded by @kama/image at its default limits from the bytes its issues are read
    from, its file's, its data URI's or its view's, a JPEG on the web, and any on a loader's workers, still on its way
    (`imagesPending()`); its rows not flipped (`flipY` off), as glTF's images are; in sRGB; filtered and wrapped as its
    sampler's `magFilter`, `minFilter`, `wrapS` and `wrapT` say, read as r187's `WEBGL_FILTERS` and `WEBGL_WRAPPINGS`
    read their GL codes, a member left out or outside them `Linear`, `LinearMipmapLinear` and `Repeat`, and a magFilter
    of a mipmap filter's code nearest or linear as r187's WebGPU backend samples it; its mip levels made where its
    minFilter reads them; and named by its texture, else its image, else its image's uri but a `data:image/` one. **Its
    metallic-roughness texture is both its `roughnessMap` and its `metalnessMap`,** one `Texture`, as r187's
    `assignTexture` makes both (`GLTFLoader.js:3724-3727`), made as a base color map is but read in no colour space, as
    r187 sets none for it. **Its occlusion texture is its `aoMap`,** made as a base color map is, in no colour space, as
    `assignTexture` makes it (`GLTFLoader.js:3788-3796`), so a packed occlusion-roughness-metallic image of one sampler
    is one `Texture` for the three maps. **Its normal texture is its `normalMap`,** made as a base color map is, in no
    colour space, as `assignTexture` makes it. **Its emissive texture is its `emissiveMap`,** made as a base color map
    is, in sRGB, as `assignTexture` makes it (`GLTFLoader.js:3807-3809`). A map's `texCoord` is its texture's `channel`,
    any set, as `assignTexture` sets it (`:3529-3532`, kyoten's rendering.md § Decided, 2026-12-25). A texture of one
    image, one sampler, one colour space and one set is one `Texture`, whichever textures and materials name it, so a
    base color map and an emissive map of one image and sampler share it, and an image of two samplers two `Texture`s
    sharing its `TextureSource`, as r187's caches give them; an image and sampler named as a colour map and as a
    metallic-roughness map is a `Texture` for each colour space, sharing its source, as Filament's caches give them, so
    each map reads its bytes as glTF means them (the owner, kyoten's rendering.md § Decided, 2026-12-23), where r187
    shares one `Texture` in sRGB; and one image and sampler on two sets is two `Texture`s sharing its source, as r187
    clones one for a set past 0. **The image is the KTX2 the texture's `KHR_texture_basisu` names** where the file lists
    the extension, as r187's `GLTFTextureBasisUExtension` reads it first (`GLTFLoader.js:1503-1547`), and else the
    texture's `source`, the one glTF gives a client that reads none of its extensions; a KTX2 that is a texture's
    `source` is not drawn. Its texture is made as any other's, with its mip levels the file's own and none made. **A map
    under a `KHR_texture_transform` the file lists in `extensionsUsed`** is drawn through it, as r187's `extendTexture`
    sets it on the map's texture (`GLTFLoader.js:2091-2150`; kyoten's rendering.md § Decided, 2026-12-25): its `offset`
    the texture's `offset`, its `scale` its `repeat`, its `rotation` its `rotation`, and, where it gives a rotation,
    glTF's T * R * S its `matrix`, `matrixAutoUpdate` off, where three.js makes T * S * R; its `texCoord` the texture's
    channel in place of the map's. One image, sampler, colour space, set and transform is one `Texture`, so a transform
    that changes nothing keeps the map's texture, as r187's return for one does (issue #21819), and two transforms of
    one image two `Texture`s sharing its source, where r187 clones one for each map. A file that requires it is read.
    One it does not list is not read, as r187 reads none. A map of another image, of a PNG, a JPEG or a KTX2 that does
    not decode as the file is read, of a `texCoord` no `uint32` holds, or through a listed transform whose `offset` or
    `scale` is not 2 numbers, which `issues()` names as glTF-Validator does, or whose number is past float32's range, is
    no map, and `notDrawn()` lists it, as it lists every other map, an image that does not decode `IMAGE_DATA_INVALID`
    at it in `issues()`;
  - **`defaultMaterial()`:** glTF's default material, `Standard`, as three.js's `createDefaultMaterial` makes it (white,
    metalness 1, roughness 1, no emission, front faces), one for the file, which every primitive naming no material
    draws, writable through `defaultMaterialMut()`. `None` when every primitive names one;
  - **`meshes()`:** mesh i at i, a `GLTFMesh`: its `name()` as the file gives it, "" where none, and its `primitives()`
    in order. Each `GLTFPrimitive` gives its `geometry()`, its `material()`, a `GLTFMaterial`, and its `mode()`, a
    `GLTFMode` of glTF's seven, `Points` to `TriangleFan`. `meshesMut()`, `primitivesMut()`, `geometryMut()` and
    `materialMut()` reach the same, writable.

  A primitive's geometry is made as three.js's `addPrimitiveAttributes` makes it: each attribute its accessor, read by
  `loadAccessor`, under three.js's name (`POSITION` `position`, `NORMAL` `normal`, `TANGENT` `tangent`, `TEXCOORD_0`
  `uv` and each other `TEXCOORD_n` `uv<n>`, `COLOR_0` `color`, `WEIGHTS_0` `skinWeight`, `JOINTS_0` `skinIndex`, and
  any other name lowercased, its ASCII letters alone, where JavaScript lowers every letter); r187 names `TEXCOORD_1` to
  `TEXCOORD_3` so and lowercases a later set, which its own `uv( n )` never reads, so a map on it draws zeros there,
  where here a map reads any set (kyoten's rendering.md § Decided, 2026-12-25); and its
  `indices` its index. Two names three.js names alike are both
  set, so the later in the file is kept, as three.js sets each once its accessor loads. A strip or a fan is made
  triangles by `toTrianglesDrawMode`, and its `mode()` still says what the file gave. A point or line primitive is read
  and kept, and not yet drawn. Primitives of the same attributes, index and mode share one geometry, as three.js's
  `primitiveCache` keyed by `createPrimitiveKey`; a primitive with no `mode` shares with one whose mode is 4, which
  three.js's key tells apart. **Departure:** an accessor two geometries use is copied into each, where three.js shares
  one `BufferAttribute`, until step 2 binds a buffer of the file's own.

  **Its bounds are its positions' as loaded** (§ Geometry; kyoten's rendering.md § Decided, 2026-12-28, the owner's
  entry on a geometry's bounds), whatever its `POSITION` accessor's `min` and `max` say, which a file may have wrong
  (`ACCESSOR_MIN_MISMATCH`, `ACCESSOR_MAX_MISMATCH`), where r187's `computeBounds` takes the accessor's.

  **A primitive whose normal map is drawn has tangents** (kyoten's rendering.md § Decided, 2026-12-28, the owner's two),
  where it is drawn as triangles: the file's `TANGENT`, or, where it gives none, ones worked as it loads by
  `computeMikkTSpaceTangents`, as glTF says ("When tangents are not specified and the material has a normal texture, the
  tangent vectors are calculated using the default MikkTSpace algorithms"), from the texture coordinate set its normal
  map reads, `negateSign` on.
  - One with no `NORMAL` takes its faces' own first, each corner a vertex, and its `TANGENT` is not read, as glTF says
    ("When normals are not specified, the mesh primitive has implicit flat normals. The provided tangents are ignored in
    this case").
  - One whose normal map makes no `Texture`, `loadTextures()` off or an image that does not decode, is as the file gives
    it, and so is one without the coordinates its map names.
  - Primitives of one geometry share it still where their maps read one set, or none; one whose map reads another set
    has a geometry of its own. So its `vertexCount()` may be above the file's.
  - r187 estimates them in the shader, a frame for each triangle, and makes no tangents as it loads.
- **A mesh is refused only where it cannot be drawn as the file means it** (kyoten's rendering.md § Decided,
  2026-12-16), each refusal `Invalid` at its pointer:
  - an attribute, a morph target's attribute or `indices` naming an accessor the file does not have, or a `material`
    naming a material it does not have, and a node's `mesh` naming a mesh it does not have. An attribute's name is
    escaped in its pointer as RFC 6901 escapes it, `~` as `~0` and `/` as `~1`;
  - a primitive's attributes of different counts;
  - an index that is not one unsigned integer an item (uint8, uint16 or uint32, not normalized), an index holding its
    type's largest value, which glTF reserves for primitive restart, or an index past the last vertex;
  - a `mode` outside glTF's 0 to 6;
  - a material's `baseColorFactor` of other than four numbers or `emissiveFactor` of other than three, a factor, its
    `KHR_materials_emissive_strength`'s `emissiveStrength` or its `alphaCutoff` past float32's range, as a node's
    transform is refused, and an `alphaMode` other than `OPAQUE`, `MASK` and `BLEND`.

  What only breaks a rule glTF-Validator holds is read as three.js reads it: a normal off unit length, a colour outside
  0 to 1, a `POSITION` with no `min` and `max` or none at all, data not aligned to 4 bytes, an attribute name glTF does
  not define, an accessor of a format glTF does not allow for its attribute, an index count that is not a multiple of
  3, and a factor outside 0 to 1. Each is kept in `issues()`, below, with the rest of the mesh and material rules
  glTF-Validator holds that the loader reads as three.js does.
- **A camera or a light is refused only where it cannot be drawn as the file means it** (kyoten's rendering.md §
  Decided, 2026-12-16), each refusal `Invalid` at its pointer, with `loadCameras()` or `loadLights()` off too:
  - a node's `camera` naming a camera the file does not have, or its `KHR_lights_punctual` `light` a light it does not
    have;
  - a camera's `type` other than `perspective` and `orthographic`, or a light's other than `directional`, `point` and
    `spot`, and a camera without the projection its type names;
  - a perspective camera's `yfov`, `znear` or `aspectRatio` of 0 or less, an orthographic camera's `xmag` or `ymag` of
    0 or its `znear` below 0, and a `zfar` not past its `znear`;
  - a light's `color` of other than three numbers, a point or spot light's `range` of 0 or less, and a spot's cone out
    of order: its `innerConeAngle` below 0, or its `outerConeAngle` past π/2 or not past its inner angle, each its
    default, 0 and π/4, where the file gives none;
  - a number past float32's range, in which it is drawn.

  A member glTF requires left out, a camera's or light's `type`, a perspective camera's `yfov` or `znear` and an
  orthographic camera's four, is `Json` at that member. What only breaks a rule glTF-Validator holds is read as
  three.js reads it: a `yfov` of π or more, a negative `xmag` or `ymag`, a camera with both projections, a colour
  outside 0 to 1, a negative intensity, a directional light's `range`, a `spot` on a light that is not one, and a spot
  light with no `spot`. Each is kept in `issues()`, below.
- **A skin's, an animation's and a texture map's references are held as every other reference the loader reads**
  (kyoten's rendering.md § Decided, 2026-12-18), each refusal `Invalid` at its pointer: a node's `skin` naming a skin
  the file does not have, and a skin's `joints`, `skeleton` or `inverseBindMatrices` naming a node or an accessor it
  does not have; an animation channel's `sampler` naming a sampler its animation does not have, or its target's `node` a
  node the file does not have, a channel naming none, as `KHR_animation_pointer`'s, naming nothing here; a sampler's
  `input` or `output` naming an accessor the file does not have; a material's texture map's `index` naming a texture the
  file does not have, a texture's `source` an image or its `sampler` a sampler, and an image's `bufferView` a buffer
  view. So are the references of the extensions glTF-Validator or glTF-Transform reads that name another object
  (kyoten's rendering.md § Decided, 2026-12-18): the image a texture's `EXT_texture_avif`, `EXT_texture_webp` or
  `KHR_texture_basisu` gives, after its `source` and `sampler`, in that order; the texture each of the 17 maps of the
  material extensions that name one gives, after the material's own five maps; a primitive's
  `KHR_draco_mesh_compression` `bufferView`, then its `KHR_materials_variants` mappings' `variants` and `material`, each
  mapping's variants before its material, after the primitive's own members, where the file's `extensions` gives
  `KHR_materials_variants`, a mapping in a file that gives none linked to nothing, as the validator links it (kyoten's
  rendering.md § Decided, 2026-12-21, the owner's "Follow validator"), then its `EXT_mesh_features` feature ID textures'
  `texture` `index`, each feature ID in the file's order; a node's `EXT_mesh_gpu_instancing` attributes' accessors,
  after its `mesh`; a buffer view's `EXT_meshopt_compression` `buffer`, held where its view is, after the view's own
  members; and the root's `EXT_structural_metadata`, held after every texture map, texture and image: its property
  tables' properties' `values`, `arrayOffsets` and `stringOffsets`, each a buffer view, then its property textures'
  properties' `index`, each a texture, each table, texture and property in the file's order, a property's name in the
  pointer written as a JSON pointer writes it. A primitive's `EXT_structural_metadata` `propertyTextures` and
  `propertyAttributes`, and a feature ID's `propertyTable`, name the extension's own lists, no object the loader holds,
  and one past them reads nothing. A member glTF requires of these left out, a skin's `joints`, an animation's
  `channels` or `samplers`, a channel's `sampler` or `target`, a target's `path`, a sampler's `input` or `output`, a
  texture map's `index`, an `EXT_mesh_features`' `featureIds` and its feature ID texture's `index`, and an
  `EXT_structural_metadata` table property's `values` and property texture property's `index`, is `Json` at that member.
  Each is read for these alone until the step that draws it reads it whole, and `notDrawn()` names it.
- **`GLTF.notDrawn()` lists what the file holds that the library does not draw yet,** each read whole and kept, or
  named by its pointer and kind until the step that draws it reads it whole, so nothing is dropped silently (kyoten's
  rendering.md § Decided, 2026-12-14, 2026-12-17 and 2026-12-24): its orthographic cameras, its `POINTS`, `LINES`,
  `LINE_LOOP` and `LINE_STRIP` primitives, each primitive's morph targets after it, named, its `MASK` and `BLEND`
  materials, each material's texture maps after it but a base color, metallic-roughness or emissive map `materials()`
  draws, named, and then its extensions the loader does not draw, named, in the order the file first gives each, its
  point and spot lights, its skins and its animations, named, in that order, each once, whether or not a scene reaches
  it. The material extensions named are glTF-Validator's, but `KHR_materials_emissive_strength`, drawn as the
  material's `emissiveIntensity`, and `KHR_materials_unlit`, drawn as a `MeshBasicMaterial`, and glTF-Transform's
  `KHR_materials_diffuse_transmission`, each whether or not `extensionsUsed` lists it and its own texture maps named
  with it; one `extensionsRequired` lists refuses the file at it, as every extension required but those the loader
  reads does. **An unlit material names its alpha mode and a base color map not drawn alone:** its other texture maps
  and material extensions, which the unlit model ignores, are drawn as the file means them, r187 drawing none of them
  on a `MeshBasicMaterial` (`GLTFLoader.js:3690-3700`, `:3772-3809`) and Filament none of the extensions' lobes. A
  camera or light `loadCameras()` or `loadLights()` turned off is not listed; a texture map `loadTextures()` turned off
  is, as `NotLoaded`. Each item is a `GLTFNotDrawn`:
  - **`item()`, what it is, typed, a `GLTFUndrawn`,** with the file's index of it: `OrthographicCamera`, its
    `GLTFOrthographic` projection (`xmag`, `ymag`, `znear`, `zfar`); `PointLight` and `SpotLight`, its `GLTFPunctual`
    (`color`, linear, `intensity` and `range`, `None` where it reaches to infinity, white at 1 where the file gives
    neither) and a spot's `innerConeAngle` and `outerConeAngle`, 0 and π/4 where the file gives none; `Points`, and
    `Lines` with its `GLTFMode`, whose geometry `meshes()` gives; `AlphaMask`, its `alphaCutoff`, 0.5 where the file
    gives none, and `AlphaBlend`; `MorphTargets`, a primitive's, how many it has; `TextureMap`, a material's, which, a
    `GLTFTextureSlot` in glTF's order, `BaseColor`, `MetallicRoughness`, `Normal`, `Occlusion` or `Emissive`, and the
    texture it names; `MaterialExtension`, a material's, which, a `GLTFMaterialExtension` in the order of their names,
    `Anisotropy`, `Clearcoat`, `DiffuseTransmission`, `Dispersion`, `Ior`, `Iridescence`, `PbrSpecularGlossiness`,
    `Retroreflection`, `Sheen`, `Specular`, `Transmission` or `Volume`; `Skin` and `Animation`, its index
    alone;
  - **`pointer()`,** where the file holds it: `/cameras/i`, `/meshes/m/primitives/p`, `/meshes/m/primitives/p/targets`,
    `/materials/i`, a texture map's own, such as `/materials/i/normalTexture`, a material extension's, such as
    `/materials/i/extensions/KHR_materials_clearcoat`, `/extensions/KHR_lights_punctual/lights/i`, `/skins/i` or
    `/animations/i`;
  - **`feature()`,** the test name of the FEATURES row that will draw it: `camera-ortho`, `light-point`, `light-spot`,
    `points`, `lines`, `morph-targets`, `alpha`, `texture-maps`, `normal-maps`, `material-physical`,
    `material-specgloss`, `transmission` (a transmission, a volume or a diffuse transmission), `skinning` or `clips`;
  - **`what()` and `message()`:** "an orthographic camera" or "a material's KHR_materials_clearcoat", and the line the
    loader prints for it,
    `glTF: <pointer>, <what>, is read but not drawn yet (FEATURES: <row>)`, and for a map not loaded
    `glTF: <pointer>, <what>, is read but not drawn, its image not decoded (GLTFLoader.loadTextures() is off)`;
  - **`reason()`, why it is not drawn, a `GLTFUndrawnReason`:** `NotYet`, its FEATURES row still to come, or
    `NotLoaded`, a texture map the library draws whose image `loadTextures()` off left undecoded. A map the library
    does not draw, such as a WebP's, is `NotYet` either way.
- **`GLTF.issues()` lists the rules of glTF's the file breaks and the loader reads as three.js r187 reads them,** each
  once, at its JSON pointer, or a .glb's framing at its byte, as glTF-Validator would report it (its `main` at 40a561d;
  kyoten's rendering.md § Decided, 2026-12-16), so an author finds the same issue in the validator's report. So far a
  .glb's framing, the file's own, an object's undeclared extensions, the buffer, buffer view, accessor, camera, image,
  mesh, material, node and light rules, in the validator's order (its `lib/src/base/gltf.dart`'s `fromMap`): a .glb's
  framing first; then what it finds as it reads the file, the file's own, then the accessors', the animations', the
  buffers', the views', the cameras', the images', the materials', each primitive's own and its mesh's, the nodes', the
  samplers', the scenes', the skins', the textures' and the root's own extensions', the lights' among them, a kind
  `loadCameras()` or `loadLights()` turned off not listed, and the root's `EXT_structural_metadata`'s, which the
  validator does not read; then what it finds as it links the file, the sparse accessors', the images', then each
  primitive's, the meshes in the file's order, then the animations'; then what it finds once the file is linked; then a
  .glb's BIN chunk's; then the data of the accessors the meshes and the skins read; then each skinned primitive's
  influences; and last each texture's source's type:
  - **a .glb's framing,** each at the byte of the chunk header it is found in, in the order the validator's GLB reader
    comes to it: a chunk's length not a multiple of 4, `GLB_CHUNK_LENGTH_UNALIGNED`; a BIN chunk after a chunk of
    another type, not second, `GLB_UNEXPECTED_BIN_CHUNK`; an empty BIN chunk, `GLB_EMPTY_BIN_CHUNK`, a note; a chunk of
    a type glTF does not define, skipped, `GLB_UNKNOWN_CHUNK_TYPE`; and bytes past the header's length, not read,
    `GLB_EXTRA_DATA` at that length. What the loader refuses of a .glb's framing is not listed: the file does not load;
  - **the file's own,** in the validator's order: `extensionsRequired` without `extensionsUsed`,
    `UNSATISFIED_DEPENDENCY` at it; each extension list empty, `EMPTY_ENTITY` at it, or naming an extension it named
    before, `DUPLICATE_ELEMENTS` where it comes again; each used extension's name not a prefix of capitals and digits,
    an underscore and a name, `INVALID_EXTENSION_NAME_FORMAT`, then one that neither glTF-Validator nor glTF-Transform
    reads, `UNSUPPORTED_EXTENSION`, a note, each time the list gives it, as the validator names one it does not read
    (kyoten's rendering.md § Decided, 2026-12-18, the owner's "Option 1, both lists"), else `KHR_mesh_quantization` used
    and not required, `NON_REQUIRED_EXTENSION`, each at it; each required extension the file does not use,
    `UNUSED_EXTENSION_REQUIRED` at it; and a minor version past glTF 2.0's, `UNKNOWN_ASSET_MINOR_VERSION` at the asset's
    `version`, read as glTF 2.0. The 34 extensions either tool reads, and so the loader reads for what each names, are
    the validator's 22 (its `kDefaultExtensions`), `EXT_texture_webp`, `KHR_animation_pointer`, `KHR_lights_punctual`,
    `KHR_materials_anisotropy`, `_clearcoat`, `_dispersion`, `_emissive_strength`, `_ior`, `_iridescence`,
    `_pbrSpecularGlossiness`, `_retroreflection`, `_sheen`, `_specular`, `_transmission`, `_unlit`, `_variants` and
    `_volume`, `KHR_mesh_quantization`, `KHR_node_hoverability`, `_selectability` and `_visibility`, and
    `KHR_texture_transform`; and the 12 more of glTF-Transform's 30 (c5cfdeb, its `ALL_EXTENSIONS`),
    `EXT_mesh_gpu_instancing`, `EXT_mesh_features`, `EXT_meshopt_compression`, `EXT_structural_metadata`,
    `EXT_texture_avif`, `KHR_accessor_float16` and `_float64`, `KHR_draco_mesh_compression`,
    `KHR_materials_diffuse_transmission`, `KHR_mesh_primitive_restart`, `KHR_texture_basisu` and `KHR_xmp_json_ld`. The
    validator names those 12 `UNSUPPORTED_EXTENSION`, and the loader does not;
  - **a root list the file gives empty,** `EMPTY_ENTITY` at it, an Error, first among its kind's, as glTF-Validator
    reads each collection in turn (its `lib/src/base/gltf.dart`'s `toSafeList`; kyoten's rendering.md § Decided,
    2026-12-21, the owner's "Everywhere"): `accessors`, `animations`, `buffers`, `bufferViews`, `cameras`, `images`,
    `materials`, `meshes`, `nodes`, `samplers`, `scenes`, `skins` and `textures`, whatever order the file gives them
    in, `cameras` not listed where `loadCameras()` is off. A list left out names nothing;
  - **an object's extension that `extensionsUsed` does not list,** `UNDECLARED_EXTENSION` at it, its name escaped, each
    once in the order the object first gives it, at the object's place in what the validator finds as it reads the file
    (kyoten's rendering.md § Decided, 2026-12-19, the owner's "Hand-read names now"): the asset's after the file's own
    and before its `version`'s; an accessor's, a buffer view's, a camera's, a node's, a scene's and a skin's after the
    rest of the object's, a sparse accessor's indices', its values' and its own after its accessor's bounds, and a
    camera's projection's, of the projection its `type` names, after the projection's own; a channel's target's, then
    its channel's, then each sampler's, before its animation's; an image's, a sampler's and a texture's, each kind in a
    pass of its own at the validator's place; a texture map's before its `texCoord`'s, in the order it gives them, with
    a `KHR_texture_transform` `extensionsUsed` lists at its place among them, one it does not list not read; a
    `pbrMetallicRoughness`' after its maps and before its material's normal map; a material's in the order it gives
    them, with the maps of each the loader reads; a primitive's after its `targets` and before its `EXT_mesh_features`
    textures, and a mesh's after its primitives; and the root's own last, in the order it gives them, its
    `KHR_lights_punctual`'s lights at its place among them. Those inside an extension the validator loads, one of its
    22 the list names, come after the extension's own members, as each extension's `fromMap` reads them last: a material
    extension's, of the 13 it reads, after its maps; a texture map's `KHR_texture_transform`'s after its `texCoord`; a
    texture's `EXT_texture_webp`'s and a channel target's `KHR_animation_pointer`'s at each one's place among its
    object's; a primitive's `KHR_materials_variants`' mappings', then its own, at its place among the primitive's; a
    node's `KHR_lights_punctual`'s, `KHR_node_hoverability`'s, `KHR_node_selectability`'s and `KHR_node_visibility`'s at
    each one's place among the node's, the three as the validator's source at 40a561d reads them; and the root's
    `KHR_lights_punctual`'s, each spot light's spot's, after its spot, each light's after its range, then the
    extension's own, and its `KHR_materials_variants`' variants', then its own, each at its place among the root's;
    nothing inside `KHR_lights_punctual`, the root's or a node's, listed where `loadLights()` is off. Nothing inside an
    extension the list does not name is read for any rule here, an issue, a TEXCOORD set, a tangent space or a use, as
    the validator loads an extension only where the list names it and glTF-Transform reads one only there: its maps' and
    its feature ID and property textures' sets, its lights, a transform's set, and what it names, an object only it
    names `UNUSED_OBJECT`, its lights and variants not listed;
  - **an object's extension whose value is not an object,** `TYPE_MISMATCH` at it, an Error, null, a boolean, a number,
    a string or an array, the value the file gives it last where it gives the name twice, as glTF-Validator reads the
    object's `extensions` into a map (kyoten's rendering.md § Decided, 2026-12-19, the owner's entry on the three rules
    beside `UNDECLARED_EXTENSION`): at each place `UNDECLARED_EXTENSION` is named, before it, listed or not. An
    extension the loader reads, listed or not, is refused where its value is not an object, null among them, as every
    member it reads of the wrong type is;
  - **an extension the validator loads on an object it has no reader of it for,** `UNEXPECTED_EXTENSION_OBJECT` at it,
    an Error, after `TYPE_MISMATCH`, in place of `UNDECLARED_EXTENSION`, which names one it does not load (kyoten's
    rendering.md § Decided, 2026-12-19, the owner's entry on the three rules beside `UNDECLARED_EXTENSION`): one of its
    22 `extensionsUsed` lists anywhere but where the validator's source at 40a561d has a reader of it, the file's
    `KHR_lights_punctual` and `KHR_materials_variants`, a node's `KHR_lights_punctual` and the three `KHR_node_*`, a
    material's 13 material extensions, a primitive's `KHR_materials_variants`, a texture's `EXT_texture_webp`, a texture
    map's `KHR_texture_transform` and a channel target's `KHR_animation_pointer`, so `KHR_mesh_quantization` everywhere
    and every extension inside another. Nothing inside it is read for any rule here, as the validator reads nothing
    after naming it;
  - **a material's extension that stands alone beside another,** `MULTIPLE_EXTENSIONS` at it, a Warning, after
    `TYPE_MISMATCH` and before what is inside it, which is still read (kyoten's rendering.md § Decided, 2026-12-19, the
    owner's entry on the three rules beside `UNDECLARED_EXTENSION`): a `KHR_materials_unlit` or
    `KHR_materials_pbrSpecularGlossiness` `extensionsUsed` lists, on a material whose `extensions` has another member,
    listed or not, of any value, a name the file gives twice one member, as the validator's source at 40a561d marks
    those two descriptors `standalone`;
  - **an accessor's,** used or not, in the validator's order: a `byteOffset` without a `bufferView`,
    `UNSATISFIED_DEPENDENCY` at it; its `min`, then its `max`, a FLOAT accessor's empty, `EMPTY_ENTITY`, else of another
    count than its type's, `ARRAY_LENGTH_NOT_IN_LIST`, and an integer accessor's of another count,
    `ARRAY_LENGTH_NOT_IN_LIST`, else each number not an integer, `ARRAY_TYPE_MISMATCH`, or outside its component type's
    range, `INVALID_GL_VALUE`, each at it, a bound so broken read as none, as the validator drops it, so a POSITION's is
    missing; a matrix's `byteOffset` off 4 bytes, `ACCESSOR_MATRIX_ALIGNMENT` at it;
  - **an animation's,** in the file's order: its `channels` empty, `EMPTY_ENTITY` at it; each channel target's `path`
    outside translation, rotation, scale and weights, `VALUE_NOT_IN_LIST` at it, a Warning, `pointer` in the list where
    the validator loads `KHR_animation_pointer` (`lib/src/base/animation.dart:348`, `khr_animation_pointer.dart:75`;
    kyoten's rendering.md § Decided, 2026-12-21, the owner's "Read path now"), after the target's extensions and before
    its channel's, as the validator's `fromMap` reads them; then its `samplers` empty, `EMPTY_ENTITY` at it; each
    sampler's `interpolation` outside LINEAR, STEP and CUBICSPLINE, LINEAR where it gives none, `VALUE_NOT_IN_LIST` at
    it, a Warning, before the sampler's extensions (`:387`; kyoten's rendering.md § Decided, 2026-12-22, the owner's
    "Read it now"), one that is not a string refused. An animation with no channels or no samplers is not linked, as the
    validator links none (`:70`): it names no unused sampler, and its samplers name no accessor;
  - **a buffer's,** at its `uri`, in the validator's order: in a .glb, a uri at all, `URI_GLB`, a note; then a data uri
    that Dart's `UriData` does not parse, a media type with no `/` or more than one, or a parameter with no `=` but a
    last `base64`, `INVALID_URI`; else, in a .glb, `DATA_URI_GLB`, and a media type, its escapes decoded and
    `text/plain` where it gives none, other than `application/octet-stream` or `application/gltf-buffer`, its case
    aside, `BUFFER_DATA_URI_MIME_TYPE_INVALID`; and any other uri whose scheme, the text before a `:` that comes before
    any `/`, `?` or `#`, is not a letter and then letters, digits, `+`, `-` and `.`, `INVALID_URI`, or that is not a
    relative reference, `NON_RELATIVE_URI`, named for the first it has of a scheme, an authority, an absolute path, a
    query and a fragment, as Dart's `Uri.parse` reads it. Dart's other refusals of a uri, an authority's port or IP
    literal, are not checked;
  - **a buffer view's,** used or not, in the validator's order: a `target` glTF does not define, `VALUE_NOT_IN_LIST` at
    it, read as none; a `byteStride` past its `byteLength`, `BUFFER_VIEW_TOO_BIG_BYTE_STRIDE` at it; and a
    `byteStride` on a view of indices, its `target` `ELEMENT_ARRAY_BUFFER`, `BUFFER_VIEW_INVALID_BYTE_STRIDE` at it;
  - **a camera's,** in the validator's order: both projections, `ONE_OF_MISMATCH` at the camera, read as its `type`;
    then of the projection its `type` names alone, as the validator parses that one, a `yfov` of π or more,
    `CAMERA_YFOV_GEQUAL_PI` at its `perspective`, and a negative `xmag`, then `ymag`, `CAMERA_XMAG_YMAG_NEGATIVE` at it;
  - **an image's,** in the validator's order: a `mimeType` of a type the file does not allow, `VALUE_NOT_IN_LIST` at it,
    as given, its case kept: `image/jpeg` and `image/png`, `image/webp` where the validator loads `EXT_texture_webp`,
    and `image/ktx2` where `extensionsUsed` lists `KHR_texture_basisu`, which the validator does not read, its #177, as
    the extension's specification allows it (kyoten's rendering.md § Decided, 2026-12-20, the owner's entries on KTX2
    and on AVIF); `image/avif` is none, `EXT_texture_avif` not ratified; then a `bufferView` with no `mimeType`,
    `UNSATISFIED_DEPENDENCY` at it; then both a `bufferView` and a `uri`, or neither, `ONE_OF_MISMATCH` at the image
    (the owner's entry on an image's other rules that read no image, the same day); then its `uri`, as a buffer's is
    held below but for its media type: in a .glb `URI_GLB`, a note, then a data uri that does not parse, one with no
    `,` among them, `INVALID_URI`, else in a .glb `DATA_URI_GLB`, and any other uri `INVALID_URI` or
    `NON_RELATIVE_URI`; then of a data uri that parses, data that does not decode, or a media type, its case aside and
    `text/plain` where it gives none, other than the type of the format whose whole signature its data starts with, as
    `@kama/image`'s `formatOf` names it, `INVALID_URI` at it, its data then not read (the owner's entry on the image
    rules that read an image, 2026-12-21). A `mimeType` or a `uri` that is not a string is refused at it;
  - **a material's,** in the validator's order: a `baseColorFactor` number outside 0 to 1, its base color map's
    `texCoord` below 0, a `metallicFactor` or `roughnessFactor` outside 0 to 1, its metallic-roughness, normal,
    occlusion and emissive maps' `texCoord` below 0, its occlusion map's `strength` outside 0 to 1 after its `texCoord`,
    as the validator's `OcclusionTextureInfo` reads it, an `emissiveFactor` number outside 0 to 1, and an `alphaCutoff`
    below 0, `VALUE_NOT_IN_RANGE` at it, a map's `KHR_texture_transform`'s `texCoord`, where `extensionsUsed` lists the
    transform, before its own, after the transform's `offset`, then its `scale`, empty, `EMPTY_ENTITY` at each, or not
    of 2 numbers, `ARRAY_LENGTH_NOT_IN_LIST` (the owner's "Name it now", 2026-12-22); an `alphaCutoff` where its
    `alphaMode` is not `MASK`, `MATERIAL_ALPHA_CUTOFF_INVALID_MODE` at it; then its extensions in the order it gives
    them, each the loader reads for its maps that `extensionsUsed` lists, the 17 maps alike, their `texCoord` below 0,
    `VALUE_NOT_IN_RANGE`, each after the factors of its extension the validator reads before it; and in each extension
    the validator loads, the 22 factors it holds to a range, in its `fromMap`'s order between the maps, those of
    `KHR_materials_dispersion`, `KHR_materials_emissive_strength` and `KHR_materials_ior`, which name no maps, alone: a
    number outside its range, `VALUE_NOT_IN_RANGE` at it, each number of a list's, and a list empty, `EMPTY_ENTITY`, or
    of another length, `ARRAY_LENGTH_NOT_IN_LIST`, its numbers then unread (`KHR_materials_pbrSpecularGlossiness`'
    `diffuseFactor` four numbers, its `specularFactor`, `KHR_materials_sheen`'s `sheenColorFactor`,
    `KHR_materials_specular`'s `specularColorFactor` and `KHR_materials_volume`'s `attenuationColor` three); each 0 to 1
    but `KHR_materials_dispersion`'s, `KHR_materials_emissive_strength`'s, `KHR_materials_iridescence`' two thicknesses,
    `specularColorFactor` and `thicknessFactor`, 0 or more, `iridescenceIor`, 1 or more, `ior`, 1 or more or 0, and
    `attenuationDistance`, above 0 (kyoten's rendering.md § Decided, 2026-12-22, the owner's "All 28 now"); and after
    `KHR_materials_iridescence`'s thickness texture, before its extensions, two notes: the texture where its thickness
    minimum and maximum are equal, each its default, 100 and 400, where left out,
    `KHR_MATERIALS_IRIDESCENCE_THICKNESS_TEXTURE_UNUSED` at it, and without one, a minimum given in its range,
    `KHR_MATERIALS_IRIDESCENCE_THICKNESS_RANGE_WITHOUT_TEXTURE` at it, neither where one is outside its range. A set
    below 0 is held to none. A transform's `offset` and `scale` are read for their length alone until what they change
    is drawn, and the factors for their ranges alone; a factor that is not a number is refused at it.
  - **a mesh's,** first: its `weights`, then its `primitives`, empty, `EMPTY_ENTITY` at each, its weights read for the
    rules alone until the morph targets are drawn. A mesh with no primitives is not linked, as the validator reads the
    list as none, so a node of it names none of the nodes' link rules below;
  - **a primitive's own,** in the validator's order: each attribute name glTF does not define, as its attributes are
    read, `MESH_PRIMITIVE_INVALID_ATTRIBUTE` at it: a semantic not glTF's, upper case, an index with a leading zero or
    none, or a second `_`, where a name starting `_` is the application's own; then, at its `attributes`, none,
    `EMPTY_ENTITY`, else no `POSITION`, `MESH_PRIMITIVE_NO_POSITION`; a `TANGENT` with no `NORMAL` beside it,
    `MESH_PRIMITIVE_TANGENT_WITHOUT_NORMAL` at the `TANGENT`; a set not numbered from 0 with no gap, COLOR, JOINTS,
    WEIGHTS and TEXCOORD in turn, `MESH_PRIMITIVE_INDEXED_SEMANTIC_CONTINUITY`; and its JOINTS sets other in number than
    its WEIGHTS sets, a broken set counting none, `MESH_PRIMITIVE_JOINTS_WEIGHTS_MISMATCH`; then its `targets`, an empty
    list `EMPTY_ENTITY` at it, else each target in turn, an empty one `EMPTY_ENTITY` at it, and each name a morph target
    cannot have, an attribute's but no JOINTS or WEIGHTS set, `MESH_PRIMITIVE_INVALID_ATTRIBUTE` at it, a list holding
    an empty target read as none; then each of its `EXT_mesh_features` feature ID textures' `texCoord` below 0, its
    `KHR_texture_transform`'s before its own, `VALUE_NOT_IN_RANGE` at it, which the validator does not read; then a
    count of morph targets other than its mesh's first primitive's, a list read as none counting none,
    `MESH_PRIMITIVES_UNEQUAL_TARGETS_COUNT` at its `targets` where it has some, else at the primitive. A set below 0 is
    held to none;
  - **then a mesh's `weights`,** after its primitives', not as many as its first primitive's morph targets, counted as
    above, `MESH_INVALID_WEIGHTS_COUNT` at them, none where it has no primitives (kyoten's rendering.md § Decided,
    2026-12-22, the owner's "Name them now"). Weights given empty count as none here and below, as the validator reads
    them;
  - **a node's,** its `children`, then its `weights`, empty, `EMPTY_ENTITY` at each, its weights read for the rules
    alone until the morph targets are drawn; a `skin`, then `weights`, on a node with no `mesh`,
    `UNSATISFIED_DEPENDENCY` at each; then a note: a `matrix` that is the identity, `NODE_MATRIX_DEFAULT` at it,
    compared in float32, as the validator holds a matrix. A node's other rules are refused as it is read (below).
  - **a sampler's,** in the validator's order: a `magFilter`, a `minFilter`, a `wrapS` and a `wrapT` outside the GL
    enums glTF allows it (`NEAREST` and `LINEAR`; those and the four mipmap filters; `CLAMP_TO_EDGE`, `MIRRORED_REPEAT`
    and `REPEAT`), `VALUE_NOT_IN_LIST` at each, a Warning, read as none, as the validator's `getUint` reads it;
  - **a scene's,** its `nodes` empty, `EMPTY_ENTITY` at it, before its extensions;
  - **a skin's,** its `joints` empty, `EMPTY_ENTITY` at it, else each joint the list names before, `DUPLICATE_ELEMENTS`
    at it;
  - **a light's,** in the validator's order, after the file's `lights` left out, `UNDEFINED_PROPERTY` at the extension,
    read as none (kyoten's rendering.md § Decided, 2026-12-22, the owner's "Name it, read empty"), or empty,
    `EMPTY_ENTITY` at it: each `color` number outside 0 to 1 and a negative `intensity`, `VALUE_NOT_IN_RANGE` at it; a
    spot light without its `spot`, `UNDEFINED_PROPERTY` at the light, read with its cone's defaults, or a `spot` on a
    light that is not one, `EXTRA_PROPERTY` at it, a note; and a directional light's `range`, `VALUE_NOT_IN_RANGE` at 0
    or less, as the validator's `exclMin`, else `EXTRA_PROPERTY`, a note;
  - **`KHR_materials_variants`',** where the validator loads it: the file's `variants`, at the extension's place among
    the root's, and a primitive's `mappings`, at the extension's place among the primitive's, each left out,
    `UNDEFINED_PROPERTY` at the extension, read as none, or empty, `EMPTY_ENTITY` at it; then each mapping's `variants`
    empty, before the mapping's extensions, `EMPTY_ENTITY` at it;
  - **the root's `EXT_structural_metadata`'s,** which the validator does not read: each property texture's properties'
    `texCoord` below 0, its `KHR_texture_transform`'s before its own, `VALUE_NOT_IN_RANGE` at it, each texture and
    property in the file's order. A set below 0 is held to none;
  - **then, as the file is linked, a sparse accessor's,** used or not: its indices, then its values, each on a view used
    for vertex data or indices, `BUFFER_VIEW_TARGET_OVERRIDE`, then on a view with a `byteStride`,
    `BUFFER_VIEW_INVALID_BYTE_STRIDE`, each at its `bufferView`;
  - **then an image's,** at its `bufferView`, in the file's order: its view used for vertex data or indices, by its
    `target` or a sparse accessor's, `BUFFER_VIEW_TARGET_OVERRIDE`, then on a view with a `byteStride`,
    `IMAGE_BUFFER_VIEW_WITH_BYTESTRIDE` (kyoten's rendering.md § Decided, 2026-12-20, the owner's entries on the image
    rules and on an image's other rules that read no image);
  - **then each material's extensions',** as the validator links them, each a Warning, the materials in the file's
    order and each one's extensions in the order it gives them, each where the validator loads it (kyoten's
    rendering.md § Decided, 2026-12-22, the owner's "Name it now", "All 28 now" and "Name it with them"): a
    `KHR_materials_anisotropy`'s `anisotropyTexture`, and a `KHR_materials_clearcoat`'s `clearcoatNormalTexture`, of
    another `texCoord` than the material's `normalTexture`, each below 0 read as -1, as the validator reads it,
    `KHR_MATERIALS_ANISOTROPY_ANISOTROPY_TEXTURE_TEXCOORD` or `KHR_MATERIALS_CLEARCOAT_CLEARCOAT_NORMAL_TEXTURE_TEXCOORD`
    at it; a `KHR_materials_dispersion` on a material with no `KHR_materials_volume`, listed or not,
    `KHR_MATERIALS_DISPERSION_NO_VOLUME`; a `KHR_materials_emissive_strength`'s `emissiveStrength` other than 1 where
    the material's `emissiveFactor` is zero or left out, `KHR_MATERIALS_EMISSIVE_STRENGTH_ZERO_FACTOR`; and a
    `KHR_materials_volume` on a material with no `KHR_materials_transmission`, `KHR_MATERIALS_VOLUME_NO_TRANSMISSION`,
    none where the material has an extension the validator does not load, which it keeps unread, an object or not, so
    it cannot tell whether that one lets light through (`lib/src/ext/KHR_materials_volume/khr_materials_volume.dart:86`),
    then its `thicknessFactor` above 0 on a double-sided material, `KHR_MATERIALS_VOLUME_DOUBLE_SIDED`; none where a
    factor it reads is outside its range;
  - **then each primitive's `KHR_materials_variants` mappings',** before the rest of that primitive's issues, as the
    validator links a primitive's extensions before the primitive (`lib/src/base/mesh.dart:86-97`), where
    `extensionsUsed` lists the extension and the file's `extensions` gives it (kyoten's rendering.md § Decided,
    2026-12-21, the owner's entry on a mapping's sets): each mapping in its order, its material's maps read as the
    primitive's own material's are below, one past the primitive's TEXCOORD sets `MESH_PRIMITIVE_TOO_FEW_TEXCOORDS` at
    the mapping's `material`, else that set read; and where `extensionsUsed` lists the extension and the file's
    `extensions` does not give it, `UNSATISFIED_DEPENDENCY` at each mapping, nothing of it linked (the same day's
    entry, "Follow validator");
  - **then each primitive's attributes',** in the file's order, each attribute's in this order:
    - its accessor used as indices too, `ACCESSOR_USAGE_OVERRIDE`, then its view used for indices, a sparse
      accessor's or an image too, `BUFFER_VIEW_TARGET_OVERRIDE`, or its view's first use with no `target`,
      `BUFFER_VIEW_TARGET_MISSING`, a note;
    - a `POSITION` whose accessor has no `min` and `max`, `MESH_PRIMITIVE_POSITION_ACCESSOR_WITHOUT_BOUNDS`;
    - an accessor of a format glTF does not allow for its attribute, `MESH_PRIMITIVE_ATTRIBUTES_ACCESSOR_INVALID_FORMAT`,
      looked up by the name's part before its first `_`, as the validator does, and a `UNSIGNED_INT` accessor for an
      attribute glTF gives no formats, `MESH_PRIMITIVE_ATTRIBUTES_ACCESSOR_UNSIGNED_INT`;
    - data off 4-byte alignment, `MESH_PRIMITIVE_ACCESSOR_UNALIGNED`: a `byteOffset` that is not a multiple of 4, else
      elements of a length that is not one, packed in a view with no `byteStride`, once for both;
    - an accessor on a view with no `byteStride` that another accessor of the file's attributes uses before it,
      `MESH_PRIMITIVE_ACCESSOR_WITHOUT_BYTESTRIDE`, once for each accessor after the view's first;
  - **then its indices',** at its `indices`: its accessor used as a vertex attribute too, `ACCESSOR_USAGE_OVERRIDE`;
    then its view used for vertex data, a sparse accessor's or an image too, `BUFFER_VIEW_TARGET_OVERRIDE`, or its
    view's first use with no `target`, `BUFFER_VIEW_TARGET_MISSING`, a note; then a view with a `byteStride`,
    `MESH_PRIMITIVE_INDICES_ACCESSOR_WITH_BYTESTRIDE`;
  - **then its mode's,** at the primitive: a count its mode cannot draw whole, the indices' where it has them and else
    its first attribute's, `MESH_PRIMITIVE_INCOMPATIBLE_MODE`: `LINES` odd, `LINE_LOOP` and `LINE_STRIP` below 2,
    `TRIANGLES` not a multiple of 3, and `TRIANGLE_STRIP` and `TRIANGLE_FAN` below 3;
  - **then its material's tangent space,** at its `material`, where a texture map of its material needs one, its
    `normalTexture`, then in its extensions' order a `KHR_materials_anisotropy` `anisotropyTexture` or a
    `KHR_materials_clearcoat` `clearcoatNormalTexture`, as glTF-Validator's `needsTangent`, and the primitive has not
    both a `NORMAL` and a `TANGENT`:
    `MESH_PRIMITIVE_GENERATED_TANGENT_SPACE`, a Warning, where the material's `normalTexture` gives one to generate it
    from, else `MESH_PRIMITIVE_NO_TANGENT_SPACE`, each naming the first such map and what the primitive lacks;
  - **then its material's texture maps' sets:** each map's `texCoord`, 0 where it gives none, and its
    `KHR_texture_transform`'s beside it, under the transform's pointer, where it gives one, in the order the validator
    links them, the five maps, then their transforms, then each of the material's extensions in the file's order, that
    extension's transforms before its maps, the 17 maps of the material extensions above read as the five are: one past
    the primitive's TEXCOORD sets, those numbered from 0 with no gap, `MESH_PRIMITIVE_TOO_FEW_TEXCOORDS` at its
    `material`; then each of its `EXT_mesh_features` feature ID textures' sets, which the validator does not read and
    which are held as a material's maps are (kyoten's rendering.md § Decided, 2026-12-19, the owner's entry on these
    sets), in the file's order, its `texCoord`, 0 where it gives none, then its `KHR_texture_transform`'s, one past the
    primitive's sets `MESH_PRIMITIVE_TOO_FEW_TEXCOORDS` at the texture's `texCoord`, or at the texture where it gives
    none; then, read as those are, the properties of each `EXT_structural_metadata` property texture its
    `propertyTextures` names, in that list's order, one the file does not have reading none, each texture's properties
    in the file's order, one past the primitive's sets `MESH_PRIMITIVE_TOO_FEW_TEXCOORDS` at the property's `texCoord`
    under `/extensions/EXT_structural_metadata/propertyTextures/i/properties/`, or at the property where it gives none,
    naming the primitive that lacks it; then a `TANGENT` no map of its material needs, or of a primitive with no
    material, `UNUSED_MESH_TANGENT` at it, a note; then each set nothing above reads, nor its mappings' materials,
    every set of a primitive with no material, no mapping and no such texture, `UNUSED_OBJECT` at
    `/meshes/m/primitives/p/attributes/TEXCOORD_n`, a note;
  - **then its morph targets',** where its `targets` are read whole, each target's attributes in the file's order, at
    `/meshes/m/primitives/p/targets/t/NAME`, each as an attribute's above: its accessor's use and its view's; an
    attribute its primitive does not have, `MESH_PRIMITIVE_MORPH_TARGET_NO_BASE_ACCESSOR`, else an accessor of another
    count than the primitive's, `MESH_PRIMITIVE_MORPH_TARGET_INVALID_ATTRIBUTE_COUNT`; a `POSITION` with no bounds; an
    accessor of a format glTF does not allow for a morph target, `MESH_PRIMITIVE_ATTRIBUTES_ACCESSOR_INVALID_FORMAT`, a
    `VEC3` of `FLOAT` for a `POSITION`, `NORMAL` or `TANGENT`, and `FLOAT` or any normalized integer, signed or not, for
    a set, with no rule for `UNSIGNED_INT`; and its data's alignment and its view's `byteStride`, as an attribute's;
  - **then each node's,** as the nodes are linked, none of a mesh with no primitives: its `weights` not as many as its
    mesh's first primitive's morph targets, counted as above, `NODE_WEIGHTS_INVALID` at them; then, at the node, a
    `skin` beside a mesh no primitive of which has a JOINTS set, a broken or unpaired set counting none,
    `NODE_SKIN_WITH_NON_SKINNED_MESH`, and a mesh one primitive of which has one on a node with no `skin`,
    `NODE_SKINNED_MESH_WITHOUT_SKIN`, a Warning;
  - **then each skin's,** as the skins are linked: its joints with no common root, a node each of them is or descends
    from, walked as the validator walks them, which starts again from a joint where the joints before it leave none,
    `SKIN_NO_COMMON_ROOT` at its `joints`; then at its `inverseBindMatrices`, their accessor used before for another
    use, `ACCESSOR_USAGE_OVERRIDE`, then their view, `BUFFER_VIEW_TARGET_OVERRIDE`, its first use naming no missing
    `target`; a view with a `byteStride`, `SKIN_IBM_ACCESSOR_WITH_BYTESTRIDE`; a format other than `MAT4` of `FLOAT`,
    `SKIN_IBM_INVALID_FORMAT`; and a count below its joints', `INVALID_IBM_ACCESSOR_COUNT`; then a `skeleton` that is no
    common root of its joints, `SKIN_SKELETON_INVALID`;
  - **then an animation's,** as the file is linked, a note: a sampler no channel of that animation names,
    `UNUSED_OBJECT` at `/animations/i/samplers/k`, of an animation with channels and samplers;
  - **then each channel target's `KHR_animation_pointer`** that `extensionsUsed` lists, after every animation's, in the
    file's order, a note, `INCOMPLETE_EXTENSION_SUPPORT` at it, as the validator links it as an animation's extension
    (`lib/src/ext/KHR_animation_pointer/khr_animation_pointer.dart:46`): the loader checks none of the extension's own
    rules, its pointer, its target's node and path among them (kyoten's rendering.md § Decided, 2026-12-21, the owner's
    entry on the note).
  - **then what it finds once the file is linked:** each node's, at the node, in the file's order: one that is no skin's
    joint and has no children, mesh, camera, member of its `extensions` the validator keeps or `extras` but null,
    `NODE_EMPTY`, a note, a name or a transform holding nothing, and an extension named `UNEXPECTED_EXTENSION_OBJECT`
    kept by none, as glTF-Validator's `getExtensions` keeps it; then, with a `skin`, a transform of its own, a matrix
    other than the identity, a translation other than 0, a rotation other than [0, 0, 0, 1] or a scale other than 1,
    each compared as float32, `NODE_SKINNED_MESH_LOCAL_TRANSFORMS`, a Warning; an ancestor with one, the nearest named,
    `NODE_SKINNED_MESH_PARENT_TRANSFORMS`, a Warning; a parent, `NODE_SKINNED_MESH_NON_ROOT`, a note; and a scene that
    holds it without the root of its joints' common roots, `NODE_SKIN_NO_SCENE`, the first such scene named, a skin
    whose joints have no common root naming none; then each object nothing the loader reads names, `UNUSED_OBJECT` at
    it, a note, in the validator's order, the accessors, buffers, buffer views, cameras, images, materials, meshes,
    nodes, samplers, skins and textures, then the lights and KHR_materials_variants' variants, at
    `/extensions/KHR_materials_variants/variants/i`, in the order the file's `extensions` gives the two, as the
    validator links them. What names an object is what the loader reads: a view names its buffer, an accessor and its
    sparse parts their views, an image its view, a texture its image and sampler and the image EXT_texture_avif,
    EXT_texture_webp or KHR_texture_basisu gives it, a material its five maps and the 17 of its extensions that name
    textures, KHR_materials_anisotropy's, clearcoat's, diffuse_transmission's, iridescence's, pbrSpecularGlossiness',
    retroreflection's, sheen's, specular's, transmission's and volume's, a primitive its attributes', indices', targets'
    accessors, a list of targets read as none naming none, and its material, its KHR_draco_mesh_compression its buffer
    view, its KHR_materials_variants mappings their variants and materials where the file's extensions give
    KHR_materials_variants, and its EXT_mesh_features feature ID textures their textures, a node its children, mesh,
    camera, skin and light and its EXT_mesh_gpu_instancing attributes their accessors, a buffer view's
    EXT_meshopt_compression its buffer, a skin its joints and inverse bind matrices, an animation with channels and
    samplers its channels' nodes and its samplers' accessors, a scene its nodes, and the root's EXT_structural_metadata
    its property tables' properties' buffer views and its property textures' properties' textures. A skin's `skeleton`
    names no node, as the validator reads it. An object named by one that is itself unused is named all the same, the
    validator's one step. The cameras or the lights are not listed where `loadCameras()` or `loadLights()` turns them
    off.
  - **then each mesh's `weights`** that no node using the mesh reads, of a mesh a node uses, `UNUSED_MESH_WEIGHTS` at
    them, a note, in the file's order: a node reads them where it gives no `weights` of its own and the mesh has
    primitives, as the validator marks them;
  - **a .glb's BIN chunk's,** where buffer 0 has no uri and so is that chunk: the chunk longer than the buffer's
    `byteLength` padded to 4, `BUFFER_GLB_CHUNK_TOO_BIG` at the buffer, as the validator finds it as it loads the
    file's resources.
  - **then each image's bytes,** as the validator's resources loader reads them
    (`lib/src/data_access/resources_loader.dart:159-260`; kyoten's rendering.md § Decided, 2026-12-21, the owner's
    entries on the image rules that read an image), in the file's order, of an image that keeps no extension the
    validator keeps: the file its uri names, read through the resolver at `parse`, else its data uri's data where it is
    what the uri declares, else its view's bytes in its buffer, a view past its buffer not read. A file the resolver
    cannot give, or whose uri does not decode, is `IO_ERROR` at its `uri`, which fails no load. The bytes are read by
    `@kama/image`, `formatOf` and then `readHeader`, which allocates no pixels: bytes that start with no whole signature
    of PNG, JPEG, WebP or KTX2, or a KTX2 where `extensionsUsed` does not list `KHR_texture_basisu`,
    `IMAGE_UNRECOGNIZED_FORMAT`, a Warning; a header cut short, `IMAGE_UNEXPECTED_EOS`, or refused otherwise,
    `IMAGE_DATA_INVALID`, each with the header read's words; then a WebP where the validator does not load
    `EXT_texture_webp`, `IMAGE_NON_ENABLED_MIME_TYPE`; a `mimeType` other than the type its bytes give,
    `IMAGE_MIME_TYPE_INVALID` at its `uri` or its `bufferView`, the one its bytes were read by; a side not a power of
    two, `IMAGE_NPOT_DIMENSIONS`, a note; and colour other than sRGB or linear, non-square pixels or more than one
    frame, as `@kama/image`'s `ImageInfo` gives them, `IMAGE_FEATURES_UNSUPPORTED`, a Warning. The loader departs from
    the validator where their readers differ: a KTX2 under `KHR_texture_basisu` is read, which the validator reads as
    no format; a format is named by its whole signature, where the validator names none in fewer than 14 bytes, so
    shorter bytes are cut short here and no format there, a data uri's `INVALID_URI`; a PNG chunk's CRC is held, which
    the validator skips; and the features are `ImageInfo`'s, where the validator names them from a PNG's iCCP, gAMA,
    cHRM and pHYs and a WebP's VP8X flags alone, so a JPEG's ICC profile, a PNG's cICP and an APNG's frames count, each
    one glTF's specification has said an image should not carry since its PR #2663, which the validator has not
    followed, its #21 (the owner's entry on what the rule reads, 2026-12-21); a cHRM within 0.001 of sRGB's primaries
    is sRGB's, as `ImageInfo` names them, where the validator holds it to their exact values; and a WebP is animated by
    more than one frame, where the validator reads its flag;
  - **the data of each accessor a primitive or a skin reads,** after every other kind's, each accessor's once however
    many primitives or skins read it, in the order the validator checks the data after it links the file
    (`lib/src/data_access/validate_accessors.dart`), the order it gives each accessor its first checker: each FLOAT
    accessor and each whose `min` or `max` it holds, in the file's order, as it reads them, then the rest as the meshes
    link them, each primitive's attributes and then its indices. Of an accessor, first what one of its values breaks,
    each named in the order of the first value it is found at, a value's in the order the validator adds its checkers,
    each counted, with the first: a FLOAT NaN or infinite, `ACCESSOR_INVALID_FLOAT` at the accessor; and, for each
    primitive that reads it with a format glTF allows, at that primitive's attribute, a `NORMAL`, or a `TANGENT`'s x, y
    and z, off unit length by more than the validator's 0.00674, `ACCESSOR_VECTOR3_NON_UNIT`, a `TANGENT`'s w other than
    1 or -1, `ACCESSOR_INVALID_SIGN`, and a float `COLOR_0`'s component outside 0 to 1, `ACCESSOR_NON_CLAMPED`; and, for
    each skin that reads it as inverse bind matrices of `MAT4` of `FLOAT`, at that skin's `inverseBindMatrices`, a
    matrix's bottom row other than 0, 0, 0, 1, `ACCESSOR_INVALID_IBM`; then each component's `min`, then each
    component's `max`, a kept bound other than the data's least or greatest, `ACCESSOR_MIN_MISMATCH` or
    `ACCESSOR_MAX_MISMATCH`, then the elements past it, counted, `ACCESSOR_ELEMENT_OUT_OF_MIN_BOUND` or
    `ACCESSOR_ELEMENT_OUT_OF_MAX_BOUND`, each at the component. A FLOAT accessor's bound is rounded to float32, as the
    validator reads it, and an integer accessor's is held to its integers as they are, a normalized one's too. The data
    is as read, a sparse accessor's values put in. An accessor no primitive or skin reads is not read, so its data is
    not checked, and one of neither a `bufferView` nor sparse values holds zeros, whose data the validator does not
    check, so neither does the loader, its triangles included. After an accessor's own, a note for each `TRIANGLES`
    primitive that reads it as indices, in the file's order of meshes: its triangles that name one vertex twice,
    degenerate, `ACCESSOR_INDEX_TRIANGLE_DEGENERATE` at the primitive's `indices`, counted with its triangles, as the
    validator checks each primitive's indices.
  - **then each skinned primitive's influences,** as the validator checks them after every accessor's data
    (`lib/src/data_access/validate_accessors.dart:74-336`): each primitive of a mesh a node binds with a skin, held to the
    skin with the fewest joints of those its nodes bind it with, the first such node's where several tie, a mesh whose
    such skin has no joints not held; a primitive with JOINTS sets as the skin's rules count them, each set's JOINTS and
    WEIGHTS with data, and its JOINTS integers, as the validator stops on FLOAT JOINTS. Every primitive is walked a
    component at a time together, each vertex's four in turn and each set's at a component in turn: a joint past the
    skin's last, `ACCESSOR_JOINTS_INDEX_OOB` at its JOINTS, its weight not read; a joint its vertex names before, both
    with a weight other than 0, `ACCESSOR_JOINTS_INDEX_DUPLICATE` at its JOINTS; a negative weight,
    `ACCESSOR_WEIGHTS_NEGATIVE` at its WEIGHTS; a weight of 0 whose joint is not 0, `ACCESSOR_JOINTS_USED_ZERO_WEIGHT`, a
    Warning, at its JOINTS; and a vertex whose other weights, an integer one read normalized whether its accessor says
    so or not, summed in float32, are off 1 by more than 2e-7 for each, `ACCESSOR_WEIGHTS_NON_NORMALIZED` at each set's
    WEIGHTS. Each is named once at its attribute, counted, with the first, in the order each is first found;
  - **then each texture's source's type,** as the validator holds it once the file's images are read
    (`lib/src/base/gltf.dart:403-430`): first each texture's own source of a type other than `image/jpeg` or
    `image/png`, in the file's order, at its `source`; then texture by texture, each extension in the order the file
    gives it, an `EXT_texture_webp` the validator loads whose source is not `image/webp`, and a `KHR_texture_basisu`
    `extensionsUsed` lists whose source is not `image/ktx2`, at its `source`, the validator reading no
    `KHR_texture_basisu` (its #177); each `TEXTURE_INVALID_IMAGE_MIME_TYPE` (kyoten's rendering.md § Decided,
    2026-12-20, the owner's entry on the image rules). An `EXT_texture_avif`'s source is not held, as the validator
    loads none. The type held is the one the image declares, as the validator holds it first, else the one its bytes
    give where they were read; an image whose type neither gives is not held;
  - **and last each PNG, JPEG or KTX2 a map `materials()` draws whose data does not decode,** `IMAGE_DATA_INVALID`, an
    Error, at the image, once however many maps name it, with @kama/image's words, the load going on and the map listed
    in `notDrawn()`, as three.js r187 and Godot go on and say so (the owner, kyoten's rendering.md § Decided,
    2026-12-22, "An issue at the image"). The validator decodes no image's data, so it names none of these. A JPEG the
    browser refuses after the file is read, an image a loader's workers find does not decode, and a KTX2 a renderer had
    transcoded that does not, are added by `imagesPending()`, the map kept and drawn as none.

  A primitive sharing another's accessors has its own. A view's use is its `target`'s, `ARRAY_BUFFER` vertex data and
  `ELEMENT_ARRAY_BUFFER` indices, else its first use's, and an accessor's is its first use's, each use taken in the
  order the validator links the file: the sparse accessors', then the images', then each primitive's attributes and then
  its indices, the meshes in the file's order, so a use of another kind is named where it is made. Each item is a
  `GLTFIssue`: `rule()`, typed, a `GLTFRule`; `code()`, the validator's code for it; `severity()`, a `GLTFSeverity`, the
  validator's for its rule (kyoten's rendering.md § Decided, 2026-12-17): an `Error` breaks a rule a file must follow, a
  `Warning` one it should, and `Information` and `Hint` are notes on a file that breaks none; `pointer()`, as the
  validator's, such as an attribute's, `/meshes/m/primitives/p/attributes/NAME`, "" for a .glb's framing; `offset()`,
  the byte of a .glb's framing, as the validator's report gives an `offset` in place of a `pointer`, `None` for every
  other; and `what()` and `message()`: "its accessor has no min and max, which glTF requires of a POSITION", and the
  line the loader prints for it, `glTF: <pointer>, <what> (glTF-Validator: <code>, <severity>)`, `byte <offset>` for its
  pointer where it is at a byte. No issue of any severity fails a load.
- **`GLTFLoader.checkNotes()` says whether a file is checked for the validator's notes,** its `Information` and
  `Hint`, and `issues()` lists them: false by default, since a note costs a pass a game would pay on every load for what
  only an author acts on, and on (`checkNotesMut() = true`) for an author's tool. A file's errors and warnings are
  checked either way.
- **`GLTFLoader.printNotices()` says whether `parse` prints each item of `notDrawn()`, then of `issues()`,** as one
  line to stderr, `@kama/graphics: ` before its `message()`, the line the renderer prints a misuse with: true by
  default, as three.js's `GLTFLoader` warns of what it skips, and off (`printNoticesMut() = false`) for a program that
  reads the lists itself. A file refused prints nothing.
- **The nodes and scenes are held to glTF's rules as glTF-Validator holds them** (its `main` at 40a561d). Every node is
  checked, whether a scene reaches it or not, and each refusal is `Invalid` at its pointer:
  - a child or a scene's node that is not a node of the file, or that is listed twice;
  - a node with a second parent, refused at the later parent's `children`, and a scene's node that is not a root;
  - a loop, refused at its first node in the file's order;
  - a `scene` that is not one of the file's;
  - a `matrix` beside a `translation`, `rotation` or `scale`, or a transform with the wrong count of numbers;
  - a rotation value outside -1 to 1, or a rotation off unit by more than 0.00769;
  - a transform value past float32's range, in which it is drawn, refused rather than made infinite;
  - a matrix that does not decompose: its last row is not (0, 0, 0, 1), its determinant is 0, or, taken apart and
    composed back as the validator's `isTrsDecomposable` does, its largest column sum is off by 0.00005 or more. That
    test compares column sums alone, so a shear they do not show is read, as the validator passes it, and loses its
    shear, as three.js's decompose loses it. The loader is neither stricter nor looser than the validator.

  Every check walks the file without recursion, in time linear in its nodes, so a deep hierarchy is read and never
  overflows the stack.
- **A `GLTFError` names its kind and the JSON pointer of the value at fault** (RFC 6901), "" for the file as a whole.
  `message()` gives both: `glTF, at /buffers/0/byteLength: …`. The kinds are:
  - `Container`: a `.glb`'s framing;
  - `Json`: not UTF-8 JSON, a value of the wrong type, or a member glTF requires left out;
  - `Version`: an asset of another glTF;
  - `Invalid`: a value glTF forbids, such as a negative length, a buffer shorter than its `byteLength`, a `uri` that
    is not one, or a buffer with no `uri` outside a `.glb`'s first;
  - `Extension`: an extension the file requires that the loader does not read;
  - `File`: a file the resolver could not read.
- **A hostile file is refused, never read out of bounds.** Every length and index the file gives is held to what it
  points into before anything is read through it.

## The example, `examples/cube`

A lit cube spun in a window, natively and in a browser, from one source (GFX-1's part 6, step 2), a package of its own
naming `@kama/graphics` by path: a `MeshStandardMaterial` box under a `DirectionalLight` and an `AmbientLight`, its camera
naming no target, so it draws into a 640 x 400 window and follows the window's shape. It is a `std::app` `App`, a step a
tick; Escape or the close button quits. It reaches the GPU only through the library and releases nothing by hand.

- **`cube --frames N`** draws N frames and exits, its window opened unfocused; on the web the page passes it. It asks
  `compile(scene:, camera:)` first and counts frames only once that is `Ready`, so each counted frame draws with no miss,
  and the cube turns a degree a frame, so the last frame is the same on every run. That frame is read back from the
  window with `readWindowPixels()`. Its exit status is 1 when the frame was never read or was not as it should be, a
  counted frame missed, or the renderer reported a misuse.
- **`--golden <golden>`** names a software GPU's golden: `warp` or `swiftshader`, or either followed by the
  architecture the frame is drawn on, in lower-case letters and digits, `swiftshader-arm64`. A software GPU draws on the
  CPU, and on another architecture may round a texel differently, so the gate names the cube's golden for the machine's
  architecture off x86-64, whose goldens are named for their GPU alone (`tools/legs.sh`' `cubeGolden`). The run asks for
  the fallback adapter, holds the renderer's `adapterInfo()` to the GPU named as the tests hold theirs (its kind CPU,
  and SwiftShader's architecture exactly where the run names it), and holds the last frame byte for byte to
  `examples/cube/goldens/<golden>.png`, read through `std::asset`. A frame that differs, or has no golden yet, fails and
  is printed as `golden-png cube <golden> <base64>`; one from another GPU is neither compared nor printed. Any other
  name is refused before anything is drawn. The comparison is `@kama/imagediff`'s exact one, as the tests' is.
- **`--flip-against <gpu>`** (`warp` or `swiftshader`, never beside `--golden`) draws on a player's GPU and holds the last
  frame to that software GPU's golden by NVIDIA's FLIP (`@kama/imagediff`), on two numbers: the mean error at most
  0.005, and at most 0.005 % of pixels (5e-5 of them) with an error above 0.1, so one missing highlight is not averaged
  away. The frame must be the golden's size. A frame past either limit fails and is printed as one line,
  `frame-png cube <gpu> <base64>`, which `tools/update-goldens.sh` never writes as a golden. Measured from the cube on the
  reference machine's GPU (an AMD Radeon 880M), the same on every run, debug and release: natively against WARP's golden,
  a mean of 0.00121 and no error above 0.037; in Edge at a scale of 1.5 against SwiftShader's, a mean of 0.00053 and 6
  pixels of 576,000 above 0.1, at most 0.118, on the cube's edges. Each limit is four times the most measured, rounded
  up; the cube a degree from its golden's turn, a mean of 0.0117 with 2 % of pixels above 0.1, fails both.
- With neither, the frame must be the window's size with the cube drawn at its centre.
- **The player's build, `--define CUBE_PLAYER`** (GFX-1's part 6, step 4; kyoten's rendering.md § Decided, 2026-11-20),
  leaves the harness out: `src/check.kama`'s goldens, PNG and FLIP, and the adapter hold `--golden` asks for. Its
  second line says `harness: out`, where the harness's says `harness: in`, and a run naming a golden fails before it
  draws. Under `--frames N` it still reads its last frame back and holds it as drawn. It is the build the gate measures
  as the web code a player gets. The goldens stay in its page as assets, and emscripten's file packager with them,
  about 6.8 KB of its JS, since kama packs a manifest's assets into every build (kyoten's KY-63).
- **Its manifest sets `ENVIRONMENT=web`,** a free saving, since it runs only in a browser: 0.7 KB of JS.
- **Its goldens** are the window's frames in device pixels: 640 x 400 on WARP, natively at a scale of 1 and in Firefox,
  the same bytes on both, and 960 x 600 on SwiftShader in Chrome for Testing at its 1.5. A native leg on a display at
  another scale fails its golden, saying both sizes. They are the example's own assets, since kama refuses an `assets`
  folder outside a package. `goldens/README.md` keeps the folder from being empty, which emscripten's file packager
  refuses. They are left out of the published package.

## The example, `examples/inspect`

What a glTF model holds, said as a build tool or an asset pipeline reads a model, where no GPU is: its asset, each
mesh's name, its lights, its cameras and each scene's nodes, read as a document alone (`GLTFDocument.read`), a package
of its own naming `@kama/graphics` by path. Its manifest names no `webgpu`, and it is built natively. The files a model
names are read beside it, through a resolver of its own on `std::fs`.

- **`inspect <model>`** reads the `.gltf` or `.glb` at the path `model` and prints `asset: glTF <version>, generator
  '<generator>'`, `meshes: <n>`, then `mesh <i>: '<name>'` for each mesh in the file's order; `lights: <n>`, then
  `light <i>: '<name>', <kind>, (<r>, <g>, <b>) at <intensity>` for each, `, to <range>` where it has one; `cameras:
  <n>`, then `camera <i>: '<name>', ` and its lens for each; then `nodes: <n>`, and `scene <i>: '<name>'` for each
  scene, `, the default` after the one drawn by default, its nodes under it, each `node <i>: '<name>'` two spaces in for
  each node above it, with `, mesh <i>`, `, light <i>` and `, camera <i>` where it names one. A model it cannot read is
  `inspect: <model> cannot be read: <why>`, and one the loader refuses `inspect: <model> is refused: <the GLTFError's
  message>`, each exiting 1. Given anything but one path it prints its usage and exits 2.
- **The gate** builds it natively, debug and release, and holds its manifest to naming no `webgpu` and the C it compiles
  to naming none of `@kama/gpu`'s or `@kama/window`'s code, then runs it on `NegativeScaleTest`'s `.glb` and `.gltf`,
  eight meshes each, on `PointLightIntensityTest`, eight lights, on `Cameras`, two lenses, on the Draco `Box`, refused,
  and with no model.

## The example, `examples/instances`

What a frame of many instances costs, a benchmark and not a picture: each step of instancing is measured by it before
the next is chosen (kyoten's rendering.md § Decided, 2026-12-29). It opens no window, draws into a target of its own and
prints a line for each view.

- **Its scenes** are `one`, one box and one material; `mix`, 100 boxes and 10 materials, an instance one of each at
  random; `apart`, a geometry and a material of its own for each instance, where nothing can be merged, to 10,000;
  `dense`, one box of 3,072 triangles; `moving`, `one` placed again before every frame; and `node`, `one` as an
  `InstancedMesh` whose node moves before every frame. Each stands at one density, seen by a camera with all of it in
  view, by one in its middle and by one looking away.
- **A line** gives the draws, the instances culled, the triangles and the misses; `frame`, the CPU's milliseconds in
  `renderViews`, the least and the middle one; and natively `done`, until the GPU has finished too, and for `moving`
  `placing`, its `place` calls. `node`'s are placed in `frame`, by its scene's walk. A page has no `done`, since a
  browser cannot wait for its GPU. Then, on a page too, `gpu`, what the GPU says the frame took (§ The renderer,
  `gpuTimes()`), and of it the depth prepass and the shaded pass, each the middle frame's and the frames' mean.
- **`instances --count N`** draws N of each in place of 10,000 and 100,000, `--frames N` times N frames in place of 40,
  `--scene <name>` draws one scene alone, and `--untimed yes` leaves the GPU's times out. It exits 1 where it timed nothing or a misuse was reported.
- **The gate** builds it natively, debug and release, and runs it at 60 instances, held to every view timed and no
  misuse, and to no time.

## Tests

`tools/test.sh` is the gate:
- `tools/check-roadmap.sh` and `tools/check-features.sh`;
- `tools/goldens-agree.sh` on five crafted records;
- `kama check` on the library, its tests and its examples, and on `tests/refused/`, whose marked lines each ask a read
  getter for a writable handle and whose others ask its twin: exactly the marked ones refused;
- then `tests/`, one program, built debug and release and run natively, and built for the web and run under `kama run`
  in Edge, Firefox and the pinned Chrome for Testing, each started as `tools/browsers.mjs` says;
- and `examples/cube` for 60 frames, built debug and release: natively on the GPU, held against WARP's golden by FLIP on
  Windows and Linux, and with the leg's `--golden`; and in each browser beside the tests, with the leg's `--golden`
  where it names one, and in Edge and in Firefox off Windows, each on its GPU, held against SwiftShader's golden by
  FLIP. Natively on macOS a window has no surface yet (`@kama/window`'s WIN-12, `@kama/gpu`'s GPU-11), so there the run
  is held to saying so in `@kama/gpu`'s words, until GPU-11 turns the hold red. Each run is held to its last frame read
  back, as its golden, within FLIP's limits or as drawn, to 60 frames with no misuse reported, and to the build it says
  it is;
  its release build's JS to Closure. A leg that holds the cube to no golden fails. Natively the cube naming SwiftShader
  on WARP fails on its adapter and compares and prints no frame; a run a frame short of its golden fails it by its
  texels and prints the frame, which holds the comparison itself; and the cube on the GPU stopped 30 degrees short of
  its golden's turn fails both of FLIP's limits and prints its frame, which holds FLIP's hold itself. No passing run
  prints a `golden-png` or `frame-png` line;
- **the cube as a player gets it** (GFX-1's part 6, step 4): natively, its player build says its harness is out and
  refuses `--golden warp` before it draws; built for the web at `--release`, its JS held to Closure, it is run once in a
  player's browser (Edge or Chrome as installed, else the first there is), held to 60 frames drawn with no misuse and
  read back as drawn, to `build: release` and to `harness: out`; and its wasm plus its JS, each at brotli quality 11, is
  the ratchet (`tools/web-size.mjs`, the `brotli -q 11` command line's bytes). It is held to the last entry of
  `examples/cube/web-size.json` for the emcc that built it, since a build's bytes are its toolchain's as much as its
  source's: above it the gate fails, saying by how much, and raising the record takes a written reason; below it, it
  passes and says to lower the record. Only `tools/update-web-size.sh "<why>"` writes the record, appending the size
  with its date, its kama, its emcc and the reason. `tools/web-size.mjs` is held first on crafted records, 16 cases: a
  build at, a byte over and under its record; the last entry the record, not the largest; another emcc's entry not this
  build's; no entry for its emcc, none at all, no record, a record not JSON; an entry with no reason, or whose code is not
  its wasm plus its JS; a part measured as nothing, a measurement not two byte counts; and a record with no reason, a
  record appended and then held, and a record that changes nothing;
- **the browser legs switch:** `KAMA_BROWSER_LEGS=0` leaves every browser run out, saying so for each, `1` fails a run
  that would skip one, a missing Chrome for Testing included, and unset each machine runs the browsers it has
  (`tools/browsers.mjs`, kyoten's); held on 11 crafted cases, as is `tools/fetch-browsers.sh` filling the folder
  `tools/browsers.mjs` reads;
- **every failure a `FAIL` line,** a crashed run's or a refused build's included, each naming what failed, held on 5
  crafted cases; the cube's hold on macOS on 2; the golden each browser's leg names on each system on 6, and each native
  leg on 3;
- **the gate's last word on itself:** it runs itself once more under `tee` and fails a run that printed a `FAIL` line,
  whatever its status said, so a check that prints FAIL and forgets the status cannot pass. A passing gate prints none.

Natively on Linux it is 2,296 cases on an RTX 4090 and 2,294 on lavapipe, which offers every present mode; 2,293 in
Firefox and 2,334 in Chrome for Testing there (2027-01-01): a leg that names a software GPU compares its goldens too, a
web leg reads the page's canvas and holds that it offers `Fifo` alone, and natively a mode the surface offers is taken.
Natively the window run opens a system window, so it needs a display. On macOS the window run holds a renderer on it
reporting once, as `Window`, that it has no surface yet, and leaves the cases after it to GPU-11, saying so. Natively on
Windows the legs run with `@kama/gpu`'s `dxcompiler.dll` on the PATH (`tools/legs.sh`), so Direct3D 12 compiles with
DXC, as Firefox's WebGPU does.

- **The goldens** (kyoten's rendering.md § Decided, GFX-1's part 1, questions 2 and 3):
  - Each leg names its software GPU: `--golden warp` natively on Windows and in Firefox there, whose fallback adapter
    is WARP, Direct3D 12's, `--golden swiftshader` in the pinned Chrome for Testing, started with the flags that offer
    WebGPU SwiftShader. Edge and an installed Chrome, which run on their real GPU as a player's do, Firefox off Windows,
    which has offered no other fallback adapter, and macOS natively name none. The gate fails a pinned Chrome for Testing
    that ran naming none. Every Chromium leg runs at a device scale of 1.5 (`tools/browsers.mjs`), so Edge's frames are
    SwiftShader's size.
  - A frame is held to its golden by `@kama/imagediff`'s exact comparison (`compareExact`), the golden the reference and
    the frame the test; the words are the harness's.
  - The adapter is asked for with `forceFallbackAdapter` and held to what it can say: its kind is CPU, and SwiftShader's
    architecture names it.
  - Every frame is held byte for byte to `tests/assets/goldens/<test>/<gpu>.png`, read through `std::asset` and decoded
    with `@kama/image`. A frame that differs, or has none, fails and is printed as one line,
    `golden-png <test> <gpu> <base64>`, the frame as a PNG at `archival()`.
  - `tools/update-goldens.sh`, run on purpose, writes those lines, the tests' and `examples/cube`'s, each among its own
    legs. It refuses, writing nothing, when the legs of one GPU disagree.
  - The gate holds every leg that names a GPU to declaring and matching every golden there is for it. It holds every
    leg, whether it names a GPU or not, to running its GPU cases to the end (`gpu cases: all run`).
  - A leg whose device never opens fails saying why, with its last lines, never a panic: the gate asks a browser that
    offers no fallback adapter (Edge, or an installed Chrome) for WARP.
  - Natively, a run naming a GPU the harness does not know fails. So does a run naming SwiftShader on WARP, which
    compares no golden and prints no frame, so WARP's frames are never written as SwiftShader's.
- **The harness, with no GPU:** frames made in memory, held to goldens made in memory. That covers:
  - a match;
  - a blue and an alpha one step off;
  - a golden upside down, missing, of another size, not a PNG, unreadable, or 16 bits a channel;
  - an opaque golden written as RGB;
  - a frame of the wrong length;
  - the printed line, held to `archival()` made apart;
  - a golden's names.
- **The harness end to end:** two triangles at 4x MSAA, resolved into 37x23 and read back. The goldens are
  `harness/warp.png` and `harness/swiftshader.png`. WARP draws 381 texels and SwiftShader 382.
- **`Color`, with no GPU:**
  - every 8-bit value through `fromHex` and `make`;
  - the linear values against three.js's curve in float64;
  - the channels' order;
  - `make`'s channels.
- **The renderer, on each leg's GPU:**
  - `#336699` reads back exactly, on every leg, hardware included, and against `readback/<gpu>.png`;
  - a second read says `Taken`;
  - another colour at alpha 0.4, cleared through a copy;
  - a target never cleared;
  - a read dropped while pending;
  - a second renderer on the same device, with the defaults;
  - no WebGPU error.

  The cases never poll the device.
- **Part 2, with no GPU:**
  - `Euler`, in every order: its quaternion against the product of its axes' matrices, `fromQuaternion` giving back its
    angles, `reordered`, `fromDegrees`, a node's rotation read and written after a quaternion write (nearest, its own
    triple, its order kept), the quaternion following a rotation, and `rotateOnAxis` with an axis of any length;
  - `BoxGeometry`: its counts and groups, the first vertex of each face and the first face's triangles against three.js's
    worked by hand, every triangle's winding against its normal, segments, and a count below 1;
  - the camera's projection against three.js's, its depth at the near and far planes, a changed field of view, and an
    infinite far;
  - `MeshBasicMaterial`'s default, and its version moving with its colour;
  - the tree's add, remove and freeing;
  - question 4's refusals: a node added under itself, its child, its grandchild, or its own child with a parent of its
    own, each refused with `false` and nothing changed; `isAncestorOf` above a child and a grandchild, never itself, its
    parent or a node elsewhere, and following a node `add` moved.
- **Part 2, on each leg's GPU** (`tests/src/boxes.kama`):
  - two boxes crossing in depth, against `boxes/<gpu>.png`, and on every leg every texel the backdrop or a box's colour,
    exactly, or at an edge the GPU's resolve of 4 samples of them (`tests/src/coverage.kama`: their linear values
    averaged, then encoded, within a step), which a wrong colour almost never is;
  - `info()` as the scene changes: nothing changed, one box moved, the scene moved, a mesh added and removed;
  - the nearer box covering the farther, and the same bytes in either draw order;
  - world matrices through a turned parent, `rotateOnWorldAxis` under one, `lookAt`, and a mesh removed giving up its
    record;
  - a camera inside a box seeing the backdrop;
  - a material's colour changed after its first frame;
  - question 4's on the GPU: a refused add (the scene under one of its own meshes) marking nothing and drawing the same;
    a camera naming no target drawing nothing, reported once as `NoTarget`, and drained; `printErrors` true by default
    and false once turned off; a renderer told not to print keeping the oldest 64 of 70 and counting 6, its count
    drained too.
- **Part 3, with no GPU** (`tests/src/nodes.kama`), each want the WGSL as written by hand:
  - `wgslNumber`: the shortest digits; 1,043,716 float32s, every 4,099th of each sign, reading back as themselves directly
    and through a float64; `7.038531e-26` written with its float64 digits; an infinity and a NaN refused;
  - `MaterialSettings`: the uniform layout, each value's bits at its offset, an empty block's 16 bytes, two floats side by
    side, and a mat3's columns each on 16 bytes;
  - every node an operator, a built-in or a typed function makes carrying its node type's WGSL type, and the node types
    WGSL's own;
  - `MeshBasicMaterial`'s module through the `Material` contract, and its settings the linear colour;
  - a material that sets nothing drawing white; typed functions written once, callees first, with lets, and the lets
    counted; a function of a vector; a node used once written in place; a second compile from the same named nodes giving
    the same WGSL (kyoten's KY-59); varyings, from an attribute and from `varying()`; a material's own vertex position
    with a let both stages' values share;
  - every operator and built-in spelled: a float's, a vector's and a vec4's;
  - a graph nested 256 operations deep, each of its 128 rounds a `let`, which a debug web build compiles on its
    256 KiB stack; and, each a compile that looks into a node once for every way it is reached would never end: the
    same graph handed on by `varying()`, through a shader function as deep that the vertex stage calls, and in a
    lighting model's term, what depends on a light inside the loop and what depends on none before it; and 32 shader
    functions, each reading in its body the call it is also handed, each written once, a `let` where their calls nest
    past 32 levels; one derivative, and one sample,
    each read by the bodies of two shader functions the vertex stage calls, each function refused by its name, and a
    program's own sample read so, each body reading it after a part that samples nothing; and a light sum read by both
    stages, what depends on no light written before each stage's own loop;
  - a compile's time growing with its graph's size (`tests/src/growth.kama`): a graph of 32,000 parts compiled in under
    6 times as long as 32 of 1,000, each side timed as one interval, the fastest of three runs, the ratio the machine's
    own, for each shape that met all it had met again: parts each read once, each read twice, a let each, long beside
    the compile's work on its node, a sum handed on by `varying()`, the body of a shader function the vertex stage
    calls, a shader function a part, and a lighting model's term;
  - graphs walked on the compiler's own lists (`tests/src/deep.kama`), each 100,000 rounds of x * x + 0.25 deep, each
    round a `let`: in the fragment stage, handed on by `varying()`, as the body of a shader function the vertex stage
    calls, and in a lighting model's term; and 30,000 shader functions, each calling the next in its body, written
    callees first;
  - values read once nesting past 32 levels as WebKit's parser counts, each a `let` (`tests/src/nesting.kama`), each
    module held to 64 levels so counted and compiled on the leg's GPU: 300 rounds of x + 0.25, a `let` each 33; 99
    nested calls and 99 negations, one each 17; at the bound, 28 rounds inside the stage's `vec3f` and `vec4f` as they
    are and 29 making the `vec4f` a `let`; a shader function's body of 32 rounds returned as it is and one of 33 a
    `let`; the rounds handed on by `varying()`, the vertex stage writing their lets; the rounds as a lighting model's
    term, inside the loop over the lights; and each kind of node at the bound, rounds over it nesting 33 levels so a
    level more or less for the kind moves the `let`: a negative number, an absent colour's `vec4f(1.0)` and its member,
    the normal on each side, `dFdx` and `dFdy`, and a varying inside a varying's source; a `let` read twice, its
    second read nesting none; and a program's own name, written where it is read however deep its text, as every leaf
    is, its text counted as WebKit counts;
  - a module a browser would refuse for its nesting refused, its line named with both counts (`tests/src/nesting.kama`),
    and each module the compile accepts compiled on the leg's GPU, at the bound both ways: returned by a shader
    function, 126 parentheses nesting 128 and 127 refused, 63 calls nesting 128 as WebKit counts and 64 refused, 126
    unary operators and 127; inside the loop over the lights, a term over 124 parentheses and 125; and the module read
    as the parsers read it, `&&` one operator, a block comment holding another, a line comment and WGSL's blank space
    past ASCII counting nothing, a `<` after a number a comparison and one after a name a template list, spaced or not,
    an `array`'s count a level in as WebKit counts, an array's type inside an array's template list none to WebKit, a
    count inside a count one more, and calls of `f32(` and of a program's own `for_2X(` each a call; a refused line's
    start cut at a character's start; and each rule of the reading at the bound, in a module WGSL takes: a candidate
    `<` dropped after a number, by `<<`, by `||`, by its parentheses' `)` and at a `>` of another depth; `<=`, `>=`,
    `!=` and `==` each one operator inside an array's count; four arrays deep, Tint's count past WebKit's, 128 written
    and 129 refused after a line WebKit counts 128; a call with no argument; an index no call; a unary operator's level
    lasting past a comment and through a member, and ending with its operand; a template list's name a callee; `--` two
    negations; `*` and `&` unary operators; and an array's count's level ending with its template list;
  - graphs freed with no level of the stack a node: a chain 300,000 deep, 50,000 shader functions each called in the
    body of the next or holding the call of the one before as a value only it holds, a function whose body is 300,000
    deep, and a function two calls alone hold, which keeps its values and body when one goes;
  - each refusal of § The compiler, in its words.
- **Part 3, on each leg's GPU** (`tests/src/shaders.kama`):
  - every module the node cases wrote, compiled by the leg's own WGSL compiler (naga natively and in Firefox, Tint in
    Chromium) with no message, not even a warning;
  - a mesh whose material is refused drawing nothing beside one that draws, reported once as `Material` in the compile's
    words, and neither compiled nor reported again on a second render;
  - the mesh that draws has a material whose vertex stage reads one of its settings, and it draws with no WebGPU
    error;
  - a mirrored box drawn from outside only: a camera inside it sees the backdrop, and a box not mirrored beside it,
    drawn first by the same renderer with the same WGSL, needs a pipeline of its own; seen from outside, it shows;
  - a camera inside a room, a box not mirrored, seeing a box outside it through the walls it does not draw, which a depth
    prepass that wrote them would hide (part 4).
- **Part 3's second part, with no GPU** (`tests/src/nodes.kama`): `normalWorld()` and `positionWorld()` spelled, two
  reads of the normal sharing one varying, and two varyings alike but for their operator, for the member they read or
  for the built-in they call kept apart; the normal matrix refused in the fragment stage; `Mat3Node`'s type and
  operators; and `normal` and `mat3x3f` refused as names.
- **Part 3's second part, on each leg's GPU** (`tests/src/normals.kama`): a box turned 25 degrees about x and 35 about
  y under a parent scaled (2, 0.5, 1), a shear, drawn by a program's own material showing `normalWorld()` as a colour.
  Every texel is held, within 2 steps, to a face's normal worked in float64 as S⁻¹ R n and encoded as the sRGB target
  holds it. Then the same under a parent mirrored on x, its normals still pointing out, and no WebGPU error.
- **Part 3's second part, step 2, with no GPU** (`tests/src/standard.kama`):
  - `MeshStandardMaterial`'s defaults;
  - each value's `Mut` moving `version()` and not `graphVersion()`;
  - its settings' names, types and offsets, and each value's bits;
  - `emissiveNode` set and cleared, each moving `graphVersion()` and not `version()`;
  - `MeshBasicMaterial`'s `graphVersion()` staying 0 as its colour changes.
- **Part 3's second part, step 2, on each leg's GPU** (`tests/src/standard.kama`): a box drawn by `MeshStandardMaterial`
  with no light, its centre held within a step of the want worked from the linear values, and opaque:
  - black by default;
  - its emissive;
  - at half its intensity, half the linear value;
  - a program's own `emissiveNode`;
  - the emissive back once that node is cleared.
- **Part 3's third part, step 1, with no GPU** (`tests/src/dfg.kama`):
  - `dfgTable()` holding r187's 512 half floats, held to their FNV-1a hash and its first and last texel;
  - `dfg()` spelled: `DFGLUT` written once, sampling the table group 0 declares, and read through one let; a material
    that samples nothing declaring no texture;
  - its refusals: `dfg()` called in the vertex stage, a sample there itself, a sample of a texture the renderer does not
    bind or with no coordinate, and a function named `dfgTable`, `dfgTable_sampler`, `sampler` or `texture_2d`.
- **Part 3's third part, step 1, on each leg's GPU** (`tests/src/dfg.kama`): sixteen boxes, each a program's own
  material showing `dfg()` at its own point as (scale, bias, 0). Each centre texel is held within a step to the table's
  half floats decoded in float64, mixed as a linear sampler that clamps mixes them, and encoded as the sRGB target holds
  them: at texel centres, halfway between two texels across and down, between four, and past each edge. Every point is
  a multiple of 1/32, where the GPU's own sub-texel weights are exact. No WebGPU error.

  Then a program's own material that counts its compiles: once at its first draw, not on an unchanged frame, once more
  after its `graphVersion()` moves, and not for a setting's change. No WebGPU error.
- **Part 3's third part, step 3, with no GPU** (`tests/src/physical.kama`):
  - a standard material's WGSL holding each of three.js's functions once under its name, the DFG table's read and the
    camera's position before the loop over the lights, and `BRDF_GGX` inside it; the occlusion's two functions in a
    material that gives an occlusion alone, and the number raised to a power there held at 0;
  - the float64 reference the drawn cases are held to against what three.js r188 itself drew under an ambient light, 13
    surfaces, turned, coloured, metal and occluded, within 0.0002 (kyoten's `.scratch/audit-r188/ambient-188.html`);
  - the physical model lit in the vertex stage, refused in the DFG table's words;
  - the three new slots unset by default, and each set or cleared moving `graphVersion()` and not `version()`.
- **Part 3's third part, step 3, on each leg's GPU** (`tests/src/physical.kama`):
  - a program's own material showing `cameraPosition()`, in either stage: the camera's position, then moved, then under a
    moved parent, each centre texel within a step; the camera moved compiling nothing;
  - a program's own material drawing `fSchlick` at a grazing `dotVH` of 0.3, with an F90 of 0.5, within a step;
  - a box drawn by `MeshStandardMaterial` under r188's physical model, seen from a camera off the axis, its centre texel
    held within a step to r188's formulas worked in float64 from the exact ray through it, the DFG table read as
    `dfg.kama` reads it: one sun on a dielectric of roughness 0.5; the same as a metal; two suns and an ambient light at
    roughness 0.2, half metal; the three slots set, a roughness of 1.5 among them, capped at 1; the slots cleared with an
    emissive; and an ambient light alone on the default material;
  - an ambient light alone on a program's material, (lit − r188's float64 value) × 128 + 0.5, within a step of mid-grey,
    so a term of a thousandth is many steps: a white dielectric, a grey metal, an occluded half metal and an occluded
    black dielectric. No WebGPU error;
  - an ambient light alone on a wide box, its centre texel within a step: a metal facing the camera; turned 65 degrees, a
    smoother metal, a quarter metal and a dark dielectric; a smooth metal turned and occluded, and a dielectric occluded.
    Then where r188 gives no number or no end: an occlusion below 0 beside a sun, and a rough metal of a colour past 1;
  - a program's own material drawing `reflectedDirection` at a roughness of 0.8, and one drawing
    `environmentBrdfMultiScattering` at an F90 of 0.5, each within a step;
  - how rough a surface's turning normals make it, on a square whose vertices' normals turn across it, each centre texel
    within a step of the change worked in float64 from the exact rays through it and the texels beside it: along the
    view's x, turning either way, and its y, by a camera rolled about its view, so the world's axes say otherwise; along
    its z, across and down alike, the larger and not the sum; and 0 shaded flat. `cameraViewMatrix()` takes a point to the
    rolled camera's view space. The square under one sun mirrored into the camera, at roughness 0 and 0.1, is as bright
    as r187's formulas make it with the geometry's roughness added.
- **Part 3's third part, step 4, the lit goldens, on each leg's GPU** (`tests/src/lit.kama`): one for each feature part 3
  built, named as FEATURES.md names its test:
  - `light-directional/<gpu>.png`: the default box seen from a corner under two suns of different colours and
    intensities, one aimed at a target off the origin;
  - `light-ambient/<gpu>.png`: the same box under two ambient lights;
  - `material-standard/<gpu>.png`: three boxes under a sun and an ambient light: a rough dielectric with an emissive, a
    smooth dielectric and a metal.

  On every leg, hardware included, each face the camera sees well is held at the texel its centre falls in, within a
  step of r188's formulas worked in float64 along the exact ray through that texel (`physical.kama`'s reference, at any
  point, normal and eye). WARP draws the same bytes natively and in Firefox. SwiftShader's frames differ from WARP's in
  4, 32 and 380 texels. No WebGPU error.
- **Part 4's step 3, tone mapping, on each leg's GPU** (`tests/src/tonemap.kama`), one renderer making Blender's table
  once for every job:
  - `blenderAgxTable()` holding twelve of Blender 5.3's entries, copied from its file, each within half a half float's
    step of Blender's value and its 7-decimal rounding;
  - eighteen swatches, from black to 1,000, the primaries, skin, sky and gold, through each curve: `BlenderAgX` within a
    step of what Blender 5.3 shows, worked from its own table interpolated tetrahedrally (a blue, a deep cyan and a sea
    green sit between entries, where the formulas part from it by 10 to 22 steps); `AgX` within a step of r187's formulas
    worked in float64; `Neutral` within a step of Khronos's formula worked in float64; `None` clamped and sRGB-encoded;
  - a camera drawing into a 16-bit float target ignoring its tone mapping;
  - `tone-mapping-blender-agx/<gpu>.png`, `tone-mapping-agx/<gpu>.png`, `tone-mapping-neutral/<gpu>.png` and, since
    part 6's step 4, `tone-mapping-none/<gpu>.png`: a box running red to blue across it and over about nine stops up
    it, through Blender's AgX, r187's, Neutral, and clamped with no curve. Natively on Windows the legs compile with DXC, as
    Firefox does (`tools/legs.sh` puts `@kama/gpu`'s `dxcompiler.dll` on the PATH): under FXC, WARP's two legs round 2
    of r187's 2,048 texels a step apart (kyoten's rendering.md § Decided, DXC).

  The earlier tests set each camera's tone mapping to `None`, so each holds its own feature apart from the curve.
- **Part 4's step 2, the HDR frame, on each leg's GPU** (`tests/src/frame.kama`):
  - a 16-bit float target read back as a 16 x 12 `Rgba16Float` image in linear sRGB;
  - at EV100 1, a `#336699` box stored as its linear colour × 2^−1 / 1.2, and the clear colour exposed with it, its
    alpha as cleared, each within a half float's step of the float64 value;
  - `max(0)`: a material's output of (−0.5, 0.25, −2) stored as (0, 0.25, 0);
  - an sRGB red of 4 stored unclamped, as its linear 25.3;
  - an 8-bit target showing white at EV100 1 as sRGB(2^−1 / 1.2), its clear alpha of 0.4 kept through the output pass
    as 102;
  - `clear(target:)` filling a float target with the linear clear colour;
  - and with no GPU, the camera's default exposure and tone mapping (Blender's AgX), `ev100For` and the named exposures.

  The lit goldens were written again for it: storing the scene as half floats before the 8-bit encode moves 2 to 44
  texels of each by one step, never more.
- **Part 4's step 4, 4x MSAA resolved by the GPU, on each leg's GPU** (`tests/src/frame.kama`): a white box turned 30
  degrees on black, so its edges cross texels slantwise, every texel's red k quarters of white and each of a quarter, a
  half and three quarters found: in a float target as linear values, within a half float's step, and in an 8-bit target
  sRGB-encoded after the resolve, within a step (137, 188 and 225). Every golden with an edge was written again for it;
  the normals cases hold an edge's texel to the resolve of 4 samples of the faces' colours and the backdrop.
- **Part 4's step 5, the anti-aliasing methods, on each leg's GPU** (`tests/src/antialias.kama`): one renderer draws a
  box turned 30 degrees, in (20, 4, 1) on a dark clear of alpha 0.25, into one float target, its method changed between
  renders, so each change is held to take effect at the next render. Each texel is held to what its method makes of k
  of its 4 samples, worked in float64, and each of k = 1, 2 and 3 found: the tone-mapped resolve by default, within two
  half-float steps, since it rounds twice, the samples stored and the texel written, and undoing the weight multiplies
  the first (WARP measured 1.1 steps); the GPU's average under `Msaa4`, within a step; only the clear's and the box's
  under `None`; the tone-mapped resolve again once set back. Then the tone-mapped resolve into an 8-bit target, clamped
  and sRGB-encoded after it; a box whose shader squares 10^30, stored as infinity, resolved as one at 65504 and never
  NaN; and a clear colour of linear (−1, −0.5, −0.25), given back as it was. The method is set back to the tone-mapped
  resolve by `applyQuality` with the library's `High` (part 5's step 4), so the next render is held to draw by what was
  applied. The goldens
  `anti-aliasing-msaa4-tone-mapped`, `anti-aliasing-msaa4` and `anti-aliasing-none` draw a bright box's edges over a dim
  one and the dark, through Blender's AgX, one renderer drawing all three. **Every test written before step 5 makes its
  renderer with `gpuResolved` (`tests/src/coverage.kama`), the GPU's resolve,** so its goldens and colour checks keep
  their bytes, as step 3 set the earlier tests' tone mapping to `None`.
- **Part 5's step 1, pipelines compiled off the frame, on each leg's GPU** (`tests/src/compiling.kama`): each case on a
  renderer of its own, a red unlit box drawn into a 16 x 12 8-bit target with no tone mapping. By default a new scene's
  first render draws nothing, 3 misses (the box, the tone-mapped resolve, the output) and the box skipped, and a target
  cleared to `#336699` still shows it, since the output pass is left out; drawn again each tick, a render with no miss
  comes and shows the box. `Skip` is the same first render. `Wait` draws the box at once, counting the 4 pipelines it
  compiled, and the next render compiles none. `compile(scene:, camera:)` comes to `Ready`, stays so, and the render
  after it draws everything with no miss. A material passing 40 values between its stages, beside a box that draws:
  its request answers, `takeErrors()` reports it once before any render, as `Material`, in the device's words, which
  say its stages' interface was refused (wgpu-native names the limit, Dawn each location past it, and Firefox gives
  only wgpu's first line), the other box draws, and it is no miss; drawn with no compile by a renderer that prints and
  never reads `takeErrors()`, the render that finds the refusal prints it, once (below). A scene compiled at `Msaa4` and
  drawn at `Msaa4ToneMapped` is resolved by the GPU that render,
  one miss, and none once the resolve answers; set back to `Msaa4`, it draws at once. **A render never draws with a
  pipeline it asked for itself:** twelve boxes, by turns of two materials, so another material's shader module is made
  between two draws that share a pipeline, are all skipped by a new scene's first render, under `Skip` and, with no
  general form drawn, under `General`. Before the fix, natively, five of them were drawn, on every run. A refusal one
  render found is reported by `takeErrors()` polled alone, with no render after it. **A mesh's two refused pipelines
  are one report:** twelve meshes, each a refused material of its own, drawn each tick with `takeErrors()` read after
  each render until a compile request over the scene is `Ready`, are twelve reports. Natively the two answer apart now
  and then (one native run in fifteen printed the depth-only line alone); held still by a probe that keeps one twin's
  answer for its next poll, the code before the fix made 24.
  **Every test written before part 5 makes its renderer with `waiting` or `gpuResolved` (`tests/src/coverage.kama`),
  which compile during the render, `WhileCompiling::Wait`,** so one render draws everything, as they were written to
  read.
- **Part 5's step 2, a material's general form, on each leg's GPU** (`tests/src/general.kama`; its WGSL in
  `tests/src/nodes.kama`, compiled by each leg's compiler with no message): each case on a renderer of its own, lit
  `MeshStandardMaterial` boxes 3 metres ahead of a camera, a sun and a dim ambient light, into a 32 x 24 8-bit target
  with no tone mapping. In seven trials a scene is compiled, a mesh added and drawn by its material's general form (one
  miss, `general` 1), then drawn each tick until its own pipelines answer, and the second image is held to the first
  byte for byte:
  - a copy mirrored on x beside the compiled box; and the reverse, a copy not mirrored beside a compiled mirrored box;
  - a camera inside a mirrored room added after a box beyond it was compiled: the box shows through the walls, which
    `fsCull` keeps out of the depth prepass;
  - a flat box (depth 0) facing the camera, its two faces on one another, so the shaded pass's Equal test passes for
    both and `fs` must discard the back one, drawn after it;
  - a mirrored copy of a box whose material is `BackSide`, and of one whose material is `DoubleSide` (GFX-2's first
    part): the general form culls by the side, and negates the normal on the face drawn as the own pipelines do;
  - the mirrored room again, its material `DoubleSide`: the general form discards none of its walls, so the corner shows
    a wall and the box beyond is hidden, as the room's own pipelines draw it.

  The method then set to `None`, both meshes of the first trial are skipped: a general form is drawn only at the samples
  a texel it was compiled at. A material passing 16 values, as many as a device takes, has its own pipeline and no
  general form, which takes two more: its refusal is reported once, as `Material`, once its own pipeline is made, a mirrored copy is skipped,
  and a render's miss asks for it too. `Skip` never draws by a ready general form, `compile` under `Skip` asks for none,
  and `Wait` compiles a mirrored copy's own two pipelines during the render.
- **Part 5's step 3, the stand-in and a mesh's own way, on each leg's GPU** (`tests/src/standin.kama`), in step 2's
  scene. Every case is held on the first render of a variant nothing asked for, after a compile polled to `Ready`, so
  it holds natively too, where `@kama/gpu`'s threads may answer between two renders. A pipeline is the renderer's for a
  material's WGSL, whichever material wrote it, so the cases' materials that must not share one carry nodes of their
  own.
  - **A mesh's way over the renderer's:** a mesh's `General` under `Skip` is drawn by its general form, which compile
    asked for since its way is `General`, while a copy following the renderer is skipped; a mesh's `Skip` under
    `General` is skipped though its general form is ready, and compile asks for none for it; set back to `None`, a
    mesh follows the renderer again; a mesh's `Wait` has its own two pipelines made during the render, beside a copy
    drawn by its general form; and setting a mesh's way makes one world matrix at the next render.
  - **The stand-in:** `StandIn`'s first render, nothing compiled, skips the mesh (and the frame's two passes miss).
    In three trials, a mirrored copy, a camera inside a mirrored room and a flat box, a scene is compiled, a mesh
    added and drawn by the stand-in (one miss, `standIn` 1), then given a grey `MeshStandardMaterial` of its own and
    drawn each tick until its own pipelines answer: the image is the stand-in's, byte for byte. A program's red
    `MeshBasicMaterial` draws red, and a blue one named between renders draws blue. Compile asks for the stand-in only
    where a mesh's way is `StandIn`, the renderer's or a mesh's own, never for a mesh whose material is refused, since
    it never draws, and a scene compiled under `StandIn` draws with no miss. A stand-in passing 16 values, whose general form the device refuses, is reported once, by a compile or by
    a render's ask, and a stand-in its compile refuses once, in its compile's words; the draws that would take either
    are skipped.
- **Part 5's step 4, a renderer's quality** (`tests/src/quality.kama`). Every comparison goes through `Quality`'s `!=`,
  as a program's own would.
  - **With no GPU:** the library's `Low` takes `Msaa4`, and `Medium`, `High` and `Ultra` take `Msaa4ToneMapped`.
  - **On each leg's GPU,** on one renderer:
    - a new renderer's quality is the default's;
    - `applyQuality` of each of the library's four, over a method set to `None` directly so each changes it, writes the
      method and hands it back, and `quality()` reads it. Each case states the method it wants, so a preset that is
      wrong cannot pass it;
    - a game's own preset, the library's `Low` with anti-aliasing turned off, is applied as it is, over the tone-mapped
      resolve;
    - `quality()` reads a method set directly by `antialiasingMut()`;
    - `supportsAntialiasing` answers true for each method.

  That the next render draws by what was applied is held by an image, part 4's step 5's switch back to the tone-mapped
  resolve (above). Whether `applyQuality` hands back the quality in effect, rather than the quality it was handed,
  cannot be told apart until a method can step down: GFX-19's cases hold that.
- **Part 6's step 1, the renderer in a window, on each leg's GPU** (`tests/src/window.kama`), a run of its own in a
  window opened unfocused, natively a system window and on the web the page's `#canvas`. Each renderer there requests
  its own GPU through `make(window:, options:)`, the fallback adapter on a leg that names a software GPU:
  - **a device refused:** a renderer whose device asks for a 2D texture limit past every adapter's reports it once, as
    `Device`, and draws nothing, and a render after reports nothing more, and it says no adapter; a window read on it
    fails at once, and a compile on it is `Ready`;
  - **before the GPU answers:** the present mode is `Fifo`, the only one offered, a compile is `Pending`, and it says no
    adapter; renders draw nothing and report nothing (natively about a dozen), and one draws once the GPU has answered,
    and the renderer then says its adapter: on a leg that names a software GPU the fallback one, field by field the
    check's device's adapter. The compile is asked then and is `Ready` once its pipelines are, and the render after
    draws into the window with no miss, each box twice;
  - **the window read:** a read is pending through a render into a window of no area (a posted `Resize` to 0 x 0),
    which draws nothing and reports nothing; two reads asked before one render each hand back that frame, the window's
    size in pixels; the frame reads as the same scene drawn into a target of its size, byte for byte, on every leg,
    hardware included, through the BGRA frames of Direct3D 12 and the web; on the web the page's canvas, read as a PNG
    through `toDataURL` in the tick that rendered (`tests/js/graphicstests.js`), reads as the window read, so the pass
    onto the window changed no byte; a read dropped before its frame leaves the render whole;
  - **a posted `Resize`** configures the surface again at the next render: natively the frame, and so the read, takes
    the posted size, and on the web the canvas keeps its own pixels; a camera with no aspect takes the frame's, there
    and before;
  - **a window larger than the device allows** (a posted `Resize` 16384 wide): its surface refuses it, reported once
    over two renders, as `Window`, and nothing is drawn; at its own size again it draws, with no report;
  - **vsync:** once the surface is read it offers `Fifo`, and on the web nothing else; the first mode it does not offer
    is reported once over two renders, as `Window`, each render drawing with `Fifo`, `presentMode()` saying what was
    set, and `Fifo` set again presents with no report; natively the first mode it does offer is taken with no report;
  - **the read's ends:** a renderer dropped before its next frame fails the read it holds; a renderer with no window
    fails a window read at its first poll, and offers `Fifo` alone; one made `withDevice` says its device's adapter at
    once, field by field;
  - **the camera's aspect:** 1 before a render; a 2:1 target's taken at a render; a fixed 0.75 kept through one, and
    read back; set back to `None`, the target's again;
  - **the golden `resize`** (part 6's step 4): the window's first frame, at its size in device pixels and the camera
    following its aspect, 160 x 96 at a scale of 1 and 240 x 144 at 1.5, held on a leg that names a software GPU. A
    posted `Resize` cannot be a golden, since natively the frame takes the posted size and on the web the canvas keeps
    its own, so WARP's two legs would draw two frames.

  Every other GPU case's camera now follows its target, its aspect dropped (one with no render fixes its own), and no
  golden moved.
- **Part 6's step 4, a golden for each feature GFX-1 built that draws something of its own** (kyoten's rendering.md §
  Decided, step 4's second asking, question 2; `tests/src/features.kama`), each a small scene in which the feature
  changes pixels, named as FEATURES.md names the feature's test, held byte for byte on WARP and SwiftShader:
  - `scene-graph`: a group turned 30 degrees and squashed, holding two unlit boxes, one turned and holding a third;
  - `camera-perspective`: three boxes going back from a 75-degree camera into a 2:1 target;
  - `depth-precision`: two slabs 600 m broad 5 km from a camera whose near plane is 10 cm, their faces 5 cm apart, and on
    every leg every texel where they overlap the nearer slab's colour, exactly;
  - `geometry-primitives`: a box of 6 x 6 x 6 segments under a program's material that pulls each vertex towards a
    sphere, so its faces round where a box of no segments stays flat;
  - `render-target`: two boxes crossing in depth in a 50 x 30 target, whose rows the copy pads;
  - `nodes`: a program's own node material, warm to cool by height in world space and shaded by a direction;
  - `nodes-override`: `MeshStandardMaterial`'s colour, roughness, metalness and emissive slots set to nodes over the
    world position, under a sun and an ambient light;
  - `material-unlit`: `MeshBasicMaterial` beside `MeshStandardMaterial` of its colour under a strong sun, and on every leg
    the unlit box's faces its colour, exactly;
  - `light-units`: a box under a 100,000-lux sun and a 20,000-lux ambient light at EV100 15, through Blender's AgX, its
    backdrop exposed with it;
  - `exposure`: three.js's default light on a box seen 1.5 stops brighter, `ev100For(exposure: 2.828427)`, no curve;

  and `tone-mapping-none` and `resize` beside their runs (above). On every leg each frame is held to being read back
  with something drawn, and the frames raise no WebGPU error. **Named cases** hold what draws nothing of its own, each
  printed with its test's name: `flat-core:` (the records a frame writes, one moved, the scene moved, a mesh added and
  removed, and GFX-21's flat scene, below), `presets:` (the quality cases), `pipeline-cache:` (the compiling cases), `material-values:` (a value's change
  compiles nothing) and `geometry-buffer:` (the box's index and groups, and a program's own geometry,
  `tests/src/geometry.kama`: its attributes in each type, normalized or not, its index, groups, normals and
  `toNonIndexed` with no GPU, then a quad made from attributes and read back on each leg, indexed, in vertex order, with
  no normal, moved by a position set after a render, which the next render draws, and made of normalized int16
  positions with a uint8 index; and `toTrianglesDrawMode`: a strip's and a fan's index, of five vertices, six and
  three, through a uint8, a uint16 and a uint32 index, each kept in its type, of 65,535 vertices and of 65,536, of
  fewer than three, its groups cleared, `Triangles` and a geometry with no position left as they are, one with an
  index and no position converted, then a strip
  and a fan of four triangles each drawn under `Side::Front` and read inside every triangle) and `gltf:` (the loader's document, `tests/src/gltf_document.kama`: a `.gltf`
  and a `.glb` read, buffers from each source, and each way a file can be wrong refused with its kind and pointer; and
  its accessors, `tests/src/gltf_accessors.kama`: each component type, normalized, each type's item size, a byte or
  short matrix's padded columns, a strided view, zeros and sparse values, and each way an accessor, its bufferView or
  its sparse part can be wrong refused at its pointer); `glTF scenes:`, `glTF nodes:`, `glTF names:` and `glTF
  associations:` (the scenes and their nodes, `tests/src/gltf_scene.kama`: each scene and node built, placed and named,
  each node's glTF index, and each way a scene or a node can be wrong refused at its pointer); `glTF meshes:` and `glTF
  materials:` (the meshes and materials, `tests/src/gltf_meshes.kama`, on files it writes: each attribute under its
  name in its own type, an index, a strip and a fan made triangles, point and line primitives kept, each factor or its
  default, a `KHR_materials_emissive_strength` its `emissiveIntensity`, listed or not, a `KHR_materials_unlit` a
  `MeshBasicMaterial` of its colour, its sides and its vertex colours, listed or not, a file requiring either read,
  glTF's default material,
  `vertexColors` on where `COLOR_0` is drawn, a geometry and a material shared, each
  way a mesh or a material cannot be drawn as the file means it refused at its pointer, and what only breaks the
  validator's rules read as three.js reads it); `glTF mesh nodes:` and `glTF draws:` (a node's mesh in its scene,
  `tests/src/gltf_mesh_nodes.kama`: a node that is its mesh's `Mesh` or `Group`, a point primitive's stand-in, each
  object named as three.js names it, `_instance_` copies counted on at each use, a node in two scenes, `meshIndexOf`
  and `primitiveIndexOf`; then on the GPU, a loaded quad drawn byte for byte as the same quad built by hand, plain and
  in vertex colours, a mesh two nodes use drawn at each, a mesh of a triangle list and a strip drawn each in its
  material, front faces alone, beside a point primitive that draws nothing yet, and a fan drawn as both its triangles
  beside a line, a line loop and a line strip that draw nothing yet, a PNG's base color texture drawn upright at
  glTF's uvs byte for byte as the same quad built by hand with three.js's uvs and its rows flipped, and an unlit
  material under a sun, its emissive white, drawn byte for byte as the same quad built by hand with a
  `MeshBasicMaterial` of its colour); `glTF textures:` (a material's base color, metallic-roughness and emissive maps,
  `tests/src/gltf_textures.kama`: an unlit material's base color map its `map`, its other textures neither decoded nor
  listed; SimpleTexture of glTF's
  sample models, from its file and from a data URI, its settings, its texels and its name; each GL code of a sampler's
  and its defaults; one `Texture` for one image and one sampler and two sharing a source for two; a metallic-roughness
  map both the roughness and the metalness map, one `Texture` in no colour space, and TwoSidedPlane's; one image and
  sampler as both kinds of map a `Texture` for each colour space, of one source; an emissive map its `emissiveMap` in
  sRGB, one `Texture` with a base color map of its image and sampler and a `Texture` of its own beside a
  metallic-roughness map's; a WebP's map, one of a PNG that does not decode, of each kind, and each other map still
  listed; a map under a listed `KHR_texture_transform` drawn through it, of each kind, first among its extensions or
  not, its numbers, its rotation's matrix, its `texCoord`, the textures it shares and keeps apart, TextureTransformTest's
  nine maps, and one through a transform the renderer cannot draw still listed; one under an unlisted transform drawn
  without it; a PNG that does not decode `IMAGE_DATA_INVALID` at its image, once, named by a base color,
  a metallic-roughness or an emissive map; and a texture's and an
  image's name read as strings); `glTF JPEGs:` (`tests/src/gltf_jpegs.kama`: a JPEG in a view and one in a data URI under
  every map the library draws, a source an image, `imagesPending()` 0 natively and on the web the images the browser
  decodes; one cut short refused as the file is read, on every leg; none asked for with `loadTextures()` off; a loaded
  quad drawn once its JPEG is in, byte for byte as the same quad built by hand, its `GLTF` kept or dropped, and so on two
  threads the loader was handed; and on the web one the browser refuses, named by `imagesPending()` and by the renderer,
  once each, and drawn as with no map); `glTF workers:` (`tests/src/gltf_workers.kama`, on workers that keep each job
  until the case runs or drops it: a job an image, a JPEG's and a PNG's, once however many maps sample it, both on their
  way until run; one of each that does not decode named late, once, by its format, and as late when a thread was done
  before the file was read; and those dropped unrun named; on the web no job handed over); `worker threads:` (`tests/src/worker_threads.kama`: how many a set has, three jobs at once and
  no more with 5,000 handed over meanwhile, each run once, and a set dropped giving up those not begun); `glTF cameras:`, `glTF lights:` and `glTF view:` (a
  node's camera and light, `tests/src/gltf_cameras_lights.kama`: a node that is its camera or its light, a `Group` of a
  mesh, a camera and a light in three.js's order, each named as three.js names it, `_instance_` copies counted on at
  each use, an unplaced camera's name, glTF's numbers and defaults, the stand-ins, each switch off, `cameras()`,
  `directionalLights()`, `cameraIndexOf`, `lightIndexOf` and a `Group`'s mesh's primitive, each way a camera or a light
  cannot be drawn as the file means it refused at its pointer, each number past float32's range among them, its switch
  off too, and what only breaks the validator's rules read as three.js reads it, a spot's cone out to π/2; then on the GPU,
  a quad drawn through a file's camera byte for byte as through the same camera built by hand, with and without its
  `zfar` and `aspectRatio`, lit by a file's sun on a turned node byte for byte as by the same sun built by hand, and lit
  by nothing with `loadLights()` off); and `material-flags:` (a
  material's side, `tests/src/sides.kama`: its default, `MaterialState.defaults()`'s, `sideMut()`, `state()` and
  `graphVersion()` with no GPU, then a quad drawn and read
  back on each leg, turned away under each side, facing the camera and mirrored under `BackSide`, lit from the camera's
  side under each side, a side changed after a render, and a program's own nodes reading `faceDirection()` in each
  stage and `normalWorld()` in the vertex stage; and vertex colours and a material's layouts,
  `tests/src/vertexcolors.kama`: `vertexColors`' default, pair, `state()` and `graphVersion()`, a geometry's
  `vertexLayout()` for each shape of `normal` and `color`, and what a builder with no renderer writes, with no GPU;
  then a quad drawn and read back on each leg, its flag off and on, a colour of three and of four values, times the
  material's colour, as floats, normalized uint8 and normalized uint16 byte for byte, one material drawing a coloured
  and a plain quad with two compiled forms and, its flag off, with one, a colour set after a render and deleted, and
  one deleted of a quad with no normals, which leaves its positions alone, a lit
  `MeshStandardMaterial` held to a material of the product, a program's own `vertexColor()` and `normalLocal()` over a
  geometry with and without each, the report of a missing normal made once, a mirrored copy drawn by its general form
  in its colours, and a quad with no normals drawn by the stand-in; and flat shading, `tests/src/flatshading.kama`:
  `flatShading`'s default, pair, `state()` and `graphVersion()`, and what a builder writes for a state and a layout,
  the face's normal by the flag and by the layout, not negated under `BackSide` or `DoubleSide`, the vertex's in the
  vertex stage, `normalFlat()`, `cross`, `dFdx` and `dFdy` spelled, a derivative refused in the vertex stage, itself
  and by a function, and vertex colours' input by the flag and the layout, with no GPU; then, lit by one sun and read
  back on each leg, a quad with no normals held to the quad with its normals, nothing reported, the same with its
  normals and the flag on, wound away under `DoubleSide` and `BackSide`, and mirrored; a roof of two faces whose
  ridge's normals are averaged, shaded smooth unlike a roof of each face's own normals, held to that roof with the
  flag turned on after a render, still drawn through its index, and smooth again with it off; a mirrored copy with no
  normals drawn by its material's general form; and two mirrored quads drawn by the stand-in, one whose normals lean
  aside, lit by the sky alone, and one with no normals, lit by the sun too, each by the stand-in of its own layout).
- **A texture and a material's map, `texture:`, `texture-maps:`, `color-space:` and `mipmaps:`**
  (`tests/src/textures.kama`; kyoten's rendering.md § Decided, 2026-12-22): a `Texture`'s defaults, each setting's pair
  and its version, its transform's defaults, pairs and version, `updateMatrix` held to r187's numbers, two textures of
  one source, each library map sampled through its texture's matrix, a map's default and its two numbers, a `MeshStandardMaterial`'s
  roughness and metalness maps, their defaults, each set alone, their numbers, their bindings after `map` and alone, the
  channel each reads and a slot's node in each one's place, its emissive map, its default, set alone, its numbers, its
  binding after the roughness map and alone, the emissive times its intensity times the map, and an `emissiveNode` in
  its place, a geometry's `uv` in its layout, and what a builder writes
  for a texture and refuses, with no GPU; then a quad with uvs drawn and read back on each leg: a
  2 x 2 image of four colours sampled nearest, its rows flipped and not, magnified linearly, repeated, clamped and
  mirrored past 1, a grey of 128 read as it is and in sRGB, a map times the material's colour, a map's flip, filter and
  image changed after a render, another map set and the map cleared, a lit `MeshStandardMaterial` with a red map held to
  one whose colour is red, a map over a geometry with no uv and its report, an image of 32-bit floats not drawn and
  reported once, images of one and two channels drawn grey and with their alpha, and one source sampled two ways in one
  render; and a checkerboard of a texel each drawn about seven times smaller, even where its mip levels are read, in
  linear light where it is sRGB, made again once its image changed and for a texture of 100 x 60, and read from its
  image with `generateMipmaps` off or a `minFilter` that reads no levels; and images of 16 bits, a grey of 32768 read as
  it is and made linear in sRGB, a checkerboard's levels made in linear light, one channel and two, half floats as they
  are and in sRGB, and a grey of 1000 / 65535 read back from a float target with its 16 bits kept; and a source that
  keeps its image holding it once uploaded, and one that lets it go drawn, holding none after with its size kept,
  drawing nothing laid out another way and reported once, and uploaded and let go again once given a new image; and a
  lit orange `MeshStandardMaterial` whose roughness and metalness maps are one texel of three unlike channels, within a
  step of the same material with no maps and the values they make of its settings; and an unlit black one whose
  emissive map is a texel in sRGB, within a step of the same with no map and the product as its emissive; and a
  material's settings grown after a render drawn at the next; and the four colours through a texture's transform: its
  offset moving them half their width, a repeat of (2, 2) drawn byte for byte as uvs from 0 to 2, a quarter turn about
  the middle drawn counter-clockwise, a matrix written with `matrixAutoUpdate` off drawn as written, and an offset
  moved after a render drawn at the next.
- **A texture whose image is on its way, `texture on its way:`, `a map on its way:`, `a map that fails:` and `a map
  given another image:`** (`tests/src/pending_textures.kama`; kyoten's rendering.md § Decided, 2026-12-26), on a request
  that answers after as many asks as a case says, since natively `@kama/image`'s own answers at the first: a source's
  state while its image is on its way, once it is in, once it failed and once it was given another; its mesh skipped, a
  miss, its request asked once a render and its pipelines compiled meanwhile, then drawn whole at the render that finds
  it in, and asked no more; a general form and a pipeline the device refuses reported while the image is on its way; two
  materials over one source asking once; a material of two asking for both; one that fails drawn byte for byte as with
  no map and reported once; another image given after a failure or in one's place; and a JPEG asked of `@kama/image`,
  which on the web the browser decodes.
- **Texture data, `ktx2:`** (`tests/src/compressed_textures.kama`; kyoten's rendering.md § Decided, 2026-12-27), a KTX2
  of each kind made with Khronos' `ktx create` (`tests/src/ktx2s.kama`), 16 x 16, its first level four colours and each
  of its own levels another: what a renderer's own device is asked for of each format an adapter offers; and what a
  source says, held, on its way, waiting for a renderer, let go, given an image, and given texture data in place of
  either. Then on two devices, the check's, given no compressed format, and one given each its adapter has, so
  SwiftShader draws all five and NVIDIA's draws BC7: each format drawn at each of its five levels, and its values as
  they are in no colour space, or refused in words; rows to be flipped, a 3D texture's, an array's, a cube map's, and
  blocks of 8 x 6 and 6 x 8 refused; a file of each kind waiting for its renderer, transcoded to the format
  `textureOptions()` implies and drawn, on workers where it was handed some; data let go once uploaded; and a file that
  does not decode drawn as one white texel, reported once. **`gltf-geometry:`** (`tests/src/gltf_ktx2s.kama`): a
  texture's KTX2 drawn before its own `source` where the file lists the extension, and not where it does not; none
  listed as not drawn; `imagesPending()` 0 for one no renderer asked for; a loader told of a renderer, each texture in
  the format its device takes; one that does not decode named at its image, at the load or once drawn; and a quad of a
  file that requires the extension drawn as the same quad built by hand, byte for byte, transcoded on the loader's
  workers.
- **Khronos' sample models, `glTF corpus:`** (`tests/src/gltf_corpus.kama`; kyoten's rendering.md § Decided,
  2026-12-21). Twenty-six models of glTF-Sample-Assets, one for each feature the loader reads, TextureTransformTest
  since 2026-12-25, are kept in every form Khronos gives, 58 files in `tests/assets/gltf/<model>/<form>/`, with each model's licence and its credits in that
  folder's `README.md`. Each file is read through `load(path:)` with its notes checked and is held to its record,
  `<model>/<form>.txt`:
  - its issues, each a line `issue <pointer> <code> <severity>` (`byte <offset>` for a .glb's framing), or its
    refusal, `refused <message>`;
  - the counts glTF-Validator's npm build gives the file, computed from the loaded `GLTF` as `validation_result.dart`
    counts them: draw calls, vertices, triangles, the most TEXCOORD sets, influences, attributes and materials. The
    animations are recorded and wait for the clips (FEATURES: clips). A refused model's record is its refusal alone.
  - A file that differs from its record, or has none, fails and is printed as one line,
    `corpus-record <file> <base64>`, its issues as a record holds them. The tests never write a record.
  - `tools/update-corpus.sh`, run on purpose, writes those lines through `tools/update-corpus.mjs`. That holds each
    file's issues to glTF-Validator's npm build (`GLTF_VALIDATOR` names the package, 2.0.0-dev.3.10) and refuses the
    record of any that differ, but for four departures, each named as it is written:
    - `UNSUPPORTED_EXTENSION`, which each side names for what it does not read;
    - a refusal at an extension the file requires and the loader does not read (KHR_draco_mesh_compression here);
    - `NODE_SKINNED_MESH_PARENT_TRANSFORMS`, and `NODE_SKINNED_MESH_NON_ROOT` as a note, which the npm build predates
      (the validator's 2be17ea);
    - the `UNUSED_OBJECT` the npm build names at the accessors of `EXT_mesh_gpu_instancing`, which its source at
      40a561d reads.
  - The gate holds every model file there to being a passing case of each leg, and every record to a form's folder.
  - The other 91 models of glTF-Sample-Assets are run by hand at a readying, as the mutations are.
- **GFX-21's first part, an engine's instances in a flat scene, on each leg's GPU** (`tests/src/flat.kama`), in a
  scene's own flat scene beside its tree, a unit box seen from 4 away at 50 degrees across 64 x 48. A program's own
  material shows how far its object moved since the previous frame, the world matrix's origin less
  `modelPreviousWorldMatrix()`'s, as a colour, 0.5 + offset / 4 on each axis, held on 60 texels or more within 2 steps:
  - an instance first placed shows no motion and its previous matrix is its world; the first render draws it, one object
    and one record;
  - placed where it is, bit for bit, it uploads no record; moved, its previous matrix is the one it moved from, one
    record goes up, and it shows the move; the frame after, its previous matrix is its world, one record goes up once
    more, and it shows none; then it uploads nothing;
  - two moves in one frame keep the frame's first matrix, upload once, and show the frame's whole move; a move and a
    `teleport()` upload once and show none, and leave nothing to settle; moved in two frames running, the second keeps
    the first's matrix;
  - a move into the next cell, x = −63.5 in cell (1, 0, 0), re-expresses the previous matrix there, uploads once, draws
    it at x = 0.5 and shows only its true move;
  - an instance in cell (1, 0, 0) at x = −64 draws the same frame, byte for byte, as one in the origin's cell at x = 0;
    the same matrix in another cell uploads the record;
  - a dropped instance is no object and draws nothing; one made in the record it left is at the identity in the origin's
    cell until it is placed, and shows no motion at its first place,
    one never placed is drawn at the identity beside it, the flat scene holds the two, and each record goes up;
  - its material, its geometry (48 triangles a pass) and its own way written through the instance take effect at the
    next render and upload no record;
  - a tree mesh and an instance draw together, both records going up whole, since 1 of 2 changed is above the share,
    and a tree mesh written where it was makes its matrix and uploads nothing;
  - each instance keeping its draw, found again when what it was found for changed, a program's own material showing
    its world normal as a colour: drawn with the material written last; an instance made in the record of one that
    drew with another material, drawn with its own; placed mirrored after it was drawn unmirrored,
    its front face shown, not its back; at the renderer's new samples a texel; by a second renderer drawing the same
    scene; and by the first again;
  - the frames raise no WebGPU error.
- **GFX-21's second part, views as data, on each leg's GPU** (`tests/src/views.kama`), a unit box seen from 4 away at 50
  degrees across 64 x 48:
  - two views of one flat scene, each into a target of its own through a camera of its own, are one render: one object,
    one record, four calls; `drawn()` is 64 by 48 with the projection of an aspect of 64 / 48;
  - each draws the instance, and the view whose camera is half a unit right shows it further left, a frame block each;
  - a moved instance's record goes up once, and its move shows in both views;
  - a camera at x = −64 in cell (1, 0, 0) draws, byte for byte, what one at x = 0 in the origin's cell draws;
  - views into one target are drawn in ascending order, then those of one order in the list's order, either way round,
    each clearing as it says: the renderer's colour or its own;
  - a far box a later view draws shows over a near box an earlier view drew, each flat scene's record uploaded, two in
    all;
  - a view naming no target on a renderer with no window is refused as `NoTarget` in a view's words, and `drawn()` is 0
    by 0, as it is for a view that drew before and draws nothing now;
  - a flat scene whose cell size is 0 is refused once over two renders, as `View`, and ones of infinity and NaN each
    once, drawing nothing;
  - a view of a lit `Scene`'s flat scene draws as `render(scene:, camera:)` draws it, byte for byte, lit; a camera with
    an aspect of its own, 2, draws as a view with that aspect draws, byte for byte, and not as one following its target;
  - `compileViews(views:)` of two flat scenes' views comes to `Ready`, and the first render after it misses nothing, where a
    renderer that did not compile misses.

- **Views over part of their target, on each leg's GPU** (`tests/src/rects.kama`, its cases named `viewports:`), the
  renderer's clear colour #336699, each view shown as it is:
  - five views over parts of three targets in one render: a view over the bottom-left quarter of 64 by 48 fills the read
    image's bottom-left 32 by 24 texels, rows read top first, and is `drawn()` 32 by 24; what no view covers is the clear
    colour as written; the halves of a 63-wide target are 32 and 31 wide and meet with no gap and no overlap, the
    left's projection one of 32 / 48; and the halves of a 64-wide one, which take one set of textures in turn, draw whole;
  - a minimap over the top-right quarter of a full green view, under each clear: the full view's texels outside it; its
    box inside; around the box the renderer's colour, its own, or, under `None`, the full view's, each edge texel on the
    line, in linear light, from green to the box's colour; over-exposed four times under `None`, its box clamped before
    it is blended, its edges on the line to the clamped colour;
  - a float target: its bottom-left quarter its view's clear colour, linear, and the rest the renderer's, linear, as
    written; a box under `None` over a full red view, on its top-right quarter and over the whole of it, the red kept
    around it;
  - a rectangle with a span of 0 refused once over two renders as `View`, then one holding a NaN refused again;
    one that rounds to no pixel draws and reports nothing; one partly off the left, or past the top-right corner, is
    clamped to it, 16 by 48 and 16 by 24, with no device error; a view of a size drawn before draws with no device
    error once the samples a texel change;
  - `compileViews(views:)` for a view under `None` and a float target's quarter comes to `Ready`, and the first render
    after it misses nothing.
- **What a renderer holds on the GPU, `memory:`** (`tests/src/memory.kama`; kyoten's rendering.md § Decided,
  2026-12-28), each case every field of `memory()` to the byte, but a program's text: a renderer that has drawn nothing;
  a box's first render, and the same a hundred renders later; a mesh moved, whose scatter's write is made once; a 65th
  record and a fifth light, each its buffer made again and the old one let go; a material's colour changed at each of 20
  renders, a map set after a render and taken away; an image of 4 x 4 and one of 5 x 3, each level at its own size, and
  one source sampled with mip levels and without; an attribute added and taken away, and tangents added; a mesh with a
  geometry and a material of its own let go; a second target, a 16-bit float one, no anti-aliasing and Blender's AgX
  table; a view's own textures, let go at the third render without it; two reads; a second renderer on the device; and a
  material the device refuses, its programs let go as it is refused. In `ktx2:`, each format's five levels at their
  blocks' bytes; and in the window, the frame at a new size holding as many textures at the new size's bytes.
- **Normal maps, `normal-maps:`** (`tests/src/normal_maps.kama`; kyoten's rendering.md § Decided, 2026-12-28, the
  owner's on tangents). With no GPU: a geometry's `tangent` in its layout, and one of three values or for fewer vertices
  not; a standard material with no normal map written byte for byte alike whether its geometry has tangents or not; one
  with a map taking them after the coordinate sets, over none taking none, and with no normals neither;
  `tangentGeometry()` over a geometry with none, and a function named `tangent`; and the material's defaults, versions
  and settings. Then, on each leg's GPU, a square whose vertices' normals and tangents turn across it and are of no one
  length, each centre texel within a step of the normal worked in float64 at the exact point its ray meets:
  - `normalMap`'s normal on tangents of either w, on a mirrored mesh, on a back face under each side, scaled, shaded
    flat on either face, and set again after a render; by the estimate at each of three coordinate sets, on a mirrored
    mesh, on a back face under each side, shaded flat, with tangents and no normals, scaled, and where the coordinates
    do not change;
  - `MeshStandardMaterial` lit by a sun, held to r187's formulas at that normal: its map on tangents and on none,
    scaled, on another set, its texture turned, mirrored, stretched and with no scale along v, its rows flipped and not,
    glTF's way; its `normalNode`; and both cleared, over tangents it then does not take. The frames raise no WebGPU
    error.
- **Tangents, `tangents:`** (`tests/src/tangents.kama`; kyoten's rendering.md § Decided, 2026-12-28, the owner's two),
  with no GPU: a curved grid whose coordinates are mirrored about its middle, each of its triangles' corners within
  0.001 of what `mikktspace.c` gives it, so a later generator that departs from it fails; the vertices along the seam
  split and no other, with every attribute; a vertex whose triangles' tangents differ in w alone, and along x, y or z
  alone; `negateSign`; worked again; with no index; from the third coordinate set; each refusal; a triangle of no area
  and one past the vertices; and 32,000 triangles of no area over one another in no time, each way two corners or all
  three are one point. Then a glTF's (`glTF tangents:`): a list and a strip given none, one that gives its own, one with
  no normals, those whose material makes no normal map, `loadTextures()` off, and one geometry under maps of one set and
  of another.
- **Automatic instancing, `instancing:`** (`tests/src/instancing.kama`; kyoten's rendering.md § Decided, 2026-12-29), on
  each leg's GPU:
  - 24 rounds of random changes made to two scenes alike, one sharing three geometries and four materials, one lit, and
    one with a copy for each instance, so nothing merges: instances made, dropped, placed, mirrored, given another
    geometry, material or way, and kept from culling. The two frames are the same, byte for byte, and the draws,
    triangles and instances left out are those worked out from what each was given;
  - fifty instances one draw a pass, and fifty with their own fifty; each change out of a group and back; one dropped,
    the last of a draw, and one made in a dropped one's record, a mirrored one's too; a group with none in view not
    drawn; nine cells in one draw; a `Scene`'s meshes;
  - two views, each its own instances, and two renderers of one scene, whichever draws first after a change;
  - a material and a geometry changed in place, its bounds with it; a program's own geometry handing over other buffers;
    and a geometry and a material let go before any render once nothing draws them;
  - surfaces at one depth, by pipeline, then by material, in the order first met; a view's list grown, to the byte; and
    the instances skipped, drawn by the general form or by the stand-in while their pipelines compile, or skipped while
    their map's image is on its way, each counted.
- **Instanced meshes, `instanced mesh:`** (`tests/src/instancedmesh.kama`; kyoten's rendering.md § Decided, 2026-12-29).
  With no GPU: what one is made with, a count lowered and raised again, and each misuse. On each leg's GPU:
  - 16 rounds of random changes, matrices set, some mirrored, the count set, the node moved, another geometry or
    material: the frame, draws, triangles and instances left out of the same instances placed one by one in a flat
    scene;
  - what a render places, by `info()`'s `records` and `matrices`: the one set, one set twice once, none where nothing
    changed, every one where the node or a group above it moved, and the new alone where the count rose, each with the
    mesh's `whileCompiling` and `frustumCulled`;
  - each left out by its own box; drawn with a mesh and another instanced mesh that share its geometry and material, and
    apart once one of the four a group shares differs;
  - out of its scene and back, with a group above it, into another scene, in a scene under a scene, and dropped; and a
    child placed by the node.
- **An instance's own colour, `instance colours:`** (`tests/src/instancecolors.kama`; kyoten's rendering.md § Decided,
  2026-12-29). With no GPU: the WGSL of a library material and of a program's own, for instances with colours and with
  none, over vertex colours and in a shader function; a layout's; and what `setColor` and `setColorAt` hand back. On
  each leg's GPU:
  - twenty instances of one material in twenty colours, turned, stretched and some mirrored: the frame twenty materials
    of those colours make, byte for byte, unlit, lit, over a material's own colour and over vertex colours, and an
    `InstancedMesh`'s; and five drawn by the general form, the frame their own pipelines draw;
  - the draws: those with a colour one, those with none another; a colour set, set again to what it was, and taken away,
    each uploading its record alone or nothing; and one made in a coloured one's record.
- **GPU time per pass, `gpu-timing:`** (`tests/src/gpu_times.kama`; kyoten's rendering.md § Decided, 2026-12-31). With no
  GPU, a frame's times worked out from what its passes wrote: each pass's and the frame's; passes that overlap, that
  come out of turn and that end before they begin; those that wrote no time, by a 0, by Metal's value for a sample it
  could not take, or by holding the frame before's; and a time past what an `int64` holds. On each leg's GPU, on a
  device given timestamps:
  - off by default, no frame timed and no buffer held; on, the frame a render drew, by its number, its passes in order
    under each way of anti-aliasing, over a 16-bit float target and with a record scattered; each view's under its place
    in the list, two views drawn the other way round; 32 passes, as many as one set of queries holds, and 120; and the
    sets used again;
  - natively, each pass's time its own: of 40 views the one with the most to draw the longest, in the first set and in
    the last; a pass whose times nobody wrote, as Metal leaves out an empty one, no part of its frame; and of three
    frames finished the newest read;
  - 200 boxes of 3,072 triangles longer than 10 of 12, over 12 frames of each, but in Firefox on macOS, held instead to a
    pass read without a time (`--raced-times`, tools/legs.sh); a second read the same; a render that draws nothing
    leaving the last frame's; numbers that never go back; and the buffers used again;
  - turned off, no time at once and nothing held, after a render with no pass to time too, a frame on its way never
    coming back; the same frame byte for byte timed or not; and a renderer dropped with a frame on its way;
  - on a device given none, one report each time it is turned on, no times, no query asked of it, and every draw made;
  - and in the window, the renderer's own device asked for timestamps, and the window's fill and the read's pass timed.
  An adapter with no timestamps runs those with no GPU and those on a device given none, and says so.
- **GFX-21's third part, lights in a flat scene** (`tests/src/flatlights.kama`): with no GPU, a `LightInstance`'s
  defaults and what its writers hand back; on each leg's GPU, drawn through `renderViews(views:)`:
  - four boxes lit only by a flat scene's `LightInstance`s, each a program's own model showing what it reads (the lights'
    colours through the diffuse halves, their directions, the colours through the specular halves, and the colours lit
    in the vertex stage), each box's centre within one 8-bit step of its want worked in float64: a light at the identity
    shining along −Z; placed facing down in another cell, recoloured and dimmed; a second light along −X; the first
    dropped; a direction off the axes, beside another flat scene's light; and a light with no direction;
  - `RenderInfo.lights` frame by frame: one light written for three changes; none for the same place, colour and
    intensity, for a directional light moved without turning, or scaled; two when a second is added; one left when one
    is dropped; two again for a light made at the identity in a dropped light's slot holding the same values; a light
    in another flat scene never drawn is not written, and a render of two flat scenes' views writes each one's, summed;
  - a light placed with a Z column of zero, then one not finite, each reported once as `Light`, naming no direction,
    and not again for an unchanged frame, the same place again or a new intensity;
  - a standard box lit by a light instance facing down is, byte for byte, the scene graph's lit by its default
    `DirectionalLight`, its top face lit and its front not; and the frames raise no WebGPU error.
- **GFX-21's third part, a flat scene's environment** (`tests/src/environment.kama`): with no GPU, a flat scene's defaults,
  what its property pairs hand back, and a view's default clear, `Background`; on each leg's GPU, four boxes with no
  light, each showing what it reads, and the frame's top-left texel behind them:
  - with no background the renderer's clear colour; a flat scene's ambient light on the boxes that read it, and not on the
    one showing the lights' directions; a background behind everything, the renderer's colour under `ViewClear::Renderer`
    and a view's own under `Custom`;
  - under an exposure of its own, a view draws its scene's background byte for byte as a `Custom` clear of that colour;
  - two views of one flat scene, side by side, each show its background;
  - the background opaque whatever the renderer's clear alpha, which shows again with the background taken away;
  - a `Scene` drawn by `render(scene:, camera:)` shows its flat scene's background, and its flat scene's ambient light
    adds to its tree's `AmbientLight`; and the frames raise no WebGPU error.

  In the window (`tests/src/window.kama`): a `compileViews(views:)` asked before the renderer's GPU is `Pending`, then
  `Ready` once a render finds the GPU, and the view it names, of a material nothing else asked for, then draws with no
  miss; two views over the window's left half and top-right quarter fill their rectangles of the frame, the quarter no
  view covers the clear colour, as the window read shows; and a frame acquired for views that draw no pixel is still
  filled, all of it the clear colour.
- **An instance's record, `record:`** (`tests/src/records.kama`; kyoten's rendering.md § Decided, 2026-12-30), with no
  GPU: its bytes held to a packer that writes each number a byte at a time at the offsets § The flat scene gives, for
  each field alone, one moved, ones in the farthest cells on either side of the origin, and 200 of random bits, a
  not-a-number and infinities among them; what is read back, bit for bit; a matrix told from another by the last bit of
  any of its 16 numbers, and 0 from −0; and a run of records their bytes with nothing between them.
- **GFX-21's fourth part, the scatter** (`tests/src/scatter.kama`). With no GPU, the dispatch's shape,
  `scatterGroups(records:, limit:)`: one workgroup for 1 record and for 5, 240 words, and two for 6; one row of 65,535
  for 349,520 records and two rows for 349,525, past what Bevy's one row takes; under a limit of 1 a row, 6 records as
  1 x 2, and of 2, 26 as 2 x 3; and none for none. On each leg's GPU, a grid of 100 boxes in a flat scene across
  128 x 96, each frame of a scatter matched byte for byte with a fresh flat scene's of the same places, whose one upload
  is the whole buffer, so a record placed nowhere or in another's slot shows:
  - the share 0.35 until it is set; `compileViews(views:)` of a view of the scene comes to `Ready`;
  - the first render writes the whole buffer, 100 records and none scattered; 5 changed, at slots out of order and at
    both ends, are scattered and drawn where they were placed; the frame after, their previous matrices settling, they
    are scattered again; a frame where nothing changed uploads and scatters nothing;
  - under a share of 0.15, exactly 15 changed are scattered, as Bevy's test is strictly greater, and 16 go up whole; under
    1 all 100 are scattered; under 0 one change goes up whole;
  - grown to 130, the scene goes up whole into its new buffer, and 3 changed are scattered into it the frame after;
  - a renderer whose scatter's pipeline is still compiling writes the whole buffer and draws the frame the scatter would;
  - the shader alone, read back: 26 records into 40 slots, dispatched in rows as 2 x 3 workgroups, every slot named
    holding its record and every other keeping its words;
  - the renderer refuses nothing, and the frames and the dispatch raise no WebGPU error.
- **Part 2's golden holds part 3's compiler:** `boxes/<gpu>.png` is matched byte for byte with `MeshBasicMaterial`'s
  nodes, as it was with its WGSL by hand.
- **Printed from outside the program:** the gate counts each leg's printed lines: one for the render refused by the
  renderer that prints, five for the refused adds, one for the refused material, one for the directional light at its
  own target, one for the directional light along its own -Z scaled to 0 along it, two for the light instances placed with no direction, one for the material's pipeline the device refuses, found by a render, in either twin's words, and none
  from the renderer told not to print.
