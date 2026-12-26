package javax.microedition.media;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;

import javax.microedition.io.Connector;
import javax.microedition.media.protocol.DataSource;
import javax.microedition.media.protocol.SourceStream;
import javax.microedition.media.tone.ToneManager;
import javax.microedition.shell.AppClassLoader;

public class Manager {
	public static final String TONE_DEVICE_LOCATOR = "device://tone";
	public static final String MIDI_DEVICE_LOCATOR = "device://midi";
	private static final TimeBase TIME = new TimeBase() {
		public long getTime() { return System.nanoTime() / 1000; }
	};

	private Manager() {}

	public static Player createPlayer(InputStream stream, String type) throws IOException, MediaException {
		if (stream == null) throw new IllegalArgumentException();
		return create(readAll(stream), type);
	}

	private static Player create(byte[] data, String type) {
		if (data.length > 8 && data[0] == 'M' && data[1] == 'M' && data[2] == 'M' && data[3] == 'D') {
			try { // Yamaha SMAF ringtones
				data = new MMFConverter().convertToMDI(data);
			} catch (Exception e) {
				System.out.println("[Media] MMF: " + e);
			}
		}
		return new MicroPlayer(data, type == null ? "audio/midi" : type);
	}

	public static Player createPlayer(String locator) throws IOException, MediaException {
		if (locator == null) throw new IllegalArgumentException();
		if (TONE_DEVICE_LOCATOR.equals(locator)) return new TonePlayer();
		if (MIDI_DEVICE_LOCATOR.equals(locator)) return new MidiDevicePlayer();
		String type = typeOf(locator);
		if (locator.startsWith("resource:")) {
			byte[] data = AppClassLoader.getResourceAsBytes(locator.substring(9));
			if (data == null) throw new IOException("Not found: " + locator);
			return create(data, type);
		}
		if (locator.startsWith("capture:") || locator.indexOf(':') < 0) throw new MediaException("Unsupported locator: " + locator);
		return create(readAll(Connector.openInputStream(locator)), type);
	}

	public static Player createPlayer(DataSource source) throws IOException, MediaException {
		if (source == null) throw new IllegalArgumentException();
		source.connect();
		SourceStream[] streams = source.getStreams();
		if (streams == null || streams.length == 0) throw new MediaException();
		ByteArrayOutputStream out = new ByteArrayOutputStream();
		byte[] buf = new byte[4096];
		for (int n; (n = streams[0].read(buf, 0, buf.length)) > 0; ) out.write(buf, 0, n);
		return create(out.toByteArray(), source.getContentType());
	}

	private static String typeOf(String name) {
		String s = name.toLowerCase();
		return s.endsWith(".wav") ? "audio/x-wav" : s.endsWith(".mp3") ? "audio/mpeg" : s.endsWith(".amr") ? "audio/amr"
				: s.endsWith(".mmf") ? "audio/mmf" : s.endsWith(".aac") ? "audio/aac" : "audio/midi";
	}

	public static String[] getSupportedContentTypes(String protocol) {
		if ("device".equals(protocol)) return new String[]{"audio/x-tone-seq", "audio/midi"};
		return new String[]{"audio/wav", "audio/x-wav", "audio/midi", "audio/x-midi", "audio/sp-midi", "audio/mpeg", "audio/mp3",
				"audio/aac", "audio/amr", "audio/mp4", "audio/mmf", "audio/x-tone-seq", "audio/imelody"};
	}
	public static String[] getSupportedProtocols(String type) { return new String[]{"device", "file", "http", "resource"}; }
	public static TimeBase getSystemTimeBase() { return TIME; }

	public static void playTone(int note, int duration, int volume) throws MediaException {
		ToneManager.play(note, duration, volume);
	}

	private static byte[] readAll(InputStream in) throws IOException {
		ByteArrayOutputStream out = new ByteArrayOutputStream(8192);
		byte[] buf = new byte[8192];
		for (int n; (n = in.read(buf)) > 0; ) out.write(buf, 0, n);
		return out.toByteArray();
	}
}
