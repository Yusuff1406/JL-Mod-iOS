#ifndef JL_AUDIO_H
#define JL_AUDIO_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
#define JL_AUDIO_RATE 44100
struct _MiniJVM;
void jl_audio_register(struct _MiniJVM *jvm);
/// SF2 or DLS bank for MIDI; NULL or "" selects the built-in one. Call while no game runs.
void jl_audio_set_soundbank(const char *path);
void jl_audio_stop_all(void);
/// Mixes everything that plays: `frames` interleaved stereo samples at JL_AUDIO_RATE.
void jl_audio_render(int16_t *out, int frames);
void jl_audio_set_paused(int paused);
void jl_audio_set_volume(float volume);

// Implemented per platform
void jl_plat_audio_start(void);
void jl_plat_audio_stop(void);
/// Decodes MP3/AAC/AMR/... to 16-bit PCM (malloc'ed). Returns the number of frames or 0.
int jl_plat_audio_decode(const uint8_t *data, int len, int16_t **pcm, int *channels, int *rate);
#ifdef __cplusplus
}
#endif
#endif
