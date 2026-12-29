import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WebPStudio

GlassPanel {
    id: root
    required property var backend
    signal addFiles()
    signal addFolder()
    readonly property bool compact: width < 500
    highlighted: drop.containsDrag && !backend.busy
    DropArea {
        id: drop; anchors.fill: parent; z: 2
        enabled: !root.backend.busy
        onDropped: function(event) {
            if (event.hasUrls) { root.backend.addUrls(event.urls); event.acceptProposedAction() }
        }
    }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: Theme.padding; spacing: Theme.gap
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            GlassLabel { text: "Files"; font.pixelSize: 17; font.weight: Font.DemiBold }
            GlassLabel { text: root.backend.count.toString(); color: Theme.muted }
            Item { Layout.fillWidth: true }
            GlassButton { text: root.compact ? "" : "Add files"; symbol: "plus"; hint: "Add files (Ctrl+O)"; enabled: !root.backend.busy; onClicked: root.addFiles() }
            GlassButton { text: root.compact ? "" : "Folder"; symbol: "folder"; hint: "Add folder"; enabled: !root.backend.busy; onClicked: root.addFolder() }
            GlassButton { symbol: "trash"; hint: "Clear queue"; enabled: !root.backend.busy && root.backend.count > 0; onClicked: root.backend.clear() }
        }
        GlassDivider { Layout.fillWidth: true }
        RowLayout {
            visible: root.backend.count > 0
            Layout.fillWidth: true; spacing: 8
            SectionLabel { text: "Image"; Layout.fillWidth: true }
            SectionLabel { text: "Original"; Layout.preferredWidth: 68; visible: !root.compact }
            SectionLabel { text: "WebP"; Layout.preferredWidth: 68; visible: !root.compact }
            SectionLabel { text: "Status"; Layout.preferredWidth: 76 }
            Item { Layout.preferredWidth: 34 }
        }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            ListView {
                id: list; anchors.fill: parent; clip: true
                model: root.backend; spacing: 5; reuseItems: true; cacheBuffer: 150
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                delegate: Rectangle {
                    id: row
                    required property int index
                    required property string fileName
                    required property url thumbnail
                    required property string inputSize
                    required property string outputSize
                    required property string fileStatus
                    required property string dimensions
                    required property string fileError
                    width: list.width - 8; height: 57; radius: Theme.controlRadius
                    color: pointer.hovered ? Theme.hover : "#0affffff"
                    border.color: pointer.hovered ? Theme.line : "transparent"
                    HoverHandler { id: pointer }
                    RowLayout {
                        anchors.fill: parent; anchors.margins: 7; spacing: 8
                        Rectangle {
                            Layout.preferredWidth: 42; Layout.preferredHeight: 42
                            radius: 7; color: Theme.surface; clip: true
                            Image { anchors.fill: parent; anchors.margins: 2; source: row.thumbnail; fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize: Qt.size(84,84); cache: true }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 3
                            GlassLabel { text: row.fileName; font.weight: Font.Medium; elide: Text.ElideMiddle; Layout.fillWidth: true }
                            GlassLabel { text: row.dimensions + (root.compact ? "  ·  " + row.inputSize + (row.outputSize !== "—" ? " → " + row.outputSize : "") : ""); color: Theme.muted; font.pixelSize: Theme.smallText; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                        GlassLabel { text: row.inputSize; Layout.preferredWidth: 68; visible: !root.compact; font.pixelSize: Theme.smallText; color: Theme.muted }
                        GlassLabel { text: row.outputSize; Layout.preferredWidth: 68; visible: !root.compact; font.pixelSize: Theme.smallText }
                        GlassLabel {
                            text: row.fileStatus; Layout.preferredWidth: 76; font.pixelSize: Theme.smallText
                            color: row.fileStatus === "Converted" ? Theme.success : row.fileStatus === "Failed" ? Theme.danger : row.fileStatus === "Skipped" ? Theme.warning : Theme.muted
                            elide: Text.ElideRight
                            ToolTip.visible: pointer.hovered && row.fileError !== ""
                            ToolTip.text: row.fileError
                        }
                        GlassButton { symbol: "x"; hint: "Remove " + row.fileName; enabled: !root.backend.busy; Layout.preferredWidth: 34; onClicked: root.backend.removeAt(row.index) }
                    }
                }
            }
            ColumnLayout {
                visible: root.backend.count === 0
                anchors.centerIn: parent; width: Math.min(parent.width, 290); spacing: 12
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 62; Layout.preferredHeight: 62
                    radius: 22; color: Theme.hover; border.color: Theme.line
                    LucideIcon { name: "upload"; light: Theme.dark; anchors.centerIn: parent; width: 29; height: 29 }
                }
                GlassLabel { text: root.backend.importing ? "Scanning images…" : "Drop images or folders"; font.pixelSize: 19; font.weight: Font.DemiBold; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap }
                GlassLabel { text: "PNG, JPEG, BMP, TIFF and static GIF"; color: Theme.muted; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap }
                GlassButton { text: "Browse files"; symbol: "plus"; primary: true; enabled: !root.backend.busy; Layout.alignment: Qt.AlignHCenter; onClicked: root.addFiles() }
            }
        }
    }
}
