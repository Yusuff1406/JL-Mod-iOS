/* SPDX-License-Identifier: MIT */
package org.mini.gcf;

public interface ContentConnection extends StreamConnection {
    String getType();
    String getEncoding();
    long getLength();
}
