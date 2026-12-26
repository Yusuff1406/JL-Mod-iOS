// Reads one entry of a JAR for the shell: manifest and icons.
#ifndef JL_ZIP_H
#define JL_ZIP_H
#include <stdint.h>
/// Name lookup ignores case and a leading slash. The caller frees the result; NULL if there is no such entry.
uint8_t *jl_zip_read(const char *path, const char *name, int *length);
#endif
