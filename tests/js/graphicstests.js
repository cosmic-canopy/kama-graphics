// tests/js/graphicstests.js: what the tests program asks the page, on the web (tests/src/window_web.kama). It reads the
// window's canvas back the way a page can: as a PNG file through toDataURL, which the program decodes with @kama/image.
// That read is exact in every browser measured, where a 2D canvas's drawImage of a WebGPU canvas, and
// createImageBitmap of one, read all zeros in headless Chrome for Testing on Linux (kyoten's rendering.md § Decided,
// 2026-12-13). A browser lets a page read a WebGPU canvas exactly while the task that drew it runs, before its frame is
// presented (Chrome for Testing and Edge read zeros after; kyoten's .scratch/s40/probe-canvas), so the tests read it in
// the tick that rendered.
//
// The gate builds it in a release build too, which runs Closure over it (kama 0.9.966, KR-289).
mergeInto(LibraryManager.library, {
  graphicstests_canvas_read__deps: ['$UTF8ToString'],
  graphicstests_canvas_read: function (sel, dst, capacity, width, height) {
    var canvas = document.querySelector(UTF8ToString(sel));
    if (!canvas) return -1;
    HEAP32[width >> 2] = canvas.width;
    HEAP32[height >> 2] = canvas.height;
    var url = canvas.toDataURL('image/png');
    var head = 'data:image/png;base64,';
    if (url.lastIndexOf(head, 0) !== 0) return -3;
    var png = atob(url.substring(head.length));
    if (png.length > capacity) return -2;
    for (var i = 0; i < png.length; i++) HEAPU8[dst + i] = png.charCodeAt(i);
    return png.length;
  },
});
