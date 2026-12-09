%global debug_package %{nil}
%global skyler_version %(cat %{_sourcedir}/VERSION)

Name:           plasma6-applets-animated-taskmanager
Version:        %{skyler_version}
Release:        1%{?dist}
Summary:        Forked KDE Plasma 6 plasmoids with press / entry / minimize animations

License:        GPL-3.0-only
URL:            https://github.com/SkyShadowHero/Animated-plasma-task
Source0:        https://github.com/SkyShadowHero/Animated-plasma-task/archive/refs/tags/%{skyler_version}.tar.gz

BuildArch:      x86_64

BuildRequires:  cmake
BuildRequires:  extra-cmake-modules
BuildRequires:  gcc-c++
BuildRequires:  cmake(Qt6Core)
BuildRequires:  cmake(Qt6Qml)
BuildRequires:  cmake(Qt6Quick)
BuildRequires:  cmake(KF6I18n)
BuildRequires:  cmake(KF6Notifications)
BuildRequires:  cmake(KF6Service)
BuildRequires:  cmake(KF6WindowSystem)
BuildRequires:  cmake(KF6Config)
BuildRequires:  cmake(KF6KIO)
BuildRequires:  cmake(Plasma)
BuildRequires:  cmake(PlasmaActivities)
BuildRequires:  cmake(PlasmaActivitiesStats)
BuildRequires:  cmake(KSysGuard)
BuildRequires:  cmake(LibNotificationManager)
BuildRequires:  cmake(KF6ItemModels)
BuildRequires:  gettext

Requires:       plasma-workspace
Requires:       hicolor-icon-theme

%description
A set of forked KDE Plasma 6 plasmoids that bring Windows/macOS-like
animations to the taskbar and the application launcher:

* Icons-Only Task Manager (SkyAnimation) — org.kde.plasma.icontasks.skyler
* Task Manager (SkyAnimation) — org.kde.plasma.taskmanager.skyler
* Application Launcher (SkyAnimation) — org.kde.plasma.kickoff.skyler

Features include press scale, entry slide-in, minimize bounce,
exit slide-out, reappear pop-up, hover animation, icon scaling,
5-speed animation settings and custom decorations.

%prep
%autosetup -n Animated-plasma-task-%{version} -p1

%build
%cmake
%cmake_build

%install
%cmake_install

# upstream installs the .pot template straight into /usr/share/locale
rm -f %{buildroot}%{_datadir}/locale/*.pot

%find_lang plasma_applet_org.kde.plasma.taskmanager.skyler || true
%find_lang plasma_applet_org.kde.plasma.kickoff.skyler || true
%find_lang plasma_applet_org.kde.plasma.icontasks.skyler || true

%files -f plasma_applet_org.kde.plasma.taskmanager.skyler.lang -f plasma_applet_org.kde.plasma.kickoff.skyler.lang -f plasma_applet_org.kde.plasma.icontasks.skyler.lang
%doc README.md READMECN.md
%{_libdir}/qt6/plugins/*
%{_datadir}/plasma/plasmoids/*

%changelog
* Wed Dec 09 2026 SkyShadowHero <a1233456333@163.com> - 1.1.11-1
- fix: Fix Win11 launcher hover mask clipping at grid and list edges when cards are enlarged
- update: Read the version from a single VERSION file across CMake, PKGBUILD and the RPM spec; bump to 1.1.11
- update: Name .deb packages -ubuntu-<arch>.deb instead of -Linux.deb
- update: Add KairikiFedora to the About page of all three plugins
- i18n: Refresh translations

* Wed Dec 09 2026 SkyShadowHero <a1233456333@163.com> - 1.1.10-1
- feat: Win11 preview cards enabled by default; taskbar and launcher hover masks unified as white, with separate dark (20%) / light (60%) opacity settings
- update: README rewritten, version bumped to 1.1.10
- i18n: zh_CN/zh_TW translations completed; author info added to all three plugins

* Tue Dec 08 2026 SkyShadowHero <a1233456333@163.com> - 1.1.9-1
- feat: Windows 11 style window previews with floating tooltips, a separate centred Win11 launcher with resize/size memory, and a Win11 card size setting; tooltip animations follow the 5-speed setting

* Thu Nov 26 2026 SkyShadowHero <a1233456333@163.com> - 1.1.8-1
- feat: match Plasma power-button order in Win11 Start menu, document install and build deps

* Thu Nov 26 2026 SkyShadowHero <a1233456333@163.com> - 1.1.7-1
- fix: allow dragging apps out of the Win11 menu

* Mon Nov 23 2026 SkyShadowHero <a1233456333@163.com> - 1.1.6-1
- update: translation

* Sun Nov 22 2026 SkyShadowHero <a1233456333@163.com> - 1.1.5-1
- feat: Port 8 recent upstream Plasma Desktop fixes to the task manager and Kickoff launcher: guard the window-highlight DBus call against a stale hover-leave, remove WithinBounds on the right-click handler, enable wheel scrolling in horizontal group tooltips, show an attention badge in tooltips, disable item reuse in KickoffGridView, keep the pressed state while an action menu is open, fit the initial menu height to sidebar content, and wrap long labels on the Appearance page.
- fix: Restore task context menus — the backend property reused its own name as the inner object id, so createObject() failed and every right-click crashed with "Cannot read showAllPlaces / Cannot call show of null".

* Sun Nov 22 2026 SkyShadowHero <a1233456333@163.com> - 1.1.4-1
- feat: pin external drops at drop location from upstream Plasma Desktop

* Fri Nov 20 2026 SkyShadowHero <a1233456333@163.com> - 1.1.3-1
- feat: Add a Windows 11 style start menu layout.
- feat: Add a fake-acrylic backdrop with its own toggle; corner radius follows the Plasma style or can be set by hand.
- feat: Add background page-change bounce and indicator flash to the task manager: when a minimized, non-active window changes title or demands attention, the icon hops twice and the indicator flashes the accent colour twice.
- feat: Add an "Animation speed" setting to the launcher, matching the task manager's five steps.
- fix: Hide the shell's expanded tab frame behind the launcher when KDE theme decorations are off — the blue bar came from the desktop shell, not the applet's background.
- fix: The task highlight mask no longer blinks when hover turns into active — one mask now fades between the hover and active alphas.
- i18n: Generalise Recent wording to items and add the new strings across all 59 catalogs.
- update: Bump the version to 1.1.3 and complete the PKGBUILD dependencies.

* Mon Nov 09 2026 SkyShadowHero <a1233456333@163.com> - 1.1.2-2
- update: update translation

* Fri Nov 06 2026 SkyShadowHero <a1233456333@163.com> - 1.1.2-1
- feat: Add a Fluent (Windows 11) styling switch for the launcher popup.
- feat: Add animated hover/press feedback, a sidebar accent pill, a sliding tab indicator and a restyled search field.
- feat: Add an "Automatic" highlight colour and a highlight size setting to the taskbar.
- feat: Resolve the real KDE accent colour in both widgets.
- fix: Fix taskbar indicator colouring and its hover behaviour.

* Sun Sep 06 2026 SkyShadowHero <a1233456333@163.com> - 1.1.1-2
- fix: translation for kickoff-skyler and taskmanager-skyler

* Sun Sep 06 2026 SkyShadowHero <a1233456333@163.com> - 1.1.1-1
- update: update translation by @EvernightFedora

* Sat Sep 05 2026 SkyShadowHero <a1233456333@163.com> - 1.1.0-2
- fix: the kickoff misaligned problem

* Sun Aug 23 2026 SkyShadowHero <a1233456333@163.com> - 1.1.0-1
- feat: icon+text task manager highlight now spans the whole icon+text button
- fix: task manager applet(icon+text variant) could not be added by @xjyzs
- fix: TypeError Cannot read property 'useThemeDecorations'

* Sat Aug 15 2026 SkyShadowHero <a1233456333@163.com> - 1.0.8-1
- feat: add demo.gif showcasing plugin animations
- fix: closing ghost icon now matches the live icon's size/position
- fix: indicator bar now follows the KDE accent color by reading kdeglobals AccentColor directly

* Fri Aug 14 2026 SkyShadowHero <a1233456333@163.com> - 1.0.7-1
- feat: Taskbar & launcher highlight overlays unified
- feat: Launcher decoration settings: toggle KDE theme decorations vs. custom highlight
- feat: Taskbar per-task hover highlight
- feat: Indicator bar+dot centered as a unit
- feat: kickoff translations — own domain, 59 languages from upstream + zh_CN additions
- fix: Indicator/highlight no longer drifts left when the icon uses anchor-based centering
- fix: Bar no longer jitters while thickening on hover
- fix: Launcher highlight now matches the icon size

* Thu Aug 13 2026 SkyShadowHero <a1233456333@163.com> - 1.0.6-1
- feat: Add master switch to toggle between KDE theme decorations and custom decorations, plus a fully custom indicator bar with position and color settings
- feat: Add highlight background behind the icon for hover and active states, with options and  animation
- feat: Add a taskbar-level shared hover highlight that slides smoothly between icons as the mouse moves across them, with a delayed fade-out after leaving
- feat: Make the hover lift direction configurable
- feat: Move all animation settings to the Appearance page under a dedicated "Animation" section; fine-tune indicator line lengths
- feat: Bump version to 1.0.6 and adjust decoration defaults — KDE theme decorations on by default; when custom decorations are enabled, indicator is on and highlight is off
- fix: Fix indicator position switching glitches

* Sun Aug 09 2026 SkyShadowHero <a1233456333@163.com> - 1.0.5-1
- feat: taskbar icon scaling (20-150%), kickoff hover lift, and icon hover animation with 5-speed control
- fix: restore missing hover checkbox and improve KF6 compatibility
- docs: update README and fix license formatting

* Thu Jul 02 2026 SkyShadowHero <a1233456333@163.com> - 1.0.4-1
- feat: improve task minimize/reappear timing and
- feat: add launcher sidebar hover animation

* Sun Jun 28 2026 SkyShadowHero <a1233456333@163.com> - 1.0.3-1
- feat: compact mini tooltip layout with toggle
- fix: pinned group exit animation firing twice when leftover windows are minimized
- chore: remove unused code

* Sun Jun 28 2026 SkyShadowHero <a1233456333@163.com> - 1.0.2-1
- feat: add entry bump, fix multi-window close reappear & restore drag reorder animation
- fix: some bugs

* Sun Jun 28 2026 SkyShadowHero <a1233456333@163.com> - 1.0.1-1
- add: exiting ghost animation

* Fri Jun 19 2026 SkyShadowHero <a1233456333@163.com> - 1.0.0-1
- inital release
