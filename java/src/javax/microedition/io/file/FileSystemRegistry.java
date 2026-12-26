package javax.microedition.io.file;

import java.util.Enumeration;

import org.microemu.cldc.file.FileSystemFileConnection;

public class FileSystemRegistry {
	protected FileSystemRegistry() {}
	public static boolean addFileSystemListener(FileSystemListener listener) { return false; }
	public static boolean removeFileSystemListener(FileSystemListener listener) { return false; }
	public static Enumeration<String> listRoots() { return FileSystemFileConnection.listRoots(); }
}
