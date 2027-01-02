# @kama/graphics roadmap, the detail

Each row's reasoning: what drives it, what it builds, what it needs, what is open, and what done means. A row's
questions are asked when it comes up, and their answers are recorded in kyoten's `docs/design/rendering.md` § Decided
and, for a departure from kama's design, in [AGENTS.graphics.md](AGENTS.graphics.md). When a row ships, its section
goes: what was built is the [SPEC](SPEC.md), its features turn `built` in [FEATURES.md](FEATURES.md), and how it was
decided is the git log. `tools/check-roadmap.sh` holds every section to a row.

**Every row keeps the decided design** (kyoten's design pass, 2026-11-11, in [AGENTS.graphics.md](AGENTS.graphics.md)
§ Where things stand): the two tiers, the names, the renderer's core and the ladders of methods. Every row is
test-first, and every feature it builds gets a golden image per method (FEATURES.md § How to read a row).

**A budget never limits what is built** (the owner, 2026-11-11). Each feature's web code size and GPU time are set by
its first measurement, a ratchet fails only when something built gets costlier without a written reason, and a
method's cost on a machine decides whether a preset turns it on there, never whether it exists.

<a id="level"></a>
## GFX-2: a level

**What drives it:** kyoten's level A2, a level loaded from glTF at the scale of about 10⁴ draws a frame (kyoten's
web-and-native question 6, 2026-11-07). Where it starts, measured with the flat scene's scatter (kyoten's sixty-second
session, natively on the AMD Radeon 880M, release): 10,000 instances of one box and one material, 20,000 draws, take
11 to 12 ms a frame whatever moved, about 10 ms of it the draws' CPU, which batching and render bundles address.

- **What it builds:**
  - `GLTFLoader`'s core: scenes, nodes, meshes, metal-roughness materials, cameras and punctual lights;
  - glTF's geometry extensions: quantized and meshopt-compressed meshes, GPU instancing, and Basis-compressed textures;
  - images decoded, KTX2 transcoded to BC, ASTC or ETC2 as the device offers, mipmaps generated, and samplers;
  - automatic instancing, `InstancedMesh` and `BatchedMesh`, bounds, CPU frustum culling and render bundles;
  - GPU time per pass and the renderer's statistics;
  - r187's geometry roughness in `getRoughness`, the largest change of the normal in view space across a pixel, with the
    view matrix in the frame block that it reads (SPEC § Typed nodes, `getGeometryRoughness`).
- **It needs** `@kama/gpu`'s timestamps (GPU-6), indirect draws and render bundles (GPU-7), and texture uploads (GPU-8);
  and `@kama/image`'s header read (its IMG-14), each image's facts the glTF-Validator image rules read, a KTX2's among
  them where the file lists `KHR_texture_basisu` (kyoten's rendering.md § Decided, 2026-12-20).
- **Its first part, the loader core** (kyoten's rendering.md § Decided, 2026-12-13): `GLTFLoader.parse(bytes:, resolver:)`
  and `load(path:)` over it, with no textures: `.gltf` and `.glb`, buffers, accessors, meshes, nodes and scenes,
  metal-roughness factors, cameras and punctual lights, held to Khronos' sample models under CC0-1.0 or CC-BY-4.0 alone,
  vendored in `tests/`. It builds `BufferGeometry` from a program's attributes, double-sided materials and vertex
  colours. What the library does not draw yet (point and spot lights, orthographic cameras, point and line primitives,
  alpha modes) is read whole, kept on the result and reported once, naming its row, until that row builds it, and the
  rules of glTF's a drawn file breaks are named beside it, each with glTF-Validator's code and severity (kyoten's
  rendering.md § Decided, 2026-12-16 and 2026-12-17). Textures, images and the material maps are the second part; alpha
  modes and bounds are parts of their own.
- **Its second part, textures and images** (kyoten's rendering.md § Decided, 2026-12-22, its four entries): the
  texture path first, on PNG, which `@kama/image` decodes on every leg: a `Texture`, its sampler, upload, mipmaps,
  colour space and a material's maps; then JPEG, natively `@kama/image`'s own decoder held to libjpeg-turbo at the
  browsers' settings (its IMG-4), and KTX2 through Basis Universal's own transcoder, vendored there (its IMG-5). Each
  image's bytes are kept on the `GLTF` until its decode reads them. The three are built, and
  glTF's normal map with them, on MikkTSpace tangents made at load where the file gives none (2026-12-28).
- **Its third part, the scale** (kyoten's rendering.md § Decided, 2026-12-28, its order's entry), in this order: a
  geometry's bounds, then frustum culling on the CPU, a world box kept for each instance and then the mesh's own box
  turned with it; automatic instancing, the draws sorted and a geometry and a material in common drawn as one, with
  `InstancedMesh`; `@kama/gpu`'s GPU-6 and GPU-7; GPU time per pass and the renderer's statistics; culling in compute,
  which writes the list the draws read and one indirect draw a group, moved up from GFX-7 (the owner, 2026-12-29); and
  `BatchedMesh` and render bundles, where that leaves them something to save. The first two need this package alone.
  Culling by occlusion, a detail level for each instance, a compact instance for millions and one multi-draw natively
  are the rungs above it, each measured by `examples/instances` before the next is chosen (kyoten's rendering.md §
  Decided, 2026-12-29, the track). Bounds and culling are built (2026-12-29), on the kept box alone: the mesh's own box
  turned with it was measured beside it and cost more than it saved, and is measured again with GPU time per pass
  (kyoten's rendering.md § Decided, 2026-12-28, that entry's built one). Automatic instancing, `InstancedMesh` and a
  colour for each instance are built (2026-12-29). What they left on the CPU was what moves, each record packed a byte
  at a time: a scene keeps its records as the GPU reads them since 2026-12-30, so nothing is packed (kyoten's
  rendering.md § Decided, that entry). GPU time per pass is built (2026-12-31).
- **Questions for when it comes up:**
  - meshoptimizer's decoder as vendored C;
  - a flat scene past 699,050 records: they are bound whole, WebGPU's default `maxStorageBufferBindingSize`, 128 MiB,
    holds 699,050 of them, past which the bind group is refused, and the renderer asks for the default limits (found
    building the scatter, kyoten's sixty-second session): the adapter's own limit asked for, or the records split
    across bindings.
- **Done:** the level renders at about 10⁴ draws on the reference machines, and the loader's corpus matches its goldens.

<a id="everyday"></a>
## GFX-30: everyday three.js

**What drives it:** the audit against three.js r188 that kyoten's owner asked for (kyoten's research/graphics.md § 13) and
their answers (kyoten's rendering.md § Decided, 2027-01-01). A program moved from three.js reaches for these first, and
none waited on a slice. It comes before GFX-2's culling in compute and before GFX-3.

- **What it builds,** in this order, each part shipped alone:
  - ambient light reflected by the standard material and its occlusion as r188 has them, the goldens it moves reviewed;
  - `visible`, and the rest of three.js's node helpers;
  - every shape three.js has, each held to r188's vertices;
  - several materials a mesh, drawn by the geometry's groups;
  - a material's blending and depth state, with GFX-2's transparency;
  - WGSL's functions as typed nodes, the time, a condition and a discard, and the position, opacity and output slots;
  - a geometry changed in place, and the geometry tools;
  - what is left of the cube's rows and no slice has: ACES and Reinhard, SMAA and FXAA, bump and object-space normal maps.
- **Questions for when it comes up:** what `traverse` and `clone` are in kama, where a method cannot hand back the
  `Shared` that holds its object (kyoten's KY-58, kama's KR-395); and what `userData` holds, with no untyped value.
- **Done:** `examples/gallery` draws every shape natively and on the web, moving by `time`, one of several materials and
  one blended, each shape's golden matched.

<a id="frames-in-flight"></a>
## GFX-22: frames in flight bounded with no window

**What drives it:** kyoten's sixty-third session (its `docs/design/rendering.md` § Decided, 2026-12-05, question 10,
(A); its owner: "sounds good"). Natively with no surface nothing waits for the GPU outside a pixel read, so a program
drawing flat out runs ahead of it without limit, each submission holding its memory until the GPU reaches it.
kyoten's hello cube, 20,000 frames with no window, grew to 7.7 GB in 12 s, and wgpu refused a submit. A probe's wait
for the queue after each render held the same run at 335 MB: a queue, not a leak.

- **What it builds:** with no surface, the renderer counts the frames it has submitted and the GPU has not finished.
  Before it submits one past the bound, it waits for the oldest. The bound is `framesInFlight`, a getter and setter, 2
  by default, as Godot's `frame_queue_size` and Unity's `maxQueuedFrames` are and as wgpu's surface bounds a window's
  (`desired_maximum_frame_latency`, 2). Nothing changes with a surface, which bounds it already, or on the web, where
  the browser paces each frame.
- **What it needs:** `@kama/gpu`'s `onSubmittedWorkDone`, brought forward from its GPU-8, natively and on the web.
- **Done:** 10,000 frames drawn with no surface, natively, debug and release, at memory that stops growing, red first
  without the bound; and kyoten's long `--no-window` run ending with 0.

<a id="arrays-let-go"></a>
## GFX-23: a geometry's arrays let go once uploaded

**What drives it:** kyoten's hundredth session (its `docs/design/content-delivery-tool.md` § Decided, 2026-12-24,
question 45, (A); its owner: "Go with the event list as recommended, plus the four rows"). kyoten's platform builds a
geometry for each primitive of a model from a copy the render list carries, while the world keeps its own copy, so a
model is held twice on the CPU and once on the GPU. A geometry keeps its arrays once uploaded (`BufferGeometry`'s
`attrs`, `GeometryGpu` beside them), as three.js r188's does by default, and the platform reads them no more.

- **What it builds:** a geometry's switch, kept by default and turned off as a texture source's `keepsImageMut()` is
  (SPEC § Textures), which lets each array go once every device drawing the geometry has it uploaded. Whatever the
  library reads from the positions, such as GFX-2's bounds for frustum culling, is computed before they go. A renderer
  that would upload it again, on another device or laid out another way, draws nothing with it and says so once, as a
  texture whose image was let go does (SPEC § Misuse), until the program gives it new arrays.
- **The peers:** three.js r188 keeps them and offers `onUpload` to free them (`src/core/BufferAttribute.js:640-653`);
  Filament's gltfio frees its copy with `releaseSourceData()` (`libs/gltfio/include/gltfio/FilamentAsset.h:236`), and
  a vertex buffer takes a moved `BufferDescriptor`, freed once uploaded; Bevy's mesh with
  `RenderAssetUsages::RENDER_WORLD` alone keeps only its metadata (`crates/bevy_asset/src/render_asset.rs`); Unity's
  mesh with Read/Write off, its importer's default, is "removed from CPU-addressable memory" once uploaded; Godot's
  `ArrayMesh` keeps none and reads the GPU back (`servers/rendering/renderer_rd/storage_rd/mesh_storage.cpp:670-681`).
- **Done:** a geometry with the switch off holds no array once drawn, natively and on the web, debug and release, red
  first, and one drawn again on a second device draws nothing and says so once; kyoten's platform turns it off for a
  model's meshes.

<a id="viewer"></a>
## GFX-3: a product viewer

**What drives it:** the first non-game example (kyoten's architecture § Decided, how the libraries grow, 2026-11-10),
which keeps the library general. A product or model shown as faithfully as glTF describes it.

- **What it builds:**
  - `MeshPhysicalMaterial` with glTF's material extensions, texture transforms and material variants;
  - lighting from an HDR image: the HDR and EXR loaders, a prefiltered environment and a BRDF table, and a scene's
    environment and background;
  - `HemisphereLight`, area lights and `ShadowMaterial`;
  - output dithering and screenshots;
  - `OrbitControls`, on `@kama/window`'s input, and `Raycaster`;
  - `SkinnedMesh`, morph targets and `AnimationMixer`'s clip playback;
  - transmission in screen space;
  - recovery from a lost device.
- **Questions for when it comes up:** the EXR decoder and its license, and whether Khronos' glTF Sample Viewer's
  images serve as a perceptual cross-check.
- **Done:** the corpus's material models match their goldens, and a model with clips plays on both legs.

<a id="shooter"></a>
## GFX-4: a shooter's level

**What drives it:** kyoten's fps example at its first version, the first game to need lights, shadows and
post-processing at scale.

- **What it builds:**
  - `PointLight` and `SpotLight`, culled into clusters in compute;
  - shadows: the sun in cascades with soft PCF, spot and point maps, contact-hardening soft shadows and contact
    shadows;
  - the post-processing chain over MRT: bloom, GTAO, TAA with the library's own temporal upscaler, sharpening and auto
    exposure, with motion vectors from the depth prepass;
  - `LOD` with a dithered cross-fade, decals, GPU particles with flipbooks and soft edges, and fog;
  - sprites and text for a HUD, on a screen layer;
  - a native pipeline cache on disk;
  - first-person and pointer-lock controls.
- **It needs** `@kama/gpu`'s compute (GPU-5).
- **Questions for when it comes up:**
  - AMD's FSR 2 as the upscaler's start, once its license is read (kyoten's rendering.md § Decided, area 4, item 4);
  - whether text's glyph atlases are made at runtime, baked by the content pipeline, or both.
- **Done:** the level holds its display's rate on the reference machines at each one's default preset.

<a id="headset"></a>
## GFX-5: stereo on a standalone headset, natively

**What drives it:** kyoten's VR example on Meta Quest 3, reached natively first (the owner, 2026-11-11: "native meta
quest is more important up front"). Its graphics needs are small, and what gates it is elsewhere: kama's Android app,
the XR package, and `@kama/gpu`'s Android surface (GPU-11). The owner may move it earlier.

- **What it builds:**
  - multiview stereo on wgpu-native's `Multiview` feature, with a two-pass method under it;
  - fixed foveation, then eye-tracked;
  - motion vectors and depth handed to the compositor for space warp;
  - dynamic resolution, and the classic Lambert and Phong presets for the cheapest shading.
- **Questions for when it comes up:**
  - how foveation reaches wgpu-native, which may not expose it yet;
  - whether the depth prepass pays on the Quest's tiled GPU, measured.
- **Done:** the cube and the level run in stereo on Quest 3 at its display's rate.

<a id="editor"></a>
## GFX-6: an editor viewport

**What drives it:** kyoten's human tools (its KYR-26), and any editor built on the library.

- **What it builds:**
  - the helpers three.js has, a grid among them, and transform gizmos;
  - trackball and arcball controls;
  - ID-buffer picking, box selection and selection outlines;
  - wireframes and edges, lines, the unlit and debug materials, and debug views;
  - clipping planes and visibility layers;
  - several views at once, and shader hot reload.
- **Done:** an editor's scene shows its helpers, picks and outlines on both legs.

<a id="dataviz"></a>
## GFX-7: a data visualization

**What drives it:** the second non-game example: many marks, crisp text and views without perspective.

- **What it builds:**
  - thick lines, points at a million, and MSDF text;
  - `OrthographicCamera`;
  - data, 3D and array textures, and volume rendering;
  - shapes, extrusions and vector paths.
- **Done:** a million points and their labels draw at the display's rate on the laptop's browsers.

<a id="msaa8"></a>
## GFX-19: 8x MSAA natively

The anti-aliasing ladder's rung above 4x MSAA (FEATURES.md's anti-aliasing row), natively where the adapter takes 8
samples for the formats the renderer draws to: the scene's 16-bit float colour and its depth. WebGPU's core takes 1 and
4 alone, so the web never has it. It is the first method a device may lack, so it brings the step-down the quality
presets left for it (SPEC § The renderer, `applyQuality`; kyoten's `docs/design/rendering.md` § Decided, the owner,
2026-11-19):
- `applyQuality(quality:)` taking the next method down where the device lacks 8x, and handing back the `Quality` in
  effect; `supportsAntialiasing(method:)` answering from the device;
- a technique set directly stepping down the same way at the next render, `antialiasing()` saying what was asked and
  `quality()` what is in effect;
- its goldens where a leg takes 8 samples, and the step-down held on the web, a real device that never does.

It starts in `@kama/gpu`'s GPU-17, the per-format query wgpu-native's C API lacks, with GPU-10's way of asking a
device for a native feature. Which presets take it is the row's. Whichever method a device may lack is built first,
this or another, brings the step-down.

<a id="gi"></a>
## GFX-8: global illumination

The ladder, best first: hardware ray traced, software traced, screen space, a probe grid, then ambient light and the
environment. Light probes and lightmaps come with it: lightmaps baked by the content pipeline, and a GPU bake at runtime
as three.js offers one.

- **It brings the native ray-tracing leg:**
  - acceleration structures, kept per mesh and per scene and refit or rebuilt;
  - on `@kama/gpu`'s pinned build of wgpu-native PR #630, a stopgap until wgpu-native's release (GPU-10). On the web,
    the method arrives when browsers ship gpuweb's acceleration structures.
- **A question for when it comes up:** which software-traced method, between distance fields (Lumen's software path,
  Godot's SDFGI) and voxels (three.js's `VXGINode`), measured on the reference machines.

<a id="reflections"></a>
## GFX-9: reflections

The ladder, best first: hardware ray traced, screen space, box-projected probes captured by a cube camera, then the
environment. Planar mirrors and refraction (`Reflector`, `Refractor`) are a method of their own for flat surfaces.

<a id="vsm"></a>
## GFX-10: virtual shadow maps

The sun's top raster method, natively on wgpu-native v29's 64-bit atomics, as Unreal's need. On the web, Chrome's
`atomic-vec2u-min-max` is measured for it when this row comes up (kyoten's rendering.md § Decided, area 4, item 3).

<a id="virtual-geometry"></a>
## GFX-11: virtualized geometry

Clusters of triangles built by the content pipeline, with a visibility buffer and compute rasterization of small
triangles natively on 64-bit atomics, as Bevy's does without mesh shaders. Mesh shaders, through the same PR #630 build,
come as a faster method once a measurement shows they pay (area 4, item 3). It brings the GPU-driven draws' top methods
with it: two-phase occlusion culling on a depth pyramid, and bindless textures.

<a id="sky"></a>
## GFX-12: sky, atmosphere, volumetric clouds and fog

A physically based atmosphere (Hillaire's), with the analytic `Sky` and a sky texture under it; volumetric clouds
ray-marched in compute; and volumetric fog in froxels with light shafts, over height and distance fog.

<a id="outdoor"></a>
## GFX-13: large outdoor worlds

Water (an FFT ocean in compute), terrain (clipmaps with virtual texturing), vegetation (GPU-instanced with wind) and
impostors, streamed meshes and textures, and camera-relative rendering for large coordinates. The terrain's data comes
from its program: kyoten's comes from its world stores, never from the library.

<a id="character"></a>
## GFX-14: characters

Hair (strands, cards and shells), subsurface scattering for skin, eyes, cloth shading, and layered materials of
Substrate's class, each as a ladder of methods.

<a id="path-tracer"></a>
## GFX-15: a reference path tracer

Progressive, on the native ray-tracing leg first and on a BVH in compute under it. It is the ground truth GFX-8's and
GFX-9's goldens are checked against, and a way to render offline images.

<a id="vendor-upscalers"></a>
## GFX-16: vendor upscalers

NVIDIA's DLSS, Intel's XeSS and AMD's FSR, each an optional native package of its own so a vendor SDK's license stays
out of this one. Each needs the raw Vulkan or D3D12 device, which wgpu-native does not expose. That is one more C API
addition, by the path PR #630 takes (`@kama/gpu`'s GPU-10).

<a id="hdr-output"></a>
## GFX-17: HDR displays and wide gamut

Output to HDR displays (extended-range or PQ swapchains, where each leg offers them) and Display P3, after tone
mapping, which kyoten's area 3, item 5 left for the feature map.

<a id="web-size"></a>
## GFX-20: the cube's web code beside three.js's

**Its comparison since 2026-12-05 is the same cube on three.js** (kyoten's `docs/design/web-and-native.md` question 4,
its owner: "Three.js is NOT an engine", "it is a general purpose web graphics library", "our fair comparison would be
kama graphics which is our kama analog to Three.js"). The 150 KB below was kyoten's hello cube's gauge, an engine and
its game held to three.js's whole WebGL library, and is retired. Measured that day (kyoten's
`docs/research/web-baseline.md` § 1): `examples/cube`'s scene on three.js r187's `WebGPURenderer`, bundled by
three.js's own tools (Rollup and terser), tree-shaken and minified, is **172,827 B** at brotli 11, the cube keeping 69%
of the library; 182,115 B by esbuild, and 103,605 B on `WebGLRenderer`. The cube's player build is **188,951 B**, 9%
more, a whole program: this library's code the cube reaches, `@kama/gpu`, `@kama/window`, kama's runtime, libc,
emscripten's loader, the goldens' file packager (KY-63) and its frame read, "all required to run kama graphics so I'd
say that is fair to compare to what is required to run Three.js in full" (the owner). The row: the gate reports the
three.js cube beside the ratchet, never failing on it, and each saving below is measured, taken only when it drops no
feature and costs no speed, a frame's or a load's ("I don't want to nerf features or negatively impact performance").

**What drove it first:** kyoten's hello cube has a gauge of 150 KB of code on the web (wasm plus JS, release, brotli;
kyoten's `docs/design/web-and-native.md` question 4), and a player's build of `examples/cube` is its ratchet: 169.1 KB
on 2026-11-20 (`examples/cube/web-size.json`; kama 0.9.978, emcc 6.0.13), with `ENVIRONMENT=web`. The stand-in measured
before it, with no assets and emmalloc, was 158.7 KB (kyoten's `.scratch/s42/size/`); the ratchet's build holds 6.8 KB
of emscripten's file packager for the goldens, which a flag cannot leave out (kyoten's KY-63), and 1.9 KB of the
example's own argument handling and frame read. The gauge
shows growth and holds nothing back (the owner, 2026-11-20: "the gauge is just a budget we want to identify growth"),
and confirming: "Yes we should not hold a slice back due to our arbitrary guage.  we likely will increase the guage and
determine if there is something that can be done to lower and get back into range.  but that is arbitrary." So this
row is that finding, when the owner calls it, and the cube's ratchet holds the cube from growing meanwhile.

**Where to look first,** from a build with `--profiling-funcs`: of 426 KB of raw code, this library holds 199 KB, the
example's own seven functions 91 KB with what `-Oz` inlined into them, libc and the rest 65 KB, `@kama/gpu` 39 KB,
emdawnwebgpu 21 KB and kama's runtime 11 KB, and the data section 45 KB. The leads:
- `__floatscan` and `sscanf`, 11 KB raw, whose caller is not yet found;
- the standard material's `shade` (25 KB) and the node builder's `wgsl` and `spelled` (22 KB);
- what `-Oz` inlines, `Cube.render` alone being 59 KB;
- emmalloc, 1.8 KB of wasm (the stand-in, measured), a trade of allocation speed for size;
- the file packager's 6.8 KB, which leaves once kama gives a build a way to leave its assets out (KY-63).

Each saving is measured as a change of the cube's ratchet, and none drops a feature or a method.
