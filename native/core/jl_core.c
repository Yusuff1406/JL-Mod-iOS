// Session lifecycle: starts the JVM, runs one MIDlet, tears everything down.
#include "jl_internal.h"
#include "jl_natives.h"
#include "jl_audio.h"
#include "garbage.h"
#include "jvm_util.h"
#include "j2me_micro3d_gl.h"
#include "j2me_m3g.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

int g_render_3d_scale = 1;
static int g_running;

int jl_is_running(void) { return __atomic_load_n(&g_running, __ATOMIC_ACQUIRE); }
void jl_request_stop(void) { jl_post_event(JL_EV_STOP, 0, 0, 0, NULL); }

static void set_props(MiniJVM *jvm, const char *props) {
    char *copy = strdup(props ? props : ""), *save = NULL;
    for (char *line = strtok_r(copy, "\r\n", &save); line; line = strtok_r(NULL, "\r\n", &save)) {
        char *colon = strchr(line, ':');
        // Property names may themselves contain dots but never ": "
        if (!colon || colon == line) continue;
        *colon++ = 0;
        while (*colon == ' ') colon++;
        sys_properties_set_c(jvm, line, colon);
        if (!strcmp(line, "jl.render3d.scale")) g_render_3d_scale = atoi(colon) > 1 ? (atoi(colon) > 4 ? 4 : atoi(colon)) : 1;
    }
    free(copy);
}

int jl_run(const char *res, const char *data, const char *jar, const char *main_class, const char *props) {
    if (__atomic_exchange_n(&g_running, 1, __ATOMIC_ACQ_REL)) return -1;
    jl_natives_reset();
    size_t n = strlen(res) * 2 + strlen(jar) + 64;
    char *boot = malloc(n), *cp = malloc(n);
    snprintf(boot, n, "%s/minijvm_rt.jar", res);
    snprintf(cp, n, "%s/j2me_api.jar:%s", res, jar);
    g_render_3d_scale = 1;

    int ret = -2;
    MiniJVM *jvm = jvm_create();
    if (jvm) {
        jvm->jdwp_enable = 0;
        jvm->jdwp_suspend_on_start = 0;
        jvm->max_heap_size = 256LL * 1024 * 1024;
        jvm->garbage_collect_period_ms = 1000;
        jvm->heap_overload_percent = 70;
        ret = jvm_init(jvm, boot, cp) ? -3 : 0;
        if (!ret) {
            jl_natives_register(jvm);
            jl_audio_register(jvm);
            j2me_micro3d_gl_reg_natives(jvm);
            j2me_m3g_reg_natives(jvm);
            sys_properties_set_c(jvm, "app.save.root", data);
            char scale[8], zone[16];
            time_t now = time(NULL); struct tm lt; localtime_r(&now, &lt);
            int off = (int)(lt.tm_gmtoff / 60), abs_off = off < 0 ? -off : off;
            snprintf(zone, sizeof zone, "GMT%c%02d:%02d", off < 0 ? '-' : '+', abs_off / 60, abs_off % 60);
            sys_properties_set_c(jvm, "com.sun.cldc.util.j2me.TimeZoneImpl.timezone", zone);
            set_props(jvm, props);
            snprintf(scale, sizeof scale, "%d", g_render_3d_scale);
            sys_properties_set_c(jvm, "micro3d.v3.fbo.scale", scale);
            ArrayList *args = arraylist_create(0);
            arraylist_push_back(args, (void *)jar);
            if (main_class && *main_class) arraylist_push_back(args, (void *)main_class);
            ret = call_main(jvm, "javax/microedition/shell/MIDletRunner", args);
            arraylist_destroy(args);
        }
        // Threads of the game may still be running: silence them, then wait (up to 3 s)
        jl_audio_stop_all();
        jvm->collector->exit_flag = 1; // do not wait for non-daemon threads
        jvm_destroy(jvm);
        j2me_micro3d_gl_cleanup();
        j2me_m3g_cleanup();
    }
    jl_natives_reset();
    free(boot); free(cp);
    __atomic_store_n(&g_running, 0, __ATOMIC_RELEASE);
    return ret;
}
