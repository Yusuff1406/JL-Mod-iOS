#include "jl_gfx.h"
#include <math.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

#define STBI_NO_STDIO
#define STBI_NO_HDR
#define STBI_NO_LINEAR
#define STBI_ONLY_PNG
#define STBI_ONLY_JPEG
#define STBI_ONLY_GIF
#define STBI_ONLY_BMP
#define STB_IMAGE_IMPLEMENTATION
#define STB_IMAGE_STATIC
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#include "stb_image.h"
#pragma GCC diagnostic pop

#define MINI(a, b) ((a) < (b) ? (a) : (b))
#define MAXI(a, b) ((a) > (b) ? (a) : (b))
#define MAX_DIM 8192

extern int64_t g_native_extra_heap; // read by the JVM garbage collector

static int64_t g_bytes;

static void account(int64_t d) {
    __atomic_fetch_add(&g_bytes, d, __ATOMIC_RELAXED);
    __atomic_fetch_add(&g_native_extra_heap, d, __ATOMIC_RELAXED);
}
int64_t jl_surface_bytes_alive(void) { return __atomic_load_n(&g_bytes, __ATOMIC_RELAXED); }

// ---------------------------------------------------------------- surfaces

JLSurface *jl_surface_new(int w, int h, uint32_t fill) {
    if (w <= 0 || h <= 0 || w > MAX_DIM || h > MAX_DIM) return NULL;
    JLSurface *s = calloc(1, sizeof *s);
    if (!s) return NULL;
    size_t n = (size_t)w * h;
    s->px = fill ? malloc(n * 4) : calloc(n, 4);
    if (!s->px) { free(s); return NULL; }
    if (fill) for (size_t i = 0; i < n; i++) s->px[i] = fill;
    s->w = w; s->h = h; s->refs = 1;
    s->opaque = (fill >> 24) == 255;
    account((int64_t)n * 4);
    return s;
}
JLSurface *jl_surface_retain(JLSurface *s) {
    if (s) __atomic_fetch_add(&s->refs, 1, __ATOMIC_RELAXED);
    return s;
}
void jl_surface_release(JLSurface *s) {
    if (s && __atomic_fetch_sub(&s->refs, 1, __ATOMIC_ACQ_REL) == 1) {
        account(-(int64_t)s->w * s->h * 4);
        free(s->px);
        free(s);
    }
}
void jl_surface_update_opaque(JLSurface *s) {
    size_t n = (size_t)s->w * s->h;
    uint32_t a = 0xFF000000u;
    for (size_t i = 0; i < n; i++) a &= s->px[i];
    s->opaque = a == 0xFF000000u;
}
JLSurface *jl_surface_decode(const uint8_t *data, int len) {
    int w, h, comp;
    uint8_t *p = stbi_load_from_memory(data, len, &w, &h, &comp, 4);
    if (!p) return NULL;
    JLSurface *s = jl_surface_new(w, h, 0);
    if (s) {
        for (size_t i = 0, n = (size_t)w * h; i < n; i++)
            s->px[i] = (uint32_t)p[i * 4 + 3] << 24 | (uint32_t)p[i * 4] << 16 | (uint32_t)p[i * 4 + 1] << 8 | p[i * 4 + 2];
        jl_surface_update_opaque(s);
    }
    stbi_image_free(p);
    return s;
}

// ---------------------------------------------------------------- blending

static inline uint32_t mix(uint32_t d, uint32_t s, uint32_t a) { // a 0..255, result opaque
    a += a >> 7;
    uint32_t rb = d & 0xFF00FF, g = d & 0xFF00;
    rb += (((s & 0xFF00FF) - rb) * a) >> 8;
    g += (((s & 0xFF00) - g) * a) >> 8;
    return 0xFF000000u | (rb & 0xFF00FF) | (g & 0xFF00);
}
static inline uint32_t over(uint32_t d, uint32_t s) {
    uint32_t sa = s >> 24, da = d >> 24;
    if (sa == 255 || da == 0) return sa ? s : d;
    if (sa == 0) return d;
    if (da == 255) return mix(d, s, sa);
    uint32_t oa = sa * 255 + da * (255 - sa); // *255
    uint32_t r = ((s >> 16 & 255) * sa * 255 + (d >> 16 & 255) * da * (255 - sa)) / oa;
    uint32_t g = ((s >> 8 & 255) * sa * 255 + (d >> 8 & 255) * da * (255 - sa)) / oa;
    uint32_t b = ((s & 255) * sa * 255 + (d & 255) * da * (255 - sa)) / oa;
    return ((oa + 127) / 255) << 24 | r << 16 | g << 8 | b;
}

// ---------------------------------------------------------------- context

void jl_ctx_init(JLContext *c, JLSurface *s) {
    memset(c, 0, sizeof *c);
    c->s = s; c->x1 = s->w; c->y1 = s->h; c->color = 0xFF000000u;
}
static int clampi(int64_t v, int lo, int hi) { return v < lo ? lo : v > hi ? hi : (int)v; }
void jl_ctx_clip(JLContext *c, int x, int y, int w, int h) {
    c->x0 = clampi(x, 0, c->s->w); c->y0 = clampi(y, 0, c->s->h);
    c->x1 = clampi((int64_t)x + w, c->x0, c->s->w); c->y1 = clampi((int64_t)y + h, c->y0, c->s->h);
}

static inline void plot(JLContext *c, int x, int y) {
    if (x >= c->x0 && x < c->x1 && y >= c->y0 && y < c->y1) {
        uint32_t *p = c->s->px + (size_t)y * c->s->w + x;
        *p = over(*p, c->color);
    }
}
static void span(JLContext *c, int64_t xa, int64_t xb, int y) { // [xa, xb)
    if (y < c->y0 || y >= c->y1) return;
    if (xa < c->x0) xa = c->x0;
    if (xb > c->x1) xb = c->x1;
    if (xa >= xb) return;
    uint32_t *p = c->s->px + (size_t)y * c->s->w + xa, col = c->color;
    int n = (int)(xb - xa);
    if (col >> 24 == 255) while (n--) *p++ = col;
    else while (n--) { *p = over(*p, col); p++; }
}

// ---------------------------------------------------------------- shapes

#define DASH_ON(i) (!((i) / 5 & 1))

static void line_from(JLContext *c, int x1, int y1, int x2, int y2, int *phase, int skip_last) {
    // Reject what cannot touch the clip, so huge off-screen lines stay cheap
    if (MAXI(x1, x2) < c->x0 || MINI(x1, x2) >= c->x1 || MAXI(y1, y2) < c->y0 || MINI(y1, y2) >= c->y1) return;
    if (y1 == y2 && !c->dotted) {
        int a = MINI(x1, x2), b = MAXI(x1, x2);
        if (skip_last && a != b) { if (x2 > x1) b--; else a++; }
        span(c, a, (int64_t)b + 1, y1);
        return;
    }
    int64_t dx = llabs((int64_t)x2 - x1), dy = llabs((int64_t)y2 - y1);
    int64_t n = MAXI(dx, dy);
    if (n > 65536) { // clip the parametric range of very long lines
        double t0 = 0, t1 = 1, p[4] = {-(double)(x2 - (double)x1), x2 - (double)x1, -(double)(y2 - (double)y1), y2 - (double)y1};
        double q[4] = {x1 - (double)c->x0, c->x1 - (double)x1, y1 - (double)c->y0, c->y1 - (double)y1};
        for (int i = 0; i < 4; i++) {
            if (p[i] == 0) { if (q[i] < 0) return; continue; }
            double r = q[i] / p[i];
            if (p[i] < 0) { if (r > t0) t0 = r; } else if (r < t1) t1 = r;
        }
        if (t0 > t1) return;
        double fx = x1, fy = y1, ddx = x2 - (double)x1, ddy = y2 - (double)y1;
        for (int64_t i = (int64_t)(t0 * n); i <= (int64_t)(t1 * n) + 1; i++)
            plot(c, (int)lrint(fx + ddx * i / n), (int)lrint(fy + ddy * i / n));
        return;
    }
    int sx = x1 < x2 ? 1 : -1, sy = y1 < y2 ? 1 : -1;
    int64_t err = dx - dy;
    int x = x1, y = y1, i = phase ? *phase : 0;
    for (int64_t k = 0; k <= n; k++) {
        if (skip_last && k == n && n) break;
        if (!c->dotted || DASH_ON(i)) plot(c, x, y);
        i++;
        int64_t e2 = 2 * err;
        if (e2 > -dy) { err -= dy; x += sx; }
        if (e2 < dx) { err += dx; y += sy; }
    }
    if (phase) *phase = i;
}
void jl_line(JLContext *c, int x1, int y1, int x2, int y2) { line_from(c, x1, y1, x2, y2, NULL, 0); }

void jl_fill_rect(JLContext *c, int x, int y, int w, int h) {
    if (w <= 0 || h <= 0) return;
    int64_t ye = MINI((int64_t)y + h, c->y1);
    for (int64_t j = MAXI(y, c->y0); j < ye; j++) span(c, x, (int64_t)x + w, (int)j);
}
void jl_draw_rect(JLContext *c, int x, int y, int w, int h) {
    if (w < 0 || h < 0) return;
    if (w == 0 || h == 0) { jl_line(c, x, y, x + w, y + h); return; }
    int xs[4] = {x, x + w, x + w, x}, ys[4] = {y, y, y + h, y + h};
    jl_draw_polygon(c, xs, ys, 4);
}

// Is the direction (dx, dy up) inside the pie that starts at `start` and sweeps `arc` degrees?
typedef struct { int full, big; double sx, sy, ex, ey; } Pie;
static Pie pie_make(int start, int arc) {
    Pie p = {0};
    if (arc >= 360 || arc <= -360) { p.full = 1; return p; }
    if (arc < 0) { start += arc; arc = -arc; }
    double a = (start % 360) * M_PI / 180, b = a + arc * M_PI / 180;
    p.big = arc > 180;
    p.sx = cos(a); p.sy = sin(a); p.ex = cos(b); p.ey = sin(b);
    return p;
}
static inline int pie_has(const Pie *p, double x, double y) {
    if (p->full) return 1;
    int after = p->sx * y - p->sy * x >= -1e-9, before = x * p->ey - y * p->ex >= -1e-9;
    return p->big ? after || before : after && before;
}

void jl_fill_arc(JLContext *c, int x, int y, int w, int h, int start, int arc) {
    if (w <= 0 || h <= 0 || arc == 0) return;
    Pie pie = pie_make(start, arc);
    double rx = w / 2.0, ry = h / 2.0;
    int ya = MAXI(y, c->y0), yb = (int)MINI((int64_t)y + h, c->y1);
    for (int j = ya; j < yb; j++) {
        double fy = (j + 0.5 - y - ry) / ry, t = 1 - fy * fy;
        if (t <= 0) continue;
        double half = rx * sqrt(t);
        int xa = (int)ceil(x + rx - half - 0.5), xb = (int)floor(x + rx + half - 0.5) + 1;
        if (pie.full) { span(c, xa, xb, j); continue; }
        // Angles are measured on the unscaled circle that is then stretched to the box
        int run = -1;
        if (xa < c->x0) xa = c->x0;
        if (xb > c->x1) xb = c->x1;
        for (int i = xa; i <= xb; i++) {
            int in = i < xb && pie_has(&pie, (i + 0.5 - x - rx) / rx, -fy);
            if (in && run < 0) run = i;
            else if (!in && run >= 0) { span(c, run, i, j); run = -1; }
        }
    }
}

// Outline of an ellipse quarter by quarter; `mid` stretches it into a rounded rectangle.
static void ellipse_outline(JLContext *c, int x0, int y0, int x1, int y1, double rx, double ry, const Pie *pie) {
    double cxl = x0 + rx, cxr = x1 - rx, cyt = y0 + ry, cyb = y1 - ry;
    int dash = 0;
#define PT(px, py, ux, uy) do { if (!pie || pie_has(pie, ux, uy)) { if (!c->dotted || DASH_ON(dash)) plot(c, px, py); } } while (0)
    if (rx < 0.5 || ry < 0.5) {
        for (int i = x0; i <= x1; i++, dash++) { PT(i, y0, i - (x0 + x1) / 2.0, 0); if (y1 != y0) PT(i, y1, i - (x0 + x1) / 2.0, 0); }
        return;
    }
    // Column steps where the curve is flat, row steps where it is steep: no gaps, no doubles
    double split = rx * rx / sqrt(rx * rx + ry * ry);
    int lastx = -1;
    for (int i = (int)floor(split); i >= 0; i--, dash++) {
        double u = i / rx, v = sqrt(fmax(0, 1 - u * u)), dy = ry * v;
        double fx = (rx == floor(rx)) ? i : i + 0.5;
        if (fx != i) { u = fx / rx; if (u > 1) continue; v = sqrt(1 - u * u); dy = ry * v; }
        int xr = (int)lrint(cxr + fx), xl = (int)lrint(cxl - fx), yt = (int)lrint(cyt - dy), yb = (int)lrint(cyb + dy);
        PT(xr, yt, u, v); if (xl != xr) PT(xl, yt, -u, v);
        if (yb != yt) { PT(xr, yb, u, -v); if (xl != xr) PT(xl, yb, -u, -v); }
        if ((int)lrint(fx) > lastx) lastx = (int)lrint(fx);
    }
    double vs = sqrt(fmax(0, 1 - (split / rx) * (split / rx))) * ry;
    for (int j = 0; j <= (int)ceil(vs); j++, dash++) {
        double fy = (ry == floor(ry)) ? j : j + 0.5, v = fy / ry;
        if (v > 1) continue;
        double u = sqrt(1 - v * v), dx = rx * u;
        if (dx < split - 0.5) continue;
        int xr = (int)lrint(cxr + dx), xl = (int)lrint(cxl - dx), yt = (int)lrint(cyt - fy), yb = (int)lrint(cyb + fy);
        PT(xr, yt, u, v); if (xl != xr) PT(xl, yt, -u, v);
        if (yb != yt) { PT(xr, yb, u, -v); if (xl != xr) PT(xl, yb, -u, -v); }
    }
#undef PT
}
void jl_draw_arc(JLContext *c, int x, int y, int w, int h, int start, int arc) {
    if (w < 0 || h < 0 || arc == 0) return;
    if (x > c->x1 || y > c->y1 || (int64_t)x + w < c->x0 || (int64_t)y + h < c->y0) return;
    if (w > 4 * MAX_DIM || h > 4 * MAX_DIM) return;
    Pie pie = pie_make(start, arc);
    ellipse_outline(c, x, y, x + w, y + h, w / 2.0, h / 2.0, pie.full ? NULL : &pie);
}

void jl_fill_round_rect(JLContext *c, int x, int y, int w, int h, int aw, int ah) {
    if (w <= 0 || h <= 0) return;
    double rx = MINI(abs(aw), w) / 2.0, ry = MINI(abs(ah), h) / 2.0;
    if (rx < 0.5 || ry < 0.5) { jl_fill_rect(c, x, y, w, h); return; }
    int yb = (int)MINI((int64_t)y + h, c->y1);
    for (int j = MAXI(y, c->y0); j < yb; j++) {
        double fy = j + 0.5 - y, d = 0;
        if (fy < ry) d = (ry - fy) / ry; else if (fy > h - ry) d = (fy - (h - ry)) / ry;
        double inset = d > 0 ? rx * (1 - sqrt(fmax(0, 1 - d * d))) : 0;
        int xa = (int)ceil(x + inset - 0.5);
        span(c, xa, (int64_t)x + w - (xa - x), j);
    }
}
void jl_draw_round_rect(JLContext *c, int x, int y, int w, int h, int aw, int ah) {
    if (w < 0 || h < 0) return;
    double rx = MINI(abs(aw), w) / 2.0, ry = MINI(abs(ah), h) / 2.0;
    if (rx < 0.5 || ry < 0.5) { jl_draw_rect(c, x, y, w, h); return; }
    ellipse_outline(c, x, y, x + w, y + h, rx, ry, NULL);
    int xa = (int)lrint(x + rx) + 1, xb = (int)lrint(x + w - rx) - 1, ya = (int)lrint(y + ry) + 1, yb = (int)lrint(y + h - ry) - 1;
    if (xa <= xb) { jl_line(c, xa, y, xb, y); if (h) jl_line(c, xa, y + h, xb, y + h); }
    if (ya <= yb) { jl_line(c, x, ya, x, yb); if (w) jl_line(c, x + w, ya, x + w, yb); }
}

static int cmp_d(const void *a, const void *b) { double x = *(const double *)a, y = *(const double *)b; return (x > y) - (x < y); }
void jl_fill_polygon(JLContext *c, const int *xs, const int *ys, int n) {
    if (n < 1) return;
    int lo = ys[0], hi = ys[0];
    for (int i = 1; i < n; i++) { lo = MINI(lo, ys[i]); hi = MAXI(hi, ys[i]); }
    double stackx[32], *hit = n <= 32 ? stackx : malloc(sizeof(double) * n);
    if (!hit) return;
    int ya = MAXI(lo, c->y0), yb = MINI(hi, c->y1);
    for (int j = ya; j < yb; j++) {
        double fy = j + 0.5;
        int k = 0;
        for (int i = 0, p = n - 1; i < n; p = i++) {
            double y1 = ys[p], y2 = ys[i];
            if ((y1 <= fy) != (y2 <= fy)) hit[k++] = xs[p] + (fy - y1) * ((double)xs[i] - xs[p]) / (y2 - y1);
        }
        if (k > 2) qsort(hit, k, sizeof(double), cmp_d);
        else if (k == 2 && hit[0] > hit[1]) { double t = hit[0]; hit[0] = hit[1]; hit[1] = t; }
        for (int i = 0; i + 1 < k; i += 2) {
            double a = ceil(hit[i] - 0.5), b = ceil(hit[i + 1] - 0.5);
            if (a < c->x0) a = c->x0;
            if (b > c->x1) b = c->x1;
            if (a < b) span(c, (int)a, (int)b, j);
        }
    }
    if (hit != stackx) free(hit);
}
void jl_draw_polygon(JLContext *c, const int *xs, const int *ys, int n) {
    int phase = 0;
    for (int i = 0; i < n; i++) line_from(c, xs[i], ys[i], xs[(i + 1) % n], ys[(i + 1) % n], &phase, n > 1);
}

// ---------------------------------------------------------------- images

static inline void blend_row(uint32_t *d, const uint32_t *s, int step, int n, int opaque) {
    if (opaque) {
        if (step == 1) memcpy(d, s, (size_t)n * 4);
        else while (n--) { *d++ = *s; s += step; }
        return;
    }
    while (n--) {
        uint32_t v = *s, a = v >> 24;
        if (a == 255) *d = v; else if (a) *d = over(*d, v);
        d++; s += step;
    }
}
void jl_blit(JLContext *c, JLSurface *src, int sx, int sy, int w, int h, int transform, int dx, int dy) {
    // Trim the source rectangle; the destination moves with it according to the transform
    if (w <= 0 || h <= 0) return;
    // Destination step for +1 in source x (ax, ay) and source y (bx, by); origin of source pixel (0,0)
    int ax = 1, ay = 0, bx = 0, by = 1, ox = 0, oy = 0;
    switch (transform) {
        case 0: break;
        case 1: by = -1; oy = h - 1; break;                                   // MIRROR_ROT180
        case 2: ax = -1; ox = w - 1; break;                                   // MIRROR
        case 3: ax = -1; by = -1; ox = w - 1; oy = h - 1; break;              // ROT180
        case 4: ax = 0; ay = 1; bx = 1; by = 0; break;                        // MIRROR_ROT270
        case 5: ax = 0; ay = 1; bx = -1; by = 0; ox = h - 1; break;           // ROT90
        case 6: ax = 0; ay = -1; bx = 1; by = 0; oy = w - 1; break;           // ROT270
        case 7: ax = 0; ay = -1; bx = -1; by = 0; ox = h - 1; oy = w - 1; break; // MIRROR_ROT90
        default: return;
    }
    int swap = ax == 0, ow = swap ? h : w, oh = swap ? w : h;
    int64_t X0 = MAXI((int64_t)dx, c->x0), Y0 = MAXI((int64_t)dy, c->y0);
    int64_t X1 = MINI((int64_t)dx + ow, c->x1), Y1 = MINI((int64_t)dy + oh, c->y1);
    if (X0 >= X1 || Y0 >= Y1) return;
    uint32_t *tmp = NULL;
    const uint32_t *base = src->px;
    int stride = src->w;
    if (src == c->s) { // drawing an image onto itself
        size_t n = (size_t)src->w * src->h * 4;
        tmp = malloc(n);
        if (!tmp) return;
        memcpy(tmp, src->px, n);
        base = tmp;
    }
    for (int64_t Y = Y0; Y < Y1; Y++) {
        // Source coordinates as functions of destination column
        int rx = (int)(X0 - dx) - ox, ry = (int)(Y - dy) - oy;
        int64_t u = (int64_t)sx + rx * ax + ry * ay, v = (int64_t)sy + rx * bx + ry * by; // inverse = transpose
        int ustep = ax, vstep = bx;
        int64_t a = 0, n = X1 - X0;
        // Keep only the part whose source is inside the image
        #define TRIM(p, st, lim) \
            if (st == 0) { if (p < 0 || p >= lim) continue; } \
            else if (st > 0) { if (p < 0) a = MAXI(a, -p); if (p + n > lim) n = lim - p; } \
            else { if (p >= lim) a = MAXI(a, p - lim + 1); if (p - n + 1 < 0) n = p + 1; }
        TRIM(u, ustep, src->w)
        TRIM(v, vstep, src->h)
        #undef TRIM
        if (a >= n) continue;
        blend_row(c->s->px + (size_t)Y * c->s->w + X0 + a,
                  base + (v + vstep * a) * stride + u + ustep * a, ustep + vstep * stride, (int)(n - a), src->opaque);
    }
    free(tmp);
}
void jl_blit_scaled(JLContext *c, const uint32_t *src, int sw, int sh, int stride, int dx, int dy, int dw, int dh, int blend) {
    if (dw <= 0 || dh <= 0 || sw <= 0 || sh <= 0) return;
    int kx = sw / dw, ky = sh / dh;
    int box = kx >= 2 && ky >= 2 && kx * dw == sw && ky * dh == sh; // exact downscale: average, used for 3D antialiasing
    for (int j = MAXI(0, c->y0 - dy); j < dh && dy + j < c->y1; j++) {
        uint32_t *d = c->s->px + (size_t)(dy + j) * c->s->w;
        for (int i = MAXI(0, c->x0 - dx); i < dw && dx + i < c->x1; i++) {
            uint32_t v;
            if (box) {
                uint32_t A = 0, R = 0, G = 0, B = 0, n = (uint32_t)(kx * ky);
                for (int q = 0; q < ky; q++) for (int p = 0; p < kx; p++) {
                    uint32_t t = src[(size_t)(j * ky + q) * stride + i * kx + p];
                    A += t >> 24; R += t >> 16 & 255; G += t >> 8 & 255; B += t & 255;
                }
                v = A / n << 24 | R / n << 16 | G / n << 8 | B / n;
            } else v = src[(size_t)((int64_t)j * sh / dh) * stride + (int64_t)i * sw / dw];
            d[dx + i] = blend ? over(d[dx + i], v) : (c->s->opaque ? v | 0xFF000000u : v);
        }
    }
}
void jl_draw_rgb(JLContext *c, const int32_t *src, int64_t off, int scan, int x, int y, int w, int h, int alpha) {
    int xa = MAXI(x, c->x0), xb = (int)MINI((int64_t)x + w, c->x1);
    for (int j = MAXI(y, c->y0); j < MINI((int64_t)y + h, c->y1) && xa < xb; j++) {
        const uint32_t *s = (const uint32_t *)src + off + (int64_t)(j - y) * scan + (xa - x);
        uint32_t *d = c->s->px + (size_t)j * c->s->w + xa;
        if (alpha) blend_row(d, s, 1, xb - xa, 0);
        else for (int i = xb - xa; i > 0; i--) *d++ = *s++ | 0xFF000000u;
    }
}
void jl_copy_area(JLContext *c, int sx, int sy, int w, int h, int dx, int dy) {
    if (w <= 0 || h <= 0) return;
    jl_blit(c, c->s, sx, sy, w, h, 0, dx, dy);
}

// ---------------------------------------------------------------- fonts

#define MAX_FONTS 128
#define GLYPH_BUCKETS 512
typedef struct Node { uint32_t cp; JLGlyph g; struct Node *next; } Node;
typedef struct { int used, face, style, aa; float px, ascent, descent; void *plat; Node *map[GLYPH_BUCKETS]; } FontSlot;
static FontSlot g_fonts[MAX_FONTS];
static pthread_mutex_t g_font_lock = PTHREAD_MUTEX_INITIALIZER;

int jl_font_create(int face, int style, float px, int aa) {
    if (!(px >= 4)) px = 4;
    if (px > 400) px = 400;
    pthread_mutex_lock(&g_font_lock);
    int i, id = -1;
    for (i = 0; i < MAX_FONTS && g_fonts[i].used; i++)
        if (g_fonts[i].face == face && g_fonts[i].style == style && g_fonts[i].px == px && g_fonts[i].aa == aa) { id = i; break; }
    if (id < 0 && i < MAX_FONTS) {
        FontSlot *f = &g_fonts[i];
        f->plat = jl_plat_font_open(face, style, px, &f->ascent, &f->descent);
        if (f->plat) { f->used = 1; f->face = face; f->style = style; f->px = px; f->aa = aa; id = i; }
    }
    pthread_mutex_unlock(&g_font_lock);
    return id < 0 ? 0 : id;
}
void jl_font_metrics(int id, float *a, float *d) {
    int ok = id >= 0 && id < MAX_FONTS && g_fonts[id].used;
    *a = ok ? g_fonts[id].ascent : 12; *d = ok ? g_fonts[id].descent : 4;
}
static JLGlyph *glyph(FontSlot *f, uint32_t cp) { // lock held
    Node **b = &f->map[cp % GLYPH_BUCKETS], *n;
    for (n = *b; n; n = n->next) if (n->cp == cp) return &n->g;
    n = calloc(1, sizeof *n);
    if (!n) return NULL;
    n->cp = cp;
    if (cp >= 32 && jl_plat_font_glyph(f->plat, cp, &n->g) && !f->aa && n->g.a)
        for (int i = 0; i < n->g.w * n->g.h; i++) n->g.a[i] = n->g.a[i] >= 110 ? 255 : 0;
    n->next = *b; *b = n;
    return &n->g;
}
static uint32_t next_cp(const uint16_t *s, int n, int *i) {
    uint32_t c = s[(*i)++];
    if (c >= 0xD800 && c < 0xDC00 && *i < n && s[*i] >= 0xDC00 && s[*i] < 0xE000) c = 0x10000 + ((c - 0xD800) << 10) + (s[(*i)++] - 0xDC00);
    return c;
}
static float width_locked(FontSlot *f, const uint16_t *s, int n) {
    float w = 0;
    for (int i = 0; i < n;) { JLGlyph *g = glyph(f, next_cp(s, n, &i)); if (g) w += g->advance; }
    return w;
}
float jl_font_width(int id, const uint16_t *s, int n) {
    if (id < 0 || id >= MAX_FONTS || !g_fonts[id].used) return n * 8;
    pthread_mutex_lock(&g_font_lock);
    float w = width_locked(&g_fonts[id], s, n);
    pthread_mutex_unlock(&g_font_lock);
    return w;
}
void jl_font_draw(JLContext *c, int id, const uint16_t *s, int n, int x, int y, int anchor) {
    if (id < 0 || id >= MAX_FONTS || !g_fonts[id].used || n <= 0) return;
    pthread_mutex_lock(&g_font_lock);
    FontSlot *f = &g_fonts[id];
    float w = (anchor & (JL_RIGHT | JL_HCENTER)) || (f->style & 4) ? width_locked(f, s, n) : 0, fx = x, fy;
    if (anchor & JL_RIGHT) fx -= w; else if (anchor & JL_HCENTER) fx -= w / 2;
    if (anchor & JL_BOTTOM) fy = y - f->descent;
    else if (anchor & JL_VCENTER) fy = y + (f->ascent - f->descent) / 2;
    else if (anchor & JL_BASELINE) fy = y;
    else fy = y + f->ascent;
    int base = (int)lrintf(fy);
    if (f->style & 4) jl_fill_rect(c, (int)lrintf(fx), base + 1 + (int)(f->px / 24), (int)ceilf(w), MAXI(1, (int)(f->px / 18)));
    uint32_t rgb = c->color & 0xFFFFFF, ca = c->color >> 24;
    for (int i = 0; i < n;) {
        JLGlyph *g = glyph(f, next_cp(s, n, &i));
        if (!g) continue;
        if (g->a) {
            int gx = (int)lrintf(fx) + g->left, gy = base - g->top;
            for (int j = MAXI(0, c->y0 - gy); j < g->h && gy + j < c->y1; j++) {
                uint32_t *d = c->s->px + (int64_t)(gy + j) * c->s->w + gx;
                const uint8_t *a = g->a + j * g->w;
                for (int k = MAXI(0, c->x0 - gx); k < g->w && gx + k < c->x1; k++)
                    if (a[k]) d[k] = over(d[k], (a[k] * ca / 255) << 24 | rgb);
            }
        }
        fx += g->advance;
    }
    pthread_mutex_unlock(&g_font_lock);
}
void jl_font_reset(void) {
    pthread_mutex_lock(&g_font_lock);
    for (int i = 0; i < MAX_FONTS; i++) if (g_fonts[i].used) {
        for (int b = 0; b < GLYPH_BUCKETS; b++) for (Node *n = g_fonts[i].map[b], *x; n; n = x) { x = n->next; free(n->g.a); free(n); }
        jl_plat_font_close(g_fonts[i].plat);
        memset(&g_fonts[i], 0, sizeof g_fonts[i]);
    }
    pthread_mutex_unlock(&g_font_lock);
}
