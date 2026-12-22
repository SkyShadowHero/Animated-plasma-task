/*
    SPDX-FileCopyrightText: 2013 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2021 Mikel Johnson <mikel5764@gmail.com>
    SPDX-FileCopyrightText: 2022 Nate Graham <nate@kde.org>
    SPDX-FileCopyrightText: 2022 ivan tkachenko <me@ratijas.tk>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2

import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg
import org.kde.iconthemes as KIconThemes
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.config as KConfig
import org.kde.plasma.plasmoid

import "code/tools.js" as Tools

KCM.SimpleKCM {
    id: root

    property string cfg_menuLabel: menuLabel.text
    property string cfg_icon: Plasmoid.configuration.icon
    property alias cfg_appNameFormat: appNameFormat.currentIndex
    property bool cfg_paneSwap: Plasmoid.configuration.paneSwap
    property int cfg_favoritesDisplay: Plasmoid.configuration.favoritesDisplay
    property int cfg_applicationsDisplay: Plasmoid.configuration.applicationsDisplay
    property alias cfg_alphaSort: alphaSort.checked
    property var cfg_systemFavorites: String(Plasmoid.configuration.systemFavorites)
    property int cfg_primaryActions: Plasmoid.configuration.primaryActions
    property alias cfg_showActionButtonCaptions: showActionButtonCaptions.checked
    property alias cfg_compactMode: compactModeCheckbox.checked
    property alias cfg_highlightNewlyInstalledApps: highlightNewlyInstalledAppsCheckbox.checked
    property alias cfg_showFlatpakEmblem: showFlatpakEmblemCheckbox.checked
    property alias cfg_hoverEffect: hoverEffectCheckbox.checked
    property alias cfg_switchCategoryOnHover: switchCategoryOnHoverCheckbox.checked
    property alias cfg_useThemeDecorations: useThemeDecorationsCheckbox.checked
    property alias cfg_useCustomDecorations: useCustomDecorationsCheckbox.checked
    property alias cfg_useHighlight: useHighlightCheckbox.checked
    property alias cfg_highlightShape: highlightShapeCombo.currentIndex
    property alias cfg_highlightOpacityDark: highlightOpacityDarkSpin.value
    property alias cfg_highlightOpacityLight: highlightOpacityLightSpin.value
    property alias cfg_highlightScale: highlightScaleSpin.value
    property alias cfg_animationSpeed: animationSpeed.currentIndex
    property alias cfg_useFluentStyle: useFluentStyleCheckbox.checked
    property alias cfg_useAcrylic: useAcrylicCheckbox.checked
    property alias cfg_useWin11Menu: useWin11MenuCheckbox.checked
    property alias cfg_win11CenterPopup: win11CenterPopupCheckbox.checked
    property alias cfg_win11AppsAsCards: win11AppsAsCardsCheckbox.checked
    property alias cfg_win11AllAppsGrouping: win11AllAppsGroupingCombo.currentIndex
    property alias cfg_win11ShowRecent: win11ShowRecentCheckbox.checked
    property alias cfg_win11CardScale: win11CardScaleSpin.value
    property alias cfg_acrylicFollowsTheme: acrylicFollowsThemeCheckbox.checked
    property alias cfg_acrylicRadius: acrylicRadiusSpin.value

    Kirigami.FormLayout {
        QQC2.Button {
            id: iconButton

            Kirigami.FormData.label: i18nc("@label prefix for icon-only button", "Icon:") // qmllint disable unqualified

            implicitWidth: previewFrame.width + Kirigami.Units.smallSpacing * 2
            implicitHeight: previewFrame.height + Kirigami.Units.smallSpacing * 2
            hoverEnabled: true

            Accessible.name: i18nc("@action:button", "Change Application Launcher's icon") // qmllint disable unqualified
            Accessible.description: i18nc("@info:whatsthis", "Current icon is %1. Click to open menu to change the current icon or reset to the default icon.", root.cfg_icon) // qmllint disable unqualified
            Accessible.role: Accessible.ButtonMenu

            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            QQC2.ToolTip.text: i18nc("@info:tooltip", "Icon name is \"%1\"", root.cfg_icon) // qmllint disable unqualified
            QQC2.ToolTip.visible: iconButton.hovered && root.cfg_icon.length > 0

            KIconThemes.IconDialog {
                id: iconDialog
                onAccepted: {
                    root.cfg_icon = iconName || Tools.defaultIconName;
                }
            }

            onPressed: iconMenu.opened ? iconMenu.close() : iconMenu.open()

            KSvg.FrameSvgItem {
                id: previewFrame
                anchors.centerIn: parent
                imagePath: Plasmoid.formFactor === PlasmaCore.Types.Vertical || Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                        ? "widgets/panel-background" : "widgets/background"
                width: Kirigami.Units.iconSizes.large + fixedMargins.left + fixedMargins.right
                height: Kirigami.Units.iconSizes.large + fixedMargins.top + fixedMargins.bottom

                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.large
                    height: width
                    source: Tools.iconOrDefault(Plasmoid.formFactor, root.cfg_icon)
                }
            }

            QQC2.Menu {
                id: iconMenu

                // Appear below the button
                y: parent.height

                QQC2.MenuItem {
                    text: i18nc("@item:inmenu Open icon chooser dialog", "Choose…") // qmllint disable unqualified
                    icon.name: "document-open-folder"
                    Accessible.description: i18nc("@info:whatsthis", "Choose an icon for Application Launcher") // qmllint disable unqualified
                    onClicked: iconDialog.open()
                }
                QQC2.MenuItem {
                    text: i18nc("@item:inmenu Reset icon to default", "Reset to default icon") // qmllint disable unqualified
                    icon.name: "edit-clear"
                    enabled: root.cfg_icon !== Tools.defaultIconName
                    onClicked: root.cfg_icon = Tools.defaultIconName
                }
                QQC2.MenuItem {
                    text: i18nc("@action:inmenu", "Remove icon") // qmllint disable unqualified
                    icon.name: "delete"
                    enabled: root.cfg_icon !== "" && menuLabel.text && Plasmoid.formFactor !== PlasmaCore.Types.Vertical
                    onClicked: root.cfg_icon = ""
                }
            }
        }

        Kirigami.ActionTextField {
            id: menuLabel
            enabled: Plasmoid.formFactor !== PlasmaCore.Types.Vertical
            Kirigami.FormData.label: i18nc("@label:textbox", "Text label:") // qmllint disable unqualified
            text: Plasmoid.configuration.menuLabel
            placeholderText: i18nc("@info:placeholder", "Type here to add a text label") // qmllint disable unqualified
            onTextEdited: {
                root.cfg_menuLabel = menuLabel.text

                // This is to make sure that we always have a icon if there is no text.
                // If the user remove the icon and remove the text, without this, we'll have no icon and no text.
                // This is to force the icon to be there.
                if (!menuLabel.text) {
                    root.cfg_icon = root.cfg_icon || Tools.defaultIconName
                }
            }
            rightActions: QQC2.Action {
                icon.name: "edit-clear"
                enabled: menuLabel.text !== ""
                text: i18nc("@action:button", "Reset menu label") // qmllint disable unqualified
                onTriggered: {
                    menuLabel.clear()
                    root.cfg_menuLabel = ""
                    root.cfg_icon = root.cfg_icon || Tools.defaultIconName
                }
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 25
            visible: Plasmoid.formFactor === PlasmaCore.Types.Vertical
            text: i18nc("@info", "A text label cannot be set when the Panel is vertical.") // qmllint disable unqualified
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.ComboBox {
            id: appNameFormat

            Kirigami.FormData.label: i18nc("@label:listbox", "Show applications as:") // qmllint disable unqualified

            model: [i18nc("@item:inlistbox", "Name only"), i18nc("@item:inlistbox", "Description only"), i18nc("@item:inlistbox", "Name (Description)"), i18nc("@item:inlistbox", "Description (Name)")] // qmllint disable unqualified
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        RowLayout {
            Kirigami.FormData.label: i18nc("General options", "General:") // qmllint disable unqualified
            spacing: Kirigami.Units.smallSpacing
            QQC2.CheckBox {
                id: alphaSort
                text: i18nc("@option:check", "Sort applications alphabetically") // qmllint disable unqualified
            }

            Kirigami.ContextualHelpButton {
                toolTipText: i18nc("@info:whatsthis", "This doesn't affect how applications are sorted in either search results or the favorites page.") // qmllint disable unqualified
            }
        }

        QQC2.CheckBox {
            id: compactModeCheckbox
            text: i18nc("@option:check", "Use compact list item style") // qmllint disable unqualified
            checked: Plasmoid.configuration.compactMode
        }

        QQC2.CheckBox {
            id: highlightNewlyInstalledAppsCheckbox
            text: i18nc("@option:check", "Highlight newly-installed applications") // qmllint disable unqualified
        }

        QQC2.CheckBox {
            id: showFlatpakEmblemCheckbox
            text: i18nc("@option:check", "Show Flatpak emblem on application icons") // qmllint disable unqualified
        }

        QQC2.CheckBox {
            id: hoverEffectCheckbox
            text: i18n("Icon hover effect")
            checked: false
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.CheckBox {
            id: useThemeDecorationsCheckbox
            text: i18nc("@option:check", "Use KDE theme decorations")
            checked: true
        }

        QQC2.CheckBox {
            id: useCustomDecorationsCheckbox
            text: i18nc("@option:check", "Use custom launcher decorations")
            checked: false
        }

        QQC2.CheckBox {
            id: useHighlightCheckbox
            text: i18nc("@option:check", "Show highlight background on hover")
            enabled: useCustomDecorationsCheckbox.checked
            checked: false
        }

        QQC2.ComboBox {
            id: highlightShapeCombo
            Kirigami.FormData.label: i18nc("@label:listbox", "Highlight shape:")
            Layout.fillWidth: true
            enabled: useCustomDecorationsCheckbox.checked && useHighlightCheckbox.checked
            model: [
                i18nc("@item:inlistbox highlight shape", "Rounded rectangle"),
                i18nc("@item:inlistbox highlight shape", "Rectangle"),
                i18nc("@item:inlistbox highlight shape", "Circle")
            ]
        }

        QQC2.SpinBox {
            id: highlightOpacityDarkSpin
            Kirigami.FormData.label: i18nc("@label:spinbox", "Highlight opacity (dark):")
            enabled: useCustomDecorationsCheckbox.checked && useHighlightCheckbox.checked
            from: 0
            to: 100
            stepSize: 5
            value: 20
            editable: true
            textFromValue: function(val) { return val + "%" }
            valueFromText: function(txt) { return parseInt(txt) || 0 }
        }

        QQC2.SpinBox {
            id: highlightOpacityLightSpin
            Kirigami.FormData.label: i18nc("@label:spinbox", "Highlight opacity (light):")
            enabled: useCustomDecorationsCheckbox.checked && useHighlightCheckbox.checked
            from: 0
            to: 100
            stepSize: 5
            value: 60
            editable: true
            textFromValue: function(val) { return val + "%" }
            valueFromText: function(txt) { return parseInt(txt) || 0 }
        }

        QQC2.SpinBox {
            id: highlightScaleSpin
            Kirigami.FormData.label: i18nc("@label:spinbox", "Highlight size:")
            enabled: useCustomDecorationsCheckbox.checked && useHighlightCheckbox.checked
            from: 50
            to: 200
            stepSize: 5
            value: 90
            editable: true
            textFromValue: function(val) { return val + "%" }
            valueFromText: function(txt) { return parseInt(txt) || 90 }
        }

        QQC2.ComboBox {
            id: animationSpeed
            Kirigami.FormData.label: i18nc("@label:listbox", "Animation speed:")
            enabled: useCustomDecorationsCheckbox.checked
            Layout.fillWidth: true
            model: [
                i18nc("@item:inlistbox animation speed", "Very Fast"),
                i18nc("@item:inlistbox animation speed", "Fast"),
                i18nc("@item:inlistbox animation speed", "Normal"),
                i18nc("@item:inlistbox animation speed", "Slow"),
                i18nc("@item:inlistbox animation speed", "Very Slow")
            ]
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.CheckBox {
            id: useFluentStyleCheckbox
            text: i18nc("@option:check", "Use Fluent (Windows 11) styling for the popup")
            checked: false
        }

        QQC2.CheckBox {
            id: useAcrylicCheckbox
            text: i18nc("@option:check", "Fake acrylic backdrop behind the popup")
            enabled: useFluentStyleCheckbox.checked
            checked: false
        }

        QQC2.CheckBox {
            id: acrylicFollowsThemeCheckbox
            Kirigami.FormData.label: i18nc("@label:group prefix for fake acrylic options", "Fake acrylic mask:")
            text: i18nc("@option:check", "Take the corner radius from the Plasma style")
            enabled: useFluentStyleCheckbox.checked && useAcrylicCheckbox.checked
            checked: true
        }

        QQC2.SpinBox {
            id: acrylicRadiusSpin
            Kirigami.FormData.label: i18nc("@label:spinbox", "Corner radius:")
            // Only meaningful once the mask stops following the style, and only
            // when there is a mask at all.
            enabled: useFluentStyleCheckbox.checked && useAcrylicCheckbox.checked && !acrylicFollowsThemeCheckbox.checked
            from: 0
            to: 64
            stepSize: 1
            editable: true
            value: 12
            textFromValue: function(val) { return i18np("%1 pixel", "%1 pixels", val) }
            valueFromText: function(txt) { return parseInt(txt) || 0 }
        }

        QQC2.CheckBox {
            id: useWin11MenuCheckbox
            Kirigami.FormData.label: i18nc("@label:group prefix for menu layout options", "Menu layout:")
            text: i18nc("@option:check", "Windows 11 Start menu layout (Pinned, All apps, Recent)")
            enabled: useFluentStyleCheckbox.checked
            checked: false
        }

        QQC2.CheckBox {
            id: win11CenterPopupCheckbox
            Kirigami.FormData.label: i18nc("@label:group prefix for Win11 menu options", "Popup position:")
            text: i18nc("@option:check", "Open the launcher centred on the screen edge")
            enabled: useFluentStyleCheckbox.checked && useWin11MenuCheckbox.checked
            checked: false
        }

        QQC2.CheckBox {
            id: win11AppsAsCardsCheckbox
            Kirigami.FormData.label: i18nc("@label:group prefix for Win11 menu options", "All apps:")
            text: i18nc("@option:check", "Show as pinned-style cards instead of a list")
            enabled: useFluentStyleCheckbox.checked && useWin11MenuCheckbox.checked
            checked: false
        }

        QQC2.ComboBox {
            id: win11AllAppsGroupingCombo
            Kirigami.FormData.label: i18nc("@label:listbox", "Group by:")
            enabled: useFluentStyleCheckbox.checked && useWin11MenuCheckbox.checked
            model: [
                i18nc("@item:inlistbox all apps grouping", "First letter (A–Z)"), // qmllint disable unqualified
                i18nc("@item:inlistbox all apps grouping", "Category") // qmllint disable unqualified
            ]
        }

        QQC2.CheckBox {
            id: win11ShowRecentCheckbox
            Kirigami.FormData.label: i18nc("@label:group prefix for Win11 menu options", "Recent:")
            text: i18nc("@option:check", "Show recently used items above All apps")
            enabled: useFluentStyleCheckbox.checked && useWin11MenuCheckbox.checked
            checked: false
        }

        QQC2.SpinBox {
            id: win11CardScaleSpin
            Kirigami.FormData.label: i18nc("@label:spinbox", "Card size:")
            enabled: useFluentStyleCheckbox.checked && useWin11MenuCheckbox.checked
            from: 60
            to: 160
            stepSize: 5
            editable: true
            value: 100
            textFromValue: function(val) { return val + "%" }
            valueFromText: function(txt) { return parseInt(txt) || 100 }
        }

        QQC2.CheckBox {
            id: switchCategoryOnHoverCheckbox
            text: i18nc("@option:check", "Switch sidebar categories when hovering over them") // qmllint disable unqualified
        }

        QQC2.Button {
            enabled: KConfig.KAuthorized.authorizeControlModule("kcm_plasmasearch")
            icon.name: "settings-configure"
            text: i18nc("@action:button opens plasmasearch kcm", "Configure Search Plugins…") // qmllint disable unqualified
            onClicked: KCM.KCMLauncher.openSystemSettings("kcm_plasmasearch")
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.RadioButton {
            id: paneSwapOff
            Kirigami.FormData.label: i18nc("@label:group prefix for radio button group", "Sidebar position:") // qmllint disable unqualified
            text: mirrored ? i18nc("@option:radio sidebar position", "Right") : i18nc("option:radio sidebar position", "Left") // qmllint disable unqualified
            QQC2.ButtonGroup.group: paneSwapGroup
            property int index: 0
            checked: !Plasmoid.configuration.paneSwap
        }

        QQC2.RadioButton {
            id: paneSwapOn
            text: mirrored ? i18nc("@option:radio sidebar position", "Left") : i18nc("@option:radio sidebar position", "Right") // qmllint disable unqualified
            QQC2.ButtonGroup.group: paneSwapGroup
            property int index: 1
            checked: Plasmoid.configuration.paneSwap
        }

        QQC2.RadioButton {
            id: showFavoritesInGrid
            Kirigami.FormData.label: i18nc("@title:group prefix for radio button group", "Show favorites:") // qmllint disable unqualified
            text: i18nc("@option:radio Part of a sentence: 'Show favorites in a grid'", "In a grid") // qmllint disable unqualified
            QQC2.ButtonGroup.group: favoritesDisplayGroup
            property int index: 0
            checked: Plasmoid.configuration.favoritesDisplay === index
        }

        QQC2.RadioButton {
            id: showFavoritesInList
            text: i18nc("@option:radio Part of a sentence: 'Show favorites in a list'", "In a list") // qmllint disable unqualified
            QQC2.ButtonGroup.group: favoritesDisplayGroup
            property int index: 1
            checked: Plasmoid.configuration.favoritesDisplay === index
        }

        QQC2.RadioButton {
            id: showAppsInGrid
            Kirigami.FormData.label: i18nc("@title:group prefix for radio button group", "Show other applications:") // qmllint disable unqualified
            text: i18nc("@option:radio Part of a sentence: 'Show other applications in a grid'", "In a grid") // qmllint disable unqualified
            QQC2.ButtonGroup.group: applicationsDisplayGroup
            property int index: 0
            checked: Plasmoid.configuration.applicationsDisplay === index
        }

        QQC2.RadioButton {
            id: showAppsInList
            text: i18nc("@option:radio Part of a sentence: 'Show other applications in a list'", "In a list") // qmllint disable unqualified
            QQC2.ButtonGroup.group: applicationsDisplayGroup
            property int index: 1
            checked: Plasmoid.configuration.applicationsDisplay === index
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.RadioButton {
            id: powerActionsButton
            Kirigami.FormData.label: i18nc("@title:group prefix for radio button group", "Show buttons for:") // qmllint disable unqualified
            text: i18nc("@option:radio Show buttons for", "Power") // qmllint disable unqualified
            QQC2.ButtonGroup.group: radioGroup
            property string actions: "suspend,hibernate,reboot,shutdown"
            property int index: 0
            checked: Plasmoid.configuration.primaryActions === index
        }

        QQC2.RadioButton {
            id: sessionActionsButton
            text: i18nc("@option:radio Show buttons for", "Session") // qmllint disable unqualified
            QQC2.ButtonGroup.group: radioGroup
            property string actions: "lock-screen,logout,save-session,switch-user"
            property int index: 1
            checked: Plasmoid.configuration.primaryActions === index
        }

        QQC2.RadioButton {
            id: allActionsButton
            text: i18nc("@option:radio Show buttons for", "Power and session") // qmllint disable unqualified
            QQC2.ButtonGroup.group: radioGroup
            property string actions: "lock-screen,logout,save-session,switch-user,suspend,hibernate,reboot,shutdown"
            property int index: 3
            checked: Plasmoid.configuration.primaryActions === index
        }

        QQC2.CheckBox {
            id: showActionButtonCaptions
            text: i18nc("@option:check", "Show action button captions") // qmllint disable unqualified
        }
    }

    QQC2.ButtonGroup {
        id: paneSwapGroup
        onCheckedButtonChanged: {
            if (checkedButton) {
                root.cfg_paneSwap = checkedButton.index === 1
            }
        }
    }

    QQC2.ButtonGroup {
        id: favoritesDisplayGroup
        onCheckedButtonChanged: {
            if (checkedButton) {
                root.cfg_favoritesDisplay = checkedButton.index
            }
        }
    }

    QQC2.ButtonGroup {
        id: applicationsDisplayGroup
        onCheckedButtonChanged: {
            if (checkedButton) {
                root.cfg_applicationsDisplay = checkedButton.index
            }
        }
    }

    QQC2.ButtonGroup {
        id: radioGroup
        onCheckedButtonChanged: {
            if (checkedButton) {
                root.cfg_primaryActions = checkedButton.index
                root.cfg_systemFavorites = checkedButton.actions
            }
        }
    }
}
