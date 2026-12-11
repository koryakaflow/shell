import QtQuick
import QtQuick.Templates
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services

Slider {
    id: root

    required property string icon
    property real oldValue
    property bool initialized

    // Where the handle is drawn: on a critically damped spring behind visualPosition, which keeps
    // its speed when the value changes again mid-way (an eased animation started over from slow
    // on each wheel notch, so the handle lagged behind). Straight with the pointer while dragged.
    property real shownPosition: visualPosition
    property real shownVelocity
    // Seconds for one period of the spring: glass-shell's "snappy"
    readonly property real response: 0.25

    orientation: Qt.Vertical

    background: StyledRect {
        color: Colours.layer(Colours.palette.m3surfaceContainer, 2)
        radius: Tokens.rounding.full

        StyledRect {
            anchors.left: parent.left
            anchors.right: parent.right

            y: root.handle.y
            implicitHeight: parent.height - y

            color: Colours.palette.m3secondary
            radius: parent.radius
        }
    }

    handle: Item {
        id: handle

        property alias moving: icon.moving

        y: root.shownPosition * (root.availableHeight - height)
        implicitWidth: root.width
        implicitHeight: root.width

        Elevation {
            anchors.fill: parent
            radius: rect.radius
            level: handleInteraction.containsMouse ? 2 : 1
        }

        StyledRect {
            id: rect

            anchors.fill: parent

            color: Colours.palette.m3inverseSurface
            radius: Tokens.rounding.full

            MouseArea {
                id: handleInteraction

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.NoButton
            }

            MaterialIcon {
                id: icon

                property bool moving

                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1
                text: moving ? Math.round(root.value * 100) : root.icon
                color: Colours.palette.m3inverseOnSurface
                font: moving ? Tokens.font.body.small : Tokens.font.icon.medium

                Behavior on moving {
                    SequentialAnimation {
                        Anim {
                            target: icon
                            property: "scale"
                            to: 0.3
                            duration: Tokens.anim.durations.small / 2
                            easing: Tokens.anim.standardAccel
                        }
                        PropertyAction {}
                        Anim {
                            target: icon
                            property: "scale"
                            to: 1
                            duration: Tokens.anim.durations.normal / 2
                            easing: Tokens.anim.standardDecel
                        }
                    }
                }
            }
        }
    }

    onPressedChanged: handle.moving = pressed

    onValueChanged: {
        if (!initialized) {
            initialized = true;
            return;
        }
        if (Math.abs(value - oldValue) < 0.01)
            return;
        oldValue = value;
        handle.moving = true;
        stateChangeDelay.restart();
    }

    Timer {
        id: stateChangeDelay

        interval: 500
        onTriggered: {
            if (!root.pressed)
                handle.moving = false;
        }
    }

    onVisualPositionChanged: {
        if (pressed || !initialized) {
            springFrames.stop();
            shownVelocity = 0;
            shownPosition = visualPosition;
        } else {
            springFrames.start();
        }
    }

    FrameAnimation {
        id: springFrames

        onTriggered: {
            const k = Math.pow(2 * Math.PI / root.response, 2);
            const c = 2 * Math.sqrt(k);
            const dt = Math.min(frameTime, 1 / 30);
            const steps = Math.max(1, Math.ceil(dt * 480));
            const h = dt / steps;
            const to = root.visualPosition;
            let x = root.shownPosition;
            let v = root.shownVelocity;
            for (let i = 0; i < steps; i++) {
                v += (-k * (x - to) - c * v) * h;
                x += v * h;
            }
            if (Math.abs(x - to) < 0.0005 && Math.abs(v) < 0.005) {
                x = to;
                v = 0;
                stop();
            }
            root.shownVelocity = v;
            root.shownPosition = x;
        }
    }
}
