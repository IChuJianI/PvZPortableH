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

#include "OhosSystemFont.h"

#ifdef __OHOS__

#include <native_drawing/drawing_bitmap.h>
#include <native_drawing/drawing_brush.h>
#include <native_drawing/drawing_canvas.h>
#include <native_drawing/drawing_font.h>
#include <native_drawing/drawing_rect.h>
#include <native_drawing/drawing_text_blob.h>
#include <native_drawing/drawing_types.h>
#include <cmath>
#include <cstring>
#include <mutex>

namespace Sexy
{

static std::mutex gRasterMutex;

static uint32_t UnpremultiplyChannel(uint32_t theColor, uint32_t theFillAlpha, uint32_t theCoverage)
{
	uint32_t aChannel = (theColor * theFillAlpha + theCoverage / 2U) / theCoverage;
	return aChannel > 255U ? 255U : aChannel;
}

static size_t EncodeUtf8(char32_t theChar, char theBuffer[5])
{
	memset(theBuffer, 0, 5);
	if (theChar < 0x80)
	{
		theBuffer[0] = static_cast<char>(theChar);
		return 1;
	}
	if (theChar < 0x800)
	{
		theBuffer[0] = static_cast<char>(0xC0 | (theChar >> 6));
		theBuffer[1] = static_cast<char>(0x80 | (theChar & 0x3F));
		return 2;
	}
	if (theChar < 0x10000)
	{
		theBuffer[0] = static_cast<char>(0xE0 | (theChar >> 12));
		theBuffer[1] = static_cast<char>(0x80 | ((theChar >> 6) & 0x3F));
		theBuffer[2] = static_cast<char>(0x80 | (theChar & 0x3F));
		return 3;
	}
	theBuffer[0] = static_cast<char>(0xF0 | (theChar >> 18));
	theBuffer[1] = static_cast<char>(0x80 | ((theChar >> 12) & 0x3F));
	theBuffer[2] = static_cast<char>(0x80 | ((theChar >> 6) & 0x3F));
	theBuffer[3] = static_cast<char>(0x80 | (theChar & 0x3F));
	return 4;
}

bool OhosSystemFontRasterize(char32_t theChar, int thePixelSize, uint32_t theFillRGB, int theOutline, OhosGlyphBitmap& theBitmap)
{
	if (thePixelSize <= 0 || thePixelSize > 512)
		return false;

	// CJK glyphs below ~12 px collapse into unreadable blobs with a vector
	// rasterizer, so enforce a legible minimum; the advance is measured at
	// the same size, keeping layout and measurement consistent.
	if (thePixelSize < 12)
		thePixelSize = 12;

	std::lock_guard<std::mutex> aLock(gRasterMutex);

	char aText[5];
	size_t aLen = EncodeUtf8(theChar, aText);

	OH_Drawing_Font* aFont = OH_Drawing_FontCreate();
	if (aFont == nullptr)
		return false;
	OH_Drawing_FontSetTextSize(aFont, static_cast<float>(thePixelSize));
	OH_Drawing_FontSetTypeface(aFont, nullptr);  // default typeface covers CJK

	float anAdvance = static_cast<float>(thePixelSize);
	OH_Drawing_FontMeasureText(aFont, aText, aLen, TEXT_ENCODING_UTF8, nullptr, &anAdvance);

	theBitmap.mWidth = 0;
	theBitmap.mHeight = 0;
	theBitmap.mOffsetX = 0;
	theBitmap.mOffsetY = 0;
	theBitmap.mAdvance = static_cast<int>(std::lround(anAdvance));
	theBitmap.mPixels.clear();

	OH_Drawing_TextBlob* aBlob = OH_Drawing_TextBlobCreateFromString(aText, aFont, TEXT_ENCODING_UTF8);
	if (aBlob == nullptr)
	{
		OH_Drawing_FontDestroy(aFont);
		return theBitmap.mAdvance > 0;
	}

	OH_Drawing_Rect* aBounds = OH_Drawing_RectCreate(0, 0, 0, 0);
	OH_Drawing_TextBlobGetBounds(aBlob, aBounds);
	float aLeft = OH_Drawing_RectGetLeft(aBounds);
	float aTop = OH_Drawing_RectGetTop(aBounds);
	float aRight = OH_Drawing_RectGetRight(aBounds);
	float aBottom = OH_Drawing_RectGetBottom(aBounds);
	OH_Drawing_RectDestroy(aBounds);

	// PopCap bitmap fonts bake a near-black outline of 1-2 px into the glyph
	// atlases (1 px at 15 pt, 2 px from 18 pt up), so CJK fallback glyphs get
	// a synthesized outline of matching weight to keep a single visual style.
	// At tiny sizes the ring of adjacent CJK glyphs merges into a solid band,
	// so the smallest tier skips it. A caller-supplied width wins (draw sites
	// use 0 for the Brianne atlases, which carry no baked outline).
	int aOutline = theOutline;
	if (aOutline < 0)
	{
		aOutline = 1;
		if (thePixelSize < 14)
			aOutline = 0;
		else if (thePixelSize > 44)
			aOutline = 3;
		else if (thePixelSize > 20)
			aOutline = 2;
	}

	// One pixel of slack hides antialiasing fringes from rounding; the glyph
	// is drawn at (-x0, -y0) so its ink starts at (1 + aOutline, 1 + aOutline).
	int aX0 = static_cast<int>(std::floor(aLeft)) - 1 - aOutline;
	int aY0 = static_cast<int>(std::floor(aTop)) - 1 - aOutline;
	int aX1 = static_cast<int>(std::ceil(aRight)) + 1 + aOutline;
	int aY1 = static_cast<int>(std::ceil(aBottom)) + 1 + aOutline;
	int aWidth = aX1 - aX0;
	int aHeight = aY1 - aY0;
	if (aWidth <= 0 || aHeight <= 0)
	{
		OH_Drawing_TextBlobDestroy(aBlob);
		OH_Drawing_FontDestroy(aFont);
		return theBitmap.mAdvance > 0;
	}

	std::vector<uint32_t> aPixels(static_cast<size_t>(aWidth) * aHeight, 0);

	OH_Drawing_Image_Info aImageInfo;
	aImageInfo.width = aWidth;
	aImageInfo.height = aHeight;
	aImageInfo.colorType = COLOR_FORMAT_RGBA_8888;
	aImageInfo.alphaType = ALPHA_FORMAT_UNPREMUL;
	OH_Drawing_Bitmap* aBitmap = OH_Drawing_BitmapCreateFromPixels(
		&aImageInfo, aPixels.data(), static_cast<uint32_t>(aWidth * 4));

	OH_Drawing_Canvas* aCanvas = OH_Drawing_CanvasCreate();
	OH_Drawing_CanvasBind(aCanvas, aBitmap);

	OH_Drawing_Brush* aBrush = OH_Drawing_BrushCreate();
	OH_Drawing_BrushSetAntiAlias(aBrush, true);
	OH_Drawing_BrushSetColor(aBrush, 0xFFFFFFFF);
	OH_Drawing_CanvasAttachBrush(aCanvas, aBrush);
	OH_Drawing_CanvasTranslate(aCanvas, static_cast<float>(-aX0), static_cast<float>(-aY0));
	OH_Drawing_CanvasDrawTextBlob(aCanvas, aBlob, 0.0f, 0.0f);
	OH_Drawing_CanvasDetachBrush(aCanvas);

	OH_Drawing_BrushDestroy(aBrush);
	OH_Drawing_CanvasDestroy(aCanvas);
	OH_Drawing_BitmapDestroy(aBitmap);
	OH_Drawing_TextBlobDestroy(aBlob);
	OH_Drawing_FontDestroy(aFont);

	// RGBA_8888 little-endian bytes read as uint32 are A<<24|B<<16|G<<8|R.
	// The glyph was drawn in white, so the alpha byte is its coverage.
	size_t aCount = static_cast<size_t>(aWidth) * aHeight;
	std::vector<uint8_t> aFill(aCount);
	for (size_t i = 0; i < aCount; i++)
		aFill[i] = static_cast<uint8_t>(aPixels[i] >> 24);

	// Dilate the fill coverage to get the outline silhouette, then composite
	// the fill color over a black ring in premultiplied space. Under the
	// ImageFont colorize pass (RGB multiply) the black ring stays black and
	// the fill keeps the color baked in by the bitmap font atlas; for the
	// green-inset stone button fonts that is green.
	std::vector<uint8_t> anOutline(aFill);
	std::vector<uint8_t> aScratch(aCount);
	for (int aPass = 0; aPass < 2; aPass++)
	{
		int aStepX = aPass == 0 ? 1 : 0;
		int aStepY = aPass == 0 ? 0 : 1;
		for (int y = 0; y < aHeight; y++)
		{
			for (int x = 0; x < aWidth; x++)
			{
				uint8_t aMax = 0;
				for (int d = -aOutline; d <= aOutline; d++)
				{
					int aSampleX = x + d * aStepX;
					int aSampleY = y + d * aStepY;
					if (aSampleX < 0 || aSampleX >= aWidth || aSampleY < 0 || aSampleY >= aHeight)
						continue;
					uint8_t aSample = anOutline[static_cast<size_t>(aSampleY) * aWidth + aSampleX];
					if (aSample > aMax)
						aMax = aSample;
				}
				aScratch[static_cast<size_t>(y) * aWidth + x] = aMax;
			}
		}
		anOutline.swap(aScratch);
	}

	const uint32_t aFillRed = (theFillRGB >> 16) & 0xFF;
	const uint32_t aFillGreen = (theFillRGB >> 8) & 0xFF;
	const uint32_t aFillBlue = theFillRGB & 0xFF;
	for (size_t i = 0; i < aCount; i++)
	{
		uint32_t aCoverage = anOutline[i];
		if (aCoverage == 0)
		{
			aPixels[i] = 0;
			continue;
		}
		uint32_t aFillAlpha = static_cast<uint32_t>(aFill[i]);
		uint32_t aRed = UnpremultiplyChannel(aFillRed, aFillAlpha, aCoverage);
		uint32_t aGreen = UnpremultiplyChannel(aFillGreen, aFillAlpha, aCoverage);
		uint32_t aBlue = UnpremultiplyChannel(aFillBlue, aFillAlpha, aCoverage);
		aPixels[i] = (aCoverage << 24) | (aRed << 16) | (aGreen << 8) | aBlue;
	}

	theBitmap.mWidth = aWidth;
	theBitmap.mHeight = aHeight;
	theBitmap.mOffsetX = aX0;
	theBitmap.mOffsetY = aY0;
	theBitmap.mPixels = std::move(aPixels);
	return true;
}

}

#else

namespace Sexy
{

bool OhosSystemFontRasterize(char32_t, int, uint32_t, int, OhosGlyphBitmap&)
{
	return false;
}

}

#endif //__OHOS__