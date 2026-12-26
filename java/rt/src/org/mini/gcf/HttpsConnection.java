/* SPDX-License-Identifier: MIT */
package org.mini.gcf;

import java.io.IOException;

public interface HttpsConnection extends HttpConnection {
    SecurityInfo getSecurityInfo() throws IOException;
    int getPort();
}
