pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.services

// Fullscreen overlay shown while an app is waiting on a verdict. Modal (grabs
// keyboard, dims the desktop) but clicking the scrim does NOT dismiss — a
// security prompt must be answered, not fat-fingered away.
Scope {
    id: root

    readonly property var current: Firewall.pending[0] ?? null
    readonly property bool open: Firewall.pendingCount > 0
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Hypr.focusedMonitor?.name) ?? Quickshell.screens[0]

    StyledWindow {
        id: win

        screen: root.focusedScreen
        name: "firewall-prompt"
        visible: root.open || closeTimer.running

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        // Holds the window alive through the exit animation.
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

        // Scrim.
        StyledRect {
            anchors.fill: parent
            color: Colours.palette.m3scrim
            opacity: root.open ? 0.55 : 0

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            MouseArea {
                anchors.fill: parent
            } // swallow clicks; intentionally no dismiss
        }

        // Card.
        StyledClippingRect {
            id: card

            anchors.centerIn: parent
            implicitWidth: 460
            implicitHeight: content.implicitHeight + Tokens.padding.extraLargeIncreased * 2

            radius: Tokens.rounding.large
            color: Colours.palette.m3surfaceContainer
            border.width: 1
            border.color: Colours.palette.m3primary

            opacity: root.open ? 1 : 0
            scale: root.open ? 1 : 0.9

            transform: Translate {
                y: root.open ? 0 : 40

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
                id: content

                anchors.centerIn: parent
                width: parent.width - Tokens.padding.extraLargeIncreased * 2
                spacing: Tokens.spacing.medium

                // Shield + heading.
                Row {
                    width: parent.width
                    spacing: Tokens.spacing.medium

                    StyledRect {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: implicitHeight
                        implicitHeight: shield.implicitHeight + Tokens.padding.large
                        radius: Tokens.rounding.full
                        color: Qt.alpha(Colours.palette.m3primary, 0.15)

                        MaterialIcon {
                            id: shield

                            anchors.centerIn: parent
                            text: "gpp_maybe"
                            fill: 1
                            color: Colours.palette.m3primary
                            fontStyle: Tokens.font.icon.large
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - parent.spacing - shield.width - Tokens.padding.large

                        StyledText {
                            text: qsTr("Connection request")
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.small
                        }

                        StyledText {
                            width: parent.width
                            text: root.current?.name ?? ""
                            color: Colours.palette.m3onSurface
                            font: Tokens.font.body.builders.large.weight(Font.Bold).build()
                            elide: Text.ElideRight
                        }
                    }
                }

                // Details.
                StyledRect {
                    width: parent.width
                    implicitHeight: details.implicitHeight + Tokens.padding.large * 2
                    radius: Tokens.rounding.medium
                    color: Colours.palette.m3surfaceContainerHigh

                    Column {
                        id: details

                        anchors.centerIn: parent
                        width: parent.width - Tokens.padding.large * 2
                        spacing: Tokens.spacing.small

                        DetailRow {
                            label: qsTr("Path")
                            value: root.current?.exe ?? ""
                            mono: true
                        }
                        DetailRow {
                            label: qsTr("Destination")
                            value: root.current ? `${root.current.dst}:${root.current.port}` : ""
                            mono: true
                        }
                        DetailRow {
                            label: qsTr("Protocol")
                            value: (root.current?.proto ?? "").toUpperCase()
                        }
                    }
                }

                StyledText {
                    visible: Firewall.pendingCount > 1
                    text: qsTr("＋%1 more waiting").arg(Firewall.pendingCount - 1)
                    color: Colours.palette.m3primary
                    font: Tokens.font.body.small
                }

                // Actions.
                Row {
                    width: parent.width
                    spacing: Tokens.spacing.small
                    layoutDirection: Qt.RightToLeft

                    PromptButton {
                        text: qsTr("Allow")
                        icon: "check"
                        accent: Colours.palette.m3primary
                        onColour: Colours.palette.m3onPrimary
                        onClicked: {
                            if (root.current)
                                Firewall.allow(root.current.id);
                        }
                    }

                    PromptButton {
                        text: qsTr("Deny")
                        icon: "block"
                        accent: Colours.palette.m3errorContainer
                        onColour: Colours.palette.m3onErrorContainer
                        onClicked: {
                            if (root.current)
                                Firewall.deny(root.current.id);
                        }
                    }

                    PromptButton {
                        text: qsTr("Once")
                        icon: "timelapse"
                        accent: Colours.palette.m3surfaceContainerHighest
                        onColour: Colours.palette.m3onSurface
                        onClicked: {
                            if (root.current)
                                Firewall.allowOnce(root.current.id);
                        }
                    }
                }
            }
        }
    }

    component DetailRow: Row {
        required property string label
        property string value
        property bool mono: false

        width: parent.width
        spacing: Tokens.spacing.medium

        StyledText {
            width: 96
            text: parent.label
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
        }

        StyledText {
            width: parent.width - parent.spacing - 96
            text: parent.value
            color: Colours.palette.m3onSurface
            font: parent.mono ? Tokens.font.mono.small : Tokens.font.body.small
            elide: Text.ElideMiddle
        }
    }

    component PromptButton: StyledRect {
        id: btn

        required property string text
        required property string icon
        required property color accent
        required property color onColour

        signal clicked

        implicitWidth: row.implicitWidth + Tokens.padding.large * 2
        implicitHeight: row.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.full
        color: accent
        scale: layer.containsMouse ? 1.05 : 1

        Behavior on scale {
            Anim {
                type: Anim.FastSpatial
            }
        }

        StateLayer {
            id: layer
            color: btn.onColour
            onClicked: btn.clicked()
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: Tokens.spacing.small

            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: btn.icon
                color: btn.onColour
                fontStyle: Tokens.font.icon.small
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: btn.text
                color: btn.onColour
                font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
            }
        }
    }
}
