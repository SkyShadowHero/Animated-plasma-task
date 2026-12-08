# Attribution

## KDE-Windows-Modern — Windows 11 style window previews (GPL-3.0)

The optional Windows 11 style window preview cards are a port of the Icon Tasks
applet from **KDE-Windows-Modern**:

- Project: <https://github.com/Jeysef/KDE-Windows-Modern>
- Author: Jeysef <josimich7@gmail.com>
- Ported from commit: [`36ff2b2`](https://github.com/Jeysef/KDE-Windows-Modern/commit/36ff2b2409145d67ace93edecbecc8fae6831441)
- Upstream files:
  - `plasma/applets/org.kde.windowsmodern.icontasks/contents/ui/ToolTipDelegate.qml`
  - `plasma/applets/org.kde.windowsmodern.icontasks/contents/ui/ToolTipInstance.qml`
- Upstream license: GNU General Public License v3.0 (GPL-3.0), see the
  `LICENSE` file in that repository.

The port lives in:

- `taskmanager-skyler/qml/ToolTipDelegateWin11.qml`
- `taskmanager-skyler/qml/ToolTipInstanceWin11.qml`
- `taskmanager-skyler/floatingtooltiparea.{h,cpp}`
- `taskmanager-skyler/floatingtooltipdialog.{h,cpp}`
- `taskmanager-skyler/qwayland-plasma-shell.h` (build-time stand-in for the
  qtwaylandscanner-generated header)

The floating tooltip area/dialog are based on libplasma's `ToolTipArea` /
`ToolTipDialog` (`plasma-framework`, GPL-2.0-or-later) by Marco Martin, Artur
Duque de Souza, Sebastian Kügler and David Edmundson, as carried by
KDE-Windows-Modern. The `positionAnchor` property added here makes the popup
follow an item that is animated between task buttons.

It reuses the card geometry, hover highlight, close button and thumbnail
behaviour from the upstream implementation. Those two files are therefore
distributed under **GPL-3.0-only** (see their SPDX headers), while the rest of
this repository keeps its original `GPL-2.0-or-later` licensing. Because a
combined work cannot be distributed under a license older than GPL-3.0, the
whole applet package is distributed under **GPL-3.0-only**.

The base tooltip code that KDE-Windows-Modern itself forked comes from the KDE
Plasma task manager (`plasma-desktop`) and is LGPL-2.0-or-later:

- Sebastian Kügler <sebas@kde.org>
- Martin Gräßlin <mgraesslin@kde.org>
- Kai Uwe Broulik <kde@privat.broulik.de>
- Roman Gilg <subdiff@gmail.com>
- Nate Graham <nate@kde.org>

The GNU GPL v3 text is available at <https://www.gnu.org/licenses/gpl-3.0.html>.
