// MMAPI playback: Sonivox EAS (MIDI, tones, iMelody, RTTTL, OTA, XMF), TinySoundFont (MIDI with SF2) and PCM.
#include "jl_audio.h"
#include "jl_core.h"
#include "jvm.h"
#include "jvm_util.h"
#include "libsonivox/eas.h"
#include "libsonivox/eas_reverb.h"
#include <math.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#define TSF_IMPLEMENTATION
#define TSF_STATIC
#include "tsf.h"
#define TML_IMPLEMENTATION
#define TML_STATIC
#include "tml.h"

enum { K_EAS = 1, K_TSF, K_PCM };
typedef struct Player {
    int id, kind, playing, loops, left, ended; // loops: -1 = forever
    float volume;
    int64_t duration, time, seek;              // microseconds; seek -1 = none
    uint8_t *data; int len;
    // EAS
    EAS_DATA_HANDLE eas; EAS_FILE file; EAS_HANDLE media, midi;
    int16_t buf[2 * 512]; int buf_n, buf_i;    // 22 kHz frames waiting for output
    int16_t prev[2]; int half;
    // TSF
    tsf *synth; tml_message *msgs, *msg; double tsf_ms;
    // PCM
    int16_t *pcm; int frames, channels, rate; double pos;
    struct Player *next;
} Player;

static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
static Player *g_players;
static int g_next_id = 1, g_paused;
static float g_volume = 1;
static EAS_DLSLIB_HANDLE g_dls;
static tsf *g_sf2;

// ---------------------------------------------------------------- EAS

static int file_read(void *h, void *buf, int off, int n) {
    Player *p = h;
    if (off < 0 || off >= p->len || n < 0) return -1;
    if (n > p->len - off) n = p->len - off;
    memcpy(buf, p->data + off, n);
    return n;
}
static int file_size(void *h) { return ((Player *)h)->len; }

static int eas_setup(Player *p) {
    if (EAS_Init(&p->eas) != EAS_SUCCESS) { p->eas = NULL; return 0; }
    EAS_SetHeaderSearchFlag(p->eas, EAS_FALSE);
    if (g_dls) EAS_SetGlobalDLSLib(p->eas, g_dls);
    else {
        EAS_SetParameter(p->eas, EAS_MODULE_REVERB, EAS_PARAM_REVERB_PRESET, EAS_PARAM_REVERB_CHAMBER);
        EAS_SetParameter(p->eas, EAS_MODULE_REVERB, EAS_PARAM_REVERB_BYPASS, EAS_FALSE);
    }
    p->kind = K_EAS;
    return 1;
}
static int eas_open(Player *p) {
    if (!eas_setup(p)) return 0;
    p->file.handle = p; p->file.readAt = file_read; p->file.size = file_size;
    EAS_RESULT r = EAS_OpenFile(p->eas, &p->file, &p->media);
    if (r != EAS_SUCCESS) r = EAS_MMAPIToneControl(p->eas, &p->file, &p->media);
    if (r != EAS_SUCCESS) { p->media = NULL; return 0; }
    EAS_I32 type = EAS_FILE_UNKNOWN, ms = -1;
    if (EAS_Prepare(p->eas, p->media) != EAS_SUCCESS || EAS_GetFileType(p->eas, p->media, &type) != EAS_SUCCESS ||
        type == EAS_FILE_UNKNOWN || EAS_ParseMetaData(p->eas, p->media, &ms) != EAS_SUCCESS) return 0;
    p->duration = ms >= 0 ? ms * 1000LL : -1;
    return 1;
}
static void eas_close(Player *p) {
    if (!p->eas) return;
    if (p->media) EAS_CloseFile(p->eas, p->media);
    if (p->midi) EAS_CloseMIDIStream(p->eas, p->midi);
    EAS_Shutdown(p->eas);
    p->eas = NULL; p->media = p->midi = NULL;
}
static int eas_fill(Player *p) { // renders the next block; 0 = the media is over
    if (p->media) {
        if (p->seek >= 0) { EAS_Locate(p->eas, p->media, (EAS_I32)(p->seek / 1000), EAS_FALSE); p->time = p->seek; p->seek = -1; }
        EAS_STATE st = EAS_STATE_PLAY;
        EAS_State(p->eas, p->media, &st);
        if (st == EAS_STATE_STOPPED || st == EAS_STATE_ERROR) return 0;
    }
    const S_EAS_LIB_CONFIG *cfg = EAS_Config();
    EAS_I32 got = 0;
    if (cfg->mixBufferSize > 512 || EAS_Render(p->eas, p->buf, cfg->mixBufferSize, &got) != EAS_SUCCESS || got <= 0) return 0;
    p->buf_n = got; p->buf_i = 0;
    EAS_I32 ms = 0;
    if (p->media && EAS_GetLocation(p->eas, p->media, &ms) == EAS_SUCCESS) p->time = ms * 1000LL;
    return 1;
}
static int mix_eas(Player *p, int32_t *out, int n, int gain) { // 22050 -> 44100, linear
    for (int i = 0; i < n; i++) {
        if (p->buf_i >= p->buf_n && !eas_fill(p)) return i;
        int16_t *s = p->buf + p->buf_i * 2;
        if (!p->half) {
            out[i * 2] += (p->prev[0] + s[0]) / 2 * gain >> 12;
            out[i * 2 + 1] += (p->prev[1] + s[1]) / 2 * gain >> 12;
            p->half = 1;
        } else {
            out[i * 2] += s[0] * gain >> 12;
            out[i * 2 + 1] += s[1] * gain >> 12;
            p->prev[0] = s[0]; p->prev[1] = s[1];
            p->half = 0; p->buf_i++;
        }
    }
    return n;
}

// ---------------------------------------------------------------- TinySoundFont

static void tsf_events(Player *p, int notes) {
    for (; p->msg && p->tsf_ms >= p->msg->time; p->msg = p->msg->next) {
        tml_message *m = p->msg;
        switch (m->type) {
            case TML_PROGRAM_CHANGE: tsf_channel_set_presetnumber(p->synth, m->channel, m->program, m->channel == 9); break;
            case TML_NOTE_ON: if (notes) tsf_channel_note_on(p->synth, m->channel, m->key, m->velocity / 127.0f); break;
            case TML_NOTE_OFF: if (notes) tsf_channel_note_off(p->synth, m->channel, m->key); break;
            case TML_PITCH_BEND: tsf_channel_set_pitchwheel(p->synth, m->channel, m->pitch_bend); break;
            case TML_CONTROL_CHANGE: tsf_channel_midi_control(p->synth, m->channel, m->control, m->control_value); break;
        }
    }
}
static int tsf_open(Player *p) {
    if (!(p->msgs = tml_load_memory(p->data, p->len))) return 0;
    if (!(p->synth = tsf_copy(g_sf2))) return 0;
    tsf_set_output(p->synth, TSF_STEREO_INTERLEAVED, JL_AUDIO_RATE, 0);
    tsf_channel_set_bank_preset(p->synth, 9, 128, 0);
    unsigned len = 0;
    tml_get_info(p->msgs, NULL, NULL, NULL, NULL, &len);
    p->duration = len * 1000LL; p->msg = p->msgs; p->kind = K_TSF;
    return 1;
}
static int mix_tsf(Player *p, int32_t *out, int n, int gain) {
    float tmp[2 * 64];
    int done = 0;
    if (p->seek >= 0) {
        tsf_reset(p->synth);
        tsf_channel_set_bank_preset(p->synth, 9, 128, 0);
        p->msg = p->msgs; p->tsf_ms = p->seek / 1000.0; p->seek = -1;
        tsf_events(p, 0);
    }
    while (done < n) {
        if (!p->msg && p->tsf_ms * 1000 >= p->duration) return done;
        int k = n - done < 64 ? n - done : 64;
        tsf_events(p, 1);
        tsf_render_float(p->synth, tmp, k, 0);
        for (int i = 0; i < k * 2; i++) out[done * 2 + i] += (int32_t)(tmp[i] * 8 * gain); // 32768 / 4096
        p->tsf_ms += k * 1000.0 / JL_AUDIO_RATE;
        p->time = (int64_t)(p->tsf_ms * 1000);
        done += k;
    }
    return done;
}

// ---------------------------------------------------------------- PCM

static const int IMA_STEP[89] = {7,8,9,10,11,12,13,14,16,17,19,21,23,25,28,31,34,37,41,45,50,55,60,66,73,80,88,97,107,118,130,143,157,173,190,209,230,253,279,307,337,371,408,449,494,544,598,658,724,796,876,963,1060,1166,1282,1411,1552,1707,1878,2066,2272,2499,2749,3024,3327,3660,4026,4428,4871,5358,5894,6484,7132,7845,8630,9493,10442,11487,12635,13899,15289,16818,18500,20350,22385,24623,27086,29794,32767};
static const int IMA_IDX[8] = {-1,-1,-1,-1,2,4,6,8};
static int ima(int nib, int *pred, int *idx) {
    int st = IMA_STEP[*idx], d = st >> 3;
    if (nib & 1) d += st >> 2;
    if (nib & 2) d += st >> 1;
    if (nib & 4) d += st;
    *pred += nib & 8 ? -d : d;
    if (*pred > 32767) *pred = 32767; else if (*pred < -32768) *pred = -32768;
    *idx += IMA_IDX[nib & 7];
    if (*idx < 0) *idx = 0; else if (*idx > 88) *idx = 88;
    return *pred;
}
static int law(int v, int alaw) {
    if (alaw) { v ^= 0x55; int e = v >> 4 & 7, m = (v & 15) << 4 | 8; if (e) m = (m + 256) << (e - 1); return v & 128 ? m : -m; }
    v = ~v; int t = (((v & 15) << 3) + 132) << (v >> 4 & 7); return v & 128 ? 132 - t : t - 132;
}
#define U16(p) ((p)[0] | (p)[1] << 8)
#define U32(p) ((uint32_t)U16(p) | (uint32_t)U16((p) + 2) << 16)
static int wav_open(Player *p) {
    const uint8_t *d = p->data, *fmt = NULL, *pcm = NULL;
    uint32_t n = 0, fl = 0;
    if (p->len < 44 || memcmp(d, "RIFF", 4) || memcmp(d + 8, "WAVE", 4)) return 0;
    for (int64_t i = 12; i + 8 <= p->len;) {
        uint32_t sz = U32(d + i + 4), room = (uint32_t)(p->len - i - 8);
        if (!memcmp(d + i, "fmt ", 4) && room >= 16) { fmt = d + i + 8; fl = sz; }
        else if (!memcmp(d + i, "data", 4)) { pcm = d + i + 8; n = sz > room ? room : sz; break; } // sizes are often wrong
        i += 8 + (int64_t)sz + (sz & 1);
    }
    if (!fmt || !pcm) return 0;
    int tag = U16(fmt), ch = U16(fmt + 2), align = U16(fmt + 12), bits = U16(fmt + 14);
    uint32_t rate = U32(fmt + 4);
    (void)fl;
    if (ch < 1 || ch > 2 || rate < 1000 || rate > 192000) return 0;
    int frames;
    int16_t *o;
    if ((tag == 1 && (bits == 8 || bits == 16)) || ((tag == 6 || tag == 7) && bits == 8)) {
        frames = n / (ch * bits / 8);
        if (!(o = malloc((size_t)frames * ch * 2 + 4))) return 0;
        for (int i = 0; i < frames * ch; i++)
            o[i] = tag != 1 ? law(pcm[i], tag == 6) : bits == 8 ? (pcm[i] - 128) * 256 : (int16_t)U16(pcm + i * 2);
    } else if (tag == 17 && bits == 4 && align > 4 * ch) {
        int per = (align - 4 * ch) * 2 / ch + 1, blocks = (n + align - 1) / align, f = 0;
        if (!(o = malloc(((size_t)blocks * per + 8) * ch * 2))) return 0;
        for (uint32_t b = 0; b + 4 * ch < n; b += align) {
            const uint8_t *q = pcm + b;
            int end = n - b < (uint32_t)align ? (int)(n - b) : align, pr[2], ix[2];
            for (int c = 0; c < ch; c++) { pr[c] = (int16_t)U16(q + c * 4); ix[c] = q[c * 4 + 2] > 88 ? 88 : q[c * 4 + 2]; o[f * ch + c] = pr[c]; }
            f++;
            for (int i = 4 * ch; i + 4 * ch <= end || (ch == 1 && i < end); i += 4 * ch) {
                int cnt = 0;
                for (int c = 0; c < ch; c++) { cnt = 0; for (int k = 0; k < 4 && i + c * 4 + k < end; k++) {
                    int v = q[i + c * 4 + k];
                    o[(f + cnt++) * ch + c] = ima(v & 15, &pr[c], &ix[c]);
                    o[(f + cnt++) * ch + c] = ima(v >> 4, &pr[c], &ix[c]);
                } }
                f += cnt;
            }
        }
        frames = f;
    } else return 0;
    p->pcm = o; p->frames = frames; p->channels = ch; p->rate = rate;
    return 1;
}
static int pcm_ready(Player *p) {
    p->kind = K_PCM;
    p->duration = p->frames * 1000000LL / p->rate;
    return p->frames > 0;
}
static int mix_pcm(Player *p, int32_t *out, int n, int gain) {
    if (p->seek >= 0) { p->pos = p->seek * (double)p->rate / 1e6; p->seek = -1; }
    double step = p->rate / (double)JL_AUDIO_RATE;
    int i, ch = p->channels, r = ch - 1;
    for (i = 0; i < n; i++, p->pos += step) {
        int k = (int)p->pos;
        if (k >= p->frames) break;
        int m = k + 1 < p->frames ? k + 1 : k, f = (int)((p->pos - k) * 4096);
        int a = p->pcm[k * ch], b = p->pcm[m * ch], c = p->pcm[k * ch + r], d = p->pcm[m * ch + r];
        out[i * 2] += (a + ((b - a) * f >> 12)) * gain >> 12;
        out[i * 2 + 1] += (c + ((d - c) * f >> 12)) * gain >> 12;
    }
    p->time = (int64_t)(p->pos * 1e6 / p->rate);
    return i;
}

// ---------------------------------------------------------------- mixer

void jl_audio_render(int16_t *out, int frames) {
    static int32_t acc[2 * 4096];
    while (frames > 0) {
        int n = frames < 4096 ? frames : 4096;
        memset(acc, 0, sizeof(int32_t) * 2 * n);
        pthread_mutex_lock(&g_lock);
        for (Player *p = g_players; p && !g_paused; p = p->next) {
            int gain = (int)(p->volume * g_volume * 4096), done = 0, guard = 0;
            while (p->playing && done < n && guard++ < 64) {
                int32_t *o = acc + done * 2;
                int k = n - done;
                done += p->kind == K_EAS ? mix_eas(p, o, k, gain) : p->kind == K_TSF ? mix_tsf(p, o, k, gain) : mix_pcm(p, o, k, gain);
                if (done < n) { // reached the end
                    int again = p->loops < 0 || --p->left > 0;
                    int ms = (int)((p->duration > 0 ? p->duration : p->time) / 1000);
                    p->seek = 0;
                    if (!again) p->playing = 0;
                    jl_post_event(JL_EV_MEDIA_END, p->id, again, ms, NULL);
                }
            }
        }
        pthread_mutex_unlock(&g_lock);
        for (int i = 0; i < n * 2; i++) { int v = acc[i]; out[i] = v > 32767 ? 32767 : v < -32768 ? -32768 : v; }
        out += n * 2; frames -= n;
    }
}
void jl_audio_set_paused(int v) { pthread_mutex_lock(&g_lock); g_paused = v; pthread_mutex_unlock(&g_lock); }
void jl_audio_set_volume(float v) { pthread_mutex_lock(&g_lock); g_volume = v < 0 ? 0 : v > 1 ? 1 : v; pthread_mutex_unlock(&g_lock); }

static void player_free(Player *p) {
    eas_close(p);
    if (p->synth) tsf_close(p->synth);
    if (p->msgs) tml_free(p->msgs);
    free(p->pcm); free(p->data); free(p);
}
void jl_audio_stop_all(void) {
    pthread_mutex_lock(&g_lock);
    Player *l = g_players;
    g_players = NULL;
    g_paused = 0;
    pthread_mutex_unlock(&g_lock);
    while (l) { Player *n = l->next; player_free(l); l = n; }
    jl_plat_audio_stop();
}
void jl_audio_set_soundbank(const char *path) {
    if (g_sf2) { tsf_close(g_sf2); g_sf2 = NULL; }
    g_dls = NULL; // EAS keeps DLS collections for the life of the process
    if (!path || !*path) return;
    size_t n = strlen(path);
    if (n > 4 && !strcasecmp(path + n - 4, ".sf2")) { g_sf2 = tsf_load_filename(path); return; }
    FILE *f = fopen(path, "rb");
    if (!f) return;
    Player t = {0};
    fseek(f, 0, SEEK_END); t.len = (int)ftell(f); rewind(f);
    if (t.len > 0 && (t.data = malloc(t.len)) && fread(t.data, 1, t.len, f) == (size_t)t.len && EAS_Init(&t.eas) == EAS_SUCCESS) {
        EAS_FILE ef = {&t, file_read, file_size};
        if (EAS_LoadDLSCollection(t.eas, NULL, &ef) == EAS_SUCCESS) EAS_GetGlobalDLSLib(t.eas, &g_dls);
        EAS_Shutdown(t.eas);
    }
    free(t.data);
    fclose(f);
}

static int is_midi(const uint8_t *d, int n) { return n > 22 && (!memcmp(d, "MThd", 4) || (!memcmp(d, "RIFF", 4) && !memcmp(d + 8, "RMID", 4))); }
static int is_compressed(const uint8_t *d, int n) {
    return n > 8 && (!memcmp(d, "ID3", 3) || (d[0] == 0xFF && (d[1] & 0xE0) == 0xE0) || !memcmp(d, "#!AMR", 5) || !memcmp(d + 4, "ftyp", 4) || !memcmp(d, "OggS", 4));
}
static int platform_open(Player *p) {
    p->frames = jl_plat_audio_decode(p->data, p->len, &p->pcm, &p->channels, &p->rate);
    return p->frames > 0;
}
static int player_new(const uint8_t *data, int len) {
    Player *p = calloc(1, sizeof *p);
    if (!p) return 0;
    p->volume = 1; p->loops = p->left = 1; p->seek = -1;
    int ok = 0;
    if (!data) { // device://midi
        ok = eas_setup(p) && EAS_OpenMIDIStream(p->eas, &p->midi, NULL) == EAS_SUCCESS;
        p->duration = -1; p->playing = ok;
    } else if (len > 0 && (p->data = malloc(len))) {
        memcpy(p->data, data, len);
        p->len = len;
        if (g_sf2 && is_midi(data, len)) ok = tsf_open(p);
        if (!ok && (wav_open(p) || (is_compressed(data, len) && platform_open(p)))) ok = pcm_ready(p);
        if (!ok) { ok = eas_open(p); if (!ok) eas_close(p); }
        if (!ok && platform_open(p)) ok = pcm_ready(p);
    }
    if (!ok) { player_free(p); return 0; }
    pthread_mutex_lock(&g_lock);
    p->id = g_next_id++;
    p->next = g_players; g_players = p;
    int id = p->id;
    pthread_mutex_unlock(&g_lock);
    if (p->playing) jl_plat_audio_start();
    return id;
}

// ---------------------------------------------------------------- javax.microedition.media.NativeAudio

#define INT(i) env->localvar_getInt(runtime->localvar, i)
#define NATIVE(name) static s32 n_##name(Runtime *runtime, JClass *clazz)
#define WITH(code) do { pthread_mutex_lock(&g_lock); for (Player *p = g_players; p; p = p->next) if (p->id == id) { code; break; } pthread_mutex_unlock(&g_lock); } while (0)
#define BEGIN JniEnv *env = runtime->jnienv; (void)clazz; int id = INT(0); (void)id
#define DONE return RUNTIME_STATUS_NORMAL

NATIVE(create) {
    JniEnv *env = runtime->jnienv; (void)clazz;
    Instance *a = env->localvar_getRefer(runtime->localvar, 0);
    env->push_int(runtime->stack, a ? player_new((uint8_t *)jarray_body(a), jarray_length(a)) : player_new(NULL, 0));
    DONE;
}
NATIVE(start) { BEGIN; WITH(if (!p->playing) { p->left = p->loops; p->playing = 1; }); jl_plat_audio_start(); DONE; }
NATIVE(stop) { BEGIN; WITH(p->playing = 0); DONE; }
NATIVE(close) {
    BEGIN;
    pthread_mutex_lock(&g_lock);
    Player **q = &g_players, *p = NULL;
    while (*q && (*q)->id != id) q = &(*q)->next;
    if ((p = *q)) *q = p->next;
    pthread_mutex_unlock(&g_lock);
    if (p) player_free(p);
    DONE;
}
NATIVE(setLoopCount) { BEGIN; int v = INT(1); WITH(p->loops = p->left = v < 0 ? -1 : v); DONE; }
NATIVE(setVolume) { BEGIN; int v = INT(1); WITH(p->volume = v / 100.0f * v / 100.0f * 0.3f + v / 100.0f * 0.7f); DONE; }
NATIVE(getDuration) { BEGIN; int64_t v = -1; WITH(v = p->duration); env->push_long(runtime->stack, v); DONE; }
NATIVE(getTime) { BEGIN; int64_t v = -1; WITH(v = p->seek >= 0 ? p->seek : p->time); env->push_long(runtime->stack, v); DONE; }
NATIVE(setTime) {
    BEGIN;
    int64_t v = env->localvar_getLong_2slot(runtime->localvar, 1);
    WITH(if (v < 0) v = 0; if (p->duration >= 0 && v > p->duration) v = p->duration; p->seek = v; p->buf_n = p->buf_i = 0);
    env->push_long(runtime->stack, v);
    DONE;
}
NATIVE(writeMidi) {
    BEGIN;
    Instance *a = env->localvar_getRefer(runtime->localvar, 1);
    int off = INT(2), n = INT(3), ok = 0;
    if (a && off >= 0 && n > 0 && (int64_t)off + n <= jarray_length(a))
        WITH(if (p->midi) ok = EAS_WriteMIDIStream(p->eas, p->midi, (EAS_U8 *)jarray_body(a) + off, n) == EAS_SUCCESS);
    env->push_int(runtime->stack, ok ? n : -1);
    DONE;
}
#define CLS "javax/microedition/media/NativeAudio"
static java_native_method g_methods[] = {
    {CLS, "create", "([B)I", n_create}, {CLS, "start", "(I)V", n_start}, {CLS, "stop", "(I)V", n_stop},
    {CLS, "close", "(I)V", n_close}, {CLS, "setLoopCount", "(II)V", n_setLoopCount}, {CLS, "setVolume", "(II)V", n_setVolume},
    {CLS, "getDuration", "(I)J", n_getDuration}, {CLS, "getTime", "(I)J", n_getTime}, {CLS, "setTime", "(IJ)J", n_setTime},
    {CLS, "writeMidi", "(I[BII)I", n_writeMidi},
};
void jl_audio_register(MiniJVM *jvm) { native_reg_lib(jvm, g_methods, sizeof g_methods / sizeof *g_methods); }
