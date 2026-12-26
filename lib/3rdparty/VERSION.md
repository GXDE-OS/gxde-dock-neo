# VERSION | 第三方库版本

## In the binary · 编入二进制的部分
`gxde-dock` links these statically, so binary packages carry their licenses (see `debian/copyright`): | `gxde-dock`静态链接以下组件，因此二进制包需附带其许可证（见`debian/copyright`）：
* Abseil, Material Color Utility, QWindowKit: Apache-2.0, always. | 始终编入。
* libdbusmenu-lxqt: LGPL-2.0-or-later, with `-DUSE_VENDORED_LIBS=ON` or `-DDEBIAN_PRESET=ON`. | 仅在传入这两个选项之一时编入。
* Layershell-Qt: LGPL-2.1-only OR LGPL-3.0-only OR LicenseRef-KDE-Accepted-LGPL, with `-DUSE_VENDORED_LIBS=ON`, or `-DDEBIAN_PRESET=ON` where the system LayerShellQt is older than 6.4. | 仅在传入`-DUSE_VENDORED_LIBS=ON`，或系统LayerShellQt低于6.4且传入`-DDEBIAN_PRESET=ON`时编入。
* Material Symbols fonts (`res/fonts/material-symbols`, Apache-2.0) stay in the source tree only and are no longer embedded. | 仅保留在源码树中，不再作为资源嵌入。

Extra CMake Modules, Qmsetup, Syscmdline and Google Test are used only to build; PAUVControl-Qt is not built. Their sources keep their own license files. | Extra CMake Modules、Qmsetup、Syscmdline和Google Test仅用于构建，PAUVControl-Qt未参与构建，它们的源码均保留各自的许可证文件。
## Layershell-Qt
* **Author · 原作者**: KDE
* **Repository · 原储存库**: https://github.com/KDE/layer-shell-qt.git
* **Commit ID**: `58f549d136375ca932a79e18df7b33fafc88e1dd`.
* **Commit date · 提交日期**: Dec 24<sup>th</sup>, 2025.
* **Check out date · 拉取日期**: Dec 26<sup>th</sup>, 2025.
* **License · 许可证**: LGPL-2.1-only OR LGPL-3.0-only OR LicenseRef-KDE-Accepted-LGPL (code · 代码); BSD-3-Clause (CMake files · CMake文件); CC0-1.0 (`README.md`).
* **Note · 备注**: The license texts are in `LICENSES/`. | 许可证全文位于`LICENSES/`。
* **Local changes · 本地修改**: The Qt 6.8 code paths (`setWindowGeometry`, `sendRecursiveExposeEvent`) are restored from layer-shell-qt 6.3 in `src/qwaylandlayersurface*`, and `QT_MIN_VERSION` is lowered to 6.8.0, for Debian trixie (GXDE OS 25). Keep them when updating. | 为支持Debian trixie（GXDE OS 25）的Qt 6.8，从layer-shell-qt 6.3恢复了`src/qwaylandlayersurface*`中的Qt 6.8代码分支（`setWindowGeometry`、`sendRecursiveExposeEvent`），并将`QT_MIN_VERSION`降为6.8.0。更新时请保留。

## Material Color Utility
* **Author · 原作者**: Material Foundation
* **Repository · 原储存库**: https://github.com/material-foundation/material-color-utilities/tree/main
* **Commit ID**: `eeaf82b8e11bf20f6d8da7c76336575b69e79e01`.
* **Commit date · 提交日期**: Jan 20<sup>th</sup>, 2026.
* **Check out date · 拉取日期**: Feb 3<sup>rd</sup>, 2026.
* **License · 许可证**: Apache License Version 2.0.
* **Note · 备注**: None | 无

## Abseil
* **Author · 原作者**: Google Inc.
* **Repository · 原储存库**: https://github.com/abseil/abseil-cpp.git
* **Commit ID**: `d38452e1ee03523a208362186fd42248ff2609f6`.
* **Commit date · 提交日期**: Sep 22<sup>th</sup>, 2025.
* **Check out date · 拉取日期**: Feb 4<sup>th</sup>, 2026.
* **License · 许可证**: Apache License Version 2.0.
* **Note · 备注**: This abseil has branch of `lts_2025_08_14`, DO NOT UPGRADE IT to newer version, for the material-color-utility explicitly depends on this branch (using internal namespace `absl::lts_20250814::xxx`). | 此版本的Abseil分支名称为`lts_2025_08_14`，切勿更新到更加新的分支版本。这是因material-color-utility库依赖此分支版本（内部使用的命名空间为`absl::lts_20250814::xxx`）。

## Google Test
* **Author · 原作者**: Google Inc.
* **Repository · 原储存库**: https://github.com/google/googletest.git
* **Commit ID**: `872d386a87799a9f5ae1a802759b98ac943d2161`.
* **Commit date · 提交日期**: Feb 4<sup>th</sup>, 2026.
* **Check out date · 拉取日期**: Feb 4<sup>th</sup>, 2026.
* **License · 许可证**: BSD-3-Clause license.
* **Note · 备注**: None | 无

## QWindowKit
* **Author · 原作者**: Stdware Collections
* **Repository · 原储存库**: https://github.com/stdware/qwindowkit.git
* **Commit ID**: `e84ec40a970855673038906a793336c5da59e0c2`.
* **Commit date · 提交日期**: Feb 4<sup>th</sup>, 2026.
* **Check out date · 拉取日期**: Feb 6<sup>th</sup>, 2026.
* **License · 许可证**: Apache License Version 2.0.
* **Note · 备注**: None | 无

### Qmsetup
* **Author · 原作者**: Stdware Collections
* **Repository · 原储存库**: https://github.com/stdware/qmsetup.git
* **Commit ID**: `bdaf089df697b7cf6121c6b34f098093b914e32c`.
* **Commit date · 提交日期**: Feb 2<sup>nd</sup>, 2026.
* **Check out date · 拉取日期**: Feb 6<sup>th</sup>, 2026.
* **License · 许可证**: MIT License.
* **Note · 备注**: Submodule of QWindowKit | QWindowKit所依赖的子模块。

### Syscmdline
* **Author · 原作者**: SineStriker
* **Repository · 原储存库**: https://github.com/SineStriker/syscmdline.git
* **Commit ID**: `0c9f3de8b11bd2f33b03bea5521bf446af4ead69`.
* **Commit date · 提交日期**: Jan 18<sup>th</sup>, 2026.
* **Check out date · 拉取日期**: Feb 6<sup>th</sup>, 2026.
* **License · 许可证**: MIT License.
* **Note · 备注**: Submodule of QWindowKit | QWindowKit所依赖的子模块。

## libdbusmenu-lxqt
* **Author · 原作者**: lxqt
* **Repository · 原储存库**: https://github.com/lxqt/libdbusmenu-lxqt.git
* **Commit ID**: `e7f8dccf563b91e092deb186a8e31f1511f370bd`.
* **Commit date · 提交日期**: Dec 10<sup>th</sup>, 2025.
* **Check out date · 拉取日期**: Feb 16<sup>th</sup>, 2026.
* **License · 许可证**: LGPL-2.0-or-later (GNU Library General Public License version 2, or any later version · 第2版或任意更新版本).
* **Note · 备注**: `cmake/libdbusmenu` builds it as a static library from a copy in the build directory, changing only `SHARED` to `STATIC` there; the files here are unchanged. | `cmake/libdbusmenu`在构建目录的副本中仅将`SHARED`改为`STATIC`以构建静态库，此处文件未经修改。

## Extra CMake Modules
* **Author · 原作者**: KDE
* **Repository · 原储存库**: https://github.com/KDE/extra-cmake-modules.git
* **Commit ID**: `862b5b0ed8b2413a6c0e524a13640495dc5bb0d3`.
* **Commit date · 提交日期**: Feb 25<sup>th</sup>, 2026.
* **Check out date · 拉取日期**: Mar 6<sup>th</sup>, 2026.
* **License · 许可证**: BSD-3-Clause, with some files under BSD-2-Clause, MIT or CC0-1.0 (see `LICENSES/`). | 部分文件为BSD-2-Clause、MIT或CC0-1.0（见`LICENSES/`）。
* **Note · 备注**: Build-time only: a configure builds it into the build directory when the system ECM is too old for the vendored Layershell-Qt. | 仅在构建时使用：系统ECM版本不足以构建集成的Layershell-Qt时，configure会将其构建到构建目录中。

## PAUVControl-Qt
* **Author · 原作者**: lxqt
* **Repository · 原储存库**: https://github.com/lxqt/pavucontrol-qt.git
* **Commit ID**: `5b280a4e45453560ea2ea839a9a3db0069c57ce8`.
* **Commit date · 提交日期**: Nov 5<sup>th</sup>, 2025.
* **Check out date · 拉取日期**: Apr 12<sup>nd</sup>, 2026.
* **License · 许可证**: GPL-2.0-or-later (GNU General Public License version 2, or any later version · 第2版或任意更新版本).
* **Note · 备注**: Not built into the dock. | 未编入本程序。