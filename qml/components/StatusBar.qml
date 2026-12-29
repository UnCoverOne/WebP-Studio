import QtQuick
import QtQuick.Layouts
import WebPStudio
GlassPanel {
    id: root
    required property var backend
    readonly property bool compact: width < 730
    implicitHeight: compact ? 84 : 56
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 10; spacing: 5
        RowLayout {
            Layout.fillWidth: true; visible: root.compact
            GlassLabel { text: root.backend.importing ? "Scanning images…" : root.backend.summary; color: Theme.muted; Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: Theme.smallText }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Rectangle { width: 7; height: 7; radius: 4; color: root.backend.busy ? Theme.warning : Theme.success; visible: !root.compact }
            GlassLabel { visible: !root.compact; text: root.backend.importing ? "Scanning images…" : root.backend.summary; color: Theme.muted; Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: Theme.smallText }
            Item { visible: root.compact; Layout.fillWidth: true }
            GlassLabel { visible: root.backend.busy && !root.backend.importing; text: Math.round(root.backend.progress * 100) + "%"; color: Theme.accent }
            GlassButton { symbol: "external"; text: root.compact ? "" : "Open output"; hint: "Open output folder"; enabled: root.backend.count > 0 || root.backend.outputFolder !== ""; onClicked: root.backend.revealOutput() }
            GlassButton {
                primary: true; symbol: root.backend.busy ? "stop" : "zap"
                text: root.backend.busy ? "Cancel" : "Convert to WebP"
                enabled: root.backend.busy || root.backend.count > 0
                onClicked: root.backend.busy ? root.backend.cancel() : root.backend.convertAll()
            }
        }
    }
    Rectangle {
        visible: root.backend.busy && !root.backend.importing
        anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - 24; height: 3; radius: 2; color: Theme.surface
        Rectangle { width: parent.width * root.backend.progress; height: 3; radius: 2; color: Theme.accent; Behavior on width { NumberAnimation { duration: Theme.motion } } }
    }
}
