/*
 * Copyright (C) 2026 Zhou Qiankang <wszqkzqk@qq.com>
 *
 * SPDX-License-Identifier: LGPL-3.0-or-later
 *
 * This file is part of PvZ-Portable.
 *
 * PvZ-Portable is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * PvZ-Portable is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with PvZ-Portable. If not, see <https://www.gnu.org/licenses/>.
 */

#ifndef __OHOSSYSTEMFONT_H__
#define __OHOSSYSTEMFONT_H__

#include <cstdint>
#include <vector>

namespace Sexy
{

struct OhosGlyphBitmap
{
	int						mWidth;
	int						mHeight;
	int						mOffsetX;	// left edge relative to the pen position
	int						mOffsetY;	// top edge relative to the baseline (negative = above)
	int						mAdvance;	// pen advance in pixels
	std::vector<uint32_t>	mPixels;	// ARGB 0xAARRGGBB, coverage in alpha
};

// Rasterizes one character with the default system typeface (OH_Drawing),
// which covers CJK. theFillRGB (0xRRGGBB) is the glyph body color sampled
// from the bitmap font atlas so the fallback matches colored fonts such as
// the green-inset stone button fonts. theOutline is the synthesized black
// ring width in pixels; -1 picks the automatic rule. Returns false when the
// platform has no drawing backend.
bool OhosSystemFontRasterize(char32_t theChar, int thePixelSize, uint32_t theFillRGB, int theOutline, OhosGlyphBitmap& theBitmap);

}

#endif //__OHOSSYSTEMFONT_H__