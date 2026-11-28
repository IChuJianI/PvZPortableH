# PvZ PortableH

[PvZ-Portable](https://github.com/wszqkzqk/PvZ-Portable) 的 HarmonyOS 2in1 移植，用于运行《植物大战僵尸：年度版》游戏数据。

![PvZ PortableH 应用图标](store/icon/pvzportableh_icon_216.png)

## 功能

- 原版关卡、植物、僵尸与音效，中文界面与提示
- 2in1 全屏键鼠操作，支持窗口 / 全屏切换与 4:3 等比显示
- 首次运行导入游戏资源：选择包含 `main.pak` 与 `properties/` 的文件夹
- 主菜单「选项」内新增导出存档 / 导入存档
- 冒险、迷你游戏与生存模式，20 项成就中文本地化

> 本程序不包含任何游戏文件，需要自备正版《植物大战僵尸：年度版》。

| 游戏对局 | 成就收集 | 主菜单 |
| --- | --- | --- |
| ![游戏对局](store/promo/pc_01_game.png) | ![成就收集](store/promo/pc_02_achievements.png) | ![主菜单](store/promo/pc_03_menu.png) |

## 环境

- HarmonyOS 7.0 及以上，API 26，仅 2in1（电脑）
- DevEco Studio 6.0 及以上
- 游戏数据：自有合法副本的 `main.pak` 与 `properties/` 文件夹

## 构建

1. 使用 DevEco Studio 打开工程构建。原生部分由 `entry/src/main/cpp/CMakeLists.txt` 驱动，SDL3 / SDL3_mixer / libpng / libjpeg-turbo 源码内嵌，游戏源码在 `PvZ-Portable-main/`。

2. 签名配置：复制 `build-profile.sample.json5` 为 `build-profile.json5`，在 DevEco Studio 中配置本地签名。`build-profile.json5`、`local.properties` 与构建产物已被 `.gitignore` 排除，避免提交签名口令、证书路径与本机产物。

3. 命令行构建：

   ```sh
   hvigorw assembleHap --no-daemon --mode module -p product=default -p module=entry@default -p buildMode=release
   ```

移植对上游源码的修改均以 `__OHOS__` 宏隔离，清单与说明见 [移植说明.md](移植说明.md)。

## 目录

- `AppScope/` — 应用级配置与分层图标
- `entry/` — HarmonyOS 应用（ArkTS 界面、游戏资源导入、存档导出 / 导入、原生渲染）
- `entry/src/main/cpp/third_party/` — SDL3、SDL3_mixer、libpng、libjpeg-turbo 等内嵌源码
- `PvZ-Portable-main/` — 上游 PvZ-Portable 游戏源码（LGPL-3.0，含移植修改）
- `tools/promo/` — 宣传图渲染脚本与素材
- `store/` — 图标与宣传图
- `build-profile.sample.json5` — 签名配置样例

## 开源许可

PvZ PortableH 以 GNU LGPL v3 发布，全文见 [LICENSE](LICENSE)（GPL v3 全文见 [COPYING](COPYING)）。游戏代码来自 PvZ-Portable（LGPL-3.0-or-later，Copyright (C) 2026 Zhou Qiankang 及贡献者）；其中 `SexyAppFramework` 部分源自 PopCap Games Framework（© 2005-2009 PopCap Games, Inc.），经社区重构后随上游分发。本仓库为面向 HarmonyOS 2in1 的修改版，修改以 `__OHOS__` 宏隔离并在 [移植说明.md](移植说明.md) 中逐项记录；应用主菜单「许可证」对话框显示同样的作者、许可、上游与素材声明。第三方组件与完整声明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。致谢 SDL 团队、OpenMPT 团队与 PvZ-Portable 社区。

| 项目 | 角色 | 许可证 | 地址 |
| --- | --- | --- | --- |
| PvZ PortableH | 本项目（HarmonyOS 移植） | LGPL-3.0-or-later | https://github.com/IChuJianI/PvZPortableH |
| PvZ-Portable | 游戏引擎主体 | LGPL-3.0-or-later | https://github.com/wszqkzqk/PvZ-Portable |
| SDL3 | 窗口、输入与渲染后端 | zlib | https://github.com/libsdl-org/SDL |
| SDL3_mixer | 音频混音 | zlib | https://github.com/libsdl-org/SDL_mixer |
| libopenmpt | MO3 音乐解码 | BSD-3-Clause | https://lib.openmpt.org |
| fmt | 字符串格式化 | MIT | https://github.com/fmtlib/fmt |
| libjpeg-turbo | JPEG 解码 | BSD-3-Clause / IJG | https://libjpeg-turbo.org |
| libpng | PNG 解码 | PNG Reference Library License v2 | http://www.libpng.org/pub/png/libpng.html |
| zlib | 压缩库（静态链入） | zlib | https://zlib.net |
| libc++ | C++ 运行库（随 HAP 分发） | Apache-2.0 WITH LLVM-exception | https://libcxx.llvm.org |

《植物大战僵尸》是 Electronic Arts Inc. 的商标；游戏素材版权归 Electronic Arts / PopCap 所有。应用安装包与仓库均不含游戏数据文件（`main.pak`、`properties/`）；README 与宣传图含本移植运行截图、仅用于展示说明。应用图标沿用 PvZ-Portable 项目图标（非 EA 官方素材）。PvZ PortableH 是社区移植项目，与 Electronic Arts / PopCap 无隶属关系，也未获其认可或授权。

## 作者

李晨 · 3093376617@qq.com
