// Offscreen OpenGL ES contexts: EAGL on iOS, EGL on the host.
#ifndef JL_GL_H
#define JL_GL_H
void *jl_gl_create(int api);
void *jl_gl_current(void);
void jl_gl_make_current(void *ctx);
void jl_gl_destroy(void *ctx);
#endif
