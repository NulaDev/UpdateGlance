import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

// Ring that fills while updating, then a tick or a cross. Drawn on a 24 x 24 grid.
Item {
    id: gauge

    required property var widget
    readonly property string phase: widget.phase
    readonly property bool waiting: phase === "auth" || (phase === "running" && widget.progress <= 0)
    readonly property bool animate: visible && Kirigami.Units.longDuration > 1
    readonly property color ringColor: phase === "done" ? Kirigami.Theme.positiveTextColor
                                     : phase === "failed" ? Kirigami.Theme.negativeTextColor : widget.accent
    property real shown: waiting ? 0.22 : phase === "running" ? Math.max(0.04, widget.progress) : 1
    Behavior on shown { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }

    Item {
        width: 24
        height: 24
        anchors.centerIn: parent
        scale: Math.min(gauge.width, gauge.height) / 24

        component Line: ShapePath {
            strokeColor: Kirigami.Theme.textColor
            strokeWidth: 1.8
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            Line {
                strokeWidth: 2.4
                strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.25)
                PathAngleArc { centerX: 12; centerY: 12; radiusX: 9.8; radiusY: 9.8; startAngle: 0; sweepAngle: 360 }
            }
        }
        Shape {
            id: ring
            width: 24
            height: 24
            preferredRendererType: Shape.CurveRenderer
            Line {
                strokeWidth: 2.4
                strokeColor: gauge.ringColor
                PathAngleArc { centerX: 12; centerY: 12; radiusX: 9.8; radiusY: 9.8; startAngle: -90; sweepAngle: 360 * gauge.shown }
            }
            RotationAnimation on rotation {
                running: gauge.waiting && gauge.animate
                from: 0; to: 360
                duration: 1300
                loops: Animation.Infinite
                onRunningChanged: if (!running) ring.rotation = 0
            }
        }
        Shape {
            id: mark
            width: 24
            height: 24
            preferredRendererType: Shape.CurveRenderer
            Line {
                PathSvg {
                    path: gauge.phase === "done" ? "M7.8 12.4l2.9 2.9l5.6 -5.8"
                        : gauge.phase === "failed" ? "M9 9l6 6M15 9l-6 6"
                        : "M12 7.8v7.6M8.9 12.4l3.1 3.1l3.1 -3.1"
                }
            }
            SequentialAnimation on y {
                running: gauge.phase === "running" && gauge.animate
                loops: Animation.Infinite
                onRunningChanged: if (!running) mark.y = 0
                NumberAnimation { to: 1.2; duration: 450; easing.type: Easing.InOutQuad }
                NumberAnimation { to: -0.8; duration: 450; easing.type: Easing.InOutQuad }
            }
        }
    }
}
