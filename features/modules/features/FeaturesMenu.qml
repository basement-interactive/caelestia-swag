pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services

// Feature-mode menu, toggled by the bar wrench. One switch row per entry in
// Features.features. Dismiss: click the scrim or press Escape.
Scope {
    id: root

    readonly property bool open: Features.menuOpen
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Hypr.focusedMonitor?.name) ?? Quickshell.screens[0]

    StyledWindow {
        id: win

        screen: root.focusedScreen
        name: "features-menu"
        visible: root.open || closeTimer.running

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        Timer {
            id: closeTimer
            interval: Tokens.anim.durations.large
        }

        Connections {
            target: root
            function onOpenChanged(): void {
                if (!root.open)
                    closeTimer.restart();
            }
        }

        StyledRect {
            anchors.fill: parent
            color: Colours.palette.m3scrim
            opacity: root.open ? 0.25 : 0

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: Features.menuOpen = false
            }
        }

        StyledClippingRect {
            id: card

            // Sits under the right bar cluster, where the wrench lives.
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: Tokens.sizes.bar.innerWidth + Tokens.padding.large * 2
            anchors.rightMargin: Tokens.padding.large * 2

            implicitWidth: 380
            implicitHeight: inner.implicitHeight

            radius: Tokens.rounding.large
            color: Colours.palette.m3surfaceContainer
            border.width: 1
            border.color: Qt.alpha(Colours.palette.m3primary, 0.6)

            opacity: root.open ? 1 : 0
            scale: root.open ? 1 : 0.94
            focus: root.open

            Keys.onEscapePressed: Features.menuOpen = false

            transform: Translate {
                y: root.open ? 0 : -30

                Behavior on y {
                    Anim {
                        type: Anim.Emphasized
                    }
                }
            }

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Behavior on scale {
                Anim {
                    type: Anim.Emphasized
                }
            }

            Column {
                id: inner

                width: parent.width
                spacing: 0

                // Header.
                Item {
                    width: parent.width
                    implicitHeight: header.implicitHeight + Tokens.padding.large * 2

                    Row {
                        id: header

                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: Tokens.padding.extraLargeIncreased
                        spacing: Tokens.spacing.medium

                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "build"
                            fill: 1
                            color: Colours.palette.m3primary
                            fontStyle: Tokens.font.icon.large
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter

                            StyledText {
                                text: qsTr("Features")
                                color: Colours.palette.m3onSurface
                                font: Tokens.font.body.builders.large.weight(Font.Bold).build()
                            }

                            StyledText {
                                text: Features.activeCount > 0 ? qsTr("%1 active").arg(Features.activeCount) : qsTr("All off")
                                color: Features.activeCount > 0 ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                                font: Tokens.font.body.small
                            }
                        }
                    }

                    MaterialIcon {
                        id: closeBtn

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: Tokens.padding.extraLargeIncreased

                        text: "close"
                        color: closeLayer.containsMouse ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant

                        StateLayer {
                            id: closeLayer
                            anchors.centerIn: parent
                            implicitWidth: parent.implicitHeight + Tokens.padding.medium
                            implicitHeight: implicitWidth
                            radius: Tokens.rounding.full
                            onClicked: Features.menuOpen = false
                        }
                    }
                }

                // One row per feature.
                Repeater {
                    model: ScriptModel {
                        values: Features.features
                    }

                    Item {
                        id: row

                        required property var modelData

                        width: inner.width
                        implicitHeight: rowContent.implicitHeight + Tokens.padding.large

                        StateLayer {
                            radius: 0
                            onClicked: Features.toggle(row.modelData.id)
                        }

                        RowLayout {
                            id: rowContent

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: Tokens.padding.extraLargeIncreased
                            anchors.rightMargin: Tokens.padding.extraLargeIncreased
                            spacing: Tokens.spacing.medium

                            MaterialIcon {
                                text: row.modelData.icon
                                color: row.modelData.enabled ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                                fill: row.modelData.enabled ? 1 : 0

                                Behavior on fill {
                                    Anim {
                                        type: Anim.DefaultEffects
                                    }
                                }
                            }

                            Column {
                                Layout.fillWidth: true

                                StyledText {
                                    text: row.modelData.name
                                    color: Colours.palette.m3onSurface
                                    font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
                                }

                                StyledText {
                                    width: parent.width
                                    text: row.modelData.desc
                                    color: Colours.palette.m3onSurfaceVariant
                                    font: Tokens.font.body.small
                                    wrapMode: Text.WordWrap
                                }
                            }

                            StyledSwitch {
                                checked: row.modelData.enabled
                                onToggled: Features.toggle(row.modelData.id)
                            }
                        }
                    }
                }

                // Footer hint.
                StyledText {
                    width: parent.width - Tokens.padding.extraLargeIncreased * 2
                    x: Tokens.padding.extraLargeIncreased
                    topPadding: Tokens.padding.medium
                    bottomPadding: Tokens.padding.large
                    text: qsTr("Modes persist across reboots. Add more in services/Features.qml.")
                    color: Colours.palette.m3outline
                    font: Tokens.font.body.small
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
