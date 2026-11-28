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

#ifndef __GBKTOUTF8_H__
#define __GBKTOUTF8_H__

#include <string>

namespace Sexy
{

// Decodes a CP936 (GBK) byte buffer into UTF-8. Returns false unless every
// non-ASCII sequence is a valid GBK double-byte pair, at least one CJK
// ideograph is produced, and the text is dense enough in double-high pairs
// that Windows-125x text cannot plausibly be misread as GBK.
bool GbkToUTF8(const char* theData, int theLength, std::string* theString);

}

#endif //__GBKTOUTF8_H__