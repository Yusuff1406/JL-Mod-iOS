#include "jl_zip.h"
#include "miniz.h"
#include <stdlib.h>
#include <string.h>

uint8_t *jl_zip_read(const char *path, const char *name, int *length) {
    mz_zip_archive zip;
    memset(&zip, 0, sizeof zip);
    *length = 0;
    if (!mz_zip_reader_init_file(&zip, path, 0)) return NULL;
    while (*name == '/') name++;
    uint8_t *out = NULL;
    int i = mz_zip_reader_locate_file(&zip, name, NULL, 0);
    mz_zip_archive_file_stat st;
    if (i >= 0 && mz_zip_reader_file_stat(&zip, i, &st) && st.m_uncomp_size < 64 << 20) {
        out = malloc((size_t)st.m_uncomp_size + 1);
        if (out && mz_zip_reader_extract_to_mem(&zip, i, out, (size_t)st.m_uncomp_size, 0)) *length = (int)st.m_uncomp_size;
        else { free(out); out = NULL; }
    }
    mz_zip_reader_end(&zip);
    return out;
}
