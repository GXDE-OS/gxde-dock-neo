# GXDE Dock (Remake VER)
GXDE Dock is the dock of GXDE Desktop Environment. It was based on a fork of old DDE Dock before, 
and now it is based on [HuskyPanel](https://github.com/Flake-Shell/Husky-Panel.git).

Currently, DDE 15's `fashion` and `effcient` modes are supportted.

## Tech Stack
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

Yay!! No DTK2 required!

## Building GXDE Dock
### Handle ECM
ECM (Extra CMake Modules) is required by the vendored `layer-shell-qt`.

If your system ECM version is too low then no worries!! To solve this, we have vendored the ECM module as well.
Whenever the vendored `layer-shell-qt` is built (`-DUSE_VENDORED_LIBS=ON`, or `-DDEBIAN_PRESET=ON` on a system whose LayerShellQt is older than 6.4, such as Debian trixie / GXDE OS 25) and the system ECM is too old for it, CMake builds the vendored ECM into `<build dir>/ecm-install` by itself.

You can also build it ahead of time. Open a terminal, make sure you are **on project root**, then execute the following: 
```bash
./scripts/configure_ecm.sh
```

If you see the log output:
```bash
[ OK ] ECM should be built and available in "/home/char/Desktop/Repository/GXDE/gxde-dock-neo/build/ecm-install/" now.
```

... then you're good to go!!

### Install Dependencies
#### Debian-Based Distributions
> ℹ️ **Note**: On Debian forky/sid/Ubuntu 26, etc. (Qt ≥ 6.10), `qt6-wayland-dev-tools` no longer exists —
> `qtwaylandscanner` now ships in `qt6-base-dev-tools`. Drop `qt6-wayland-dev-tools` from
> the command above and install `qt6-base-dev-tools` instead.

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

### Build GXDE Dock Manually
Configure with vendored libraries, then build:
```bash
mkdir build && cd build
cmake -DCMAKE_BUILD_TYPE=Release ..
cmake --build .
```

### (OPTIONAL) Install to System
```bash
sudo cmake --install .
```

### Packaging
#### Debian-Based Distributions
We have provided a `build-deb` script. If it is your first time to use the script, run: 
```bash
$ ./build-deb -d
```

This will automatically install the dependencies for this dock and build the dock.

From the second time you may run: 
```bash
$ ./build-deb
```

... which skips dependency checking.

After a successful building you may find your artifacts on the parent folder of the project root.

To do a clean-up, run:
```bash
$ ./build-deb -c
```

Please note that this command also deletes your artifacts so please be sure to back them up if you 
need them.

#### Archlinux Packaging
```bash
$ cd arch
$ makepkg -si  # or makepkg -s if you don't want to install it right away
```

## Contributors
<a href="https://github.com/GXDE-OS/gxde-dock-neo/contributors">
  <img src="https://contrib.rocks/image?repo=GXDE-OS/gxde-dock-neo" alt="contrib.rocks image" />
</a>

## License
This project is licensed under GNU GENERAL PUBLIC LICENSE Version 3, you may find a copy of the license
under the [COPYING](./COPYING) file.

For the vendored libraries, their licensing info may be found on [lib/3rdparty/VERSION.md](./lib/3rdparty/VERSION.md).

## Acknowledgments
### Authors of Third Party Libraries Used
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

### Original Docks
* **DDE Dock**: Deepin Community.
* **GXDE Dock**: GXDE Community.

### Template & Reference
* [Best-README-Template](https://github.com/othneildrew/Best-README-Template.git)
* [LXQt-Panel](https://github.com/lxqt/lxqt-panel.git)
* [PAUVControl-Qt](https://github.com/lxqt/pavucontrol-qt.git)
