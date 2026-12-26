/* SPDX-License-Identifier: MIT */
package org.mini.gcf;

public interface SecurityInfo {
    String getProtocolVersion();
    String getProtocolName();
    String getCipherSuite();
}
