package ru.woesss.j2me.micro3d;

import java.nio.Buffer;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.FloatBuffer;
import java.nio.IntBuffer;

import org.mini.reflect.ReflectArray;

/** Buffers backed by arrays: the VM does not move them, so GL can read them by address. */
public class BufferUtils {
	private BufferUtils() {}
	public static IntBuffer createIntBuffer(int n) { return IntBuffer.allocate(n); }
	public static FloatBuffer createFloatBuffer(int n) { return FloatBuffer.allocate(n); }
	public static ByteBuffer createByteBuffer(int n) { return ByteBuffer.allocate(n).order(ByteOrder.nativeOrder()); }

	static long getAddress(Buffer b) {
		if (b == null) return 0;
		Object array = b instanceof FloatBuffer ? ((FloatBuffer) b).array()
				: b instanceof ByteBuffer ? ((ByteBuffer) b).array() : ((IntBuffer) b).array();
		return ReflectArray.getBodyPtr(array);
	}
}
