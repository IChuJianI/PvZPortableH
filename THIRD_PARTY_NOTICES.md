# 第三方软件声明

PvZ PortableH 以 GNU LGPL v3 发布，全文见 [LICENSE](LICENSE)（GPL v3 全文见 [COPYING](COPYING)）。应用主菜单右上角「许可证」对话框显示作者、许可、上游与素材声明；本文件补充第三方组件、版权与许可信息。

## PvZ-Portable（游戏引擎）

- 来源：https://github.com/wszqkzqk/PvZ-Portable
- 许可证：GNU LGPL v3（[PvZ-Portable-main/LICENSE](PvZ-Portable-main/LICENSE)、GPL v3 全文 [PvZ-Portable-main/COPYING](PvZ-Portable-main/COPYING)）
- 版权：Copyright (C) 2026 Zhou Qiankang <wszqkzqk@qq.com> 及 PvZ-Portable 贡献者
- 说明：本仓库为其 HarmonyOS 2in1 修改版；对上游源码的修改均以 `__OHOS__` 宏隔离，并逐项记录在 [移植说明.md](移植说明.md)。上游 README 中「不含受版权保护素材」「清洁室实现」「非官方」等声明同样适用。
- PopCap 框架声明：This product includes portions of the PopCap Games Framework, © 2005-2009 PopCap Games, Inc. All rights reserved. (http://popcapframework.sourceforge.net/)，其许可全文见 [PvZ-Portable-main/src/SexyAppFramework/LICENSE](PvZ-Portable-main/src/SexyAppFramework/LICENSE)；该部分经重构后随 PvZ-Portable 以 LGPL-3.0-or-later 分发。
- 上游源码树另含 fcaseopen（MIT）等组件，许可文件随各自源码目录保留。

## SDL3 / SDL3_mixer

- 来源：https://github.com/libsdl-org/SDL · https://github.com/libsdl-org/SDL_mixer
- 许可证：zlib（[entry/src/main/cpp/third_party/SDL/LICENSE.txt](entry/src/main/cpp/third_party/SDL/LICENSE.txt)、[SDL_mixer/LICENSE.txt](entry/src/main/cpp/third_party/SDL_mixer/LICENSE.txt)）
- 版权：Copyright (C) 1997-2026 Sam Lantinga 及 SDL 贡献者
- 说明：SDL3_mixer 源码内含可选组件（timidity、dr_libs、stb_vorbis 等）。本项目构建仅启用自包含解码器（WAV/AIFF/VOC/AU、dr_mp3、stb_vorbis），MIDI 等选项关闭，timidity（Artistic-1.0）未参与编译；dr_libs 与 stb_vorbis 以公有领域 / MIT 双许可分发，许可文本见源码目录。
- SDL3 源码还内含 hidapi 等内置第三方组件（BSD-3-Clause 等，见 `SDL/src/hidapi/LICENSE*`），按各自许可分发。

## libopenmpt

- 来源：https://lib.openmpt.org
- 许可证：BSD-3-Clause（[LICENSE](entry/src/main/cpp/third_party/openmpt/LICENSE)）
- 版权：Copyright (c) 2004-2026 OpenMPT Project Developers and Contributors；Copyright (c) 1997-2003 Olivier Lapicque
- 说明：本项目静态编译其核心库，并包含 minimp3（CC0-1.0）与 stb_vorbis（公有领域 / MIT）等内置解码器，许可文本见源码目录。

## fmt

- 来源：https://github.com/fmtlib/fmt
- 许可证：MIT（[LICENSE](entry/src/main/cpp/third_party/fmt/LICENSE)）
- 版权：Copyright (c) 2012-present Victor Zverovich 及 {fmt} 贡献者

## libjpeg-turbo

- 来源：https://libjpeg-turbo.org
- 许可证：IJG / BSD-3-Clause / zlib 的兼容组合（[LICENSE.md](entry/src/main/cpp/third_party/libjpeg-turbo/LICENSE.md)）
- 版权：Copyright (C) 2009-2026 D. R. Commander 等 libjpeg-turbo 贡献者；IJG 部分 Copyright (C) 1991-2020 Thomas G. Lane

## libpng

- 来源：http://www.libpng.org/pub/png/libpng.html
- 许可证：PNG Reference Library License version 2（[LICENSE](entry/src/main/cpp/third_party/libpng/LICENSE)）
- 版权：Copyright (c) 1995-2025 The PNG Reference Library Authors、Cosmin Truta 等

## C++ 运行库（libc++_shared）

- 来源：https://libcxx.llvm.org
- 许可证：Apache-2.0 WITH LLVM-exception
- 版权：Copyright (c) 2009-2026 LLVM Project
- 说明：随 HAP 以 `libc++_shared.so` 分发

## zlib

- 来源：https://zlib.net
- 许可证：zlib（静态链入 `libmain.so`，不单独分发文件）
- 版权：Copyright (C) 1995-2024 Jean-loup Gailly and Mark Adler

## 游戏素材

- 《植物大战僵尸》的游戏素材（图像、音频、字体等）版权归 Electronic Arts / PopCap 所有。
- 应用安装包不含任何游戏素材；仓库不含游戏数据文件（`main.pak`、`properties/` 等），仅 README 与宣传图使用本移植运行截图（见下条）。运行时需自备正版《植物大战僵尸：年度版》的游戏数据。
- 应用图标沿用 PvZ-Portable 的项目图标（由 wszqkzqk 制作，非 EA 官方素材）；README 与宣传图展示的游戏画面截取自本移植运行画面，版权归 Electronic Arts / PopCap 所有，仅用于展示说明。
- 第三方库源码树内自带示例与测试媒体（如 SDL `test/`、libjpeg-turbo `testimages/`），版权归各项目，按其目录内许可文件分发。
- 本项目与 Electronic Arts / PopCap 无隶属关系，也未获其认可或授权。
