// Native half of javax.microedition.lcdui.NativeBridge: 2D graphics, input and screens.
#include <iconv.h>
#include <errno.h>
#include <strings.h>
#include "jl_internal.h"
#include "jl_natives.h"
#include "jvm_util.h"
#include <math.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>

#define REF(i) env->localvar_getRefer(runtime->localvar, i)
#define INT(i) env->localvar_getInt(runtime->localvar, i)
#define LONG(i) env->localvar_getLong_2slot(runtime->localvar, i)
#define NATIVE(name) static s32 n_##name(Runtime *runtime, JClass *clazz)
#define BEGIN JniEnv *env = runtime->jnienv; (void)env; (void)clazz
#define DONE return RUNTIME_STATUS_NORMAL

// ---------------------------------------------------------------- handles
// A handle is generation << 32 | index. Threads that outlive a game session hold stale
// generations, so they can never reach freed memory.

typedef struct { uint32_t gen; int kind; JLSurface *s; JLContext ctx; } Slot; // kind: 0 free, 1 image, 2 context
static Slot *g_slots;
static int g_slot_cap, g_free_top, *g_free;
static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;

static int64_t slot_new(int kind, JLSurface *s) { // takes ownership of one reference
    if (!s) return 0;
    pthread_mutex_lock(&g_lock);
    if (!g_free_top) {
        int cap = g_slot_cap ? g_slot_cap * 2 : 1024;
        Slot *ns = realloc(g_slots, cap * sizeof *ns);
        if (ns) g_slots = ns;
        int *nf = realloc(g_free, cap * sizeof *nf);
        if (nf) g_free = nf;
        if (!ns || !nf) { pthread_mutex_unlock(&g_lock); jl_surface_release(s); return 0; }
        memset(g_slots + g_slot_cap, 0, (cap - g_slot_cap) * sizeof *ns);
        for (int i = cap - 1; i >= g_slot_cap; i--) g_free[g_free_top++] = i;
        g_slot_cap = cap;
    }
    int i = g_free[--g_free_top];
    Slot *t = &g_slots[i];
    t->gen = (t->gen + 1) & 0x7FFFFFFF;
    if (!t->gen) t->gen = 1;
    t->kind = kind; t->s = s;
    if (kind == 2) jl_ctx_init(&t->ctx, s);
    int64_t h = (int64_t)t->gen << 32 | i;
    pthread_mutex_unlock(&g_lock);
    return h;
}
static Slot *slot_find(int64_t h, int kind) { // lock held
    uint32_t i = (uint32_t)h;
    if (!h || i >= (uint32_t)g_slot_cap) return NULL;
    Slot *t = &g_slots[i];
    return t->gen == (uint32_t)(h >> 32) && (kind ? t->kind == kind : t->kind != 0) ? t : NULL;
}
static JLSurface *slot_get(int64_t h, int kind, JLContext *ctx) {
    pthread_mutex_lock(&g_lock);
    Slot *t = slot_find(h, kind);
    JLSurface *s = t ? jl_surface_retain(t->s) : NULL;
    if (t && ctx) *ctx = t->ctx;
    pthread_mutex_unlock(&g_lock);
    return s;
}
static void slot_free(int64_t h) {
    JLSurface *s = NULL;
    pthread_mutex_lock(&g_lock);
    Slot *t = slot_find(h, 0);
    if (t) { s = t->s; t->kind = 0; t->s = NULL; g_free[g_free_top++] = (int)(t - g_slots); }
    pthread_mutex_unlock(&g_lock);
    jl_surface_release(s);
}
JLSurface *jl_context_surface(int64_t h, JLContext *copy) { return slot_get(h, 2, copy); }

#define CTX(h) JLContext cx, *c = &cx; JLSurface *surf = slot_get(h, 2, c); if (surf) {
#define END } jl_surface_release(surf); DONE
#define MODIFY(h, code) do { pthread_mutex_lock(&g_lock); Slot *t = slot_find(h, 2); if (t) { JLContext *c = &t->ctx; code; } pthread_mutex_unlock(&g_lock); } while (0)

// ---------------------------------------------------------------- frames

static pthread_mutex_t g_frame_lock = PTHREAD_MUTEX_INITIALIZER;
static uint32_t *g_frame;
static int g_frame_w, g_frame_h;
static uint64_t g_frame_no;

uint64_t jl_frame_lock(const uint32_t **px, int *w, int *h) {
    pthread_mutex_lock(&g_frame_lock);
    *px = g_frame; *w = g_frame_w; *h = g_frame_h;
    return g_frame_no;
}
void jl_frame_unlock(void) { pthread_mutex_unlock(&g_frame_lock); }
uint64_t jl_frame_number(void) { return __atomic_load_n(&g_frame_no, __ATOMIC_RELAXED); }

NATIVE(present) {
    BEGIN;
    JLSurface *s = slot_get(LONG(0), 1, NULL);
    int w = INT(2), h = INT(3);
    if (s) {
        if (w > s->w) w = s->w;
        if (h > s->h) h = s->h;
        pthread_mutex_lock(&g_frame_lock);
        if (w != g_frame_w || h != g_frame_h || !g_frame) {
            free(g_frame);
            g_frame = malloc((size_t)w * h * 4); g_frame_w = w; g_frame_h = h;
        }
        if (g_frame) for (int y = 0; y < h; y++) memcpy(g_frame + (size_t)y * w, s->px + (size_t)y * s->w, (size_t)w * 4);
        g_frame_no++;
        pthread_mutex_unlock(&g_frame_lock);
    }
    jl_surface_release(s);
    DONE;
}

// ---------------------------------------------------------------- graphics natives

NATIVE(createContext) { BEGIN; env->push_long(runtime->stack, slot_new(2, slot_get(LONG(0), 1, NULL))); DONE; }
NATIVE(destroyContext) { BEGIN; slot_free(LONG(0)); DONE; }
NATIVE(setColor) { BEGIN; int v = INT(2); MODIFY(LONG(0), c->color = (uint32_t)v); DONE; }
NATIVE(setClip) { BEGIN; int x = INT(2), y = INT(3), w = INT(4), h = INT(5); MODIFY(LONG(0), jl_ctx_clip(c, x, y, w, h)); DONE; }
NATIVE(setStrokeStyle) { BEGIN; int v = INT(2); MODIFY(LONG(0), c->dotted = v == 1); DONE; }
NATIVE(drawLine) { BEGIN; CTX(LONG(0)) jl_line(c, INT(2), INT(3), INT(4), INT(5)); END; }
NATIVE(fillRect) { BEGIN; CTX(LONG(0)) jl_fill_rect(c, INT(2), INT(3), INT(4), INT(5)); END; }
NATIVE(drawRect) { BEGIN; CTX(LONG(0)) jl_draw_rect(c, INT(2), INT(3), INT(4), INT(5)); END; }
NATIVE(fillArc) { BEGIN; CTX(LONG(0)) jl_fill_arc(c, INT(2), INT(3), INT(4), INT(5), INT(6), INT(7)); END; }
NATIVE(drawArc) { BEGIN; CTX(LONG(0)) jl_draw_arc(c, INT(2), INT(3), INT(4), INT(5), INT(6), INT(7)); END; }
NATIVE(fillRoundRect) { BEGIN; CTX(LONG(0)) jl_fill_round_rect(c, INT(2), INT(3), INT(4), INT(5), INT(6), INT(7)); END; }
NATIVE(drawRoundRect) { BEGIN; CTX(LONG(0)) jl_draw_round_rect(c, INT(2), INT(3), INT(4), INT(5), INT(6), INT(7)); END; }

static void polygon(Runtime *runtime, void (*fn)(JLContext *, const int *, const int *, int)) {
    JniEnv *env = runtime->jnienv;
    Instance *xa = REF(2), *ya = REF(4);
    int xo = INT(3), yo = INT(5), n = INT(6), tx = INT(7), ty = INT(8);
    if (!xa || !ya || n <= 0 || xo < 0 || yo < 0 || (int64_t)xo + n > jarray_length(xa) || (int64_t)yo + n > jarray_length(ya)) return;
    int st[64], *p = n <= 32 ? st : malloc(sizeof(int) * 2 * n);
    if (!p) return;
    for (int i = 0; i < n; i++) { p[i] = ((s32 *)jarray_body(xa))[xo + i] + tx; p[n + i] = ((s32 *)jarray_body(ya))[yo + i] + ty; }
    JLContext cx;
    JLSurface *s = slot_get(LONG(0), 2, &cx);
    if (s) fn(&cx, p, p + n, n);
    jl_surface_release(s);
    if (p != st) free(p);
}
NATIVE(fillPolygon) { (void)clazz; polygon(runtime, jl_fill_polygon); DONE; }
NATIVE(drawPolygon) { (void)clazz; polygon(runtime, jl_draw_polygon); DONE; }
NATIVE(fillTriangle) {
    BEGIN;
    CTX(LONG(0)) int xs[3] = {INT(2), INT(4), INT(6)}, ys[3] = {INT(3), INT(5), INT(7)}; jl_fill_polygon(c, xs, ys, 3);
    END;
}

static int64_t image_from(JLSurface *s) { return slot_new(1, s); }
NATIVE(createImage) { BEGIN; env->push_long(runtime->stack, image_from(jl_surface_new(INT(0), INT(1), (uint32_t)INT(2)))); DONE; }
NATIVE(decodeImage) {
    BEGIN;
    Instance *arr = REF(0);
    int off = INT(1), len = INT(2);
    JLSurface *s = NULL;
    if (arr && off >= 0 && len > 0 && (int64_t)off + len <= jarray_length(arr)) {
        const uint8_t *d = (uint8_t *)jarray_body(arr) + off;
        s = jl_surface_decode(d, len);
        if (!s) s = jl_plat_decode_image(d, len);
    }
    env->push_long(runtime->stack, image_from(s));
    DONE;
}
NATIVE(createRGBImage) {
    BEGIN;
    Instance *arr = REF(0);
    int w = INT(1), h = INT(2), alpha = INT(3);
    JLSurface *s = arr && w > 0 && h > 0 && (int64_t)w * h <= jarray_length(arr) ? jl_surface_new(w, h, 0) : NULL;
    if (s) {
        const uint32_t *p = (uint32_t *)jarray_body(arr);
        for (size_t i = 0, n = (size_t)w * h; i < n; i++) s->px[i] = alpha ? p[i] : p[i] | 0xFF000000u;
        jl_surface_update_opaque(s);
    }
    env->push_long(runtime->stack, image_from(s));
    DONE;
}
NATIVE(copyImage) { // (src, x, y, w, h, transform)
    BEGIN;
    JLSurface *src = slot_get(LONG(0), 1, NULL), *s = NULL;
    int w = INT(4), h = INT(5), tr = INT(6);
    if (src) {
        s = tr >= 4 ? jl_surface_new(h, w, 0) : jl_surface_new(w, h, 0);
        if (s) { JLContext cx; jl_ctx_init(&cx, s); jl_blit(&cx, src, INT(2), INT(3), w, h, tr, 0, 0); jl_surface_update_opaque(s); }
    }
    jl_surface_release(src);
    env->push_long(runtime->stack, image_from(s));
    DONE;
}
NATIVE(destroyImage) { BEGIN; slot_free(LONG(0)); DONE; }
NATIVE(imageSize) {
    BEGIN;
    JLSurface *s = slot_get(LONG(0), 1, NULL);
    env->push_long(runtime->stack, s ? (s64)s->w << 32 | s->h : 0);
    jl_surface_release(s);
    DONE;
}
NATIVE(drawRegion) {
    BEGIN;
    JLSurface *src = slot_get(LONG(2), 1, NULL);
    if (src) {
        JLContext cx;
        JLSurface *s = slot_get(LONG(0), 2, &cx);
        if (s) jl_blit(&cx, src, INT(4), INT(5), INT(6), INT(7), INT(8), INT(9), INT(10));
        jl_surface_release(s);
    }
    jl_surface_release(src);
    DONE;
}
NATIVE(drawRGB) { // bounds were checked in Java
    BEGIN;
    Instance *arr = REF(2);
    if (!arr) DONE;
    CTX(LONG(0)) jl_draw_rgb(c, (s32 *)jarray_body(arr), INT(3), INT(4), INT(5), INT(6), INT(7), INT(8), INT(9)); END;
}
static void read_pixels(JLSurface *s, Instance *arr, int off, int scan, int x, int y, int w, int h) {
    s32 *d = (s32 *)jarray_body(arr);
    for (int j = 0; j < h; j++) {
        if (y + j < 0 || y + j >= s->h) continue;
        for (int i = 0; i < w; i++) {
            int64_t k = (int64_t)off + (int64_t)j * scan + i;
            if (x + i >= 0 && x + i < s->w && k >= 0 && k < jarray_length(arr)) d[k] = (s32)s->px[(size_t)(y + j) * s->w + x + i];
        }
    }
}
NATIVE(getImageRGB) {
    BEGIN;
    Instance *arr = REF(2);
    JLSurface *s = slot_get(LONG(0), 0, NULL); // image or context
    if (s && arr) read_pixels(s, arr, INT(3), INT(4), INT(5), INT(6), INT(7), INT(8));
    jl_surface_release(s);
    DONE;
}
NATIVE(setImageRGB) {
    BEGIN;
    Instance *arr = REF(2);
    JLSurface *s = slot_get(LONG(0), 1, NULL);
    int off = INT(3), scan = INT(4), x = INT(5), y = INT(6), w = INT(7), h = INT(8);
    if (s && arr) {
        const uint32_t *p = (uint32_t *)jarray_body(arr);
        int n = jarray_length(arr);
        for (int j = 0; j < h; j++) for (int i = 0; i < w; i++) {
            int64_t k = (int64_t)off + (int64_t)j * scan + i;
            if (x + i >= 0 && x + i < s->w && y + j >= 0 && y + j < s->h && k >= 0 && k < n) {
                s->px[(size_t)(y + j) * s->w + x + i] = p[k];
                if (p[k] >> 24 != 255) s->opaque = 0;
            }
        }
    }
    jl_surface_release(s);
    DONE;
}
// PNG with stored (uncompressed) deflate blocks: these files are small and rare
static uint32_t crc(uint32_t c, const uint8_t *p, size_t n) {
    c = ~c;
    while (n--) { c ^= *p++; for (int k = 0; k < 8; k++) c = c >> 1 ^ (0xEDB88320u & -(c & 1)); }
    return ~c;
}
static uint8_t *be32(uint8_t *p, uint32_t v) { p[0] = v >> 24; p[1] = v >> 16; p[2] = v >> 8; p[3] = v; return p + 4; }
NATIVE(encodePng) {
    BEGIN;
    Instance *arr = REF(0), *out = NULL;
    int w = INT(1), h = INT(2);
    if (arr && w > 0 && h > 0 && (int64_t)w * h <= jarray_length(arr)) {
        size_t row = (size_t)w * 4 + 1, raw = row * h, blocks = (raw + 65534) / 65535, z = raw + blocks * 5 + 6, size = 8 + 25 + 12 + z + 12;
        uint8_t *buf = malloc(size), *p = buf;
        if (buf) {
            memcpy(p, "\x89PNG\r\n\x1a\n", 8); p += 8;
            uint8_t *t = be32(p, 13) ; memcpy(t, "IHDR", 4); be32(be32(t + 4, w), h); memcpy(t + 12, "\x08\x06\0\0\0", 5);
            p = be32(t + 17, crc(0, t, 17));
            t = be32(p, (uint32_t)z); memcpy(t, "IDAT", 4); p = t + 4; *p++ = 0x78; *p++ = 1;
            uint32_t a = 1, b = 0; size_t left = raw, room = 0;
            const uint32_t *px = (uint32_t *)jarray_body(arr);
            for (int y = 0; y < h; y++) for (size_t i = 0; i < row; i++) {
                if (!room) { room = left < 65535 ? left : 65535; *p++ = left <= 65535; *p++ = room; *p++ = room >> 8; *p++ = ~room; *p++ = ~room >> 8; }
                static const int sh[4] = {16, 8, 0, 24};
                uint8_t v = i ? px[(size_t)y * w + (i - 1) / 4] >> sh[(i - 1) & 3] : 0;
                *p++ = v; room--; left--;
                a = (a + v) % 65521; b = (b + a) % 65521;
            }
            p = be32(p, b << 16 | a); p = be32(p, crc(0, t, p - t));
            t = be32(p, 0); memcpy(t, "IEND", 4); p = be32(t + 4, crc(0, t, 4));
            out = jarray_create_by_type_index(runtime, (s32)(p - buf), DATATYPE_BYTE);
            if (out) memcpy(jarray_body(out), buf, p - buf);
            free(buf);
        }
    }
    env->push_ref(runtime->stack, out);
    DONE;
}
NATIVE(copyArea) { BEGIN; CTX(LONG(0)) jl_copy_area(c, INT(2), INT(3), INT(4), INT(5), INT(6), INT(7)); END; }

uint32_t *jl_image_copy(int64_t handle, int *w, int *h) {
    JLSurface *s = slot_get(handle, 1, NULL);
    uint32_t *p = NULL;
    if (s && (p = malloc((size_t)s->w * s->h * 4))) { memcpy(p, s->px, (size_t)s->w * s->h * 4); *w = s->w; *h = s->h; }
    jl_surface_release(s);
    return p;
}

// ---------------------------------------------------------------- text

static const uint16_t *string_chars(Instance *str, int *n, Runtime *runtime) {
    if (!str) return NULL;
    Instance *arr = jstring_get_value_array(str, runtime);
    *n = jstring_get_count(str, runtime);
    return arr ? (const uint16_t *)jarray_body(arr) + jstring_get_offset(str, runtime) : NULL;
}
NATIVE(fontCreate) {
    BEGIN;
    union { s32 i; float f; } px = {.i = INT(2)};
    env->push_int(runtime->stack, jl_font_create(INT(0), INT(1), px.f, INT(3)));
    DONE;
}
NATIVE(fontMetrics) { // ascent, descent in 1/1024 px packed into a long
    BEGIN;
    float a, d;
    jl_font_metrics(INT(0), &a, &d);
    env->push_long(runtime->stack, (s64)(s32)(a * 1024) << 32 | (uint32_t)(s32)(d * 1024));
    DONE;
}
NATIVE(stringWidth) {
    BEGIN;
    int n = 0;
    const uint16_t *s = string_chars(REF(1), &n, runtime);
    env->push_int(runtime->stack, s ? (s32)ceilf(jl_font_width(INT(0), s, n) - 0.01f) : 0);
    DONE;
}
NATIVE(charsWidth) {
    BEGIN;
    Instance *arr = REF(1);
    int off = INT(2), n = INT(3);
    int ok = arr && off >= 0 && n >= 0 && (int64_t)off + n <= jarray_length(arr);
    env->push_int(runtime->stack, ok ? (s32)ceilf(jl_font_width(INT(0), (uint16_t *)jarray_body(arr) + off, n) - 0.01f) : 0);
    DONE;
}
NATIVE(drawString) {
    BEGIN;
    int n = 0;
    const uint16_t *s = string_chars(REF(3), &n, runtime);
    if (!s) DONE;
    CTX(LONG(0)) jl_font_draw(c, INT(2), s, n, INT(4), INT(5), INT(6)); END;
}
NATIVE(drawChars) {
    BEGIN;
    Instance *arr = REF(3);
    int off = INT(4), n = INT(5);
    if (!arr || off < 0 || n < 0 || (int64_t)off + n > jarray_length(arr)) DONE;
    CTX(LONG(0)) jl_font_draw(c, INT(2), (uint16_t *)jarray_body(arr) + off, n, INT(6), INT(7), INT(8)); END;
}

// ---------------------------------------------------------------- events

#define EV_MAX 512
typedef struct { int type, a, b, c; char *text; } Event;
static Event g_ev[EV_MAX];
static int g_ev_head, g_ev_count;
static char *g_ev_text; // text of the event returned last
static pthread_mutex_t g_ev_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_ev_cond = PTHREAD_COND_INITIALIZER;

void jl_post_event(int type, int a, int b, int c, const char *text) {
    pthread_mutex_lock(&g_ev_lock);
    int last = (g_ev_head + g_ev_count + EV_MAX - 1) % EV_MAX;
    if (type == JL_EV_POINTER_DRAGGED && g_ev_count && g_ev[last].type == type && g_ev[last].a == a) {
        g_ev[last].b = b; g_ev[last].c = c; // only the newest position matters
    } else if (g_ev_count < EV_MAX) {
        g_ev[(g_ev_head + g_ev_count++) % EV_MAX] = (Event){type, a, b, c, text ? strdup(text) : NULL};
    }
    pthread_cond_signal(&g_ev_cond);
    pthread_mutex_unlock(&g_ev_lock);
}
NATIVE(waitEvent) {
    BEGIN;
    Instance *out = REF(0);
    int ms = INT(1), got = 0;
    Event e = {0};
    env->jthread_block_enter(runtime);
    pthread_mutex_lock(&g_ev_lock);
    if (!g_ev_count) {
        struct timeval tv;
        gettimeofday(&tv, NULL);
        int64_t us = tv.tv_usec + (int64_t)ms * 1000;
        struct timespec ts = {tv.tv_sec + us / 1000000, us % 1000000 * 1000};
        pthread_cond_timedwait(&g_ev_cond, &g_ev_lock, &ts);
    }
    if (g_ev_count) {
        e = g_ev[g_ev_head];
        g_ev_head = (g_ev_head + 1) % EV_MAX; g_ev_count--;
        free(g_ev_text); g_ev_text = e.text;
        got = 1;
    }
    pthread_mutex_unlock(&g_ev_lock);
    env->jthread_block_exit(runtime);
    if (got && out && jarray_length(out) >= 4) { s32 *p = (s32 *)jarray_body(out); p[0] = e.type; p[1] = e.a; p[2] = e.b; p[3] = e.c; }
    push_int(runtime->stack, got);
    DONE;
}
NATIVE(eventText) {
    BEGIN;
    pthread_mutex_lock(&g_ev_lock);
    char *t = g_ev_text; g_ev_text = NULL;
    pthread_mutex_unlock(&g_ev_lock);
    env->push_ref(runtime->stack, t ? env->jstring_create_cstr(t, runtime) : NULL);
    free(t);
    DONE;
}

// ---------------------------------------------------------------- shell callbacks

JLCallbacks g_jl_cb;
void jl_set_callbacks(const JLCallbacks *cb) { g_jl_cb = *cb; }

static void with_string(Runtime *runtime, Instance *s, void (*fn)(const char *)) {
    if (!s || !fn) return;
    Utf8String *u = utf8_create();
    jstring_2_utf8(s, u, runtime);
    fn(utf8_cstr(u));
    utf8_destroy(u);
}
NATIVE(ui) { BEGIN; with_string(runtime, REF(0), g_jl_cb.ui); DONE; }
NATIVE(platformRequest) { BEGIN; with_string(runtime, REF(0), g_jl_cb.platform_request); DONE; }
NATIVE(vibrate) { BEGIN; if (g_jl_cb.vibrate) g_jl_cb.vibrate(INT(0)); DONE; }

// ---------------------------------------------------------------- com.sun.cldc.i18n.Charset

static __thread iconv_t t_cd[2]; static __thread char t_name[2][32];
static iconv_t charset(Runtime *runtime, Instance *name, int enc) {
    Utf8String *u = utf8_create(); jstring_2_utf8(name, u, runtime);
    const char *n = utf8_cstr(u);
    if (!strcasecmp(n, "UTF-16") || !strcasecmp(n, "UTF16")) n = "UTF-16BE";
    if (strcmp(n, t_name[enc]) || !t_cd[enc]) {
        if (t_cd[enc] && t_cd[enc] != (iconv_t)-1) iconv_close(t_cd[enc]);
        t_cd[enc] = enc ? iconv_open(n, "UTF-32LE") : iconv_open("UTF-32LE", n);
        snprintf(t_name[enc], sizeof t_name[enc], "%s", n);
    }
    utf8_destroy(u);
    if (t_cd[enc] != (iconv_t)-1) iconv(t_cd[enc], NULL, NULL, NULL, NULL);
    return t_cd[enc];
}
NATIVE(charsetDecode) {
    BEGIN;
    iconv_t cd = charset(runtime, REF(0), 0); Instance *a = REF(1); int r = -2;
    if (cd != (iconv_t)-1 && a) {
        char *in = jarray_body(a); uint32_t c[2]; char *out = (char *)c;
        size_t ni = INT(2), no = sizeof c; if (ni > (size_t)jarray_length(a)) ni = jarray_length(a);
        size_t rc = iconv(cd, &in, &ni, &out, &no);
        if (no < sizeof c) r = (int)c[0]; else r = rc == (size_t)-1 && errno == EINVAL ? -1 : 0xFFFD;
    }
    push_int(runtime->stack, r); DONE;
}
NATIVE(charsetEncode) {
    BEGIN;
    iconv_t cd = charset(runtime, REF(0), 1); Instance *a = REF(2); int r = 0;
    if (cd != (iconv_t)-1 && a) {
        uint32_t c = INT(1); char *in = (char *)&c, *out = jarray_body(a);
        size_t ni = 4, no = jarray_length(a), all = no;
        if (iconv(cd, &in, &ni, &out, &no) == 0) r = (int)(all - no);
    }
    push_int(runtime->stack, r); DONE;
}

static java_native_method g_methods[] = {
    {"com/sun/cldc/i18n/Charset", "decode", "(Ljava/lang/String;[BI)I", n_charsetDecode},
    {"com/sun/cldc/i18n/Charset", "encode", "(Ljava/lang/String;I[B)I", n_charsetEncode},
    {JL_BRIDGE, "present", "(JII)V", n_present},
    {JL_BRIDGE, "createContext", "(J)J", n_createContext},
    {JL_BRIDGE, "destroyContext", "(J)V", n_destroyContext},
    {JL_BRIDGE, "setColor", "(JI)V", n_setColor},
    {JL_BRIDGE, "setClip", "(JIIII)V", n_setClip},
    {JL_BRIDGE, "setStrokeStyle", "(JI)V", n_setStrokeStyle},
    {JL_BRIDGE, "drawLine", "(JIIII)V", n_drawLine},
    {JL_BRIDGE, "fillRect", "(JIIII)V", n_fillRect},
    {JL_BRIDGE, "drawRect", "(JIIII)V", n_drawRect},
    {JL_BRIDGE, "fillArc", "(JIIIIII)V", n_fillArc},
    {JL_BRIDGE, "drawArc", "(JIIIIII)V", n_drawArc},
    {JL_BRIDGE, "fillRoundRect", "(JIIIIII)V", n_fillRoundRect},
    {JL_BRIDGE, "drawRoundRect", "(JIIIIII)V", n_drawRoundRect},
    {JL_BRIDGE, "fillPolygon", "(J[II[IIIII)V", n_fillPolygon},
    {JL_BRIDGE, "drawPolygon", "(J[II[IIIII)V", n_drawPolygon},
    {JL_BRIDGE, "fillTriangle", "(JIIIIII)V", n_fillTriangle},
    {JL_BRIDGE, "createImage", "(III)J", n_createImage},
    {JL_BRIDGE, "decodeImage", "([BII)J", n_decodeImage},
    {JL_BRIDGE, "createRGBImage", "([IIIZ)J", n_createRGBImage},
    {JL_BRIDGE, "copyImage", "(JIIIII)J", n_copyImage},
    {JL_BRIDGE, "destroyImage", "(J)V", n_destroyImage},
    {JL_BRIDGE, "imageSize", "(J)J", n_imageSize},
    {JL_BRIDGE, "drawRegion", "(JJIIIIIII)V", n_drawRegion},
    {JL_BRIDGE, "drawRGB", "(J[IIIIIIIZ)V", n_drawRGB},
    {JL_BRIDGE, "getImageRGB", "(J[IIIIIII)V", n_getImageRGB},
    {JL_BRIDGE, "setImageRGB", "(J[IIIIIII)V", n_setImageRGB},
    {JL_BRIDGE, "encodePng", "([III)[B", n_encodePng},
    {JL_BRIDGE, "copyArea", "(JIIIIII)V", n_copyArea},
    {JL_BRIDGE, "fontCreate", "(IIIZ)I", n_fontCreate},
    {JL_BRIDGE, "fontMetrics", "(I)J", n_fontMetrics},
    {JL_BRIDGE, "stringWidth", "(ILjava/lang/String;)I", n_stringWidth},
    {JL_BRIDGE, "charsWidth", "(I[CII)I", n_charsWidth},
    {JL_BRIDGE, "drawString", "(JILjava/lang/String;III)V", n_drawString},
    {JL_BRIDGE, "drawChars", "(JI[CIIIII)V", n_drawChars},
    {JL_BRIDGE, "waitEvent", "([II)Z", n_waitEvent},
    {JL_BRIDGE, "eventText", "()Ljava/lang/String;", n_eventText},
    {JL_BRIDGE, "ui", "(Ljava/lang/String;)V", n_ui},
    {JL_BRIDGE, "platformRequest", "(Ljava/lang/String;)V", n_platformRequest},
    {JL_BRIDGE, "vibrate", "(I)V", n_vibrate},
};
void jl_natives_register(MiniJVM *jvm) { native_reg_lib(jvm, g_methods, sizeof g_methods / sizeof *g_methods); }

// Called before a session starts and after it ends
void jl_natives_reset(void) {
    pthread_mutex_lock(&g_lock);
    for (int i = 0; i < g_slot_cap; i++) if (g_slots[i].kind) {
        JLSurface *s = g_slots[i].s;
        g_slots[i].kind = 0; g_slots[i].s = NULL; g_free[g_free_top++] = i;
        jl_surface_release(s);
    }
    pthread_mutex_unlock(&g_lock);
    pthread_mutex_lock(&g_ev_lock);
    for (; g_ev_count; g_ev_count--) { free(g_ev[g_ev_head].text); g_ev_head = (g_ev_head + 1) % EV_MAX; }
    pthread_mutex_unlock(&g_ev_lock);
    pthread_mutex_lock(&g_frame_lock);
    free(g_frame); g_frame = NULL; g_frame_w = g_frame_h = 0; g_frame_no = 0;
    pthread_mutex_unlock(&g_frame_lock);
    jl_font_reset();
}
