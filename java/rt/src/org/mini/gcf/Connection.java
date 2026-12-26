/* SPDX-License-Identifier: MIT */
package org.mini.gcf;

import java.io.IOException;

public interface Connection {
    void close() throws IOException;
}
