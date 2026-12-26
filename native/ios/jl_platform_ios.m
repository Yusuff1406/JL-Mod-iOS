// iOS implementations of the platform hooks: fonts, images, OpenGL ES contexts and sound.
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreText/CoreText.h>
#import <ImageIO/ImageIO.h>
#import <OpenGLES/EAGL.h>
#import <UIKit/UIKit.h>
#include "jl_audio.h"
#include "jl_gfx.h"
#include "jl_gl.h"
#include "jl_platform_ios.h"

// ---------------------------------------------------------------- fonts

typedef struct { CTFontRef font; int fakeItalic; } JLFont;

void *jl_plat_font_open(int face, int style, float px, float *ascent, float *descent) {
    @autoreleasepool {
        BOOL bold = style & 1, italic = style & 2;
        NSString *name = face == 32 ? (bold ? @"Menlo-Bold" : @"Menlo-Regular") : (bold ? @"HelveticaNeue-Bold" : @"HelveticaNeue");
        // Menlo is wider than the monospaced Android font at the same size
        CTFontRef f = CTFontCreateWithName((__bridge CFStringRef)name, face == 32 ? px * 0.95f : px, NULL);
        if (!f) return NULL;
        if (italic) {
            CTFontRef i = CTFontCreateCopyWithSymbolicTraits(f, 0, NULL, kCTFontItalicTrait, kCTFontItalicTrait);
            if (i) { CFRelease(f); f = i; }
        }
        *ascent = (float)CTFontGetAscent(f);
        *descent = (float)CTFontGetDescent(f);
        JLFont *o = calloc(1, sizeof *o);
        o->font = f;
        return o;
    }
}

void jl_plat_font_close(void *p) {
    JLFont *f = p;
    if (!f) return;
    CFRelease(f->font);
    free(f);
}

int jl_plat_font_glyph(void *p, uint32_t cp, JLGlyph *out) {
    @autoreleasepool {
        JLFont *f = p;
        UniChar u[2]; CGGlyph g[2] = {0, 0};
        CFIndex n = 1;
        if (cp > 0xFFFF) { u[0] = 0xD800 | ((cp - 0x10000) >> 10); u[1] = 0xDC00 | (cp & 0x3FF); n = 2; } else u[0] = (UniChar)cp;
        CTFontRef font = (CTFontRef)CFRetain(f->font);
        if (!CTFontGetGlyphsForCharacters(font, u, g, n) || !g[0]) {
            NSString *s = [NSString stringWithCharacters:u length:n];
            CTFontRef other = CTFontCreateForString(font, (__bridge CFStringRef)s, CFRangeMake(0, n));
            if (other) { CFRelease(font); font = other; }
            CTFontGetGlyphsForCharacters(font, u, g, n);
        }
        CGSize adv; CGRect box;
        CTFontGetAdvancesForGlyphs(font, kCTFontOrientationHorizontal, g, &adv, 1);
        CTFontGetBoundingRectsForGlyphs(font, kCTFontOrientationHorizontal, g, &box, 1);
        out->advance = roundf((float)adv.width);
        out->a = NULL; out->w = out->h = out->left = out->top = 0;
        if (!CGRectIsEmpty(box) && g[0]) {
            int x0 = (int)floor(CGRectGetMinX(box)) - 1, x1 = (int)ceil(CGRectGetMaxX(box)) + 1;
            int y0 = (int)floor(CGRectGetMinY(box)) - 1, y1 = (int)ceil(CGRectGetMaxY(box)) + 1;
            int w = x1 - x0, h = y1 - y0;
            uint8_t *a = calloc(w, h);
            CGContextRef c = CGBitmapContextCreate(a, w, h, 8, w, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
            if (c) {
                CGContextSetAllowsFontSubpixelPositioning(c, false);
                CGContextSetShouldSmoothFonts(c, false);
                CGPoint at = CGPointMake(-x0, -y0);
                CTFontDrawGlyphs(font, g, &at, 1, c);
                CGContextRelease(c);
                out->a = a; out->w = w; out->h = h; out->left = x0; out->top = y1;
            } else free(a);
        }
        CFRelease(font);
        return 1;
    }
}

// ---------------------------------------------------------------- images the built-in decoder does not know

JLSurface *jl_plat_decode_image(const uint8_t *data, int len) {
    @autoreleasepool {
        NSData *d = [NSData dataWithBytesNoCopy:(void *)data length:len freeWhenDone:NO];
        CGImageSourceRef src = CGImageSourceCreateWithData((__bridge CFDataRef)d, NULL);
        if (!src) return NULL;
        CGImageRef img = CGImageSourceCreateImageAtIndex(src, 0, NULL);
        CFRelease(src);
        if (!img) return NULL;
        int w = (int)CGImageGetWidth(img), h = (int)CGImageGetHeight(img);
        JLSurface *s = jl_surface_new(w, h, 0);
        CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
        CGContextRef c = s ? CGBitmapContextCreate(s->px, w, h, 8, w * 4, rgb, (CGBitmapInfo)kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little) : NULL;
        CGColorSpaceRelease(rgb);
        if (c) {
            CGContextDrawImage(c, CGRectMake(0, 0, w, h), img);
            CGContextRelease(c);
            for (int i = 0; i < w * h; i++) { // the core keeps straight alpha
                uint32_t v = s->px[i], a = v >> 24;
                if (a && a < 255) {
                    uint32_t r = ((v >> 16 & 255) * 255 + a / 2) / a, g = ((v >> 8 & 255) * 255 + a / 2) / a, b = ((v & 255) * 255 + a / 2) / a;
                    s->px[i] = a << 24 | (r > 255 ? 255 : r) << 16 | (g > 255 ? 255 : g) << 8 | (b > 255 ? 255 : b);
                }
            }
            jl_surface_update_opaque(s);
        }
        CGImageRelease(img);
        return s;
    }
}

// ---------------------------------------------------------------- OpenGL ES

void *jl_gl_create(int api) {
    EAGLContext *c = [[EAGLContext alloc] initWithAPI:api == 2 ? kEAGLRenderingAPIOpenGLES2 : kEAGLRenderingAPIOpenGLES1];
    return c ? (void *)CFBridgingRetain(c) : NULL;
}
void *jl_gl_current(void) { return (__bridge void *)[EAGLContext currentContext]; }
void jl_gl_make_current(void *ctx) { [EAGLContext setCurrentContext:(__bridge EAGLContext *)ctx]; }
void jl_gl_destroy(void *ctx) { if (ctx) CFRelease(ctx); }

// ---------------------------------------------------------------- sound output

static AVAudioEngine *g_engine;
static NSMutableArray *g_observers;
static BOOL g_wanted, g_silent_switch;

void jl_ios_set_respects_silent_switch(int on) { g_silent_switch = on != 0; }

static void start_engine(void) {
    if (!g_wanted) return;
    NSError *error = nil;
    AVAudioSession *session = AVAudioSession.sharedInstance;
    if (g_silent_switch) [session setCategory:AVAudioSessionCategoryAmbient error:&error];
    else [session setCategory:AVAudioSessionCategoryPlayback withOptions:AVAudioSessionCategoryOptionMixWithOthers error:&error];
    [session setActive:YES error:&error];
    if (!g_engine) {
        g_engine = [AVAudioEngine new];
        AVAudioFormat *format = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:JL_AUDIO_RATE channels:2];
        AVAudioSourceNode *node = [[AVAudioSourceNode alloc] initWithFormat:format renderBlock:^OSStatus(BOOL *silence, const AudioTimeStamp *ts, AVAudioFrameCount frames, AudioBufferList *out) {
            int16_t mix[2 * 512];
            float *l = out->mBuffers[0].mData, *r = out->mNumberBuffers > 1 ? out->mBuffers[1].mData : l;
            for (AVAudioFrameCount at = 0; at < frames;) {
                int n = (int)MIN(frames - at, 512);
                jl_audio_render(mix, n);
                for (int i = 0; i < n; i++) { l[at + i] = mix[2 * i] / 32768.0f; r[at + i] = mix[2 * i + 1] / 32768.0f; }
                at += n;
            }
            return noErr;
        }];
        [g_engine attachNode:node];
        [g_engine connect:node to:g_engine.mainMixerNode format:format];
    }
    if (!g_engine.isRunning && ![g_engine startAndReturnError:&error]) printf("[Audio] %s\n", error.localizedDescription.UTF8String);
}

void jl_plat_audio_start(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (g_wanted) return;
        g_wanted = YES;
        start_engine();
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        g_observers = [NSMutableArray new];
        // Headphones were (un)plugged, or a phone call ended
        [g_observers addObject:[center addObserverForName:AVAudioEngineConfigurationChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { start_engine(); }]];
        [g_observers addObject:[center addObserverForName:AVAudioSessionInterruptionNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
            if ([n.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue] == AVAudioSessionInterruptionTypeEnded) start_engine();
        }]];
        [g_observers addObject:[center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { start_engine(); }]];
    });
}

void jl_plat_audio_stop(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        g_wanted = NO;
        for (id o in g_observers) [NSNotificationCenter.defaultCenter removeObserver:o];
        g_observers = nil;
        [g_engine stop];
        g_engine = nil;
        [AVAudioSession.sharedInstance setActive:NO withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:nil];
    });
}

// ---------------------------------------------------------------- decoding MP3, AAC, AMR and so on

typedef struct { const uint8_t *data; SInt64 length; } JLMemory;
static OSStatus memory_read(void *ctx, SInt64 pos, UInt32 want, void *buf, UInt32 *got) {
    JLMemory *m = ctx;
    if (pos >= m->length) { *got = 0; return noErr; }
    *got = (UInt32)MIN((SInt64)want, m->length - pos);
    memcpy(buf, m->data + pos, *got);
    return noErr;
}
static SInt64 memory_size(void *ctx) { return ((JLMemory *)ctx)->length; }

int jl_plat_audio_decode(const uint8_t *data, int len, int16_t **pcm, int *channels, int *rate) {
    if (len < 8) return 0;
    AudioFileTypeID hint = 0;
    if (!memcmp(data, "#!AMR", 5)) hint = kAudioFileAMRType;
    else if (!memcmp(data, "ID3", 3) || (data[0] == 0xFF && (data[1] & 0xE6) == 0xE2)) hint = kAudioFileMP3Type;
    else if (data[0] == 0xFF && (data[1] & 0xF6) == 0xF0) hint = kAudioFileAAC_ADTSType;
    else if (!memcmp(data + 4, "ftyp3g", 6)) hint = kAudioFile3GPType;
    else if (!memcmp(data + 4, "ftyp", 4)) hint = kAudioFileMPEG4Type;
    JLMemory m = {data, len};
    AudioFileID file = NULL; ExtAudioFileRef ext = NULL;
    if (AudioFileOpenWithCallbacks(&m, memory_read, NULL, memory_size, NULL, hint, &file) != noErr) return 0;
    int16_t *out = NULL; int total = 0, cap = 0;
    if (ExtAudioFileWrapAudioFileID(file, false, &ext) == noErr) {
        AudioStreamBasicDescription in = {0}, pcmf = {0};
        UInt32 size = sizeof in;
        ExtAudioFileGetProperty(ext, kExtAudioFileProperty_FileDataFormat, &size, &in);
        int ch = in.mChannelsPerFrame >= 2 ? 2 : 1;
        pcmf.mSampleRate = in.mSampleRate > 0 ? in.mSampleRate : 44100;
        pcmf.mFormatID = kAudioFormatLinearPCM;
        pcmf.mFormatFlags = kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked;
        pcmf.mBitsPerChannel = 16; pcmf.mChannelsPerFrame = ch; pcmf.mFramesPerPacket = 1;
        pcmf.mBytesPerFrame = pcmf.mBytesPerPacket = 2 * ch;
        if (ExtAudioFileSetProperty(ext, kExtAudioFileProperty_ClientDataFormat, sizeof pcmf, &pcmf) == noErr) {
            for (;;) {
                if (total + 4096 > cap) { cap = cap ? cap * 2 : 65536; out = realloc(out, (size_t)cap * 2 * ch); }
                AudioBufferList list = {1, {{(UInt32)ch, (UInt32)((cap - total) * 2 * ch), out + (size_t)total * ch}}};
                UInt32 frames = cap - total;
                if (ExtAudioFileRead(ext, &frames, &list) != noErr || !frames) break;
                total += frames;
            }
            *channels = ch; *rate = (int)pcmf.mSampleRate;
        }
        ExtAudioFileDispose(ext);
    }
    AudioFileClose(file);
    if (!total) { free(out); return 0; }
    *pcm = out;
    return total;
}
