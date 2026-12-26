# GXDE Dock (重制版)
GXDE Dock是GXDE桌面环境的Dock栏。曾经它派生自老DDE Dock，现在它派生自[HuskyPanel](https://github.com/Flake-Shell/Husky-Panel.git)。

当前，我们支持DDE 15风格的「时尚模式」以及「高效模式」。

## 技术栈
* Qt 6.5+
* Layer-Shell-Qt
* Abseil
* Google Test
* Libdbusmenu
* Material-Color-Utilities
* QWindowKit
* KDE Framework 6
* KServices
* PulseAudio (libpulse)

好耶！！没有DTK2！

## 构建GXDE Dock
### 处理ECM
ECM (Extra CMake Modules) 由当前集成的`layer-shell-qt`要求。

若您的系统ECM版本不符合要求，别担心，我们集成了符合最低要求的ECM模块。

只要构建集成的`layer-shell-qt`（传入`-DUSE_VENDORED_LIBS=ON`，或在LayerShellQt低于6.4的系统上传入`-DDEBIAN_PRESET=ON`，例如Debian trixie / GXDE OS 25），且系统ECM版本不够，CMake就会自动把集成的ECM构建到`<构建目录>/ecm-install`。

您也可以提前手动构建 —— 请打开一个终端并导航至项目根目录并执行以下命令：
```bash
./scripts/configure_ecm.sh
```

如果您看到类似以下输出：
```bash
[ OK ] ECM should be built and available in "/home/char/Desktop/Repository/GXDE/gxde-dock-neo/build/ecm-install/" now.
```

... 那么集成的ECM就配置好了！！

### 安装依赖
#### 基于Debian的发行版
> ℹ️ **注意**: 在Debian forky/sid/Ubuntu 26 等使用Qt ≥ 6.10的发行版上, `qt6-wayland-dev-tools`不再存在 — 
> 取而代之的是`qt6-base-dev-tools`（这个包目前负责`qtwaylandscanner`）。在这些系统上请不要安装`qt6-wayland-dev-tools`，
> 请安装`qt6-base-dev-tools`。

```bash
sudo apt install build-essential cmake \
    libwayland-dev wayland-protocols libwayland-bin libxkbcommon-dev pkg-config \
    qt6-base-dev qt6-base-private-dev \
    qt6-declarative-dev qt6-declarative-private-dev \
    qt6-wayland-dev qt6-wayland-private-dev qt6-wayland-dev-tools \
    qt6-tools-dev qtcreator \
    libkf6service-dev extra-cmake-modules \
    liblayershellqtinterface-dev \
    libpulse-dev
```

#### Archlinux
```bash
sudo pacman -S qt6-base qt6-wayland qt6-declarative layer-shell-qt kservice libdbusmenu-lxqt libpulse cmake extra-cmake-modules qt6-tools wayland wayland-protocols libxkbcommon git libxcb
```

### 手动构建GXDE Dock
配置好集成的库后，请执行：
```bash
mkdir build && cd build
cmake -DCMAKE_BUILD_TYPE=Release ..
cmake --build .
```

### (可选) 安装到系统
```bash
sudo cmake --install .
```

### 打包
#### 基于Debian的发行版
我们提供了一个`build-deb`脚本。如果这是您第一次运行该脚本，请执行：
```bash
$ ./build-deb -d
```

依赖会在构建开始前自动安装，从第二次构建开始，您就可以使用以下指令代替上述命令了：
```bash
$ ./build-deb
```

... 该命令跳过了构建前的依赖检查环节。

当构建成功后，产物将位于项目根目录的上级目录。

要进行清理，请执行：
```bash
$ ./build-deb -c
```

请注意这会将产物一并清理。如果您需要储存产物请您手动备份。

#### Archlinux Packaging
```bash
$ cd arch
$ makepkg -si  # or makepkg -s if you don't want to install it right away
```

## 贡献者
<a href="https://github.com/GXDE-OS/gxde-dock-neo/contributors">
  <img src="https://contrib.rocks/image?repo=GXDE-OS/gxde-dock-neo" alt="contrib.rocks image" />
</a>

## 许可证
本项目在GNU GENERAL PUBLIC LICENSE Version 3协议下获得授权，您可以在[COPYING](./COPYING)文件中找到许可条款。

对于集成的第三方库，请参阅[lib/3rdparty/VERSION.md](./lib/3rdparty/VERSION.md)以获得授权信息。

## 鸣谢
### 使用到的第三方库的作者
* **Layershell-Qt**: KDE.
* **Material Color Utility**: Material Foundation.
* **Abseil**: Google Inc.
* **Google Test**: Google Inc.
* **QWindowKit**: Stdware Collections.
* **Qmsetup**: Stdware Collections.
* **Syscmdline**: SineStriker.
* **libdbusmenu-lxqt**: lxqt.
* **Extra CMake Modules**: KDE.
* **KDE Frameworks 6**: KDE.

### 原版Dock
* **DDE Dock**: Deepin Community.
* **GXDE Dock**: GXDE Community.

### 模版 & 代码参考
* [Best-README-Template](https://github.com/othneildrew/Best-README-Template.git)
* [LXQt-Panel](https://github.com/lxqt/lxqt-panel.git)
* [PAUVControl-Qt](https://github.com/lxqt/pavucontrol-qt.git)
