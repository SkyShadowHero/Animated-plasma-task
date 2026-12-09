<div align="center"><a href="README.md">English</a> | 中文</div>

# Animated Plasma Task 插件 ![动画演示](demo.gif)

基于 KDE Plasma 6 插件的 Fork，带来按压 / 入场 / 最小化动画，并可选 Windows 11 风格窗口预览与开始菜单。

##### 目录

[简介](#简介) > [功能](#功能)（[任务栏](#任务栏)：[动画](#动画)、[装饰](#装饰)、[窗口预览](#窗口预览)、[音频与媒体](#音频与媒体)、[任务管理](#任务管理)；[启动器](#启动器)：[面板按钮](#面板按钮)、[经典 Kickoff](#经典-kickoff)、[Fluent 样式](#fluent-样式)、[Win11 开始菜单](#win11-开始菜单)） > [安装](#安装)（[预编译包](#预编译包)、[源码编译](#源码编译)、[打包](#打包)、[卸载](#卸载)）

## 简介

三个 Plasma 6 插件，在**添加小部件 → SkyAnimation** 中添加：

| 插件 | 插件 ID |
| --- | --- |
| 图标任务管理器 (SkyAnimation) | `org.kde.plasma.icontasks.skyler` |
| 任务管理器 (SkyAnimation) | `org.kde.plasma.taskmanager.skyler` |
| 应用启动器 (SkyAnimation) | `org.kde.plasma.kickoff.skyler` |

要求 Plasma 6.6+ / KF6 6.24+（源码针对 Plasma 6.6–6.8 开发）。插件包含编译好的 C++ `.so`，因此**无法**通过 Plasma 的“获取新小部件”（KDE Store）安装。

## 功能

两个任务管理器共用同样的动画和选项，任务管理器额外显示图标 + 文字。任务栏和启动器的常规管理功能多来自 KDE Plasma 上游，本 Fork 主要增加动画、装饰和 Win11 样式。

### 任务栏

#### 动画

* 按压缩放、入场滑入、退出滑出、最小化弹跳。
* 重显弹出、入场上弹、拖拽重排移动。
* 后台窗口翻页提醒。
* 悬停动画与五档动画速度。

#### 装饰

* KDE 主题装饰或自定义装饰。
* 白色高亮背景：深色 / 浅色不透明度分别可调，形状、大小可选。
* 自定义指示条：位置可选。
* 紧凑工具提示、按钮宽度和多行布局设置。

#### 窗口预览

* 实时窗口缩略图、分组窗口轮播和媒体控件。
* 可选 Win11 预览卡片：保持窗口比例、整卡悬停高亮。
* 浮动预览窗口，在任务按钮间滑动。
* MPRIS 专辑封面和模糊背景。

#### 音频与媒体

* 播放音频指示与点击静音。
* 提示内的音量滑块和 MPRIS 播放控件。
* 媒体快捷键与 Smart Launcher 徽章 / 进度。

#### 任务管理

* 分组、排序，按桌面 / 活动 / 屏幕过滤。
* 滚轮切换任务或调节音量。
* 键盘导航、启动器、跳转列表和完整窗口右键菜单。
* 拖放、多行布局和按活动固定启动器。

### 启动器

#### 面板按钮

* 按压缩放、悬停动画和自定义高亮。

#### 经典 Kickoff

* 分类、收藏、Places 和搜索。
* 网格 / 列表视图、紧凑模式、电源 / 会话按钮。

#### Fluent 样式

* Fluent 高亮、强调色胶囊、胶囊搜索框和仿亚克力背景。
* 强调色跟随 KDE 系统设置。

#### Win11 开始菜单

* 需先开启 Fluent 样式。居中搜索、固定应用网格、最近使用、所有应用列表或卡片、电源底栏。
* 独立窗口可缩放并记住尺寸，也支持在屏幕边缘居中打开。
* 应用和文件可从菜单拖出。

## 安装

### 预编译包

从 [Releases 页面](https://github.com/SkyShadowHero/Animated-plasma-task/releases) 下载 `.deb` / `.rpm` / `.pkg.tar.zst`。

```bash
# Debian / Ubuntu / Kubuntu 26.04+
sudo apt install ./plasma6-applets-animated-taskmanager-*.deb
# Fedora / RPM 系
sudo rpm -Uvh plasma6-applets-animated-taskmanager-*.rpm
# Arch / CachyOS
sudo pacman -U plasma6-applets-animated-taskmanager-*.pkg.tar.zst
```

重启 Shell 并添加小部件：

```bash
kquitapp6 plasmashell && plasmashell --replace
```

右键面板 → 添加小部件 → 搜索 `SkyAnimation`。

### 源码编译

#### 第一步：安装依赖

编译需要 Qt 6 / KDE Frameworks 6 / Plasma 6 的开发文件。完整的 Plasma 6 桌面通常已经装好大部分。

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

#### 第二步：下载、编译并安装

```bash
git clone https://github.com/SkyShadowHero/Animated-plasma-task.git
cd Animated-plasma-task
cmake -S . -B build -DCMAKE_INSTALL_PREFIX=/usr
cmake --build build --parallel $(nproc)
sudo cmake --install build
kquitapp6 plasmashell && plasmashell --replace
```

### 打包

以下脚本从**本地工作目录**构建（而非 GitHub tag）。版本号统一放在 `VERSION`，CMake、PKGBUILD 和 RPM spec 都从它读取：

```bash
tools/build-deb.sh    # Debian/Ubuntu；需要 file + dpkg-dev，需在目标发行版上运行
tools/build-arch.sh   # Arch/CachyOS；需要 makepkg + fakeroot
tools/build-rpm.sh    # Fedora/RHEL；需要 rpmbuild
```

产物分别位于 `build-deb/`、`build-arch/`、`build-rpm/`。可用 `BUILD_DIR=/path` 指定输出目录。

### 卸载

```bash
sudo cmake --build build --target uninstall
```

## 致谢

基于 KDE Plasma 原版插件，原作者 Eike Hein、Martin Graesslin、Mikel Johnson。Windows 11 风格窗口预览移植自 [KDE-Windows-Modern](https://github.com/Jeysef/KDE-Windows-Modern)（作者 Jeysef，GPL-3.0），详见 [ATTRIBUTION.md](ATTRIBUTION.md)。

## 许可证

- 代码：GPL-3.0-only（包含 GPL-3.0 的窗口预览移植代码，详见 [ATTRIBUTION.md](ATTRIBUTION.md)）
- 动画：CC-BY 4.0 SkyShadowHero
