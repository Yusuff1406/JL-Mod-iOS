// Software 2D rasterizer for the J2ME LCDUI. Pixels are 0xAARRGGBB, not premultiplied.
#ifndef JL_GFX_H
#define JL_GFX_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

typedef struct JLSurface {
    int w, h;
    int opaque;          // every pixel has alpha 255 and drawing keeps it that way
    int refs;
    uint32_t *px;
} JLSurface;

typedef struct JLContext {
    JLSurface *s;
    int x0, y0, x1, y1;  // clip, already inside the surface
    uint32_t color;
    int dotted;
} JLContext;

typedef struct JLGlyph {
    int w, h, left, top; // top: rows from baseline up to the first bitmap row
    float advance;
    uint8_t *a;          // coverage, w*h; NULL for blanks
} JLGlyph;

enum { JL_HCENTER = 1, JL_VCENTER = 2, JL_LEFT = 4, JL_RIGHT = 8, JL_TOP = 16, JL_BOTTOM = 32, JL_BASELINE = 64 };

JLSurface *jl_surface_new(int w, int h, uint32_t fill);
JLSurface *jl_surface_retain(JLSurface *s);
void jl_surface_release(JLSurface *s);
void jl_surface_update_opaque(JLSurface *s);
JLSurface *jl_surface_decode(const uint8_t *data, int len);
int64_t jl_surface_bytes_alive(void);

void jl_ctx_init(JLContext *c, JLSurface *s);
void jl_ctx_clip(JLContext *c, int x, int y, int w, int h);

void jl_line(JLContext *c, int x1, int y1, int x2, int y2);
void jl_fill_rect(JLContext *c, int x, int y, int w, int h);
void jl_draw_rect(JLContext *c, int x, int y, int w, int h);
void jl_fill_arc(JLContext *c, int x, int y, int w, int h, int start, int arc);
void jl_draw_arc(JLContext *c, int x, int y, int w, int h, int start, int arc);
void jl_fill_round_rect(JLContext *c, int x, int y, int w, int h, int aw, int ah);
void jl_draw_round_rect(JLContext *c, int x, int y, int w, int h, int aw, int ah);
void jl_fill_polygon(JLContext *c, const int *xs, const int *ys, int n);
void jl_draw_polygon(JLContext *c, const int *xs, const int *ys, int n);
void jl_blit(JLContext *c, JLSurface *src, int sx, int sy, int w, int h, int transform, int dx, int dy);
void jl_blit_scaled(JLContext *c, const uint32_t *src, int sw, int sh, int stride, int dx, int dy, int dw, int dh, int blend);
void jl_draw_rgb(JLContext *c, const int32_t *src, int64_t off, int scan, int x, int y, int w, int h, int alpha);
void jl_copy_area(JLContext *c, int sx, int sy, int w, int h, int dx, int dy);

// Fonts
int  jl_font_create(int face, int style, float px, int aa);
void jl_font_metrics(int font, float *ascent, float *descent);
float jl_font_width(int font, const uint16_t *s, int n);
void jl_font_draw(JLContext *c, int font, const uint16_t *s, int n, int x, int y, int anchor);
void jl_font_reset(void);

// Implemented per platform (CoreText on iOS, stb_truetype on the host)
void *jl_plat_font_open(int face, int style, float px, float *ascent, float *descent);
void  jl_plat_font_close(void *f);
int   jl_plat_font_glyph(void *f, uint32_t cp, JLGlyph *out);
#ifdef __cplusplus
}
#endif
#endif
