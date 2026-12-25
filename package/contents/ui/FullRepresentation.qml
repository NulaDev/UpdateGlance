import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

Item {
    id: full

    required property var widget
    readonly property bool jobView: widget.phase !== ""

    Layout.preferredWidth: Kirigami.Units.gridUnit * 21
    Layout.preferredHeight: Kirigami.Units.gridUnit * 25
    Layout.minimumWidth: Kirigami.Units.gridUnit * 17
    Layout.minimumHeight: Kirigami.Units.gridUnit * 14

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing

        // Headline, details, main button
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            ProgressIcon {
                widget: full.widget
                visible: full.jobView
                Layout.preferredWidth: Kirigami.Units.gridUnit * 2
                Layout.preferredHeight: Kirigami.Units.gridUnit * 2
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 3
                    elide: Text.ElideRight
                    text: !full.jobView ? widget.headline
                          : widget.phase === "running" && widget.progress > 0
                            ? i18n("Updating, %1%", Math.round(widget.progress * 100)) : widget.jobTitle
                }
                PC3.Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font: Kirigami.Theme.smallFont
                    opacity: 0.75
                    text: full.jobView ? widget.jobDetails : widget.details
                }
            }
            PC3.BusyIndicator {
                visible: widget.busy && !full.jobView
                running: visible
                Layout.preferredWidth: refreshButton.implicitHeight
                Layout.preferredHeight: refreshButton.implicitHeight
            }
            PC3.ToolButton {
                id: refreshButton
                visible: !widget.busy && !full.jobView
                icon.name: "view-refresh"
                display: PC3.AbstractButton.IconOnly
                text: i18n("Check again")
                onClicked: widget.refresh()
                PC3.ToolTip { text: refreshButton.text }
            }
            PC3.Button {
                visible: !full.jobView && widget.repoCount > 0
                highlighted: true
                icon.name: "system-software-update"
                text: i18n("Update")
                onClicked: widget.startUpdate()
            }
            PC3.Button {
                visible: widget.phase === "done" || widget.phase === "failed"
                highlighted: widget.phase === "done"
                text: widget.phase === "done" ? i18n("Done") : i18n("Back")
                onClicked: widget.closeJob()
            }
        }

        Notice {
            visible: widget.errorText !== "" && !full.jobView
            tint: Kirigami.Theme.negativeTextColor
            iconName: "dialog-error-symbolic"
            text: widget.errorText
        }

        // Running update
        PC3.ProgressBar {
            Layout.fillWidth: true
            visible: widget.updating
            indeterminate: widget.phase === "auth" || widget.progress <= 0
            value: widget.progress
        }
        Notice {
            visible: widget.phase === "done" && widget.jobKernel && widget.warnRestart
            tint: Kirigami.Theme.neutralTextColor
            iconName: "system-reboot-symbolic"
            text: i18n("The kernel was updated. Restart your PC to use it.")
        }
        Notice {
            visible: widget.phase === "done" && widget.pacnew > 0
            tint: Kirigami.Theme.neutralTextColor
            iconName: "document-edit-symbolic"
            text: i18np("1 new config file (.pacnew) to review. See the log below.",
                        "%1 new config files (.pacnew) to review. See the log below.", widget.pacnew)
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: full.jobView
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.textColor, 0.07)

            Flickable {
                id: logFlick
                property bool follow: true
                anchors.fill: parent
                anchors.margins: Kirigami.Units.largeSpacing
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: width
                contentHeight: logText.implicitHeight
                // Follow new output, unless you scrolled up to read something
                onMovementEnded: follow = atYEnd
                onContentHeightChanged: if (follow) toEnd()
                onHeightChanged: if (follow) toEnd()
                function toEnd() { contentY = Math.max(0, contentHeight - height); }

                TextEdit {
                    id: logText
                    width: logFlick.width
                    readOnly: true
                    selectByMouse: true
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.WrapAnywhere
                    color: Kirigami.Theme.textColor
                    selectionColor: Kirigami.Theme.highlightColor
                    font.family: "monospace"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize > 0 ? Kirigami.Theme.smallFont.pointSize : 8
                    text: widget.logText !== "" ? widget.logText
                          : widget.phase === "auth" ? i18n("Waiting for your password…") : ""
                }
            }
        }

        // Grouped list
        PC3.ScrollView {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !full.jobView && widget.total > 0
            contentWidth: availableWidth

            ColumnLayout {
                width: scroll.availableWidth
                spacing: Kirigami.Units.largeSpacing

                Group {
                    title: i18n("System")
                    iconName: "computer-symbolic"
                    items: widget.systemUpdates
                    open: widget.openSystem
                    onToggled: widget.openSystem = !widget.openSystem
                }
                Group {
                    title: i18n("Apps and libraries")
                    iconName: "applications-all-symbolic"
                    items: widget.appUpdates
                    open: widget.openApps
                    onToggled: widget.openApps = !widget.openApps
                }
                Group {
                    title: i18n("AUR")
                    iconName: "system-users-symbolic"
                    items: widget.aurUpdates
                    open: widget.openAur
                    onToggled: widget.openAur = !widget.openAur

                    PC3.ToolButton {
                        id: copyButton
                        property bool copied: false
                        readonly property string command: widget.aurHelper + " -Sua"
                        visible: widget.openAur
                        Layout.alignment: Qt.AlignRight
                        icon.name: copied ? "checkmark" : "edit-copy"
                        text: copied ? i18n("Copied: %1", command) : i18n("Copy command")
                        onClicked: {
                            clipboard.text = command;
                            clipboard.selectAll();
                            clipboard.copy();
                            copied = true;
                            copiedReset.restart();
                        }
                        Timer { id: copiedReset; interval: 3000; onTriggered: copyButton.copied = false }
                        PC3.ToolTip { text: i18n("AUR packages are built from user scripts, so update them in a terminal where you can review them.") }
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !full.jobView && widget.total === 0
            PlasmaExtras.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 2
                iconName: widget.failed ? "network-disconnect" : widget.checked ? "checkmark" : "view-refresh"
                text: widget.headline
            }
        }

    }

    TextEdit { id: clipboard; visible: false }

    component Group: Rectangle {
        id: group
        property string title
        property string iconName
        property var items: []
        property bool open: false
        default property alias extra: column.data
        signal toggled()

        Layout.fillWidth: true
        visible: items.length > 0
        implicitHeight: column.implicitHeight + Kirigami.Units.largeSpacing
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.textColor, 0.07)

        ColumnLayout {
            id: column
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Kirigami.Units.largeSpacing
            anchors.rightMargin: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing

            MouseArea {
                Layout.fillWidth: true
                implicitHeight: headRow.implicitHeight + Kirigami.Units.smallSpacing * 2
                cursorShape: Qt.PointingHandCursor
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: group.title + ", " + group.items.length
                Accessible.onPressAction: group.toggled()
                Keys.onSpacePressed: group.toggled()
                Keys.onReturnPressed: group.toggled()
                onClicked: group.toggled()

                RowLayout {
                    id: headRow
                    anchors.fill: parent
                    spacing: Kirigami.Units.largeSpacing
                    Kirigami.Icon {
                        source: group.iconName
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    }
                    PC3.Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        font.bold: true
                        text: group.title
                    }
                    PC3.Label {
                        font.bold: true
                        text: group.items.length
                    }
                    Kirigami.Icon {
                        source: "arrow-right-symbolic"
                        rotation: group.open ? 90 : 0
                        Behavior on rotation { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    }
                }
            }
            Repeater {
                model: group.open ? group.items : []
                delegate: RowLayout {
                    id: entry
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.largeSpacing
                    PC3.Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: entry.modelData.name
                    }
                    PC3.Label {
                        Layout.maximumWidth: group.width * 0.5
                        elide: Text.ElideMiddle
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        opacity: entry.modelData.kernel && widget.warnRestart ? 1 : 0.75
                        color: entry.modelData.kernel && widget.warnRestart ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                        text: entry.modelData.kernel && widget.warnRestart ? i18n("%1, restart", entry.modelData.to) : entry.modelData.to
                    }
                }
            }
        }
    }

    component Notice: Rectangle {
        id: notice
        property color tint
        property alias iconName: noticeIcon.source
        property alias text: noticeLabel.text
        Layout.fillWidth: true
        implicitHeight: noticeRow.implicitHeight + Kirigami.Units.largeSpacing
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(tint, 0.18)
        RowLayout {
            id: noticeRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Kirigami.Units.largeSpacing
            Kirigami.Icon {
                id: noticeIcon
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }
            PC3.Label {
                id: noticeLabel
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                font: Kirigami.Theme.smallFont
            }
        }
    }
}
