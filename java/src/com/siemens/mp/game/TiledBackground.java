/*
 *  Copyright 2020 Yury Kharchenko
 *
 *  Licensed under the Apache License, Version 2.0 (the "License");
 *  you may not use this file except in compliance with the License.
 *  You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 *  Unless required by applicable law or agreed to in writing, software
 *  distributed under the License is distributed on an "AS IS" BASIS,
 *  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 *  See the License for the specific language governing permissions and
 *  limitations under the License.
 */

package com.siemens.mp.game;

import javax.microedition.util.Log;

import javax.microedition.lcdui.Image;

public class TiledBackground extends GraphicObject {
	private static final String TAG = TiledBackground.class.getName();
	private Image pixels;
	private byte[][] map;
	private int widthInTiles;
	private int heightInTiles;
	private int posX;
	private int posY;

	public TiledBackground(byte[] tilePixels, byte[] tileMask, byte[] map,
						   int widthInTiles, int heightInTiles) {
		this(
				com.siemens.mp.ui.Image.createImageFromBitmap(tilePixels, tileMask, 8, tilePixels.length),
				null,
				map,
				widthInTiles,
				heightInTiles
		);
	}

	public TiledBackground(ExtendedImage tilePixels, ExtendedImage tileMask, byte[] map,
						   int widthInTiles, int heightInTiles) {
		this(tilePixels.getImage(), tileMask == null ? null : tileMask.getImage(), map, widthInTiles, heightInTiles);
	}

	public TiledBackground(Image tilePixels, Image tileMask, byte[] map,
						   int widthInTiles, int heightInTiles) {
		this.map = new byte[heightInTiles][widthInTiles];
		this.heightInTiles = heightInTiles;
		this.widthInTiles = widthInTiles;

		int idx = 0;
		for (int i = 0; i < heightInTiles; i++) {
			byte[] row = this.map[i];
			for (int j = 0; j < widthInTiles; j++) {
				row[j] = map[idx++];
			}
		}
		pixels = tilePixels.masked(tileMask);
	}

	public void setPositionInMap(int x, int y) {
		posX = x;
		posY = y;
	}

	protected void paint(javax.microedition.lcdui.Graphics g, int x, int y) {
		int cx = g.getClipX(), cy = g.getClipY(), cw = g.getClipWidth(), ch = g.getClipHeight();
		int l = Math.max(cx, x), t = Math.max(cy, y), r = cx + cw, b = cy + ch;
		g.clipRect(l, t, r - l, b - t);
		int color = g.getColor();
		int row = posY / 8;
		for (int dy = y - posY % 8; dy < b; dy += 8, row++) {
			byte[] line = map[row % heightInTiles];
			int col = posX / 8;
			for (int dx = x - posX % 8; dx < r; dx += 8, col++) {
				int tile = line[col % widthInTiles] & 0xff;
				if (tile == 0) continue;
				if (tile <= 2) {
					g.setColor(tile == 1 ? 0xFFFFFF : 0);
					g.fillRect(dx, dy, 8, 8);
				} else {
					g.drawRegion(pixels, 0, (tile - 3) * 8, 8, 8, 0, dx, dy, 0);
				}
			}
		}
		g.setColor(color);
		g.setClip(cx, cy, cw, ch);
	}
}
