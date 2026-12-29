// tangentseam.h: meshoptimizer's tangent generator as this package calls it (src/tangents.kama).
#ifndef TANGENTSEAM_H
#define TANGENTSEAM_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// Into `into`, four floats for each of the `count` `corners`, three a triangle, each a vertex below `vertices`: its
// MikkTSpace tangent of length 1 and its w, 1 or -1, from three floats a vertex of `positions` and of `normals` and two of
// `coordinates`.
void tangentseam_generate(float* into, uint32_t const* corners, int64_t count, float const* positions, int64_t vertices,
                          float const* normals, float const* coordinates);

#ifdef __cplusplus
}
#endif
#endif
