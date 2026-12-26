// Host (Linux) implementations of the platform hooks, for headless tests.
#include "jl_gfx.h"
#include "jl_gl.h"
#include "jl_audio.h"
#include "jl_natives.h"
#include <EGL/egl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <time.h>
#include <math.h>
#define STB_TRUETYPE_IMPLEMENTATION
#include "stb_truetype.h"

typedef struct { stbtt_fontinfo f; unsigned char *data; float scale; int oblique; } HFont;
void *jl_plat_font_open(int face, int style, float px, float *asc, float *desc) {
    char path[256];
    snprintf(path, sizeof path, "/usr/share/fonts/truetype/dejavu/DejaVuSans%s%s.ttf", face == 32 ? "Mono" : "", style & 1 ? "-Bold" : "");
    FILE *fp = fopen(path, "rb");
    if (!fp) return NULL;
    HFont *h = calloc(1, sizeof *h);
    fseek(fp, 0, SEEK_END); long n = ftell(fp); rewind(fp);
    h->data = malloc(n);
    if (fread(h->data, 1, n, fp) != (size_t)n) {}
    fclose(fp);
    stbtt_InitFont(&h->f, h->data, 0);
    h->scale = stbtt_ScaleForPixelHeight(&h->f, px);
    int a, d, g; stbtt_GetFontVMetrics(&h->f, &a, &d, &g);
    *asc = a * h->scale; *desc = -d * h->scale;
    return h;
}
void jl_plat_font_close(void *f) { HFont *h = f; free(h->data); free(h); }
int jl_plat_font_glyph(void *f, uint32_t cp, JLGlyph *o) {
    HFont *h = f; int adv, lsb, w, hh, x, y;
    stbtt_GetCodepointHMetrics(&h->f, cp, &adv, &lsb);
    o->advance = roundf(adv * h->scale);
    unsigned char *b = stbtt_GetCodepointBitmap(&h->f, 0, h->scale, cp, &w, &hh, &x, &y);
    o->a = b; o->w = w; o->h = hh; o->left = x; o->top = -y;
    return 1;
}
JLSurface *jl_plat_decode_image(const uint8_t *d, int n) { (void)d; (void)n; return NULL; }

// GL
static EGLDisplay dpy() {
    static EGLDisplay d; if (!d) { d = eglGetDisplay(EGL_DEFAULT_DISPLAY); eglInitialize(d, 0, 0); } return d;
}
typedef struct { EGLContext c; EGLSurface s; } HGL;
static __thread HGL *cur;
void *jl_gl_create(int api) {
    EGLint ca[] = {EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE, api == 2 ? EGL_OPENGL_ES2_BIT : EGL_OPENGL_ES_BIT, EGL_RED_SIZE, 8, EGL_ALPHA_SIZE, 8, EGL_DEPTH_SIZE, 16, EGL_NONE};
    EGLConfig cfg; EGLint n = 0;
    if (!eglChooseConfig(dpy(), ca, &cfg, 1, &n) || !n) return NULL;
    EGLint pa[] = {EGL_WIDTH, 16, EGL_HEIGHT, 16, EGL_NONE}, xa[] = {EGL_CONTEXT_CLIENT_VERSION, api, EGL_NONE};
    HGL *h = calloc(1, sizeof *h);
    eglBindAPI(EGL_OPENGL_ES_API);
    h->s = eglCreatePbufferSurface(dpy(), cfg, pa); h->c = eglCreateContext(dpy(), cfg, EGL_NO_CONTEXT, xa);
    if (!h->c) { free(h); return NULL; }
    return h;
}
void *jl_gl_current(void) { return cur; }
void jl_gl_make_current(void *p) { HGL *h = p; cur = h; eglMakeCurrent(dpy(), h ? h->s : 0, h ? h->s : 0, h ? h->c : 0); }
void jl_gl_destroy(void *p) { HGL *h = p; if (h) { eglDestroyContext(dpy(), h->c); eglDestroySurface(dpy(), h->s); free(h); } }

// Audio: a thread pulls the mixer in real time and appends to a WAV file
static FILE *g_wav; static int g_run; static pthread_t g_t; static uint32_t g_bytes_out;
static void header(void) {
    uint32_t v; uint16_t s; rewind(g_wav);
    fwrite("RIFF", 1, 4, g_wav); v = 36 + g_bytes_out; fwrite(&v, 4, 1, g_wav); fwrite("WAVEfmt ", 1, 8, g_wav);
    v = 16; fwrite(&v, 4, 1, g_wav); s = 1; fwrite(&s, 2, 1, g_wav); s = 2; fwrite(&s, 2, 1, g_wav); v = JL_AUDIO_RATE; fwrite(&v, 4, 1, g_wav);
    v *= 4; fwrite(&v, 4, 1, g_wav); s = 4; fwrite(&s, 2, 1, g_wav); s = 16; fwrite(&s, 2, 1, g_wav); fwrite("data", 1, 4, g_wav); fwrite(&g_bytes_out, 4, 1, g_wav);
}
static void *audio_main(void *x) {
    int16_t b[2 * 441];
    while (g_run) { jl_audio_render(b, 441); if (g_wav) { fwrite(b, 4, 441, g_wav); g_bytes_out += 441 * 4; } usleep(10000); }
    return x;
}
void jl_plat_audio_start(void) {
    if (g_run) return;
    const char *p = getenv("JL_WAV");
    if (p) { g_wav = fopen(p, "wb"); g_bytes_out = 0; header(); }
    g_run = 1; pthread_create(&g_t, NULL, audio_main, NULL);
}
void jl_plat_audio_stop(void) { if (g_run) { g_run = 0; pthread_join(g_t, NULL); if (g_wav) { header(); fclose(g_wav); g_wav = NULL; } } }
int jl_plat_audio_decode(const uint8_t *d, int n, int16_t **p, int *c, int *r) { (void)d; (void)n; (void)p; (void)c; (void)r; return 0; }
