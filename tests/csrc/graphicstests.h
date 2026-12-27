// graphicstests.h: what the tests ask the page, on the web (tests/js/graphicstests.js). Declares and never defines (kama
// emits each extern header into one shared header).
#ifndef GRAPHICSTESTS_H
#define GRAPHICSTESTS_H

#include <stdint.h>

// The canvas `sel` names, as the page would show it now, read back as a PNG file through toDataURL into `dst`, at most
// `capacity` bytes; its size in pixels into `width` and `height`. The file's bytes, or -1 when no canvas matches `sel`,
// -2 when `capacity` is too small, and -3 when the browser encodes no PNG of it.
int32_t graphicstests_canvas_read(const char *sel, uint8_t *dst, int32_t capacity, int32_t *width, int32_t *height);

// The browser made to refuse every picture it is asked for, `on`, or as it was.
void graphicstests_refuse_images(int32_t on);

#endif
