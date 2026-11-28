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

#include "GbkToUTF8.h"
#include <cstdint>

namespace Sexy
{

#include "GbkToUTF8Table.inc"

static void AppendUtf8(char32_t theChar, std::string& theString)
{
	if (theChar < 0x80)
	{
		theString.append(1, static_cast<char>(theChar));
	}
	else if (theChar < 0x800)
	{
		theString.append(1, static_cast<char>(0xC0 | (theChar >> 6)));
		theString.append(1, static_cast<char>(0x80 | (theChar & 0x3F)));
	}
	else if (theChar < 0x10000)
	{
		theString.append(1, static_cast<char>(0xE0 | (theChar >> 12)));
		theString.append(1, static_cast<char>(0x80 | ((theChar >> 6) & 0x3F)));
		theString.append(1, static_cast<char>(0x80 | (theChar & 0x3F)));
	}
	else
	{
		theString.append(1, static_cast<char>(0xF0 | (theChar >> 18)));
		theString.append(1, static_cast<char>(0x80 | ((theChar >> 12) & 0x3F)));
		theString.append(1, static_cast<char>(0x80 | ((theChar >> 6) & 0x3F)));
		theString.append(1, static_cast<char>(0x80 | (theChar & 0x3F)));
	}
}

static bool LookupGbk(const unsigned char* theData, int theLength, int& thePos, char32_t& theChar, bool& theHighTrail)
{
	unsigned char aLead = theData[thePos];
	if (aLead == 0x80)  // single-byte Euro sign in CP936
	{
		theChar = 0x20AC;
		theHighTrail = true;
		thePos += 1;
		return true;
	}
	if (aLead < 0x81 || aLead > 0xFE || thePos + 1 >= theLength)
		return false;

	unsigned char aTrail = theData[thePos + 1];
	if (aTrail < 0x40 || aTrail == 0x7F || aTrail > 0xFE)
		return false;

	int aTrailIndex = (aTrail < 0x7F) ? (aTrail - 0x40) : (aTrail - 0x41);
	uint16_t aMapped = GBK_TO_UNICODE[(aLead - 0x81) * 190 + aTrailIndex];
	if (aMapped == 0)
		return false;

	theChar = aMapped;
	theHighTrail = (aTrail >= 0x81);
	thePos += 2;
	return true;
}

bool GbkToUTF8(const char* theData, int theLength, std::string* theString)
{
	if (theData == nullptr || theLength <= 0 || theString == nullptr)
		return false;

	std::string aResult;
	aResult.reserve(theLength);

	const unsigned char* aData = reinterpret_cast<const unsigned char*>(theData);
	bool aHasCJK = false;
	int aPairs = 0;
	int aHighTrailPairs = 0;
	int aPos = 0;

	while (aPos < theLength)
	{
		unsigned char aByte = aData[aPos];
		if (aByte < 0x80)
		{
			aResult.append(1, static_cast<char>(aByte));
			aPos++;
			continue;
		}

		char32_t aChar = 0;
		bool aHighTrail = false;
		if (!LookupGbk(aData, theLength, aPos, aChar, aHighTrail))
			return false;

		aPairs++;
		if (aHighTrail)
			aHighTrailPairs++;

		if ((aChar >= 0x4E00 && aChar <= 0x9FFF) ||
			(aChar >= 0x3400 && aChar <= 0x4DBF) ||
			(aChar >= 0xF900 && aChar <= 0xFAFF))
			aHasCJK = true;

		AppendUtf8(aChar, aResult);
	}

	// Real GBK Chinese text is built from double-high pairs; Windows-125x
	// text that happens to survive the strict parse does not look like this.
	if (!aHasCJK || aPairs < 8 || aHighTrailPairs * 20 < aPairs * 19)
		return false;

	theString->append(aResult);
	return true;
}

}