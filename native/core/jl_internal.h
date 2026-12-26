#ifndef JL_INTERNAL_H
#define JL_INTERNAL_H
#include "jl_core.h"
#include "jl_gfx.h"
#ifdef __cplusplus
extern "C" {
#endif
#define JL_BRIDGE "javax/microedition/lcdui/NativeBridge"

/// Locks a graphics context handle: the surface stays alive until released. NULL for stale handles.
JLSurface *jl_context_surface(int64_t ctx, JLContext *copy);

extern int g_render_3d_scale;
extern JLCallbacks g_jl_cb;
#ifdef __cplusplus
}
#endif
#endif
