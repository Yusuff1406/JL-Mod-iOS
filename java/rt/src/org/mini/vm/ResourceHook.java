package org.mini.vm;

import java.io.InputStream;

/** JL-Mod addition: lets the MIDP library resolve resources of application classes. */
public abstract class ResourceHook {
    public static ResourceHook instance;

    /** Null passes the request on to the class loader. */
    public abstract InputStream open(Class<?> c, String name);
}
