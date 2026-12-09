<div align="center">English | <a href="READMECN.md">中文</a></div>

# Animated Plasma Task Plugins ![Animation demo](demo.gif)

Forked KDE Plasma 6 plasmoids with press / entry / minimize animations, plus an optional Windows 11 style task tooltip and Start menu.

##### Table of Contents

[Overview](#overview) > [Features](#features) ([Taskbar](#taskbar): [Animations](#animations), [Decorations](#decorations), [Window previews](#window-previews), [Audio and media](#audio-and-media), [Task management](#task-management); [Launcher](#launcher): [Panel button](#panel-button), [Classic Kickoff](#classic-kickoff), [Fluent styling](#fluent-styling), [Windows 11 Start menu](#windows-11-start-menu)) > [Installation](#installation) ([Pre-built packages](#pre-built-packages), [Build from source](#build-from-source), [Package from source](#package-from-source), [Uninstall](#uninstall))

## Overview

Three Plasma 6 applets; add them from **Add Widgets → SkyAnimation**.

| Plugin | Plugin ID |
| --- | --- |
| Icons-Only Task Manager (SkyAnimation) | `org.kde.plasma.icontasks.skyler` |
| Task Manager (SkyAnimation) | `org.kde.plasma.taskmanager.skyler` |
| Application Launcher (SkyAnimation) | `org.kde.plasma.kickoff.skyler` |

Requires Plasma 6.6+ / KF6 6.24+ (source is developed against Plasma 6.6–6.8). Because the applets ship a compiled C++ `.so`, they are **not** available through *Get New Widgets* (KDE Store).

## Features

Both task managers share the same animations and options; the Task Manager adds icon + text buttons. Most taskbar and launcher management features come from upstream KDE Plasma; this fork adds the animations, decorations and Win11 styling.

### Taskbar

#### Animations

* Press scale, entry slide-in, exit slide-out and minimize bounce.
* Reappear pop-up, entry bump and smooth reordering when tasks move.
* Background page-change bounce for minimized windows.
* Hover lift and icon zoom with five animation speeds.

#### Decorations

* KDE theme decorations or custom decorations.
* White highlight background with separate dark/light opacity settings, plus shape and size.
* Custom indicator bar with selectable position.
* Compact tooltips, adjustable button width and multi-row layout.

#### Window previews

* Live window thumbnails, grouped-window carousel and media controls.
* Optional Windows 11 preview cards with aspect-ratio thumbnails and whole-card hover.
* Floating tooltip window that slides between task buttons.
* Album art and blurred backdrop from MPRIS metadata.

#### Audio and media

* Playback indicators and click-to-mute.
* Volume slider and MPRIS play/pause and track controls in tooltips.
* Media keys and Smart Launcher badges / progress.

#### Task management

* Grouping, sorting and filtering by desktop, activity and screen.
* Wheel actions for switching tasks or changing volume.
* Keyboard navigation, launchers, jump lists and a full window context menu.
* Drag and drop, multi-row layout and per-activity pinning.

### Launcher

#### Panel button

* Press scale, hover animation and custom highlight.

#### Classic Kickoff

* Categories, favorites, Places and search.
* Grid / list views, compact mode and power / session buttons.

#### Fluent styling

* Fluent highlights, accent pill, capsule search field and fake acrylic backdrop.
* Accent colour follows KDE system settings.

#### Windows 11 Start menu

* Requires Fluent styling. Centered search, Pinned grid, Recent row, All apps list or cards and power footer.
* Own resizable window that remembers its size; can open centered on the screen edge.
* Apps and files can be dragged out of the menu.

## Installation

### Pre-built packages

Download `.deb` / `.rpm` / `.pkg.tar.zst` from the [Releases page](https://github.com/SkyShadowHero/Animated-plasma-task/releases).

```bash
# Debian / Ubuntu / Kubuntu 26.04+
sudo apt install ./plasma6-applets-animated-taskmanager-*.deb
# Fedora / RPM-based
sudo rpm -Uvh plasma6-applets-animated-taskmanager-*.rpm
# Arch / CachyOS
sudo pacman -U plasma6-applets-animated-taskmanager-*.pkg.tar.zst
```

Restart the shell and add the widget:

```bash
kquitapp6 plasmashell && plasmashell --replace
```

Right-click panel → Add Widgets → search `SkyAnimation`.

### Build from source

#### Step 1: Install dependencies

Qt 6 / KDE Frameworks 6 / Plasma 6 development files are required. A full Plasma 6 desktop already provides most of them.

**Arch Linux / CachyOS**

```bash
sudo pacman -S base-devel cmake extra-cmake-modules gettext \
  qt6-base qt6-declarative \
  ki18n knotifications kservice kwindowsystem kconfig kio kitemmodels \
  libplasma plasma-activities plasma-activities-stats libksysguard \
  plasma-workspace
```

**Ubuntu / Kubuntu 26.04+**

```bash
sudo apt install build-essential cmake extra-cmake-modules gettext \
  qt6-base-dev qt6-declarative-dev \
  libkf6i18n-dev libkf6notifications-dev libkf6service-dev \
  libkf6windowsystem-dev libkf6config-dev libkf6kio-dev libkf6itemmodels-dev \
  libplasma-dev libplasmaactivities-dev libplasmaactivitiesstats-dev \
  libksysguard-dev plasma-workspace-dev
```

**Fedora 43+**

```bash
sudo dnf install gcc-c++ cmake extra-cmake-modules gettext \
  qt6-qtbase-devel qt6-qtdeclarative-devel \
  kf6-ki18n-devel kf6-knotifications-devel kf6-kservice-devel \
  kf6-kwindowsystem-devel kf6-kconfig-devel kf6-kio-devel kf6-kitemmodels-devel \
  libplasma-devel plasma-activities-devel plasma-activities-stats-devel \
  libksysguard-devel plasma-workspace-devel
```

#### Step 2: Download, build and install

```bash
git clone https://github.com/SkyShadowHero/Animated-plasma-task.git
cd Animated-plasma-task
cmake -S . -B build -DCMAKE_INSTALL_PREFIX=/usr
cmake --build build --parallel $(nproc)
sudo cmake --install build
kquitapp6 plasmashell && plasmashell --replace
```

### Package from source

The scripts build from the **local working tree** (not a GitHub tag). The version lives in `VERSION`; CMake, PKGBUILD and the RPM spec all read it:

```bash
tools/build-deb.sh    # Debian/Ubuntu; needs file + dpkg-dev; run on the target distro
tools/build-arch.sh   # Arch/CachyOS; needs makepkg + fakeroot
tools/build-rpm.sh    # Fedora/RHEL; needs rpmbuild
```

Packages land in `build-deb/`, `build-arch/` and `build-rpm/` respectively. Set `BUILD_DIR=/path` to override.

### Uninstall

```bash
sudo cmake --build build --target uninstall
```

## Credits

Based on KDE Plasma plasmoids by Eike Hein, Martin Graesslin and Mikel Johnson. Windows 11 style window previews are ported from [KDE-Windows-Modern](https://github.com/Jeysef/KDE-Windows-Modern) by Jeysef (GPL-3.0); see [ATTRIBUTION.md](ATTRIBUTION.md).

## License

- Code: GPL-3.0-only (including the GPL-3.0 window-preview port; see [ATTRIBUTION.md](ATTRIBUTION.md))
- Animations: CC-BY 4.0 SkyShadowHero
