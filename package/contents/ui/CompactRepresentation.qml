import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    required property var widget
    property bool wasExpanded: false
    // The tray decides the size there. Directly on a panel, stay as small as a tray icon.
    readonly property real iconSize: widget.inTray ? Math.min(width, height)
                                     : Math.min(width, height, Kirigami.Units.iconSizes.smallMedium)
    readonly property real slot: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing * 2

    Layout.minimumWidth: widget.inTray || widget.isVertical ? -1 : slot
    Layout.maximumWidth: widget.inTray || widget.isVertical ? Infinity : slot
    Layout.minimumHeight: !widget.inTray && widget.isVertical ? slot : -1
    Layout.maximumHeight: !widget.inTray && widget.isVertical ? slot : Infinity

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onPressed: wasExpanded = widget.expanded
    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton)
            widget.refresh();
        else
            widget.expanded = !(wasExpanded || widget.expanded);
        wasExpanded = false;
    }
    Accessible.role: Accessible.Button
    Accessible.name: widget.toolTipMainText + ", " + widget.toolTipSubText

    Connections {
        target: compact.widget
        function onNudge() {
            if (Kirigami.Units.longDuration > 1)
                drop.restart();
        }
    }

    ProgressIcon {
        widget: compact.widget
        visible: compact.widget.phase !== ""
        anchors.centerIn: parent
        width: compact.iconSize
        height: width
    }

    // Drawn on a 24 x 24 grid
    Item {
        id: art
        visible: compact.widget.phase === ""
        width: 24
        height: 24
        anchors.centerIn: parent
        scale: compact.iconSize / 24

        component Line: ShapePath {
            strokeColor: Kirigami.Theme.textColor
            strokeWidth: 1.8
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
        }
        readonly property bool waiting: compact.widget.total > 0
        // Left edge of the number badge on this grid. The ring ends a little before it.
        readonly property real badgeLeft: (badge.x - (compact.width - compact.iconSize) / 2) / badge.unit
        readonly property real ringEnd: 360 - Math.acos(Math.max(-0.98, Math.min(0.1, (badgeLeft - 2.3 - 12) / 8))) * 180 / Math.PI

        // Up to date: a round arrow
        Shape {
            anchors.fill: parent
            visible: !art.waiting
            preferredRendererType: Shape.CurveRenderer
            Line { PathSvg { path: "M20 12.5a8 8 0 1 1 -2.5 -5.8M20 3.5v4.5h-4.5" } }
        }
        // Updates waiting: an open ring with a centred arrow head, the number sits in the gap
        Shape {
            anchors.fill: parent
            visible: art.waiting
            preferredRendererType: Shape.CurveRenderer
            Line {
                PathAngleArc { centerX: 12; centerY: 13.5; radiusX: 8; radiusY: 8; startAngle: 9; sweepAngle: art.ringEnd - 9 }
            }
        }
        Shape {
            id: arrow
            width: 24
            height: 24
            visible: art.waiting
            preferredRendererType: Shape.CurveRenderer
            Line { PathSvg { path: "M8.8 13.6l3.2 3.2l3.2 -3.2" } }
        }
        // Check failed and nothing is known to be waiting
        Rectangle {
            visible: compact.widget.failed && compact.widget.total === 0
            x: 16
            y: 1.5
            width: 7
            height: 7
            radius: 3.5
            antialiasing: true
            color: Kirigami.Theme.neutralTextColor
        }
    }

    // Number badge at the top right. Not part of the scaled drawing, so the digits stay sharp.
    Rectangle {
        id: badge
        readonly property real unit: compact.iconSize / 24
        readonly property color fill: compact.widget.accent
        readonly property bool bright: 0.299 * fill.r + 0.587 * fill.g + 0.114 * fill.b > 0.55
        visible: compact.widget.total > 0 && compact.widget.phase === ""
        height: Math.round(13 * unit)
        width: Math.max(height, Math.ceil(number.implicitWidth + 4 * unit))
        x: Math.round((compact.width + compact.iconSize) / 2 + 2 * unit) - width
        y: Math.round((compact.height - compact.iconSize) / 2 - unit)
        radius: height / 2
        antialiasing: true
        color: fill
        Behavior on color { ColorAnimation { duration: 400 } }

        Text {
            id: number
            anchors.centerIn: parent
            text: compact.widget.total > 99 ? "99+" : compact.widget.total
            color: badge.bright ? "#1b1e20" : "#ffffff"
            font.family: Kirigami.Theme.defaultFont.family
            font.pixelSize: Math.max(8, Math.round((compact.widget.total > 99 ? 8 : 11) * badge.unit))
            font.bold: true
        }
    }

    SequentialAnimation {
        id: drop
        loops: 2
        NumberAnimation { target: arrow; property: "y"; to: 1.6; duration: 220; easing.type: Easing.InOutQuad }
        NumberAnimation { target: arrow; property: "y"; to: 0; duration: 220; easing.type: Easing.InOutQuad }
    }
}
