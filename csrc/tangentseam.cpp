// tangentseam.cpp: meshoptimizer's tangent generator, built as one unit with what this package calls of it. Its source is
// third_party/meshoptimizer/, vendored, never edited; everything about how it is built is here.
//
// - Its asserts are left out, in every build: they check what src/tangents.kama has checked.
// - What it defines is under this package's names, so a program that links a meshoptimizer of its own, of any version, has
//   one of each and not two.
#ifndef NDEBUG
#define NDEBUG
#endif
#define meshopt_generateTangents tangentseam_meshoptGenerateTangents
#define meshopt_generateNormals tangentseam_meshoptGenerateNormals
#define meshopt_setAllocator tangentseam_meshoptSetAllocator
#define meshopt_Allocator tangentseam_MeshoptAllocator
#include "tangentseam.h"
#include "../third_party/meshoptimizer/src/allocator.cpp"
#include "../third_party/meshoptimizer/src/tangentspace.cpp"

static_assert(sizeof(unsigned int) == sizeof(uint32_t), "a corner is meshoptimizer's unsigned int");

void tangentseam_generate(float* into, uint32_t const* corners, int64_t count, float const* positions, int64_t vertices,
                          float const* normals, float const* coordinates)
{
    meshopt_generateTangents(into, corners, (size_t)count, positions, (size_t)vertices, 12, normals, 12, coordinates, 8,
                             meshopt_TangentCompatible);
}
