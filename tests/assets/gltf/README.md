# Khronos' sample models, vendored for the tests

26 of Khronos' glTF sample models, each one feature the loader reads, held by `tests/src/gltf_corpus.kama` (kyoten's
rendering.md § Decided, 2026-12-21, the owner's "25 in the suite", and TextureTransformTest with the texture transform
on 2026-12-25). Each is from
[KhronosGroup/glTF-Sample-Assets](https://github.com/KhronosGroup/glTF-Sample-Assets) at commit
`6927e3f720516e33929f0361d564a2c075f4b3d2`, every form the model comes in, each file its git blob there and unchanged.
Each folder keeps Khronos' own `LICENSE.md` and `metadata.json`. Every model is under CC0-1.0 or CC-BY-4.0 alone, and
none carries a trademark notice; the package's publish leaves this folder out.

Beside each model's forms, `<form>.txt` is that form's record, the counts glTF-Validator gives it and the loader's
issues, or its refusal. Only `tools/update-corpus.sh`, run on purpose, writes one (SPEC.md § Tests).

The models under CC-BY-4.0 are credited here, as the licence asks: Box, BoxInterleaved and RiggedFigure by Cesium,
2017; MorphPrimitivesTest by ft-lab, 2018, its Draco form by Frank Galligan, 2020; NegativeScaleTest by Ed Mackey,
2023, and UnlitTest by Ed Mackey, 2019, both for Analytical Graphics, Inc.; OrientationTest by Khronos, 2017; and
SimpleSparseAccessor by Marco Hutter, 2017. Each is licensed under
[CC-BY-4.0](https://creativecommons.org/licenses/by/4.0/legalcode), and none is changed.

| Model | Licence | By | Forms |
|---|---|---|---|
| AnimatedTriangle | CC0-1.0 | by Marco Hutter, 2017 | `glTF`, `glTF-Embedded` |
| Box | CC-BY-4.0 | by Cesium, 2017 | `glTF`, `glTF-Binary`, `glTF-Draco`, `glTF-Embedded` |
| BoxInterleaved | CC-BY-4.0 | by Cesium, 2017 | `glTF`, `glTF-Binary`, `glTF-Embedded` |
| BoxVertexColors | CC0-1.0 | by Marco Hutter, 2023 | `glTF`, `glTF-Binary`, `glTF-Embedded` |
| Cameras | CC0-1.0 | by Marco Hutter, 2017 | `glTF`, `glTF-Embedded` |
| InterpolationTest | CC0-1.0 | by Khronos, 2017 | `glTF`, `glTF-Binary` |
| MeshPrimitiveModes | CC0-1.0 | by Marco Hutter, 2023 | `glTF`, `glTF-Embedded` |
| MetalRoughSpheresNoTextures | CC0-1.0 | by Krill Gavrilov, 2019, its CAD model generated with Open CASCADE Technology | `glTF`, `glTF-Binary` |
| MorphPrimitivesTest | CC-BY-4.0 | by ft-lab, 2018; its Draco form by Frank Galligan, 2020 | `glTF`, `glTF-Binary`, `glTF-Draco` |
| MultipleScenes | CC0-1.0 | by Public, 2017 | `glTF`, `glTF-Embedded` |
| NegativeScaleTest | CC-BY-4.0 | by Ed Mackey, 2023 | `glTF`, `glTF-Binary` |
| OrientationTest | CC-BY-4.0 | by Khronos, 2017 | `glTF`, `glTF-Binary`, `glTF-Embedded` |
| PointLightIntensityTest | CC0-1.0 | by Ed Mackey, 2025 | `glTF`, `glTF-Binary` |
| RiggedFigure | CC-BY-4.0 | by Cesium, 2017 | `glTF`, `glTF-Binary`, `glTF-Draco`, `glTF-Embedded` |
| SimpleInstancing | CC0-1.0 | by Marco Hutter, 2023 | `glTF`, `glTF-Binary` |
| SimpleMeshes | CC0-1.0 | by Marco Hutter, 2017 | `glTF`, `glTF-Embedded` |
| SimpleMorph | CC0-1.0 | by Marco Hutter, 2017 | `glTF`, `glTF-Embedded` |
| SimpleSkin | CC0-1.0 | by Marco Hutter, 2017 | `glTF`, `glTF-Embedded` |
| SimpleSparseAccessor | CC-BY-4.0 | by Marco Hutter, 2017 | `glTF`, `glTF-Embedded` |
| SimpleTexture | CC0-1.0 | by Marco Hutter, 2017 | `glTF`, `glTF-Embedded` |
| TextureTransformTest | CC0-1.0 | by Microsoft, 2018 | `glTF` |
| Triangle | CC0-1.0 | by Marco Hutter, 2017 | `glTF`, `glTF-Embedded` |
| TriangleWithoutIndices | CC0-1.0 | by Marco Hutter, 2017 | `glTF`, `glTF-Embedded` |
| TwoSidedPlane | CC0-1.0 | by Norbert Nopper, 2017 | `glTF` |
| Unicode❤♻Test | CC0-1.0 | by Viktor Kovács, 2017 | `glTF`, `glTF-Binary` |
| UnlitTest | CC-BY-4.0 | by Ed Mackey, 2019 | `glTF`, `glTF-Binary` |
