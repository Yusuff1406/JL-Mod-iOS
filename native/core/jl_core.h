// Public interface between the emulator core and the application shell.
#ifndef JL_CORE_H
#define JL_CORE_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

enum JLEventType {
    JL_EV_KEY_PRESSED = 0, JL_EV_KEY_REPEATED = 1, JL_EV_KEY_RELEASED = 2,
    JL_EV_POINTER_PRESSED = 3, JL_EV_POINTER_DRAGGED = 4, JL_EV_POINTER_RELEASED = 5,
    JL_EV_COMMAND = 10,       // a = screen id, b = command index
    JL_EV_ITEM_COMMAND = 11,  // a = screen id, b = item index, c = command index (-1: default)
    JL_EV_LIST_SELECT = 12,   // a = screen id, b = element, c = selected
    JL_EV_ITEM_CHOICE = 13,   // a = screen id, b = item index, c = element << 1 | selected
    JL_EV_ITEM_TEXT = 14,     // a = screen id, b = item index, text
    JL_EV_ITEM_VALUE = 15,    // a = screen id, b = item index, c = value
    JL_EV_ITEM_DATE = 16,     // a = screen id, b = item index, text = millis
    JL_EV_ITEM_POINTER = 17,  // a = screen id, b = item index | kind << 16, c = x << 16 | y
    JL_EV_ALERT_DISMISSED = 18,
    JL_EV_PAUSE = 30, JL_EV_RESUME = 31, JL_EV_STOP = 32,
    JL_EV_MEDIA_END = 40,     // a = player id
    JL_EV_FPS_LIMIT = 50      // a = limit
};

typedef struct JLCallbacks {
    void (*ui)(const char *json);             // screen description; called on a JVM thread
    void (*platform_request)(const char *url);
    void (*vibrate)(int ms);
} JLCallbacks;

void jl_set_callbacks(const JLCallbacks *cb);

/// Runs a MIDlet and blocks until it exits. `props` holds "key: value" lines.
/// Returns 0 on a normal exit.
int jl_run(const char *res_dir, const char *data_dir, const char *jar_path, const char *main_class, const char *props);
int jl_is_running(void);
void jl_request_stop(void);

void jl_post_event(int type, int a, int b, int c, const char *text);

/// Last presented frame. Returns its number (0: none yet); locks until jl_frame_unlock.
uint64_t jl_frame_lock(const uint32_t **pixels, int *w, int *h);
void jl_frame_unlock(void);
uint64_t jl_frame_number(void);

/// Copies a J2ME image as 0xAARRGGBB; the caller frees the result.
uint32_t *jl_image_copy(int64_t handle, int *w, int *h);

#ifdef __cplusplus
}
#endif
#endif
