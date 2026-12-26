// Test-only: Mesa in most distributions no longer ships OpenGL ES 1.1, so the M3G renderer runs on a desktop GL
// compatibility context here. The few ES-only calls are wrapped (see --wrap in the Makefile).
#include <EGL/egl.h>
#include <GLES/gl.h>
#include <stdlib.h>
#include <stdint.h>
#define X(v) ((v) / 65536.0f)
#define R(r, n, a) extern r __real_##n a; r __wrap_##n a
extern void glClearColor(GLfloat, GLfloat, GLfloat, GLfloat), glTexEnvf(GLenum, GLenum, GLfloat), glColor4f(GLfloat, GLfloat, GLfloat, GLfloat);
void __wrap_glClearColorx(GLfixed r, GLfixed g, GLfixed b, GLfixed a) { glClearColor(X(r), X(g), X(b), X(a)); }
void __wrap_glClearDepthx(GLfixed d) { glClearDepthf(X(d)); }
void __wrap_glColor4x(GLfixed r, GLfixed g, GLfixed b, GLfixed a) { glColor4f(X(r), X(g), X(b), X(a)); }
void __wrap_glFogxv(GLenum p, const GLfixed *v) { GLfloat f[4]; int n = p == GL_FOG_COLOR ? 4 : 1; for (int i = 0; i < n; i++) f[i] = p == GL_FOG_MODE ? v[i] : X(v[i]); glFogfv(p, f); }
void __wrap_glTexEnvx(GLenum t, GLenum p, GLfixed v) { glTexEnvf(t, p, v); }
void __wrap_glTexParameterx(GLenum t, GLenum p, GLfixed v) { glTexParameteri(t, p, v); }
void __wrap_glOrthox(GLfixed l, GLfixed r, GLfixed b, GLfixed t, GLfixed n, GLfixed f) {
    float L = X(l), Rr = X(r), B = X(b), T = X(t), N = X(n), F = X(f);
    float m[16] = {2 / (Rr - L), 0, 0, 0, 0, 2 / (T - B), 0, 0, 0, 0, -2 / (F - N), 0, -(Rr + L) / (Rr - L), -(T + B) / (T - B), -(F + N) / (F - N), 1};
    glMultMatrixf(m);
}
// GL_BYTE and GL_FIXED arrays do not exist on the desktop: convert at draw time, when the extent is known
typedef struct { int on, size, type, stride, unit; const uint8_t *p; float *f; } Arr;
static Arr av, at[8]; static int unit;
R(void, glClientActiveTexture, (GLenum t)) { unit = t - GL_TEXTURE0; __real_glClientActiveTexture(t); }
static int odd(Arr *a, GLint s, GLenum t, GLsizei st, const void *p) { a->on = t == GL_BYTE || t == GL_FIXED; a->size = s; a->type = t; a->stride = st; a->p = p; return a->on; }
R(void, glVertexPointer, (GLint s, GLenum t, GLsizei st, const void *p)) { if (!odd(&av, s, t, st, p)) __real_glVertexPointer(s, t, st, p); }
R(void, glTexCoordPointer, (GLint s, GLenum t, GLsizei st, const void *p)) { if (!odd(&at[unit & 7], s, t, st, p)) __real_glTexCoordPointer(s, t, st, p); }
static float *conv(Arr *a, int n) {
    int st = a->stride ? a->stride : a->size * (a->type == GL_BYTE ? 1 : 4);
    a->f = realloc(a->f, sizeof(float) * a->size * n);
    for (int i = 0; i < n; i++) for (int j = 0; j < a->size; j++) { const uint8_t *q = a->p + (size_t)i * st; a->f[i * a->size + j] = a->type == GL_BYTE ? ((int8_t *)q)[j] : X(((int32_t *)q)[j]); }
    return a->f;
}
static void prep(int n) {
    if (av.on) __real_glVertexPointer(av.size, GL_FLOAT, 0, conv(&av, n));
    int u = unit;
    for (int i = 0; i < 8; i++) if (at[i].on) { __real_glClientActiveTexture(GL_TEXTURE0 + i); if (glIsEnabled(GL_TEXTURE_COORD_ARRAY)) __real_glTexCoordPointer(at[i].size, GL_FLOAT, 0, conv(&at[i], n)); }
    __real_glClientActiveTexture(GL_TEXTURE0 + u);
}
static int any(void) { int r = av.on; for (int i = 0; i < 8; i++) r |= at[i].on; return r; }
static __thread int desktop;
R(void, glDrawArrays, (GLenum m, GLint f, GLsizei c)) { if (desktop && any()) prep(f + c); __real_glDrawArrays(m, f, c); }
R(void, glDrawElements, (GLenum m, GLsizei c, GLenum t, const void *ix)) {
    if (desktop && any()) { int mx = 0; for (int i = 0; i < c; i++) { int k = t == GL_UNSIGNED_BYTE ? ((uint8_t *)ix)[i] : ((uint16_t *)ix)[i]; if (k > mx) mx = k; } prep(mx + 1); }
    __real_glDrawElements(m, c, t, ix);
}
static EGLContext mine[16]; static int nmine;
R(EGLBoolean, eglChooseConfig, (EGLDisplay d, const EGLint *a, EGLConfig *c, EGLint s, EGLint *n)) {
    EGLint b[64]; int i = 0, es2 = 0;
    for (; a[i] != EGL_NONE; i += 2) { b[i] = a[i]; b[i + 1] = a[i + 1]; if (a[i] == EGL_RENDERABLE_TYPE) { es2 = 1; } }
    if (!es2) { b[i++] = EGL_RENDERABLE_TYPE; b[i++] = EGL_OPENGL_BIT; }
    b[i] = EGL_NONE; return __real_eglChooseConfig(d, b, c, s, n);
}
R(EGLContext, eglCreateContext, (EGLDisplay d, EGLConfig c, EGLContext s, const EGLint *a)) {
    if (a) return __real_eglCreateContext(d, c, s, a);
    eglBindAPI(EGL_OPENGL_API); EGLContext k = __real_eglCreateContext(d, c, s, 0); eglBindAPI(EGL_OPENGL_ES_API);
    if (k) mine[nmine++ & 15] = k;
    return k;
}
R(EGLBoolean, eglMakeCurrent, (EGLDisplay d, EGLSurface w, EGLSurface r, EGLContext c)) {
    int m = 0; for (int i = 0; i < 16; i++) m |= c && mine[i] == c;
    if (desktop != m) { eglBindAPI(desktop ? EGL_OPENGL_API : EGL_OPENGL_ES_API); __real_eglMakeCurrent(d, 0, 0, 0); }
    desktop = m; eglBindAPI(m ? EGL_OPENGL_API : EGL_OPENGL_ES_API); return __real_eglMakeCurrent(d, w, r, c);
}
