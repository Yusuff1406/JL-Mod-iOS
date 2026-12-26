// Headless runner: jlhost <res> <data> <jar> <script> <outdir> [props-file] [main-class]
// Script lines: wait MS | key CODE | down CODE | up CODE | tap X Y | ev T A B C [text] | shot NAME | ui | stop
#include "jl_core.h"
#include "jl_audio.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#define STB_IMAGE_WRITE_IMPLEMENTATION
#include "stb_image_write.h"
static const char *script, *outdir;
static char *slurp(const char *p) { FILE *f = fopen(p, "rb"); if (!f) return NULL; fseek(f, 0, SEEK_END); long n = ftell(f); rewind(f); char *b = calloc(1, n + 1); if (fread(b, 1, n, f)) {} fclose(f); return b; }
static void on_ui(const char *j) { printf("[UI] %s\n", j); fflush(stdout); }
static void on_url(const char *u) { printf("[URL] %s\n", u); }
static void on_vib(int ms) { printf("[VIB] %d\n", ms); }
static void shot(const char *name) {
    const uint32_t *px; int w, h; uint64_t n = jl_frame_lock(&px, &w, &h);
    if (px) {
        unsigned char *b = malloc(w * h * 3);
        for (int i = 0; i < w * h; i++) { b[i * 3] = px[i] >> 16; b[i * 3 + 1] = px[i] >> 8; b[i * 3 + 2] = px[i]; }
        char p[512]; snprintf(p, sizeof p, "%s/%s.png", outdir, name); stbi_write_png(p, w, h, 3, b, w * 3); free(b);
    }
    jl_frame_unlock(); printf("[SHOT] %s frame=%llu %dx%d\n", name, (unsigned long long)n, w, h); fflush(stdout);
}
static void *run_script(void *x) {
    char *s = slurp(script), *sv;
    for (char *l = strtok_r(s, "\n", &sv); l; l = strtok_r(NULL, "\n", &sv)) {
        int a, b, c, d, n = 0; char nm[128];
        if (sscanf(l, "wait %d", &a) == 1) usleep(a * 1000);
        else if (sscanf(l, "key %d", &a) == 1) { jl_post_event(JL_EV_KEY_PRESSED, a, 0, 0, NULL); usleep(60000); jl_post_event(JL_EV_KEY_RELEASED, a, 0, 0, NULL); usleep(60000); }
        else if (sscanf(l, "down %d", &a) == 1) jl_post_event(JL_EV_KEY_PRESSED, a, 0, 0, NULL);
        else if (sscanf(l, "up %d", &a) == 1) jl_post_event(JL_EV_KEY_RELEASED, a, 0, 0, NULL);
        else if (sscanf(l, "tap %d %d", &a, &b) == 2) { jl_post_event(JL_EV_POINTER_PRESSED, 0, a, b, NULL); usleep(50000); jl_post_event(JL_EV_POINTER_RELEASED, 0, a, b, NULL); }
        else if (sscanf(l, "ev %d %d %d %d%n", &a, &b, &c, &d, &n) == 4) jl_post_event(a, b, c, d, l[n] ? l + n + 1 : NULL);
        else if (sscanf(l, "shot %100s", nm) == 1) shot(nm);
        else if (!strcmp(l, "stop")) jl_request_stop();
    }
    return x;
}
int main(int n, char **a) {
    if (n < 6) return 2;
    setvbuf(stdout, NULL, _IOLBF, 0);
    script = a[4]; outdir = a[5];
    JLCallbacks cb = {on_ui, on_url, on_vib}; jl_set_callbacks(&cb);
    if (getenv("JL_BANK")) jl_audio_set_soundbank(getenv("JL_BANK"));
    char *props = n > 6 ? slurp(a[6]) : NULL;
    int reps = getenv("JL_REPEAT") ? atoi(getenv("JL_REPEAT")) : 1, r = 0;
    for (int i = 0; i < reps; i++) {
        pthread_t t; pthread_create(&t, NULL, run_script, NULL);
        r = jl_run(a[1], a[2], a[3], n > 7 ? a[7] : NULL, props);
        printf("[HOST] run %d -> %d, native bytes %lld\n", i, r, 0LL);
        pthread_join(t, NULL);
    }
    return r;
}
