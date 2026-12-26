# Headless Linux build of the emulator core, used for tests
N := ../native
O := build
EAS := -DUNIFIED_DEBUG_MESSAGES -DEAS_WT_SYNTH -D_IMELODY_PARSER -D_RTTTL_PARSER -D_OTA_PARSER -D_XMF_PARSER -DNUM_OUTPUT_CHANNELS=2 \
 -D_SAMPLE_RATE_22050 -DMAX_SYNTH_VOICES=64 -D_16_BIT_SAMPLES -D_FILTER_ENABLED -DDLS_SYNTHESIZER -D_REVERB_ENABLED \
 -DFILE_HEADER_SEARCH -DMMAPI_SUPPORT -DJET_INTERFACE -Dfalse=0 -D_CHORUS_ENABLED
INC := -I$(N)/core -I$(N)/audio -I$(N)/micro3d -I$(N)/m3g -I$(N)/m3g/inc -I$(N)/minijvm/jvm -I$(N)/minijvm/utils -I$(N)/minijvm/utils/https -I$(N)/minijvm/utils/sljit -I$(N)/minijvm/utils/mimalloc/include \
 -I$(N)/minijvm/utils/https/mbedtls/include -I$(N)/sonivox/include -I$(N)/sonivox/host_src -I$(N)/sonivox/lib_src -I$(N) -I.
CFLAGS := -std=gnu11 -g $(OPT) -w -DNDEBUG -DJL_NO_JIT -DM3G_TARGET_GENERIC $(EAS) $(INC)
OPT ?= -O2
SRC := $(wildcard $(N)/core/*.c $(N)/audio/*.c $(N)/micro3d/*.c $(N)/m3g/*.c $(N)/m3g/src/m3g_core.c $(N)/m3g/src/m3g_ios.c $(N)/m3g/src/m3g_ios_gl.c $(N)/minijvm/jvm/*.c $(N)/minijvm/utils/*.c \
 $(N)/minijvm/utils/https/*.c $(N)/minijvm/utils/https/mbedtls/library/*.c $(N)/sonivox/host_src/*.c $(N)/sonivox/lib_src/*.c) $(N)/minijvm/utils/mimalloc/src/static.c main.c host_platform.c host_gles1.c
OBJ := $(patsubst %.c,$(O)/%.o,$(subst ../,,$(SRC)))
WRAP := glClearColorx glClearDepthx glColor4x glFogxv glTexEnvx glTexParameterx glOrthox glClientActiveTexture glVertexPointer glTexCoordPointer glDrawArrays glDrawElements eglChooseConfig eglCreateContext eglMakeCurrent
$(O)/jlhost: $(OBJ)
	$(CC) -o $@ $^ $(OPT) $(WRAP:%=-Wl,--wrap=%) -lEGL -lGLESv1_CM -lGLESv2 -lz -lm -lpthread -ldl
$(O)/native/%.o: ../native/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -MMD -c $< -o $@
$(O)/%.o: %.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -MMD -c $< -o $@
-include $(OBJ:.o=.d)
