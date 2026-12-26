#ifndef JL_NATIVES_H
#define JL_NATIVES_H
#include "jvm.h"
#include "jl_gfx.h"
void jl_natives_register(MiniJVM *jvm);
void jl_natives_reset(void);
JLSurface *jl_plat_decode_image(const uint8_t *data, int len); // formats stb_image does not know
#endif
