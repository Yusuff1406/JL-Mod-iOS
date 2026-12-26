package javax.microedition.media;

/** Players of native/audio/jl_audio.c. Times are in microseconds, volume is 0..100. */
final class NativeAudio {
	private NativeAudio() {}
	/** Null data opens the interactive MIDI device; 0 means an unsupported format. */
	static native int create(byte[] data);
	static native void start(int id);
	static native void stop(int id);
	static native void close(int id);
	static native void setLoopCount(int id, int count);
	static native void setVolume(int id, int level);
	static native long getDuration(int id);
	static native long getTime(int id);
	static native long setTime(int id, long time);
	static native int writeMidi(int id, byte[] data, int offset, int length);
}
