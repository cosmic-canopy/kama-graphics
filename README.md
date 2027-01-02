# @kama/graphics

A lightweight 3D graphics library for [kama](https://kama-lang.org), on `@kama/gpu`: scenes, meshes,
materials, lights and cameras. It names no engine, so a tool, an editor, a product or a game can use it, and it
does not need a frame loop, a simulation or real time.

**Status (0.3.0):** a `Renderer` draws a scene through a perspective camera into an `@kama/window` window or a render
target, and reads either back as an `@kama/image` `Image`. A mesh is a box or a `BufferGeometry` of a program's own, lit
by directional and ambient lights through a physically based material or drawn unlit, with reversed depth, a depth
prepass, an HDR frame, AgX tone mapping by default, 4x MSAA, and pipelines compiled off the frame. A scene is a graph of
objects, or flat, as data a program writes each frame: instances in cells, views, lights and the environment. A
material's shader is typed nodes compiled to WGSL at run time. A material samples textures as three.js r187's does: a
colour, roughness, metalness, emissive and ambient-occlusion map, each at its own texture coordinate set and through its
own transform, with mip levels made on the GPU. `GLTFLoader` (`graphics::loaders`) draws a glTF or `.glb` model: its
meshes and materials, with its cameras and lights placed in its scenes, and its PNG, JPEG and KTX2 textures, a KTX2
transcoded to a compressed format the GPU takes. Images are decoded off the frame, on threads the program hands in if it
names them, and a mesh is drawn once its images are in. A file is held to glTF-Validator's rules, and what it holds that
the library does not draw yet is named. `GLTFDocument` reads a model with no GPU, for a build or a tool. A misuse the
types cannot refuse is refused and reported, never ending the program. Natively, on wgpu-native, it draws into a window
on Windows and, with `@kama/gpu` 0.1.4, on Linux's X11, and into a render target on macOS, whose window has no surface
yet; on the web, on a canvas, in Chrome, Edge and Firefox. `examples/cube`, a lit cube spun in a window, draws from
one source on both. Every frame its tests draw is held to a software GPU's golden image. A whole level comes next, with
automatic instancing, frustum culling and GPU time per pass ([ROADMAP.md](ROADMAP.md)); every feature it will have, with
its status, is [FEATURES.md](FEATURES.md), and exactly what is built is [SPEC.md](SPEC.md).

## Using it

It needs kama 0.9.1523 or later. A program names it, `@kama/window` for its window, `@kama/gpu` when it uses a device
itself, and `@kama/image` when it reads frames back, and sets `"webgpu": true` in its own `kama.json` (kama reads that
key from the root manifest only):

```json
"dependencies": {
  "@kama/graphics": { "version": "^0.3.0" },
  "@kama/window": { "version": "^0.1.1" }
},
"webgpu": true
```

Everything is `import { graphics::… }`; [SPEC.md](SPEC.md) § Using it has a first program. Natively kama links
wgpu-native, found at `$KAMA_WGPU_DIR`, and on Windows a program ships DXC's `dxcompiler.dll` beside it: `@kama/gpu`'s
README says which release of each, and where it comes from.

Licensed under either of [MIT](LICENSE-MIT) or [Apache-2.0](LICENSE-APACHE), at your option.
