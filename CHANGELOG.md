# Changelog

All notable changes to `@kama/graphics`. The format is [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this
package follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

- **Changed: a `MeshStandardMaterial` reflects the ambient light, as three.js r188's does** (GFX-30; kyoten's rendering.md
  § Decided, 2027-01-01). A metal under an `AmbientLight` alone, or a flat scene's ambient light, was black, as r187's
  is, and now shows its colour; every other surface is a little brighter, a dark one the most. Its `aoMap` and `aoNode`
  darken a light surface less than a dark one, and what it reflects by its angle and roughness. **Every scene with an
  ambient light looks different:** lower its intensity for a scene balanced by eye. `MeshBasicMaterial` is unchanged.
- **Added: `IndirectInputs.radiance(direction:, roughness:)`,** the light a program's own lighting model reflects, and
  `occluded()`, whether its material gives an occlusion; and `environmentBrdfMultiScattering` and
  `reflectedDirection` for its own nodes.
- **Changed: a getter hands back a read-only handle, and its `Mut` twin the writable one** (kyoten's KYR-107), as kama's
  `const` rules have it (its KR-532): what is read through a `const` place is read-only. `geometry()`, `material()`,
  `target()`, `child()`, `getObjectByName()`, a view's `scene()`, `standIn()`, every material's maps, a texture's
  `source()`, and a loaded file's `scene()`, `scenes()`, `cameras()`, `directionalLights()`, `materials()`,
  `defaultMaterial()` and each primitive's `geometry()` and `material()` now give a `Shared<const T>`, or a list or an
  `Optional` of them. **A program that wrote through one writes through its twin,** `mesh.materialMut()` for
  `mesh.material()`, and one that reads names its local `Shared<const T>`. The twins that were missing are added:
  `childMut`, `getObjectByNameMut`, `View.sceneMut`, `Texture.sourceMut`, and a loaded file's `sceneMut`, `scenesMut`,
  `camerasMut`, `directionalLightsMut`, `materialsMut`, `defaultMaterialMut`, `meshesMut`, `primitivesMut`,
  `geometryMut` and `materialMut`. Take a twin's handle once and keep it: `mapMut()` marks its material changed at each
  call, which compiles its nodes again, while a write through a handle kept compiles nothing (SPEC § Using it).
- **Changed: a loaded file's `scenes()`, `cameras()`, `directionalLights()` and `materials()` lend their lists** in place
  of making one at each call, and `defaultMaterial()` its `Optional`; `copy` one to keep it.
- **Changed: it needs kama 0.9.1523, `@kama/window` 0.1.1, `@kama/image` 0.1.5 and `@kama/gpu` 0.1.3,** each built on
  it. `UnsafeConstPtr<T>` is spelled `UnsafePtr<const T>` there and `ConstView<T>` `View<const T>`, and no compiler
  reads both spellings.
- **Added: GPU time per pass** (GFX-2; kyoten's rendering.md § Decided, 2026-12-31): `Renderer.trackTimestampMut()`,
  three.js's name, off by default, and `gpuTimes()`, the newest frame the GPU has finished: its render's number, each
  of its passes in order with its view and its nanoseconds, and the whole frame's. A renderer that asks for its own GPU
  asks for timestamps where its adapter has them, and `supportsTimestamp()` says so: natively a Mac has none until wgpu
  reads them right (`@kama/gpu` 0.1.2). `examples/instances` prints what the GPU took, on a page too.
- **Added: it draws in a window on Linux,** on X11, with `@kama/gpu` 0.1.4's surface there (its GPU-11). Nothing in the
  library changed: its window tests and `examples/cube` run there now, and ask for that version.
- **Changed: `RenderInfo` gains `render`,** the render's number, first of its fields. A program that makes one with
  `RenderInfo.of(…)` names the new field.
- **Changed: `@kama/gpu` `^0.1.3`:** 0.1.2's query sets time the passes, and 0.1.3 builds on kama 0.9.1523.
- **Added: `ToneMapping::Neutral`,** Khronos's PBR Neutral (GFX-28; kyoten's rendering.md § Decided, 2026-12-30): a camera
  shows a colour as it is painted, and compresses its highlights alone. Blender's AgX stays the default. A program's own
  `match` over `ToneMapping` needs an arm for it.
- **Added: an image's file kept until it is drawn** (GFX-27; kyoten's rendering.md § Decided, 2026-12-30, question 61).
  `TextureSource.ofFile(file:, workers:)` takes a PNG's, a JPEG's or a KTX2's bytes, decoded for the first renderer that
  draws it, `file()` reading them back until then, and `GLTFLoader.decodeImages()` off makes every map of a file one,
  so a model is read on a thread that has no renderer. `TextureSource.ktx2` is `ofFile` of a KTX2. A source's
  `tellsFailureMut() = false` leaves it to the program to say that its image failed.
- **Added: automatic instancing** (GFX-2; kyoten's rendering.md § Decided, 2026-12-29). The instances and meshes that
  share a geometry and a material, mirrored alike, are one draw a pass, with nothing asked for and no frame changed: on
  the reference machine's RTX 4090, 100,000 boxes in view take 1.0 ms of CPU a frame, where they took 59. The draws are
  sorted by pipeline, then material, then geometry, so of surfaces at exactly one depth, which one shows may differ from
  before: the last drawn, no longer the last made. `examples/instances` measures it.
- **Added: `InstancedMesh`** (GFX-2; kyoten's rendering.md § Decided, 2026-12-29): many instances of one geometry and
  one material as one node, `setMatrixAt`, `getMatrixAt`, `count` and `setCount`, each a full instance of the scene,
  culled by its own box, with no `needsUpdate` and no bounds to compute.
- **Added: a colour for each instance** (GFX-2): `Instance.setColor` and `InstancedMesh`'s `setColorAt`, which the
  material's colour is multiplied by, as three.js's `instanceColor`, and `instanceColor()` for a program's own nodes.
  Instances of one geometry and material in as many colours as they are stay one draw.
- **Changed: what moves costs a third or less** (GFX-2; kyoten's rendering.md § Decided, 2026-12-30). A scene keeps each
  instance's record as the GPU reads it and nothing packs it at a render: on the reference machine, 100,000 instances
  placed again every frame take 6.1 ms of CPU, those calls included, where they took 23.8, and each instance holds 164
  bytes less. No frame changes.
- **Changed: `RenderInfo.calls` counts the draws issued,** two for the instances of one geometry and material in view,
  no longer two for each instance, and `RenderInfo.triangles` is an `int64`, since one draw may now hold any number.
- **Changed: a material's vertex stage finds its record through `shown`,** a list in group 0 at binding 5, its instance
  index a place in it. `shown` and `instance` join the names a shader function or a parameter may not take.
- **Added: `GLTFDocument.lights()` and `cameras()`** (GFX-26; kyoten's components.md § Decided, 2026-12-28, question 54):
  each light's name, kind, colour, intensity, range and cone, and each camera's name and lens, with glTF's defaults, read
  with no GPU, as gltf-rs and glTF-Transform give them. `examples/inspect` prints them.
- **Added: a view draws what is in its view, frustum culling on the CPU** (GFX-2; kyoten's rendering.md § Decided,
  2026-12-28). Each view leaves out, of both its passes, each instance whose geometry's bounding box, as the instance
  is placed, is wholly outside one of its own camera's planes. No texel changes: a frame is byte for byte the frame
  drawn without it. `Instance.setFrustumCulled(on:)` and a mesh's `frustumCulled()`/`frustumCulledMut()`, three.js's
  `frustumCulled`, on by default, keep an instance drawn wherever it is, for one whose vertex stage moves it outside
  its geometry's bounds; a geometry's own box (`setBoundingBox(box:)`) widens what is tested. An instance out of view
  is still uploaded and compiled, so turning the camera hitches on neither.
- **Changed: `RenderInfo` gains `culled`,** the instances the render's views left out, and its `calls` and `triangles`
  count what was drawn, no longer every instance. A program that makes one with `RenderInfo.of(…)` names the new field.
- **Added: a geometry's bounds,** `BufferGeometry.boundingBox()` and `boundingSphere()`, three.js's names, a `Box3`
  and a `Sphere` (GFX-2; kyoten's rendering.md § Decided, 2026-12-28). The library keeps them right: they are made
  when a geometry's positions are set and again whenever they are set, where three.js's stay as they were until the
  program calls `computeBoundingBox()` again. `setBoundingBox(box:)` gives a program's own, for a material that moves
  the vertices in its shader, which stays until `clearBoundingBox()`. A glTF geometry's are its positions' as loaded,
  whatever its accessor's `min` and `max` say.
- **Added: `Renderer.memory()`, what a renderer holds on the GPU now** (GFX-2; kyoten's rendering.md § Decided,
  2026-12-28), as three.js r187's `info.memory`: a `MemoryInfo` of how many buffers, textures and programs of each kind,
  and their bytes, the geometries and the render targets, and the total. It is the same on the web and natively, so a
  leak shows as a count that grows while nothing is added, and the difference of two is what a load took. A mip level
  and a compressed block count at their own bytes, where r187 estimates them. `RenderInfo` is as it was.
- **Changed: a curved surface's highlight is as three.js r187 draws it** (GFX-1). `MeshStandardMaterial` adds how far a
  surface's normals turn within a pixel to its roughness, r187's `getGeometryRoughness`, so a highlight narrower than a
  pixel is spread to one, where it would flicker as it moved. A flat face is drawn as before but for rounding,
  which can move a texel by one level of 255.
- **Added: `cameraViewMatrix()`,** TSL's, world space to the camera's view space, read by a material's nodes.
- **Added: normal maps** (GFX-2; kyoten's rendering.md § Decided, 2026-12-28). `MeshStandardMaterial` has three.js's
  `normalMap`, `normalScale` and `normalNode`, its node in world space, where three.js's is in view space. Over a
  geometry with a `tangent` it is drawn in MikkTSpace's frame, as glTF says and tools bake; over one with none, by
  three.js r187's estimate from the map's own coordinates. Three things differ from r187 where it draws a baked map
  wrong: the frame is not made of length 1 before the map is read, a texture's transform turns the normal with its
  image, and over a geometry with no `tangent` a texture whose rows are not flipped, as glTF's, is still read green up.
  A material's nodes have `normalMap(map:, scale:, coordinates:)`, `tangentGeometry()` and `negateOnBackSide(v:)`.
- **Added: a geometry's `tangent` is drawn,** four values a vertex, and `VertexLayout` says so: `tangent()`, and
  `VertexLayout.withTangent(normal:, color:, uvs:)`.
- **Added: glTF's normal textures are drawn,** with their `scale`, and `/normalTexture` leaves `GLTF.notDrawn()`. A
  mesh that gives no tangents is given them as it loads, by MikkTSpace, as glTF says; one that gives no normals, its
  faces' own first.
- **Added: `computeMikkTSpaceTangents(geometry:, uv:, negateSign:)`,** three.js's helper, for a program's own geometry,
  and `BufferGeometry.clone()`. The generator is meshoptimizer 1.3's, C++ built with the program, which needs nothing
  installed; a program that uses neither it nor the glTF loader carries none of it. Its MIT notice is in
  `THIRD-PARTY-NOTICES.md`.

## [0.2.0] — 2026-12-28

**What a program written on 0.1.0 changes:**

- `light.targetMut() = p` is `light.aimMut() = LightAim::AtPoint(target: p)`, and `target()` is `aim()`;
- `renderViews(views:)` and `compileViews(views:)` take their views by `ref`;
- a lighting model's `indirect(irradiance:)` is `indirect(inputs:)`, and `lit(model:)` is `lit(model:, inputs:)`, each
  taking an `IndirectInputs`;
- a material of its own writes `settings(into:)` as `fn`, not `const fn`.

- **Added: `GLTFDocument.nodes()`, `scenes()` and `defaultScene()`, a model's nodes read with no GPU** (GFX-25; kyoten's
  components.md § Decided, 2026-12-28, questions 53 and 54). A `GLTFNode` gives its name as the file writes it, its
  parent and children, the mesh, camera, light and skin it names, and where it is, as `parse` places the object it
  builds; a `GLTFScene` its name and its root nodes. `examples/inspect` prints them.
- **Added: glTF's KTX2 textures drawn, and textures in a GPU's own compressed formats** (GFX-2; kyoten's rendering.md §
  Decided, 2026-12-27). The loader draws each map from the KTX2 its texture's `KHR_texture_basisu` names, where the file
  lists the extension, and reads a file that requires it, which it refused before. `@kama/image` transcodes it to ASTC,
  BC7 or ETC2 as the GPU takes them, a quarter or an eighth of the memory a PNG takes there, on the web in a Web Worker.
  - `GLTFLoader.detectSupport(renderer:)`, as three.js's `KTX2Loader.detectSupport`, has each transcoded from the load
    on. A loader told nothing loads the file alike, and each is transcoded by the first renderer that draws it.
  - `TextureSource.holding(data:)` and `Texture.holding(data:)` take `@kama/image`'s `TextureData`,
    `TextureSource.transcoding(request:)` its request, and `TextureSource.ktx2(file:, workers:)` a KTX2's bytes, for the
    renderer that draws it. `textureData()`, `textureDataMut()`, `isData()` and `isUnasked()` are the source's.
  - `Renderer.textureOptions()` says which compressed formats its GPU takes. A renderer made with a window now asks its
    device for each its adapter has.
- **Changed: `@kama/image` `^0.1.4`,** whose `image::ktx2` transcodes a KTX2 (its IMG-5).
- **Fixed: it builds and runs on kama 0.9.1370,** and still on 0.9.1232, its floor.
  - That kama refused 34 places in it. An operator there only reads its left operand, and a node's handed on the shared
    expression it holds. The nodes' two-operand operators now take both by value; what a program writes is the same.
  - A node added to itself ended the program there, where `add` refuses it: a node may not be read through a second handle
    while a call writes it. Each kind of node now asks first.
  - A program that sets a texture's image in one line, `t.source().imageMut() = …`, is asked by that kama to name the
    source first.
- **Added: a glTF's images decoded on threads the program hands in** (GFX-2; kyoten's frame-phases.md § Decided,
  2026-12-27, question 11): `GLTFLoader.setWorkers(workers:)` takes anything that implements `@kama/image`'s `Workers`,
  and `WorkerThreads` is a set ready made, `make()` a quarter of the cores and `of(threads:)` as many as it is told.
  Natively `load` and `parse` then return with the images on their way, PNGs too, as a JPEG always is on the web. Opt-in:
  a loader handed none decodes each image before it returns, as before, and this package starts no thread of its own. On
  the web they are not used, and no thread is started.
- **Added: the glTF loader draws JPEG maps** (GFX-2; kyoten's rendering.md § Decided, 2026-12-26), each map it draws of a
  PNG, decoded by `@kama/image` natively and by the browser on the web, where each was in `notDrawn()` before. `load` and
  `parse` still give the model in one call. `GLTF.imagesPending()` says how many images are still on their way, 0
  natively unless the loader was handed workers, and on the web 0 a frame or more later, for a program that waits for the whole; one that does not needs
  nothing, since each mesh appears once its maps are in. A JPEG that does not decode is `IMAGE_DATA_INVALID` at its image,
  as a PNG's is: as the file is read, or, where the browser refuses it after, once `imagesPending()` finds it.
- **Added: a texture whose image is still on its way** (GFX-2; kyoten's rendering.md § Decided, 2026-12-26):
  `TextureSource.decoding(request:)` takes `@kama/image`'s `DecodeRequest`, a JPEG's, which on the web the browser answers
  a frame or more later, and `TextureSource.awaiting(request:)` an `ImageRequest`, a new contract, for a program's own. A
  renderer asks for it once a render as it draws, and a mesh that samples it draws nothing until it is in, a skip and a
  miss in `info()`, its pipelines asked for meanwhile, where three.js r187 draws an empty texel. `isPending()`, `poll()`
  and `failure()` are the source's. One that fails draws as no map does and is reported once, as `Material`.
- **Changed: `@kama/image` `^0.1.3`,** whose `image::jpeg::request` decodes a JPEG on every leg (its IMG-4), for the glTF
  loader's JPEG maps, and whose `requestOn` does so on a program's threads (its IMG-16), for the loader's workers.
- **Added: `GLTFLoader.loadTextures()`, a read that decodes no image** (GFX-2; kyoten's content-delivery-tool.md
  § Decided, 2026-12-25, question 47, and rendering.md § Decided, 2026-12-26): true by default. Off, for a read that
  draws none, a server's or one for colliders alone, no image is decoded and no material holds a map, as Godot's
  `HANDLE_BINARY_IMAGE_MODE_DISCARD_TEXTURES` leaves a material none, and each map the library would have drawn is in
  `notDrawn()` at its pointer. `GLTFNotDrawn.reason()`, a `GLTFUndrawnReason`, says why one is not drawn: `NotYet`, or
  `NotLoaded`, a map `loadTextures()` off left unmade, whose `message()` says its image was not decoded. The file is
  checked alike, its images' headers read, but a PNG that does not decode is not found, since no decode reads it.
- **Added: `GLTFDocument.files()`, the files a glTF document names** (GFX-24; kyoten's content-delivery-tool.md
  § Decided, 2026-12-25, question 49): each buffer's and each image's path as `parse` asks its resolver for it,
  percent-decoded, its buffers' first, each once, where it is first named, so a build lists and hashes a `.gltf`'s files
  with no GPU. A data URI, an image in a buffer view and a `.glb`'s BIN chunk name none, nor an image `parse` never reads
  from a file. What a uri names and which extensions glTF-Validator keeps are read in the document's GPU-free files
  now, and `parse` reads an image's file by the same test, so the list is what it asks for.
- **Added: a texture's transform, as three.js r187's, and every library map drawn through it** (the owner, kyoten's
  rendering.md § Decided, 2026-12-25, "Always, as three.js"): `offset()`, `repeat()`, `center()` and `rotation()`,
  `matrixAutoUpdate()` and `matrix()`, each with its `…Mut()`, and `updateMatrix()`, r187's `Matrix3.setUvTransform`.
  Each library map is sampled at its channel's coordinates times its texture's matrix, declared in the material's
  settings as `<map>Transform`, a mat3x3f just before the map, the identity by default, so a material that moves none
  draws as before. `MaterialSettings.addMat3`, `NodeBuilder.uniformMat3` and `Vec3Node.xy()` are new. A program's
  own `texture(name:, at:)` samples at `at` alone.
- **Changed: a material's settings are read and written again when one of its textures changed,** not only when its
  version moved, since they hold each texture's matrix: a texture's transform moved after a render draws at the next.
- **Added: the glTF loader reads `KHR_texture_transform`, and a file that requires it,** as r187's `extendTexture` sets
  it on the map's texture where the file lists it in `extensionsUsed`: its `offset`, its `scale` as the texture's
  `repeat`, its `rotation`, and with a rotation glTF's T * R * S as its `matrix`, `matrixAutoUpdate` off; its
  `texCoord` the texture's channel in place of the map's. Each `Texture` the loader makes is one image, sampler,
  colour space, set and transform, so a transform that changes nothing keeps the map's, as r187's issue #21819 return
  keeps it, and another transform of one image is a `Texture` over its source. A map through a listed transform whose
  `offset` or `scale` is not two numbers, which `issues()` still names, or whose number is past float32's range, is
  no map and stays listed in `notDrawn()`, where a map under any listed transform was before. Each map holds its
  transform behind one pointer, so a debug web build's material readers take 17 KB less of its 256 KiB stack than
  before, where the numbers held in each map took 21 KB more and overflowed it under the tests. Khronos'
  TextureTransformTest joins the vendored models.
- **Fixed: a material whose settings grow after a render draws them at the next:** its settings' buffer was made at
  their first size and written again in place, so a `MeshStandardMaterial` drawn with no `aoMap` and given one after,
  its `aoMapIntensity` taking its settings from 48 bytes to 64, drew unoccluded. A buffer of their size is made in its
  place where they grew or shrank, and its group with it.
- **Changed: it needs kama 0.9.1232 and `@kama/gpu` 0.1.1** (the owner, kyoten's rendering.md § Decided, 2026-12-25,
  "0.9.1232, first"), kyoten's compiler, on which `@kama/gpu` 0.1.0 does not build.
- **Changed: `GLTF.scenes()` and `materials()` give their lists by value,** each handle the file's own, writable on a
  `GLTF` the program holds writable, as `cameras()` gives its cameras: since kama 0.9.1156 a handle copied out of a
  `const` place is read-only (its KR-531), so a program reached nothing it could change through the `const ref` lists
  they gave. `meshes()` keeps its `const
  ref` list, since a `GLTFMesh` is a resource that is not copied, and each primitive's `geometry()` and `material()`
  give writable handles.

- **Added: a texture's `channel()`/`channelMut()`, and each library material's map sampled at its own texture's
  channel, any texture coordinate set, as three.js r187's** (the owner, kyoten's rendering.md § Decided, 2026-12-25,
  "Any set, as three.js"): `channel` 0, the default, reads the geometry's `uv` and channel n its `uv<n>`, as r187's
  `TextureNode.getDefaultUV()`, the library setting no bound of its own; the device's `maxVertexBuffers` is the bound,
  a pipeline past it refused and reported. A material is compiled again before its next draw once one of its textures'
  channels moved, with no change of its own, where r187 reads its cache key's channels only once the material's
  version moved.
- **Changed: TSL's `uv()` is `uv(index:)`,** any texture coordinate set: `uv(index: 0)` reads `uv` and `uv(index: n)`
  `uv<n>`, zeros and a warning naming the attribute over a geometry without it. kama has no default parameter values,
  so a program's own `uv()` becomes `uv(index: 0)`. A shader function named `uv<n>` is refused, as one named `uv` is.
- **Changed: `VertexLayout` holds a geometry's texture coordinate sets, and is a resource:** `normal()`, `color()`,
  `uv(set:)` and `uvSets()` where it had the fields `normal`, `color` and `uv`, `VertexLayout.of(normal:, color:,
  uvs:)` taking the sets in any order, and `sameAs(other:)` where `key()` gave one number. A geometry's layout holds
  `uv` and each `uv<n>` of two values a vertex; a compiled vertex stage takes each set it reads at the next location
  from 3, in the order of their numbers, each a vertex buffer of its own.
- **Changed: the glTF loader draws a map on any `texCoord`, and names each `TEXCOORD_n` `uv<n>`:** a map's `texCoord`
  is its texture's `channel`, as r187's `assignTexture` sets it, so a map on `TEXCOORD_1`, which `notDrawn()` listed,
  is drawn, and one image and sampler on two sets is two `Texture`s over one `TextureSource`, uploaded once.
  `TEXCOORD_4` and later are `uv4` and on, where they were `texcoord_4`, as r187 lowercases them for a `uv( n )` that
  never reads them.

- **Changed: `LightingModel.indirect` takes one typed input, `IndirectInputs`, and `lit` takes it too** (the owner,
  kyoten's rendering.md § Decided, 2026-12-25, "One typed input"): `indirect(inputs: IndirectInputs)` where it took
  `indirect(irradiance: Vec3Node)`, and `lit(model:, inputs:)` where it took `lit(model:)`. `IndirectInputs.make()`
  holds `irradiance()`, the scene's ambient lights' sum, and `occlusion()`, 1 unless its material sets
  `occlusionMut()`, as three.js r187's lighting context hands each model `ambientOcclusion`. A program's own model
  reads `inputs.irradiance()` where it read `irradiance`, and its material calls `lit(model:, inputs:
  IndirectInputs.make())`. Each later indirect input joins the type, so a model breaks once. `PhysicalLightingModel`
  multiplies its ambient diffuse by the occlusion; its specular occlusion comes with environment maps.
- **Added: `aoMap()`/`aoMapMut()`, `aoMapIntensity()`/`aoMapIntensityMut()` and `aoNode()`/`aoNodeMut()` on
  `MeshStandardMaterial` and `MeshBasicMaterial`,** three.js r187's: the occlusion is the map's red less 1, times
  `aoMapIntensity`, plus 1, sampled at the geometry's `uv`, an `aoNode` taking the place of both. A standard material's
  occlusion darkens its ambient light alone, never a directional light's, and a basic material's colour is multiplied by
  it, as r187's `BasicLightingModel` multiplies it. The map is declared after the colour map, as r187's `NodeMaterial`
  builds them, so a standard material's `metalnessMap`, `roughnessMap` and `emissiveMap` move two bindings on where it
  has one, and `aoMapIntensity` is a setting where the map is drawn. **glTF's occlusion textures of PNG are drawn,**
  each a lit material's `aoMap` in no colour space, as r187's `assignTexture` makes it, so a packed
  occlusion-roughness-metallic image is one `Texture` for the three maps; an unlit material is given none, as r187
  gives a `MeshBasicMaterial` none. Its `strength` is the `aoMapIntensity`, 1 where it gives none, one outside 0 to 1
  `VALUE_NOT_IN_RANGE` and drawn as written, one past float32's range refusing the file at it. One not drawn yet is
  listed in `notDrawn()`, and a PNG only it names that does not decode is `IMAGE_DATA_INVALID` at its image.
- **Changed: the glTF loader's materials are a `GLTFMaterial`, and glTF's `KHR_materials_unlit` is drawn** (the owner,
  kyoten's rendering.md § Decided, 2026-12-24, "Type in library, flag in kyoten"). `GLTF.materials()`,
  `defaultMaterial()` and `GLTFPrimitive.material()` give a `GLTFMaterial`, typed, `Standard(material:)` a
  `MeshStandardMaterial` or `Basic(material:)` a `MeshBasicMaterial`, its `material()` the `Shared<Material>` it draws
  with, so a reader takes each case and none draws an unlit file lit; a program that held a
  `Shared<MeshStandardMaterial>` from them matches on it. A material giving `KHR_materials_unlit`, whether or not
  `extensionsUsed` lists it, is `Basic`, as three.js r187's loader makes it: its base colour, its base color texture as
  its `map`, its sides and its vertex colours; its other textures are not decoded, and `notDrawn()` names none of them
  nor its other material extensions, which the unlit model ignores. **A file requiring `KHR_materials_unlit` or
  `KHR_materials_emissive_strength` is read,** as r187 and Godot read one. `GLTFMaterialExtension::Unlit` is gone,
  `notDrawn()` naming twelve, and FEATURES.md's Unlit material row is built.
- **Changed: `Material`'s `settings(into:)` is no `const fn`** (2026-12-24, kama 0.9.1126 and 0.9.1232; kyoten's
  FIRST-SLICE, question 44), so the package compiles on kama 0.9.1156 and later, whose KR-531 makes `const` deep through
  a copied `Shared`. A program's own material writes `fn void settings(ref MaterialSettings into)`. The renderer keeps
  the textures a material declares, uploads each and lets its image go, and a handle copied out of a `const` place is
  read-only: a stopgap until kama's KR-532 gives a read-only handle that can be kept and the renderer keeps a
  texture's state on the device itself, when it is a `const fn` again. The glTF loader no longer reaches the materials
  it sets maps on, or the textures it makes for them, through a `const` place.
- **Added: `GLTFDocument.read(bytes:, resolver:)`, a glTF file read as a document alone, with no GPU** (kyoten's
  content-delivery-tool.md § Decided, 2026-12-23): its container, JSON, version, required extensions and buffers, then
  each reference and bound it is held to before anything is built, as `parse` reads it first, so the two refuse a file in
  the same words; `asset()` and `meshNames()`, each mesh's name in the file's order. It reads no image. `parse` is now
  this read, then the images' files, then the build, so a file refused before building no longer has its images read. A
  program that reads documents alone builds with no `webgpu` (`examples/inspect`, new): the document's files import no
  GPU type, `src/loaders/gltf_document.kama` and `src/loaders/gltf/file.kama`, and glTF's materials moved from
  `gltf/meshes.kama` to `gltf/materials.kama`.

- **Added: `Texture`, three.js r187's, and a material's colour map, `map`** (kyoten's rendering.md § Decided, 2026-12-22,
  the texture path's first four questions): a `Texture` of an `@kama/image` `Image`, its settings three.js's with its
  defaults (`wrapS`, `wrapT`, `magFilter`, `minFilter`, `anisotropy`, `colorSpace`, `flipY`, `generateMipmaps`,
  `name`), its image a `TextureSource` textures may share; uploaded the first time a renderer draws with it and again
  once its image changed, as `rgba8unorm-srgb` in `ColorSpace::SRGB` and `rgba8unorm` otherwise, an image of one or two
  channels laid out as grey, and sampled by a sampler made from its settings. `MeshBasicMaterial` and
  `MeshStandardMaterial` have `map()`/`mapMut()`, its colour times theirs, a `colorNode` taking the place of both. An
  image of 32-bit floats is not uploaded yet, and is reported.
- **Added: glTF's base color textures of PNG drawn,** each its material's `map` as three.js r187's `loadTexture` and
  `assignTexture` make it (kyoten's rendering.md § Decided, 2026-12-22): its image decoded by @kama/image, in sRGB, its
  rows not flipped, filtered and wrapped as its sampler's GL codes say, its mip levels made where its minFilter reads
  them, named as r187 names it, one `Texture` for each image and sampler and one `TextureSource` for each image. Each
  image's bytes are kept on the parser, read once. A map of another image, of a PNG that does not decode, of a TEXCOORD
  other than 0 or under a listed `KHR_texture_transform` is still listed in `notDrawn()`, as is every other map, and a
  PNG that does not decode is `IMAGE_DATA_INVALID` at its image, an Error, the load going on (the owner, 2026-12-22).
  **Changed:** a texture's or an image's `name` that is not a string refuses the file at it, as a node's does.
- **Added: `MeshStandardMaterial`'s `roughnessMap()`/`roughnessMapMut()` and `metalnessMap()`/`metalnessMapMut()`,**
  three.js r187's (kyoten's rendering.md § Decided, 2026-12-22): each sampled at the geometry's `uv`, its `roughness`
  times the roughness map's green and its `metalness` times the metalness map's blue, declared after `map`, the
  metalness map first, as r187's `MeshStandardNodeMaterial.setupVariants` builds them, a slot's node taking the place of
  its value and its map. **glTF's metallic-roughness textures of PNG are drawn,** each both maps, one `Texture` in no
  colour space, as r187's `assignTexture` makes them; an image and sampler named as a base color map and as a
  metallic-roughness map is a `Texture` for each colour space, sharing its source, where r187 shares one in sRGB (the
  owner, 2026-12-23). A metallic-roughness map not drawn yet is listed in `notDrawn()` as a base color map is, and a PNG
  only it names that does not decode is `IMAGE_DATA_INVALID` at its image.
- **Added: `MeshStandardMaterial`'s `emissiveMap()`/`emissiveMapMut()`,** three.js r187's (kyoten's rendering.md §
  Decided, 2026-12-22): sampled at the geometry's `uv`, its colour times `emissive` and `emissiveIntensity`, declared
  after the roughness map, an `emissiveNode` taking the place of the three. **glTF's emissive textures of PNG are
  drawn,** each its material's `emissiveMap` in sRGB, as r187's `assignTexture` makes it, one `Texture` with a base
  color map of the same image and sampler; one not drawn yet is listed in `notDrawn()`, and a PNG only it names that
  does not decode is `IMAGE_DATA_INVALID` at its image. **glTF's `KHR_materials_emissive_strength` is read,** its
  `emissiveStrength` the material's `emissiveIntensity`, as r187's loader reads it, whether or not `extensionsUsed`
  lists it (the owner, kyoten's rendering.md § Decided, 2026-12-23); one past float32's range refuses the file at it.
- **Added: `GLTF.notDrawn()` names each material extension the loader reads and does not draw** (the owner, kyoten's
  rendering.md § Decided, 2026-12-23 and 2026-12-24): a `GLTFUndrawn::MaterialExtension`, the material's index and
  which, a `GLTFMaterialExtension`, at `/materials/i/extensions/<name>`, after the material's texture maps, in the order
  the file first gives each, each whether or not `extensionsUsed` lists it and its own maps named with it. They are
  glTF-Validator's material extensions but `KHR_materials_emissive_strength`, drawn, and glTF-Transform's
  `KHR_materials_diffuse_transmission`: thirteen, under FEATURES' `material-physical`, `material-specgloss`,
  `transmission` and `material-unlit` rows. FEATURES.md gains the Specular-glossiness row, and its Unlit material row
  is partial until glTF's `KHR_materials_unlit` is drawn.
- **Added: a glTF sampler's `magFilter`, `minFilter`, `wrapS` and `wrapT` read, each outside the GL enums glTF allows it
  `VALUE_NOT_IN_LIST`, a Warning, as glTF-Validator names it,** read as none, for the step that draws texture maps.
- **Added: `TextureSource.keepsImage()`/`keepsImageMut()`,** true by default: false lets a source's image go once a
  renderer has it uploaded, or at the next render that draws with it where turned off after its upload (kyoten's
  rendering.md § Decided, 2026-12-22), a later upload of it drawing nothing and said once, until it is given a new
  image. **Changed:** `TextureSource.image()` and `imageMut()` give an `Optional<Image>`, None once let go.
- **Added: an image of 16 bits uploaded as `rgba16float`** (kyoten's rendering.md § Decided, 2026-12-22), a unorm's or
  half floats, its colour made linear as it is uploaded where it is read as sRGB, so it is filtered and its levels made
  in linear light as an 8-bit sRGB texture's are.
- **Added: a texture's mip levels, made on the GPU** (kyoten's rendering.md § Decided, 2026-12-22, the texture path's
  third question) where `generateMipmaps()` holds and its `minFilter` reads them, as three.js r187's: a render pass a
  level, each a linear sample of the level above through the texture's own format, so an sRGB texture's are made in
  linear light.
- **Added: a material's textures in its group 1,** declared with its settings (`MaterialSettings.addTexture`), each at
  binding 1 + 2i and its sampler at 2 + 2i, and sampled by a program's own nodes through `texture(name:, at:)`; group 1's
  layout and the pipeline layout over it made for each number of textures a material binds.
- **Added: a geometry's `uv`,** in its `VertexLayout` (`uv`, two values a vertex), bound at location 3 where a material
  reads `uv()`, TSL's, which over a geometry with none reads zeros and says so.
- **Fixed: a shader function named `max`, `select` or `textureSample` is refused,** each a built-in the compiler
  calls whatever a material's nodes call, which it hid, so only the device's compile refused the WGSL.
- **Changed: a sample of a texture the material does not declare is refused in the words "is no texture the material
  declares",** where it said the renderer binds only the DFG table.
- **Changed: the cube's web code is 219,394 B,** 12,215 B more, every draw reaching the texture path, its mip levels'
  passes, its 16-bit upload and its image let go (`examples/cube/web-size.json`).

- **Added: `KHR_MATERIALS_ANISOTROPY_ANISOTROPY_TEXTURE_TEXCOORD`,
  `KHR_MATERIALS_CLEARCOAT_CLEARCOAT_NORMAL_TEXTURE_TEXCOORD`, `KHR_MATERIALS_DISPERSION_NO_VOLUME`,
  `KHR_MATERIALS_EMISSIVE_STRENGTH_ZERO_FACTOR` and `KHR_MATERIALS_VOLUME_DOUBLE_SIDED`,** Warnings, as glTF-Validator
  names them linking a material's extensions (kyoten's rendering.md § Decided, 2026-12-22, the owner's "All 28 now"
  and "Name it with them").
- **Added: `KHR_MATERIALS_IRIDESCENCE_THICKNESS_TEXTURE_UNUSED` and
  `KHR_MATERIALS_IRIDESCENCE_THICKNESS_RANGE_WITHOUT_TEXTURE`,** notes, as glTF-Validator names them reading a
  material's `KHR_materials_iridescence`: a thickness texture where the thickness minimum and maximum are equal, and a
  minimum without one (kyoten's rendering.md § Decided, 2026-12-22, the owner's "All 28 now").
- **Added: `KHR_MATERIALS_VOLUME_NO_TRANSMISSION`,** a Warning at a material's `KHR_materials_volume` with no
  `KHR_materials_transmission`, as glTF-Validator names it as it links the materials' extensions, none where the
  material has an extension the validator does not load (kyoten's rendering.md § Decided, 2026-12-22, the owner's "Name
  it now").
- **Added: the rules that read a node's and a mesh's `weights`** (kyoten's rendering.md § Decided, 2026-12-22, the
  owner's "Name them now"), each as glTF-Validator names it, in its order: a node's `weights` without a `mesh`,
  `UNSATISFIED_DEPENDENCY` at them, after its `skin`'s; a mesh's not as many as its first primitive's morph targets,
  `MESH_INVALID_WEIGHTS_COUNT`, after its primitives; a node's not as many as its mesh's first primitive's,
  `NODE_WEIGHTS_INVALID`, as the nodes are linked; and a used mesh's that no node using it reads,
  `UNUSED_MESH_WEIGHTS`, a note, after every `UNUSED_OBJECT`. The weights are read for these rules alone until the
  morph targets are drawn.
- **Added: a `KHR_materials_variants` mapping's material held to its primitive's TEXCOORD sets** (kyoten's
  rendering.md § Decided, 2026-12-21, the owner's entry on a mapping's sets): `MESH_PRIMITIVE_TOO_FEW_TEXCOORDS` at a
  mapping's `material` whose maps read a set past the primitive's, each primitive's mappings before the rest of its
  issues, where the file lists the extension and gives it, as glTF-Validator links them; a set a mapping's material
  reads is no longer named `UNUSED_OBJECT`.
- **Added: `INCOMPLETE_EXTENSION_SUPPORT`,** a note at each channel target's `KHR_animation_pointer` the file lists,
  after every animation's issues, as glTF-Validator names it (kyoten's rendering.md § Decided, 2026-12-21, the owner's
  entry on the note): the loader checks none of the extension's own rules yet.
- **Added: the rules that read an image** (kyoten's rendering.md § Decided, 2026-12-21, the owner's entries on the
  image rules that read an image), as glTF-Validator's resources loader reads each image once the file is linked, after
  `BUFFER_GLB_CHUNK_TOO_BIG` and before the accessors' data: an image keeping no extension the validator keeps is read
  from its file, its data uri or its view, by `@kama/image`'s `formatOf` and `readHeader`. A file the resolver cannot
  give, `IO_ERROR`; bytes of no format, or a KTX2 where the file does not list `KHR_texture_basisu`,
  `IMAGE_UNRECOGNIZED_FORMAT`, a Warning; a header cut short, `IMAGE_UNEXPECTED_EOS`, or refused,
  `IMAGE_DATA_INVALID`; a WebP the file does not enable, `IMAGE_NON_ENABLED_MIME_TYPE`; a `mimeType` other than its
  bytes', `IMAGE_MIME_TYPE_INVALID`; a side not a power of two, `IMAGE_NPOT_DIMENSIONS`, a note; and colour other than
  sRGB or linear, non-square pixels or animation, `IMAGE_FEATURES_UNSUPPORTED`, a Warning, as `ImageInfo` reads them,
  so a JPEG's ICC profile, a PNG's cICP and an APNG count, where the validator names none of them (glTF's PR #2663, the
  validator's #21). A data uri whose media type is not its content's is `INVALID_URI` at it, as the validator names it.
- **Changed: `GLTFLoader.parse` asks its resolver for each image's file,** an image's that keeps no extension the
  validator keeps, for the rules above. A file it cannot give is `IO_ERROR`, an Error in `issues()`, and fails no load.
- **Changed: `@kama/image` `^0.1.1`,** whose `formatOf` names an image's format by its signature (its IMG-14).
- **Added: a texture's source of a type the texture does not take** (kyoten's rendering.md § Decided, 2026-12-20, the
  owner's entries on the image rules, on KTX2 and on AVIF): `TEXTURE_INVALID_IMAGE_MIME_TYPE`, an Error, last, after
  each skinned primitive's influences, as glTF-Validator holds a texture's source once the file's images are read:
  first each texture's own source not `image/jpeg` or `image/png`, then texture by texture, in the order the file gives
  them, an `EXT_texture_webp`'s source not `image/webp` where the validator loads it, and a `KHR_texture_basisu`'s not
  `image/ktx2` where the file lists it, which the validator does not read, each at the `source`. The type held is the
  one the image declares, else the one its bytes give where they are read (the rules that read an image, above).
- **Added: an image's view with a byteStride, and an image's view used otherwise** (kyoten's rendering.md § Decided,
  2026-12-20, the owner's entries on the image rules and on an image's other rules that read no image), as the file is
  linked, after the sparse accessors' and before each primitive's, as glTF-Validator links an image:
  `BUFFER_VIEW_TARGET_OVERRIDE` at an image's `bufferView` on a view used for vertex data or indices, by its `target`
  or a sparse accessor's, and at a primitive's attribute or indices on a view an image used first, then
  `IMAGE_BUFFER_VIEW_WITH_BYTESTRIDE`, an Error, at an image's `bufferView` on a view with a `byteStride`.
- **Added: an image's uri held as a buffer's** (kyoten's rendering.md § Decided, 2026-12-20, the owner's entry on an
  image's other rules that read no image): in a .glb `URI_GLB`, a note, and a data uri's `DATA_URI_GLB`, a Warning; a
  data uri that does not parse, one with no `,` among them, `INVALID_URI`; and any other uri, `INVALID_URI` or
  `NON_RELATIVE_URI`, as glTF-Validator names them, after the image's `ONE_OF_MISMATCH` and before its extensions'.
- **Added: an image's bufferView with no mimeType, and an image with both a bufferView and a uri, or neither**
  (kyoten's rendering.md § Decided, 2026-12-20, the owner's entry on an image's other rules that read no image):
  `UNSATISFIED_DEPENDENCY` at the `bufferView` and `ONE_OF_MISMATCH` at the image, each an Error, after its `mimeType`'s
  and before its extensions', as glTF-Validator names them. An image's `uri` is now read, so one that is not a string
  is refused at it.
- **Added: an image's type outside the ones the file allows** (kyoten's rendering.md § Decided, 2026-12-20, the
  owner's entries on the image rules, on KTX2 and on AVIF): `VALUE_NOT_IN_LIST`, a Warning, at an image's `mimeType`,
  as glTF-Validator names it: `image/jpeg` and `image/png`, `image/webp` where the validator loads `EXT_texture_webp`,
  and `image/ktx2` where the file lists `KHR_texture_basisu`, which the validator does not read. An image's `mimeType`
  is now read, so one that is not a string is refused at it.
- **Changed: a node whose every extension is `UNEXPECTED_EXTENSION_OBJECT` is `NODE_EMPTY`** (kyoten's rendering.md
  § Decided, 2026-12-19, the owner's entry on the three rules beside `UNDECLARED_EXTENSION`), as glTF-Validator keeps
  no extension it names so, so a node holding only those holds nothing to it.
- **Added: a material's extension that stands alone beside another** (kyoten's rendering.md § Decided, 2026-12-19, the
  owner's entry on the three rules beside `UNDECLARED_EXTENSION`): `MULTIPLE_EXTENSIONS`, a Warning, at a listed
  `KHR_materials_unlit` or `KHR_materials_pbrSpecularGlossiness` on a material with another extension, as
  glTF-Validator names it. What is inside it is still read.
- **Added: an extension glTF-Validator loads on an object it has no reader of it for** (kyoten's rendering.md § Decided,
  2026-12-19, the owner's entry on the three rules beside `UNDECLARED_EXTENSION`): `UNEXPECTED_EXTENSION_OBJECT`, an
  Error, at it, after `TYPE_MISMATCH`, where `extensionsUsed` lists one of the validator's 22 on a kind of object it
  does not apply to, `KHR_mesh_quantization` on any, or one inside another extension. Nothing inside it is read.
- **Added: an object's extension whose value is not an object** (kyoten's rendering.md § Decided, 2026-12-19, the
  owner's entry on the three rules beside `UNDECLARED_EXTENSION`): `TYPE_MISMATCH`, an Error, at it, before
  `UNDECLARED_EXTENSION`, listed or not, as glTF-Validator names it as it reads the object's `extensions`, its words
  naming the value's kind, the last value where the file gives the name twice. An extension the loader reads stays
  refused where its value is not an object, null among them.
- **Added: an object's extension `extensionsUsed` does not list** (kyoten's rendering.md § Decided, 2026-12-19, the
  owner's "Hand-read names now"): `UNDECLARED_EXTENSION`, an Error, at it, its name escaped, as glTF-Validator names it
  as it reads the object: the asset's, an accessor's and a sparse accessor's, its indices' and its values', an
  animation's, its channels', their targets' and its samplers', a buffer's, a buffer view's, a camera's and its
  projection's, an image's, a material's, its `pbrMetallicRoughness`' and its texture maps', a primitive's and its
  mesh's, a node's, a sampler's, a scene's, a skin's, a texture's and the file's own. Each of those objects'
  `extensions` is now read for its members' names, so one that is not an object, or whose JSON is broken, is refused at
  it, as a node's already was. Nothing inside an extension `extensionsUsed` does not list is read any longer, as
  neither the validator nor glTF-Transform reads one: a material extension's maps' sets, the tangent space a map needs,
  a `KHR_texture_transform`'s set, the lights, an `EXT_mesh_features` or `EXT_structural_metadata` texture's sets, and
  what it names, so an object only it names is `UNUSED_OBJECT`, and its lights and variants are not listed. Inside an
  extension the validator loads, the names within it are named too, after the extension's own members: each of its 13
  material extensions', a texture map's `KHR_texture_transform`'s, a texture's `EXT_texture_webp`'s, a channel target's
  `KHR_animation_pointer`'s, a primitive's `KHR_materials_variants`' and its mappings', a node's `KHR_lights_punctual`'s,
  `KHR_node_hoverability`'s, `_selectability`'s and `_visibility`'s, and the file's `KHR_lights_punctual`'s, each
  light's and each spot light's spot's, and its `KHR_materials_variants`' and each variant's, nothing inside
  `KHR_lights_punctual` where `loadLights()` is off. So those `extensions`, and a `KHR_materials_dispersion`,
  `_emissive_strength`, `_ior` or `_unlit`, a `KHR_node_*`, a `KHR_animation_pointer` or a variant read for them, are
  refused where they are not an object. None was named before.
- **Added: a skinned primitive's influences** (kyoten's rendering.md § Decided, 2026-12-19, the owner's entry on the
  rules of a skin and a morph target): after every accessor's data, each primitive of a mesh a node binds with a skin,
  held to the skin with the fewest joints, walked a component at a time as glTF-Validator walks them: a joint past the
  skin's last, `ACCESSOR_JOINTS_INDEX_OOB`, one its vertex names before with a weight, `ACCESSOR_JOINTS_INDEX_DUPLICATE`,
  a negative weight, `ACCESSOR_WEIGHTS_NEGATIVE`, a vertex's weights off 1, `ACCESSOR_WEIGHTS_NON_NORMALIZED`, each an
  Error, and a joint other than 0 with a weight of 0, `ACCESSOR_JOINTS_USED_ZERO_WEIGHT`, a Warning, each named once at
  its attribute, counted, with the first. A primitive whose JOINTS are FLOAT is not held, as the validator stops on it.
  None of them was named before.
- **Added: a skin's inverse bind matrices' values** (kyoten's rendering.md § Decided, 2026-12-19, the owner's entry on
  the rules of a skin and a morph target): their data is read and checked as an attribute's is, so a FLOAT NaN or
  infinite and a bound other than the data's are named in them too, and where their format is `MAT4` of `FLOAT`, a
  matrix's bottom row other than 0, 0, 0, 1, `ACCESSOR_INVALID_IBM` at the skin's `inverseBindMatrices`, for each skin
  that reads them, named once, counted, with the first, among their accessor's data issues, as glTF-Validator names it.
  None of them was named before.
- **Added: a skinned node's placing** (kyoten's rendering.md § Decided, 2026-12-19, the owner's entry on the rules of a
  skin and a morph target): once the file is linked, after a node's `NODE_EMPTY`, a node with a `skin` and a transform
  of its own, `NODE_SKINNED_MESH_LOCAL_TRANSFORMS`, an ancestor with one, `NODE_SKINNED_MESH_PARENT_TRANSFORMS`, each a
  Warning, a parent, `NODE_SKINNED_MESH_NON_ROOT`, a note, and in a scene without the root of its joints,
  `NODE_SKIN_NO_SCENE`, an Error, as glTF-Validator's source names them; its newest npm build, 2.0.0-dev.3.10, predates
  the second rule and gives the third as a Warning. None of them was named before.
- **Added: a skin's own rules** (kyoten's rendering.md § Decided, 2026-12-19, the owner's entry on the rules of a skin
  and a morph target): as it is read, after the nodes, empty `joints`, `EMPTY_ENTITY`, and a joint listed twice,
  `DUPLICATE_ELEMENTS`; and as the skins are linked, after the nodes' links and before the animations', joints with no
  common root, `SKIN_NO_COMMON_ROOT`, walked as glTF-Validator walks them; the inverse bind matrices' accessor and view
  used before for another use, `ACCESSOR_USAGE_OVERRIDE` and `BUFFER_VIEW_TARGET_OVERRIDE`, on a view with a
  `byteStride`, `SKIN_IBM_ACCESSOR_WITH_BYTESTRIDE`, of a format other than `MAT4` of `FLOAT`,
  `SKIN_IBM_INVALID_FORMAT`, and fewer than the joints, `INVALID_IBM_ACCESSOR_COUNT`; and a `skeleton` no common root,
  `SKIN_SKELETON_INVALID`. None of them was named before.
- **Added: a node's skin held to its mesh** (kyoten's rendering.md § Decided, 2026-12-19, the owner's entry on the rules
  of a skin and a morph target): a `skin` on a node with no `mesh`, `UNSATISFIED_DEPENDENCY` at it, as the node is read,
  before its matrix's note; and as the nodes are linked, after the meshes' links, a `skin` beside a mesh no primitive of
  which has a JOINTS set, `NODE_SKIN_WITH_NON_SKINNED_MESH`, an Error, and a mesh one primitive of which has one on a
  node with no `skin`, `NODE_SKINNED_MESH_WITHOUT_SKIN`, a Warning, at the node, as glTF-Validator names them. None of
  them was named before.
- **Added: a primitive's morph targets** (kyoten's rendering.md § Decided, 2026-12-19, the owner's entry on the rules of
  a skin and a morph target): as they are read, after the primitive's sets and before its extensions, an empty `targets`
  and an empty target, `EMPTY_ENTITY`, and a name a morph target cannot have, JOINTS and WEIGHTS sets among them,
  `MESH_PRIMITIVE_INVALID_ATTRIBUTE`, at it; once the primitive is read, a count of targets other than its mesh's first
  primitive's, `MESH_PRIMITIVES_UNEQUAL_TARGETS_COUNT`; and as they are linked, after the primitive's unused sets, each
  target's attributes in the file's order: its accessor's use and its view's, an attribute its primitive does not have,
  `MESH_PRIMITIVE_MORPH_TARGET_NO_BASE_ACCESSOR`, or of another count,
  `MESH_PRIMITIVE_MORPH_TARGET_INVALID_ATTRIBUTE_COUNT`, a `POSITION`'s bounds, its format by a morph target's own list,
  and its alignment and `byteStride`, each as glTF-Validator names them. A list holding an empty target is read as none,
  as the validator reads it, so an accessor only it names is now `UNUSED_OBJECT`. None of them was named before.
- **Added: a primitive's tangent space** (kyoten's rendering.md § Decided, 2026-12-19): where its material has a texture
  map that needs one, as glTF-Validator's `needsTangent`, its `normalTexture`, a `KHR_materials_clearcoat`
  `clearcoatNormalTexture` or a `KHR_materials_anisotropy` `anisotropyTexture`, and the primitive has not both a
  `NORMAL` and a `TANGENT`, `MESH_PRIMITIVE_GENERATED_TANGENT_SPACE`, a Warning, where its `normalTexture` gives one to
  generate it from, else `MESH_PRIMITIVE_NO_TANGENT_SPACE`, an Error, at the primitive's `material`, before its maps'
  sets; and a `TANGENT` no map of its material needs, or of a primitive with no material, `UNUSED_MESH_TANGENT`, a note,
  at it, before its unused sets. None of the three was named before.
- **Added: `UNSUPPORTED_EXTENSION`, a note** (kyoten's rendering.md § Decided, 2026-12-18, the owner's "Option 1, both
  lists"): `GLTFRule::UnsupportedExtension`, an Information, at `/extensionsUsed/i` for each used extension that neither
  glTF-Validator (its 22) nor glTF-Transform (its 30) reads, each time the list gives it, after its name's
  `INVALID_EXTENSION_NAME_FORMAT`, as the validator names one it does not read, and only where `checkNotes()` is on. The
  12 of the 34 that glTF-Transform alone reads, which the validator names, are not named. It was not listed before.
- **Added: the glTF loader reads `EXT_structural_metadata`'s references** (kyoten's rendering.md § Decided, 2026-12-18,
  the owner's entry on what counts as used, and 2026-12-19, on the sets its property textures read), which
  glTF-Transform reads and glTF-Validator does not. At the root, after every texture map, texture and image, each
  property table's properties' `values`, `arrayOffsets` and `stringOffsets` name buffer views, and each property
  texture's properties' `index` a texture: one the file does not have is refused as `Invalid` at that member, and a
  table property's `values` or a property's `index` left out as `Json`; each it names is used, not `UNUSED_OBJECT`. A
  property's `texCoord`, 0 where it gives none, and its `KHR_texture_transform`'s are held to the sets of each primitive
  whose `propertyTextures` names its property texture, after the primitive's feature ID textures: a set the primitive
  does not have is `MESH_PRIMITIVE_TOO_FEW_TEXCOORDS`, an Error, at the property's `texCoord`, or at the property where
  it gives none, naming the primitive, the set it reads is used, and a `texCoord` below 0 is `VALUE_NOT_IN_RANGE` after
  the lights' issues. A primitive's `propertyTextures` and `propertyAttributes` name the extension's own lists, no
  object the loader holds.
- **Added: the glTF loader reads `EXT_mesh_features`' feature ID textures** (kyoten's rendering.md § Decided,
  2026-12-18, the owner's entry on what counts as used, and 2026-12-19, on their sets), which glTF-Transform reads and
  glTF-Validator does not. Each feature ID's `texture` is read for its texture and its sets alone: a texture the file
  does not have is refused as `Invalid` at its `index`, after the primitive's `KHR_materials_variants` mappings, and the
  `featureIds` or a texture's `index` left out as `Json`; the texture it names is used, not `UNUSED_OBJECT`. Its
  `texCoord`, 0 where it gives none, and its `KHR_texture_transform`'s are held to the primitive's sets after the
  material's maps: a set the primitive does not have is `MESH_PRIMITIVE_TOO_FEW_TEXCOORDS`, an Error, at the texture's
  `texCoord`, or at the texture where it gives none, the set it reads is used, and a `texCoord` below 0 is
  `VALUE_NOT_IN_RANGE` at the end of the primitive's read. A feature ID's count, attribute and property table name no
  object the loader holds.
- **Fixed: the glTF loader lists a file's issues in glTF-Validator's order,** as its `GLTF.issues()` promised: what the
  validator finds as it reads the file, the file's own, then the accessors', buffers', views', cameras', materials',
  each primitive's own, the nodes' and the lights'; then what it finds as it links the file, the sparse accessors',
  each primitive's and the animations'; then once it is linked; then the data. The loader listed each kind's whole,
  the buffers and views before the accessors and the meshes before the materials, each primitive's own issues beside
  its links, an invalid attribute name after the sets' numbering, and what an attribute's data breaks with its links.
  Now each primitive's attribute names glTF does not define come first, as the validator reads them, and an attribute's
  data breaches come with the data, each accessor's in the order the validator checks them, at the first value each is
  found at.
- **Fixed: the glTF loader no longer checks the data of an accessor of neither a `bufferView` nor sparse values,** as
  glTF-Validator does not: such an accessor holds zeros, which named every NORMAL and TANGENT of it off unit length, a
  TANGENT's sign broken, its `min` and `max` other than its data, and, where the notes are checked, every triangle of
  its indices degenerate.
- **Added: the glTF loader holds each primitive's TEXCOORD sets to its material's texture maps** (kyoten's rendering.md
  § Decided, 2026-12-18, the owner's entry on reading texCoord now). Each texture map's `texCoord`, 0 where it gives
  none, and its `KHR_texture_transform`'s are read, the 17 maps of the material extensions' among them: a map reading a
  set the primitive does not have is `MESH_PRIMITIVE_TOO_FEW_TEXCOORDS`, an Error, at the primitive's `material`, a set
  no map of its material reads is `UNUSED_OBJECT`, a note, at its attribute, and a `texCoord` below 0 is
  `VALUE_NOT_IN_RANGE` where its material is read, each in glTF-Validator's order. A map's `scale` and `strength` and
  the transform's offset, rotation and scale wait for the step that draws texture maps.
- **Changed: the glTF loader checks every bufferView and accessor as it reads the file, whether or not anything reads
  it** (kyoten's rendering.md § Decided, 2026-12-18), as glTF-Validator and glTF-Transform check every one: a view whose
  buffer, offset, length or stride glTF forbids, and an accessor whose type, count, bufferView, run in its view or
  sparse values glTF forbids, refuse the file, each as `loadAccessor` refuses it, the views first. A file whose broken
  view or accessor nothing drawn reads, an animation's or a skin's among them, was read before.
- **Added: the glTF loader names a file's morph targets, texture maps, skins and animations** (kyoten's rendering.md §
  Decided, 2026-12-17, the owner's entry on naming them now, and 2026-12-18, on their references). `GLTF.notDrawn()`
  lists each primitive's morph targets after the primitive's own items, `MorphTargets` with how many, at
  `/meshes/m/primitives/p/targets`, FEATURES' `morph-targets`; each material's texture maps after the material's own,
  `TextureMap` with its `GLTFTextureSlot` and texture, at its own pointer, FEATURES' `normal-maps` for a normal map and
  the new `texture-maps` row for the rest; then, after the lights, each skin, `Skin`, at `/skins/i`, FEATURES'
  `skinning`, and each animation, `Animation`, at `/animations/i`, FEATURES' `clips`, once each whether or not anything
  uses it. Each is read for its references alone, a morph target's accessors, a texture map's texture, the 17 maps of
  the material extensions that name one, `KHR_materials_anisotropy`'s, `_clearcoat`'s, `_diffuse_transmission`'s,
  `_iridescence`'s, `_pbrSpecularGlossiness`', `_retroreflection`'s, `_sheen`'s, `_specular`'s, `_transmission`'s and
  `_volume`'s, among them, a primitive's `KHR_draco_mesh_compression` buffer view and its `KHR_materials_variants`
  mappings' variants and material, a node's `EXT_mesh_gpu_instancing` attributes' accessors, a buffer view's
  `EXT_meshopt_compression` buffer, a texture's image and sampler, and the image `EXT_texture_avif`, `EXT_texture_webp`
  or `KHR_texture_basisu` gives it, an image's buffer view, a node's `skin`, a skin's `joints`, `skeleton` and
  `inverseBindMatrices`, an animation channel's `sampler` and target `node`, and its samplers' `input` and `output`,
  each refused as `Invalid` at its pointer where the file does not have what it names, as every other reference is, and
  a member glTF requires of these left out is refused as `Json`. A file with a broken morph target, texture map, skin or
  animation was read before, each skipped unread.
- **Fixed: the glTF loader reads a buffer's uri as glTF's IRI, as three.js r187 does** (kyoten's rendering.md §
  Decided, 2026-12-17, the owner's entry on the uris). A name in UTF-8, as Khronos' own `Unicode❤♻Test` sample names
  its buffer, and one with a space were refused, each byte outside RFC 3986's ASCII set refused by the percent decoder
  it read a uri through; each is now asked of the resolver as it is written, its `%XX` escapes decoded. A data URI's
  scheme is read in any case, `DATA:` as `data:`, as RFC 3986 holds a scheme, and a data URI's text keeps such a byte
  too. A `%` without two hex digits after it is still refused.
- **Added: the glTF loader names the rules a file it draws breaks** (kyoten's rendering.md § Decided, 2026-12-16, the
  owner's entry on the issues). `GLTF.issues()` lists each, once, at its JSON pointer, typed (`GLTFRule`) and carrying
  glTF-Validator's own code, so an author finds it in the validator's report, or a .glb's framing at its byte,
  `offset()`: so far a .glb's framing, a chunk's length not a multiple of 4, a BIN chunk not second, an empty one, a
  chunk of a type glTF does not define and bytes past the header's length; a buffer's uri, any uri in a .glb, a data uri
  there, a data uri's media type not a buffer's or that does not parse, and a uri with a scheme, an authority, an
  absolute path, a query or a fragment, or whose scheme is not one; a BIN chunk longer than its buffer; the file's own,
  its extension lists empty, naming an extension twice or requiring one they do not use, an extension's name of another
  form, `KHR_mesh_quantization` not required, and a minor version past 2.0; the buffer view rules, a `target` glTF does
  not define, a `byteStride` past the view's length or on a view of indices; the accessor rules, a `byteOffset` without
  a `bufferView`, a `min` or `max` empty, of another count than its type's, not integers or outside an integer
  accessor's range, a matrix off 4 bytes, and a sparse accessor's views with a `byteStride`; the uses, an accessor used
  as indices and as a vertex attribute, a view used for two kinds of data, its `target` one of them, and a primitive's
  indices on a view with a `byteStride`; the data of each accessor a primitive reads, a FLOAT NaN or infinite, and a
  `min` or `max` other than the data's, with the elements past it counted; the mesh rules, an attribute name glTF does
  not define, a `POSITION` with no `min` and `max`, an accessor of a format glTF does not allow for its attribute or a
  `UNSIGNED_INT` one for an attribute of the application's, data off 4-byte alignment, a normal or a tangent off unit
  length, a tangent's w other than 1 or -1, a float `COLOR_0` outside 0 to 1, a primitive with no `POSITION`, a
  `TANGENT` with no `NORMAL`, sets not numbered from 0 with no gap, JOINTS and WEIGHTS sets that differ, accessors
  sharing a view with no `byteStride`, and a count a primitive's mode cannot draw whole; the material rules, a factor
  outside 0 to 1, an `alphaCutoff` below 0 or where `alphaMode` is not `MASK`; a node's matrix the identity, and a node
  that holds nothing; an object nothing the loader reads names, and an animation's sampler no channel names; the camera
  rules, both projections, a `yfov` of π or more and a negative `xmag` or `ymag`; and the light rules, a colour outside
  0 to 1, a negative intensity, a directional light's `range`, a `spot` on a light that is not one and a spot light
  without one. A kind `loadCameras()` or `loadLights()` turned off is not listed. `parse` prints each after what it does
  not draw, `@kama/graphics: glTF: <pointer>, <what> (glTF-Validator: <code>, <severity>)`, under the same
  `printNotices()`. Each issue has its severity, `GLTFSeverity`, the validator's: an Error, a Warning, or a note,
  Information or a Hint (kyoten's rendering.md § Decided, 2026-12-17); the notes are checked and listed only when
  `GLTFLoader.checkNotes()` asks for them, false by default, among them a directional light's `range`, a `spot` on a
  light that is not one, a view of vertex data or indices without a `target`, a node's matrix the identity, a node that
  holds nothing, an object or an animation's sampler nothing names, and a `TRIANGLES` primitive's degenerate triangles,
  counted; and no issue fails a load.
- **Added: the glTF loader names what a file holds that the library does not draw yet** (kyoten's rendering.md §
  Decided, 2026-12-14, the owner's entry on what the loader cannot draw yet). `GLTF.notDrawn()` lists each orthographic
  camera, point and spot light, `POINTS`, `LINES`, `LINE_LOOP` and `LINE_STRIP` primitive, and `MASK` and `BLEND`
  material, once each, typed (`GLTFUndrawn`, its numbers read as the file gives them), with its JSON pointer and the
  FEATURES row that will draw it, and `parse` prints each as a line to stderr,
  `@kama/graphics: glTF: <pointer>, <what>, is read but not drawn yet (FEATURES: <row>)`, as three.js's `GLTFLoader`
  warns of what it skips. `GLTFLoader.printNotices()`, on by default, turns the printing off for a program that reads
  the list itself. A material's `alphaCutoff` past float32's range is refused, as its factors are.
- **Changed: the library's stderr lines are written in one place,** an internal module, where the renderer and the
  scene each had a copy. The lines are as they were.
- **Added: a glTF file's cameras and `KHR_lights_punctual` lights are placed in its scenes** (kyoten's rendering.md §
  Decided, 2026-12-16, the owner's entry on cameras and lights), built as three.js r187 builds them: a node of one
  object is that object, and of a mesh, a camera and a light a `Group` of them in that order. A perspective camera is a
  `PerspectiveCamera` of glTF's numbers, seeing to infinity where the file gives no `zfar` and following its target
  where it gives no `aspectRatio`; a directional light is a `DirectionalLight` along its own -Z, of the file's linear
  colour and intensity. An orthographic camera and a point or spot light are a `Group` standing in until the renderer
  draws them. Each is named as three.js names it, `light_` and its index for a light the file does not name, and one two
  nodes use is a copy at each, named `_instance_` and its use. `GLTF.cameras()` and `directionalLights()` list them, one
  for each node that uses one, as glTFast's `SceneInstance` and Filament's `FilamentAsset` do, and
  `cameraIndexOf(object:)` and `lightIndexOf(object:)` say which of the file's each object was built from.
  `GLTFLoader.loadCameras()` and `loadLights()`, on by default, skip them for a model placed as a prop, as Bevy's
  `load_cameras` and `load_lights`. A camera or a light is refused only where it cannot be drawn as the file means it,
  with its switch off too; the rest is read as three.js reads it.
- **Added: a glTF node's mesh is drawn in its scene** (kyoten's rendering.md § Decided, 2026-12-16, the owner's entry
  on reaching what the loader built), built as three.js r187 builds it: a node with a mesh is its mesh's object, a
  `Mesh` for one primitive and an unnamed `Group` of them for several, each drawing its primitive's geometry and
  material, its children under it. A point or line primitive is a `Group` standing in for three.js's `Points` or
  `Line`, drawn when the renderer draws them. A mesh more than one node uses is a copy at each, named `_instance_` and
  its use; a mesh's objects are named by the mesh, or `mesh_` and its index, once every scene's and node's name is
  taken, and a node the file names keeps its name. `GLTF.meshIndexOf(object:)` and `primitiveIndexOf(object:)` say
  which mesh and primitive a scene's object was built from, as three.js's `parser.associations` do, and
  `nodeIndexOf(object:)` and both take a read-only handle.
- **Added: the glTF loader reads each mesh's primitives and each material** (kyoten's rendering.md § Decided,
  2026-12-16, the owner's two entries on GFX-2's meshes), reached at the file's index as Bevy's `Gltf` and Godot's
  `GLTFState` give them: `GLTF.materials()`, each a `MeshStandardMaterial` of glTF's factors, linear;
  `GLTF.defaultMaterial()`, glTF's default, for a primitive naming none; and `GLTF.meshes()`, each a `GLTFMesh` of its
  name and its `GLTFPrimitive`s, each primitive's `geometry()` of its accessors under three.js r187's names, a strip or
  a fan made triangles, its `material()`, `vertexColors` on where it has `COLOR_0`, and its `mode()`. Primitives of
  the same accessors, index and mode share a geometry, and every primitive naming a material draws that one object.
  A mesh is refused only where it cannot be drawn as the file means it: a reference to what the file does not have,
  attributes of different counts, an index that is not one unsigned integer an item, holds primitive restart's value
  or is past the last vertex, and a mode glTF does not have; and a material where a factor has the wrong count of
  numbers or is past float32's range, or its `alphaMode` is not glTF's. The rest is read as three.js reads it. A point
  or line primitive is not yet drawn, nor a material's alpha. `Color.fromLinear(r:, g:, b:)` takes numbers already
  linear.
- **Added: a module a browser would refuse for its nesting is refused by the compile** (kyoten's rendering.md §
  Decided, 2026-12-16, part 5), where it reached the GPU and failed there, in Chrome or in Safari alone. Each module
  the compiler writes is counted as Chrome's parser (Tint) and Safari's (WebKit) count it, and its first line past 128
  levels either way is a problem in `problems()`, naming the line, both counts and its first 48 characters, and the
  material draws nothing. Only a program's own name can nest that deep, since a node the compiler writes is a `let`
  past 32 levels; no module the tests wrote before is refused.
- **Fixed: a deep graph's WGSL is parsed by every browser** (kyoten's rendering.md § Decided, 2026-12-16, part 4),
  where a node read once was always written inside the one reading it, so a graph read once all the way down nested
  its WGSL as deep as it was, and Chrome refused a statement past 127 levels, Safari past 128 and Firefox past about 200.
  A node read once is now a `let` once its WGSL would nest past 32 levels, as WebKit's parser counts them, a call two
  levels and a parenthesis, an index or a unary operator one, ThreeNative's rule and number. A graph nesting 32 levels
  or less is written as it was.
- **Fixed: a graph of any depth compiles** (kyoten's rendering.md § Decided, 2026-12-16, part 3), where each of the
  compiler's walks went a level of the program's stack for each nested node, so a graph past about 620 levels ended a
  debug web build's run, and natively 8,192 to 16,384 a debug build's. Each walk keeps the nodes still to do on a list
  of its own: counting a scope's uses, taking a node's shape, asking whether a node reads a light, takes a derivative
  or samples a texture, and writing the WGSL. The WGSL is byte for byte what it was.
- **Fixed: a compile's time grows with its graph's size, not its square** (kyoten's rendering.md § Decided, 2026-12-16,
  part 2), where the compiler looked through all it had met for each node it met, and copied all it had written for
  each let and each function it wrote: a graph of 8,000 parts took 1.7 to 4.3 seconds natively in debug, and now 25 to
  50 milliseconds. What it has met, a node or a function by its identity, a shape or a name by its text, it finds in a
  hash map, and its lets and functions are written into one text that grows in place. The WGSL is byte for byte what
  it was.
- **Fixed: a graph of any depth is freed** (kyoten's rendering.md § Decided, 2026-12-16, part 1), where letting a node
  go freed its arguments by recursion, so a chain past about 3,250 nodes ended a debug web build's run when it was let
  go, and past 7,800 a release one's ("Maximum call stack size exceeded"). A node lets go of what it holds from a
  to-do list: before a handle is let go, what its node holds is taken out of it, a `Weak` saying after whether the node
  went, and what one still held elsewhere holds is put back. kama's `Shared` cannot say whether a handle is the last, as
  Rust's `Rc::into_inner` does (kyoten's KY-88). The tests' web build grows its memory, as the cube's and every game's
  on kyoten do, so its cases can hold a graph past 16 MB.
- **Fixed: a program's own node made with `Expr.make`, of a kind that takes arguments, is refused in words** (kyoten's
  rendering.md § Decided, the entry of 2026-12-14 on the compiler's walk, which found it), where the compile panicked
  with an index out of bounds since 0.1.0: an operator, a member, a varying, a derivative, a normal turned to the face
  drawn, a surface's normal and a sum over the lights each take arguments only the library's functions give, and a call
  of a shader function made so names none. A sample with no coordinate was refused already.
- **Changed: `renderViews(views:)` and `compileViews(views:)` take the views by `ref`** (2026-12-14, kama 0.9.1126 and
  0.9.1165), where they took `const ref`, so the package compiles on kama 0.9.1156 and later, whose KR-531 makes `const`
  deep through a copied `Shared`. Write `renderer.renderViews(views: ref views)`. `renderViews` writes each view's
  `drawn()`, which `const ref` hid behind the handle, so it keeps `ref`. `compileViews` only reads the views but keeps
  a handle to each one's scene, which a `const` place cannot give: a stopgap until kama's KR-532 gives a read-only
  handle that can be kept, when it takes `const ref` again. `getObjectByName` and `isAncestorOf` answer as before.
- `Renderer::layout(view:, width:, height:)`: what a render of a view into a target that size would say it drew, its
  `drawn()`, with nothing drawn, no renderer and no GPU, bit for bit, for a program with no frame to show that still
  turns a pointer through its views (kyoten's rendering.md § Decided, 2026-12-12). A render's own `drawn()` is made by
  the same function, so every golden draws as before.
- GFX-2's first part, the glTF loader core, so far (kyoten's rendering.md § Decided, 2026-12-13):
  - `BufferGeometry` from a program's own attributes, as three.js's: `make()`, `setAttribute`, `getAttribute`,
    `hasAttribute`, `deleteAttribute`, `attributeNames`, `setIndex`, `clearIndex`, `addGroup`, `clearGroups`,
    `computeVertexNormals` and `toNonIndexed`, every change moving `version()`. 0.1.0's readers are kept.
  - `BufferAttribute`, keeping the type its array came in: an `AttributeArray` of int8, uint8, int16, uint16, uint32 or
    float32, made by `ofInt8` to `ofFloat32`, with its `normalized` flag, an item 1 to 16 values, read by
    `getComponent` and `getX` to `getW` as three.js's. `setIndex` takes uint8, uint16 or uint32 and gives a `Result`,
    `GeometryError::NotAnIndex` otherwise.
  - `graphics::loaders`: `GLTFLoader.parse(bytes:, resolver:)`, a `.gltf`'s JSON or a `.glb`, its buffers from the BIN
    chunk, a data URI or the program's `Resolver`, and `GLTFParser.loadAccessor(accessorIndex:)`, an accessor as a typed
    `BufferAttribute`, strided, padded, zero-filled or sparse; every value glTF forbids refused as a `GLTFError` at its
    JSON pointer.
  - `GLTF.scene()`, `scenes()` and `nodeIndexOf(object:)`: the file's scenes as `Group`s of its nodes, each node a
    `Group` placed, named and associated as three.js's `GLTFLoader` does it, its rotation made unit; and the hierarchy
    and transforms held to glTF's rules as glTF-Validator holds them, without recursion.
  - A material's `Side`, three.js's `side`: `side()`/`sideMut()` on `MeshBasicMaterial` and `MeshStandardMaterial`,
    `Side::Front` by default, `Back` or `Double`, culled as three.js r187's WebGPU backend culls, the normal negated on
    a back face as its `negateOnBackSide`, and the node `faceDirection()`. **Breaking:** the `Material` contract gains
    `state()`, a `MaterialState` holding the side and, later, each of three.js's other render states with its default,
    so a program's own material answers `MaterialState.defaults()` for what it drew before, and no later state breaks it
    again.
  - Vertex colours, three.js's `vertexColors` (kyoten's rendering.md § Decided, 2026-12-14): `MaterialState.vertexColors`,
    off by default, and `vertexColors()`/`vertexColorsMut()` on `MeshBasicMaterial` and `MeshStandardMaterial`, which
    multiply their colour by the geometry's `color`, three or four values a vertex in any attribute type, where it has
    one; and the node `vertexColor()`, white over a geometry with none.
  - Flat shading, three.js's `flatShading` (kyoten's rendering.md § Decided, 2026-12-14): `MaterialState.flatShading`,
    off by default, and `flatShading()`/`flatShadingMut()` on `MeshStandardMaterial`, each face lit by its own normal,
    worked out while the mesh is drawn; a geometry with no normals is shaded so whatever the flag says, glTF's implicit
    flat normals, where a lit material read (0, 1, 0) and the renderer reported it. The nodes `normalFlat()`,
    `cross(a:, b:)`, `dFdx(v:)` and `dFdy(v:)`, and `NodeBuilder.drawing(settings:, state:, layout:)` and
    `isFlatShading()`.
  - Strips and fans drawn as triangles: `toTrianglesDrawMode(geometry:, drawMode:)` and `TrianglesDrawMode`, as
    three.js r187's `BufferGeometryUtils.toTrianglesDrawMode`, rewriting the index in place, an index keeping the type
    it came in; and `BufferGeometry.getIndex()`, three.js's.
  - A material is compiled for each vertex layout it draws: `BufferGeometry.vertexLayout()`, a `VertexLayout`, says
    whether a geometry has a `normal` and a `color` the renderer can bind, `NodeBuilder.hasGeometryAttribute(name:)`
    answers for the geometry compiled for, and `reads()` and `warnings()` say what the vertex stage takes and what was
    written as a constant. A geometry with no normal binds none, where it bound zeros: `normalLocal()` reads (0, 1, 0)
    there, as three.js r187's, reported once as `GraphicsErrorKind::Material`. **A material's WGSL changes** where it
    reads no normal: its vertex stage no longer takes one.
- **Breaking, so the next version is 0.2.0** (the owner's "0.2.0 now"): a `DirectionalLight` is aimed by a `LightAim` (kyoten's rendering.md § Decided, 2026-12-13, the owner's
  "yes, one DirectionalLight with the typed LightAim enum"): `aim()`/`aimMut()` replace `target()`/`targetMut()`.
  `LightAim::AtPoint(target:)` is the target as it was, the default at the origin; `LightAim::AlongNegZ` shines along
  the light's own -Z, as glTF's lights and Unity's, Godot's and Bevy's point, and the glTF loader aims a light it reads
  so. A light along its own -Z scaled to 0 along it lights nothing and is reported as `GraphicsErrorKind::Light`, as a
  light at its own target is. A program that wrote `light.targetMut() = p` writes
  `light.aimMut() = LightAim::AtPoint(target: p)`.
- Fixed: two `lit()` sums handed to the fragment stage by `varying()` shared one varying when their terms differed,
  so the second drew the first; a light sum's shape now carries its term.
- Fixed: a compile's time doubled with each level of a graph whose nodes are each read twice by the next, so one 32
  operations deep did not compile in 20 seconds, where the graph was handed on by `varying()`, went through a shader
  function called in the vertex stage, was part of a lighting model's term that depends on a light, or was a shader
  function reading in its body a call it is also handed. Each node is now looked into once, and each shader function
  written once.
- The compiler takes less of the stack to write a graph: 384 bytes a nested node in a debug web build, where it took
  about 4.4 KB, so a graph nested 256 operations deep compiles on the web's 256 KiB stack. A material of the tests'
  own, 40 to 52 values summed, about 50 levels deep, overflowed it in a debug web build once flat shading was in, which
  no version had; the library's own materials go 15 levels deep at most.
- Every node has three.js's `name()`/`nameMut()`, `""` until a program names it, and `getObjectByName(name:)`, the first
  node below it so named, its children depth-first (kyoten's rendering.md § Decided, 2026-12-13). three.js's also checks
  the node itself first, which joins when kama's KR-395 lets a node hand back the `Shared` that holds it.

## [0.1.0] — 2026-12-12

The first version, which needs kama 0.9.1126 or later, `@kama/gpu` 0.1.0 and `@kama/window` 0.1.0. What it is is
[SPEC.md](SPEC.md); each entry below is a piece as it landed, oldest first, with its date and the kama it was built on,
and names of its day.

- Seeded with `kama seed` on kama 0.9.831 (2026-11-03).
- The tests program and its gate, `tools/test.sh`, natively debug and release and in every headless browser present,
  with the golden harness: each leg names its software GPU (`--golden warp`, `--golden swiftshader`), every frame is held
  to `tests/goldens/<test>/<gpu>.png` byte for byte, a frame that differs is printed as a `golden-png` line, and
  `tools/update-goldens.sh` writes those on purpose. kama 0.9.949 or later.
- `Renderer.withDevice(device:, queue:)`, with its clear colour and alpha (`clearColor()`, `clearColorMut()`,
  `clearAlpha()`, `clearAlphaMut()`), `clear(target:)` and `readRenderTargetPixels(target:)`, a `PixelRead` polled until
  it hands back an `@kama/image` `Image`; `RenderTarget.make(width:, height:)`, 8-bit sRGB, a shared handle; and `Color`,
  written in sRGB (`make`, `fromHex`, `hex()`) and held linear. Depends on `@kama/gpu`, `@kama/window` and `@kama/image`
  by path.
- GFX-1's part 2: the scene graph on the flat core, and unlit boxes drawn with reversed depth.
  - `Scene`, `Group`, `Mesh` and `PerspectiveCamera`, typed kinds behind the `Object3D` contract, each embedding a
    `NodePart`: `position`, `rotation` (an `Euler`), `quaternion` and `scale` as property pairs, `rotateX/Y/Z`,
    `rotateOnAxis`, `rotateOnWorldAxis`, `lookAt`, `add`, `remove`, `childCount`, `child` and `matrixWorld`. Change marks
    make an unchanged scene cost nothing to walk.
  - `Euler` and `EulerOrder`, with `make(xRad:, yRad:, zRad:, order:)`, `fromDegrees`, `fromQuaternion`, `reordered` and
    `quaternion()`; a node's Euler read after a quaternion write is the one nearest its last.
  - `Geometry`, `BufferGeometry`, `GeometryGroup` and `BoxGeometry` (`make`, `withSegments`), as three.js's.
  - `Material` and `MeshBasicMaterial` (`color()`/`colorMut()`, white), its WGSL by hand until part 3.
  - `PerspectiveCamera.make(fovRad:, aspect:, near:, far:)` and `withInfiniteFar`, its `projectionMatrix()` reversed,
    and the target it draws into (`target()`/`targetMut()`).
  - `Renderer.render(scene:, camera:)` and `info()` (`RenderInfo`: calls, triangles, objects, matrices).
  - **Changed:** `RenderTarget` is a `Shared<RenderTarget>` made with `new`, as every shared object is, so `clear` and
    `readRenderTargetPixels` take one; it gains a 32-bit float depth texture on each device that draws into it.
- GFX-1's part 2, question 4: a misuse the types cannot refuse is refused and reported, never ending the program.
  - `Renderer.render` with a camera naming no target, on a renderer with no window, draws nothing and records a
    `GraphicsErrorReport` of kind `GraphicsErrorKind::NoTarget`; `renderer.takeErrors()` hands back a `RendererErrors`
    (`reports()`, `dropped()`, `isEmpty()`), the oldest 64 kept and the rest counted.
  - Each misuse is printed to stderr as `@kama/graphics: …` unless `printErrorsMut()` turns `printErrors()` off.
  - **Changed:** `add(object:)` returns `bool`. A node added under itself or one of its own children is refused,
    changes nothing, is printed and says `false`, where it ended the program.
  - `isAncestorOf(object:)` on every node, so a program can ask before it adds.
- The gate runs every browser under `kama run`, the pinned Chrome for Testing among them, started as
  `tools/browsers.mjs` says, so its DevTools driver, `tools/webtest.mjs`, is retired. The gate needs kama 0.9.956
  (`--chromium-arg`) or later.
- The tests program states its pace, `run(app:, pace: Pace::EveryRefresh)`, as kama 0.9.958's `std::app` asks
  (KR-281 4g), ticking as it did; its manifest needs kama 0.9.958 or later. Green on kama 0.9.960 at the same
  counts (2026-11-15), which also fixes kyoten's KY-59, an operator releasing a node passed to it by value
  twice, which part 3's typed nodes need.
- GFX-1's part 3, its first part: typed nodes compiled to WGSL.
  - Typed nodes: `FloatNode`, `Vec3Node`, `Vec4Node` and `Mat4Node` behind the public `Node<T is This>` contract
    (`expr()`, `wgslType()`, `over(e:)`), and `Expr`.
  - Operators by operand type, a number on either side, and parts (`x()`, `y()`, `z()`, `xyz()`, `w()`).
  - `constant`, `vec3` and `vec4`.
  - WGSL's built-ins: `dot`, `normalize`, `max`, `min`, `saturate`, `sqrt`, `exp2`, `pow` and `mix`.
  - `varying`.
  - `positionLocal`, `modelWorldMatrix` and `cameraViewProjectionMatrix`.
  - Typed functions: `ShaderFunction`, `param(function:, name:, value:)` and `called(function:, body:)`.
  - `NodeBuilder` compiles a material:
    - group 0, the settings block and the typed functions, each once with its callees first;
    - lets for nodes used twice, the varyings and the two entry points;
    - its refusals in `problems()`.
  - `MaterialSettings` declares a material's settings with their values, laid out by WGSL's uniform rules.
  - `wgslNumber` writes a float32 so that a WGSL compiler reads it back exactly, through a float64 as well.
  - **Changed:** `Material` is `settings(into:)`, `shade(builder:)`, `version()` and `gpuMut()`. `shaderSource()` and
    `settingBytes()` are gone.
  - A renderer compiles a material once. A material whose compile is refused draws nothing, and is reported once as
    `GraphicsErrorKind::Material`, which joins the enum.
  - `MeshBasicMaterial` is built from nodes behind the same API, its frames the same bytes.
  - A material's settings (group 1) are visible to the vertex stage too, so a material's vertex stage may read them.
- GFX-1's part 3, its second part, step 1: normals in world space.
  - Each mesh's record carries its normal matrix, the inverse transpose of its world matrix's 3x3, made when it moves. A
    record is 112 bytes.
  - A geometry's normals reach the vertex stage at location 1.
  - `Mat3Node`, `normalLocal`, `modelNormalMatrix`, `normalWorld` and `positionWorld`.
  - Two reads of a value written alike share one varying.
  - **Changed:** `modelWorldMatrix()` reads `objects[object].world`.
- **Fixed:** a mirrored mesh (a world matrix with a negative determinant) drew inside out. Its winding is flipped, as
  three.js r187's is, so a camera inside a mirrored box sees the backdrop.
- GFX-1's part 3, its second part, step 2: `MeshStandardMaterial`'s values and its first slot.
  - `MeshStandardMaterial`, with three.js r187's defaults: `color()`/`colorMut()`, `roughness()`/`roughnessMut()`,
    `metalness()`/`metalnessMut()`, `emissive()`/`emissiveMut()` and `emissiveIntensity()`/`emissiveIntensityMut()`,
    its settings 48 bytes. With no light it draws its emissive alone, as three.js's does.
  - `emissiveNode()`/`emissiveNodeMut()`, a program's own node in place of emissive × emissiveIntensity.
  - **Changed:** `Material` gains `graphVersion()`, which moves when a material's nodes change. A renderer compiles a
    material again before its next draw once that has moved, so a material that implements `Material` answers it, 0
    when its nodes never change.
- GFX-1's part 3, its third part, step 1: the texture-sample node and three.js r187's DFG table.
  - `dfgTable()`, r187's 16 x 16 table of half floats, which a renderer writes once into an RG16Float texture, read
    through a linear sampler that clamps, and binds in group 0 beside the frame and the records. THIRD-PARTY-NOTICES.md
    carries three.js's MIT notice for it.
  - `dfg(roughness:, dotNV:)`, r187's `DFGLUT`, sampling the table in the fragment stage.
  - `Vec2Node`, `vec2(x:, y:)` and a vec4's `xy()`.
  - The compiler declares the table only to a material that reads it, and refuses a sample in the vertex stage, a
    texture the renderer does not bind, and a function named as the table, its sampler or their WGSL types.
  - Depends on `@kama/gpu`'s `queue.writeTexture`, its AGENTS.gpu.md item 14.
- GFX-1's part 3, its third part, step 2: the lights as scene nodes, reaching a shader as data, and the lighting model
  that reads them.
  - `DirectionalLight` and `AmbientLight`, scene nodes behind `Object3D`, with three.js r187's defaults: `color()`,
    `intensity()`, and on the sun `target()`, a point in world space; each `Mut` marks the light changed.
  - Each light in a scene holds a slot in the scene's lights table. The directional lights reach group 0 as a storage
    buffer of any length (binding 4), and the frame block grows to 80 bytes with the ambient lights' sum and the
    directional lights' count. Adding, removing, moving, aiming, recolouring or dimming a light compiles nothing.
  - `LightingModel`, a public contract (`direct(lightDirection:, lightColor:)` and `indirect(irradiance:)`, each a
    `ReflectedLight`), and `lit(model:)`, the light leaving the surface.
  - The compiler writes a stage's light sums in one loop over the scene's directional lights, in either stage, with
    what depends on no light written once before it, and refuses a light's value read outside the loop, `lit()` inside
    `direct()`, and the lights read inside a shader function.
  - `GraphicsErrorKind::Light`: a directional light at its own target lights nothing, and is reported once a change.
  - **Changed:** `ExprKind` gains `Light` and `LightSum`, so a program's exhaustive `match` on it needs two arms.
- GFX-1's part 3, its third part, step 3: `MeshStandardMaterial` lit by three.js r187's physical model.
  - `cameraPosition()`, the camera's position in world space, which the frame block carries at 80; the block is 96 bytes.
  - r187's BSDFs as typed functions under its names: `brdfLambert`, `fSchlick`, `vGgxSmithCorrelated`, `dGgx` and
    `brdfGgx`, and `getRoughness` (at least 0.045, at most 1).
  - `PhysicalLightingModel.make(diffuseColor:, roughness:, metalness:, normal:)`, a `LightingModel`: r187's direct
    light, Lambert's diffuse less the Fresnel and GGX's specular with the multiple-scattering compensation, and its
    ambient indirect diffuse, read from the DFG table.
  - `MeshStandardMaterial` lit by it, plus its emissive, and its slots `colorNode`, `roughnessNode` and
    `metalnessNode`, each moving `graphVersion()`.
  - `Vec3Node` takes a float added or taken, and a number less a vec3.
- GFX-1's part 3, its third part, step 4, which builds part 3: the lit goldens, `light-directional`, `light-ambient` and
  `material-standard`, each held byte for byte on WARP and SwiftShader, with every face they show held to r187's
  formulas on every leg. The library's API is unchanged.
- GFX-1's part 4, step 1: the depth prepass. Every mesh is drawn into depth first by its material's depth-only pipeline,
  then shaded where its depth equals the prepass's, so each texel is shaded once; the clip position is `@invariant`.
  **Changed:** `info()`'s `calls` and `triangles` count both passes' draws, as three.js counts a shadow pass's.
- GFX-1's part 4, step 2: the HDR frame. The scene is drawn in linear HDR into a 16-bit float texture, every material's
  output kept at 0 or above and scaled by the camera's exposure, and an 8-bit target is written from it by an output
  pass. `RenderTarget.withFormat(width:, height:, format:)` and `TargetFormat`; a `Rgba16Float` target holds the linear
  scene and reads back as an `Rgba16Float` image. `PerspectiveCamera`'s `exposure()`/`exposureMut()` in EV100, its
  `toneMapping()`/`toneMappingMut()` (`ToneMapping::None` so far), and `ev100For`, `ev100Sunlight`, `ev100Overcast`,
  `ev100Indoor` and `ev100Blender`. **Changed:** the frame block's last field is the exposure, and `shaded` is a name the
  compiler writes.
- GFX-1's part 4, step 3: tone mapping. `ToneMapping::BlenderAgX`, the default, Blender 5.3's AgX as Blender shows it,
  through a 57³ table a renderer makes from the formulas that made Blender's (`blenderAgxTable()`) and reads
  tetrahedrally; `ToneMapping::AgX`, three.js r187's. **Changed:** a camera's tone mapping is Blender's AgX by default, so
  an 8-bit target shows the scene tone mapped. THIRD-PARTY-NOTICES credits EaryChow's and Troy Sobotka's AgX, whose
  generator states no licence (one has been asked for), and carries colour-science's BSD licence.
- r187's tone-mapping golden, `tone-mapping-agx`, on WARP and SwiftShader. Natively on Windows the gate and
  `tools/update-goldens.sh` put `@kama/gpu`'s `dxcompiler.dll` on the PATH (its `tools/fetch-dxc.sh`), so Direct3D 12
  compiles with DXC, as Firefox does, and WARP draws the same bytes on both its legs; they need it there.
- GFX-1's part 4, step 4: 4x MSAA, on by default. A render draws every mesh at 4 samples a texel, and the GPU resolves
  them into the scene's 16-bit float texture, averaging the linear scene, before the output pass tone maps it. **Changed:**
  an edge's texels are its coverage, so every golden with an edge was written again.
- GFX-1's part 4, step 5: the anti-aliasing method, set on the renderer. `Antialiasing` (`@nonExhaustive`):
  `Msaa4ToneMapped`, the default, 4x MSAA resolved by a pass of the renderer's own that weighs each sample by 1/(1 + its
  brightest channel), averages and undoes the weight, so a highlight's edge keeps its coverage after tone mapping;
  `Msaa4`, the GPU's resolve; and `None`, one sample a texel. `antialiasing()` and `antialiasingMut()`; a change
  takes effect at the next render. The goldens `anti-aliasing-msaa4-tone-mapped`, `anti-aliasing-msaa4` and
  `anti-aliasing-none`. **Changed:** a renderer's edges are the tone-mapped resolve's by default; set `Msaa4` for step
  4's.
- GFX-1's part 5, step 1: pipelines compiled off the frame, by `@kama/gpu`'s `createRenderPipelineAsync`.
  `WhileCompiling` (`@nonExhaustive`): `General`, the default, which skips a draw until its material has a general form
  (step 2); `Skip`; and `Wait`, compiling during the render. `whileCompiling()` and `whileCompilingMut()`.
  `compile(scene:, camera:)`, a `CompileRequest` polled to `CompileStatus`. `RenderInfo`'s `misses`, `skipped` and
  `waited`. `GraphicsErrorKind::Pipeline`. **Changed:** a new scene's first render draws nothing until its pipelines
  answer; poll `compile` first, or set `Wait` for step 4's behaviour. A material whose pipeline the device refuses is
  skipped alone, reported as `Material`, where its frame drew nothing before.
- GFX-1's part 5, step 2: a material's general form, so `WhileCompiling::General` draws a mesh whose own pipelines are
  compiling with the same pixels. `NodeBuilder.generalWgsl()`, written in the same pass as `wgsl()`: one more varying,
  flat, whether the object is mirrored, from its world matrix's determinant; `fs` discarding a face that faces away after
  its shading; and `fsCull`, the depth prepass's. Its pipelines cull nothing, so one draws mirrored meshes and others. A
  miss asks for it, and so does `compile(scene:, camera:)` under `General`. `RenderInfo.general`, each such draw also a
  miss. A general form the device refuses, as it does a material passing 15 or 16 values, since the general form
  takes two more, is reported once as `Material` once the material's own pipeline is made. **Changed:** `RenderInfo.of` takes `general:`; `facing` and
  `fsCull` are names the compiler writes, and a shader function named `determinant` is refused.
  **Fixed:** natively a render could draw with a pipeline it had asked for itself, where `@kama/gpu`'s threads answered
  before a later draw sharing it; every request is now polled once, at the start of a render, a compile and
  `takeErrors()`, and never during a render's draws.
- GFX-1's part 5, step 3: `WhileCompiling::StandIn` and a mesh's own way. Under `StandIn` a draw whose own pipelines
  compile is drawn with the renderer's stand-in, `standIn()` and `standInMut()`, a `Shared<Material>`: the library's
  lit grey, a `MeshStandardMaterial` of #808080, unless the program names its own. It is drawn by its general form, so
  one pair of pipelines serves every mesh; a miss asks for it, and so does `compile(scene:, camera:)` where any mesh's
  way is `StandIn`. `mesh.whileCompiling()` and `whileCompilingMut()`, an `Optional<WhileCompiling>`, `None` the
  renderer's, name a mesh's own way, in `render` and `compile` alike; the frame's own passes keep the renderer's.
  `RenderInfo.standIn`, each such draw also a miss. A stand-in the compiler or the device refuses is reported once,
  and its draws are skipped. **Changed:** `WhileCompiling` is `General`, `StandIn`, `Skip`, `Wait`; `RenderInfo.of`
  takes `standIn:`.
- **Fixed:** a mesh whose material the device refuses is one report, as the SPEC says, however its two pipelines
  answer. Natively each answers on `@kama/gpu`'s threads on its own, and where the depth-only one was found a poll
  before the shaded one, both were reported, the first in the depth-only pipeline's words; a program reading
  `takeErrors()` saw the material twice. The first found is reported and its twin never, for a general form's two as
  well.
- GFX-1's part 5, step 4: a renderer's quality, every technique set at once, and so part 5. `Quality`, a `type value`
  with one field per technique, today `antialiasing`, compared by `==` and `!=`; `Quality.of(antialiasing:)`, one built
  from nothing; `Quality.make(preset:)`, the library's four, `QualityPreset::Low`, `Medium`, `High` and `Ultra`, `Low`
  taking `Msaa4` and the rest `Msaa4ToneMapped`. `renderer.applyQuality(quality:)` writes every technique and hands
  back the quality in effect; `renderer.quality()` reads it at any time, a technique set directly included;
  `renderer.supportsAntialiasing(method:)`, true for every method, each core WebGPU. The step-down where a device lacks
  a method comes with the first method a device may lack, 8x MSAA natively (GFX-19).
- GFX-1's part 6, step 1: the renderer in a window. `Renderer.make(window:, options:)` draws into an `@kama/window`
  `Window` and requests its own GPU as `RendererOptions` say (`power`, `forceFallbackAdapter`, `device`); each render
  polls the request, and until the device answers draws nothing and reports nothing. A camera naming no target draws
  into the window: its surface configured at the window's `framebufferSize()`, and again when that or the present mode
  changes or the surface is out of date or lost, and the frame drawn as a target is and presented. `presentMode()` and
  `presentModeMut()`, `Fifo` by default, and `supportsPresentMode(mode:)`; a mode the surface does not offer is reported
  once and `Fifo` taken. `readWindowPixels()`, a `PixelRead` of the next frame drawn into the window, by Bevy's way: the
  frame drawn into a texture of its own, copied out and drawn onto the window. A compile asked before the GPU is asked
  by the render that finds it. `GraphicsErrorKind::Device` and `Window`. **Changed:** `PerspectiveCamera.make(fovRad:,
  near:, far:)` and `withInfiniteFar(fovRad:, near:)` take no aspect: `aspect()` and `aspectMut()` are an
  `Optional<float32>`, `None` by default, when a render hands the camera what it draws into's.
- GFX-1's part 6, step 2: `examples/cube`, a lit cube spun in a window, natively and in a browser from one source;
  `--frames N` reads its last frame back from the window, and `--golden <gpu>` holds it to
  `examples/cube/goldens/<gpu>.png` on that software GPU. `renderer.adapterInfo()`, an `Optional<AdapterInfo>` of the
  GPU the renderer draws with, `None` until its GPU has answered, read from `@kama/gpu`'s `Device.adapterInfo()`, so it
  needs `@kama/gpu` at `7ff6ea6` or later. The gate builds and runs the example on every leg, debug and release, and
  `tools/update-goldens.sh` writes its goldens too.
- GFX-1's part 6, step 3: `examples/cube --flip-against <gpu>`: the cube on a player's GPU held to that software GPU's golden by NVIDIA's FLIP,
  from `@kama/imagediff`, on its mean and its share of pixels above an error of 0.1, its limits measured; the gate holds
  the GPU natively against WARP's golden and Edge, at a scale of 1.5, against SwiftShader's. The tests' and the cube's
  golden comparisons are `@kama/imagediff`'s exact one.
- GFX-1's part 6, step 4, its first part: `examples/cube`'s web code as a player gets it, held by a ratchet.
  `--define CUBE_PLAYER` builds the cube with its harness left out (the goldens, PNG and FLIP), and the gate measures
  that build's wasm plus JS at brotli quality 11 (`tools/web-size.mjs`), failing when it is above
  `examples/cube/web-size.json`'s last entry for the emcc that built it; `tools/update-web-size.sh "<why>"` writes the
  record. 169.1 KB on kama 0.9.978 and emcc 6.0.13, 6.8 KB of it the goldens' file packager (kyoten's KY-63). The cube's
  manifest sets `ENVIRONMENT=web`. The gate fails a run that printed a FAIL line, whatever its status said.
- GFX-1's part 6, step 4, its second part: a golden for each feature GFX-1 built that draws something of its own,
  named as FEATURES.md names its test, each on WARP and SwiftShader: `scene-graph`, `camera-perspective`,
  `depth-precision`, `geometry-primitives`, `render-target`, `nodes`, `nodes-override`, `material-unlit`, `light-units`
  and `exposure` (`tests/src/features.kama`), `tone-mapping-none` beside the curves', and `resize` among the window's
  cases.
- GFX-1's part 6, step 4, its last part, and so GFX-1's six parts: FEATURES.md says what GFX-1 built, 14 rows built
  and 9 partial, each sharing the cube's 169.1 KB or waiting `with` its example; `tools/check-features.sh` holds a
  built row's test to its golden, an example's goldens or cases named for it, and its budget to the example's
  web-size record. The cases holding the flat core, presets, pipelines compiled off the frame, material values and
  buffer geometry carry those tests' names.
- GFX-21's first part: an engine's instances in a flat scene (SPEC § The flat scene).
  - `FlatRenderScene`, a flat container of instances for drawing alone, made with `new FlatRenderScene.make(cellSize:)`,
    with `cellSize()` and `instanceCount()`; `Scene.flat()` hands out a scene's own, whose instances draw beside its tree.
  - `Instance.make(scene:, geometry:, material:)`, an owned handle freed when dropped: `place(world:, cell:)`, which marks
    nothing when nothing changed, `teleport()`, `setGeometry`, `setMaterial`, `setWhileCompiling`, and `world()`,
    `cell()`, `previousWorld()`, `geometry()`, `material()` and `whileCompiling()`.
  - `Cell`, three `int32`s (`Cell.of`, `Cell.origin()`): world space in a shader is relative to the camera's cell.
  - `modelPreviousWorldMatrix()`, the object's world matrix as of the previous frame, kept as Godot's forward renderer
    keeps it.
  - `RenderInfo.records`, the records a render uploaded.
  - **Changed:** a record is 192 bytes, with the previous frame's matrix, the cell and the flags; the frame block is 112
    bytes, with the camera's cell and the cell size; the general form reads the record's mirrored flag, so a program's
    function may be named `determinant`, and `objectShift`, `objectWorld` and `objectPrevious` are names the compiler
    writes. Every golden and `examples/cube` draw as before, byte for byte.
  - Each instance keeps its draw: a renderer finds a record's pipeline again only when its draw version (a new instance,
    another material, its mirror), its material's graph or the renderer's samples changed, not each render.
- GFX-21's second part: views as data (SPEC § Views).
  - `View`, held through `Shared` (`new View.make(scene:, fovRad:, near:, far:)`, `withInfiniteFar`), a view of a flat
    scene: its camera as data, `place(world:, cell:)`, `world()` and `cell()`; `PerspectiveCamera`'s projection and look as
    property pairs; `target`, `order` and `clear`, a `ViewClear` (`Renderer` or `Custom(color:, alpha:)`); and
    `drawn()`, a `ViewDrawn`, its size in pixels and projection at the last render.
  - `renderer.renderViews(views:)` draws a frame's views in one render, in ascending order, each flat scene's records and
    lights uploaded once and each view with a frame block of its own, its cell world space's; `compileViews(views:)`.
  - `GraphicsErrorKind::View`: a view of a flat scene whose cell size is not a finite number above 0, refused once.
  - **Changed:** `render(scene:, camera:)` and `compile(scene:, camera:)` are one view of the scene's flat scene; a flat
    scene holds its lights, a `Scene`'s its own. Every golden and `examples/cube` draw as before, byte for byte.
  - A view's rectangle, `rectangle()`/`rectangleMut()`, a `ViewRect` (`at`, `span`, `whole()`), in fractions of its
    target from its bottom-left corner, y up, its edges rounded each on its own and clamped to the target. A view over
    part of its target draws into textures of its own, sized to its rectangle, kept by size and let go once three renders
    have not used them, and its output pass writes its rectangle under a scissor; what no view of a render covers is the
    renderer's clear colour. `ViewClear::None` keeps what an earlier view drew, blending over it premultiplied. A float
    target takes a view's scene onto its rectangle as it is. `GraphicsErrorKind::View` covers a rectangle holding a number
    that is not finite or a span not above 0, refused once until it changes.
- GFX-21's third part: lights and the environment as data in a flat scene (SPEC § The flat scene).
  - `LightInstance.make(scene:, kind:)`, an owned handle holding a light's slot in its flat scene, freed when it is
    dropped, and `LightKind` (`Directional`), each kind's own settings in its case: `place(world:, cell:)`, shining along
    its −Z, its direction the matrix's Z column normalized; `setColor(color:)` and `setIntensity(intensity:)`; and
    `kind()`, `world()`, `cell()`, `color()` and `intensity()`. A place giving no direction is reported as
    `GraphicsErrorKind::Light`.
  - `RenderInfo.lights`, the directional lights a render wrote.
  - **Changed:** a light's slot, the scene graph's lights' too, is written only when its kind, direction or colour ×
    intensity differs, bit for bit, so a directional light moved without turning writes nothing.
  - A flat scene's environment: `ambientColor()`/`ambientColorMut()` and `ambientIntensity()`/`ambientIntensityMut()`,
    white at 0, so none, by default, added to its tree's ambient lights; and `background()`/`backgroundMut()`, a
    `Background` (`None` or `Color(color:)`), `None` by default.
  - **Changed:** a view's default clear is `ViewClear::Background`, its scene's background, or the renderer's clear colour
    where it has none, so `render(scene:, camera:)` shows its scene's flat scene's background, as three.js's
    `scene.background`; `ViewClear::Renderer` shows the renderer's whatever the scene's. Every golden and `examples/cube`
    draw as before, byte for byte.
- kama 0.9.1051 or later: whether two handles hold one object is `std::memory::sameObject` (kama's KR-464), where a
  material was told from another by the address of the state it compiled, kama having called no `deref()` on a `Shared`
  of a contract.
- **`@kama/gpu` and `@kama/window` from the registry** (2026-12-12, kama 0.9.1126): the library names each `^0.1.0`, its
  first published version, where it named a checkout beside it by path, and the tests and `examples/cube` name
  `@kama/imagediff` `^0.1.0` too, so a program names `@kama/graphics` by its version, and the others beside it only when
  it names their types itself.
