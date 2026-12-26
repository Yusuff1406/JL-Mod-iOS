/*
 * Copyright 2018 Nikita Shakarun
 * Copyright 2024 Yury Kharchenko
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

package com.siemens.mp.lcdui;


import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;

import javax.microedition.io.Connector;


public class Image extends com.siemens.mp.ui.Image {

	public static javax.microedition.lcdui.Image createImageFromFile(String filename,
																	 boolean scaleToFullScreen)
			throws IOException {
		if (scaleToFullScreen) {
			return createImageFromFile(filename,
					Displayable.getVirtualWidth(),
					Displayable.getVirtualHeight());
		} else {
			return createImageFromFile(filename, 0, 0);
		}
	}

	public static javax.microedition.lcdui.Image createImageFromFile(String filename,
																	 int ScaleToWidth,
																	 int ScaleToHeight)
			throws IOException {
		if (filename == null) {
			throw new IllegalArgumentException();
		} else if (filename.startsWith("\\") || filename.startsWith("/")) {
			filename = "a:" + filename;
		}
		javax.microedition.lcdui.Image image;
		try (InputStream stream = Connector.openInputStream("file:///" + filename)) {
			image = javax.microedition.lcdui.Image.createImage(stream);
		}
		int w = ScaleToWidth, h = ScaleToHeight;
		if (w <= 0 && h <= 0) return image;
		if (h <= 0) h = Math.max(1, w * image.getHeight() / image.getWidth());
		if (w <= 0) w = Math.max(1, h * image.getWidth() / image.getHeight());
		return image.scaled(w, h);
	}

	public static int getPixelColor(javax.microedition.lcdui.Image image, int x, int y)
			throws IllegalArgumentException {
		return image.getPixel(x, y);
	}

	public static void setPixelColor(javax.microedition.lcdui.Image image, int x, int y, int color)
			throws IllegalArgumentException {
		image.setPixel(x, y, color);
	}

	public static void writeImageToFile(javax.microedition.lcdui.Image img, String file)
			throws IOException {
		if (img == null) {
			throw new NullPointerException();
		} else if (file == null) {
			throw new IllegalArgumentException();
		} else if (file.startsWith("\\") || file.startsWith("/")) {
			file = "a:" + file;
		}
		try (OutputStream stream = Connector.openOutputStream("file:///" + file)) {
			stream.write(img.toPng());
		}
	}

	public static void writeBmpToFile(javax.microedition.lcdui.Image image, String filename)
			throws IOException {
		writeImageToFile(image, filename);
	}
}
