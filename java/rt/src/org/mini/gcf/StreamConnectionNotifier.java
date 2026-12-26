/* SPDX-License-Identifier: MIT */
package org.mini.gcf;

import java.io.IOException;

public interface StreamConnectionNotifier extends Connection {
    StreamConnection acceptAndOpen() throws IOException;
}
