import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import WebPStudio
Item {
    id: root
    required property Window host
    property bool inspectorOpen: true
    signal toggleInspector()
    signal toggleTheme()
    implicitHeight: 50
    RowLayout {
        anchors.fill: parent; spacing: 8
        Rectangle {
            Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 10
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.accent }
                GradientStop { position: 1; color: Theme.accentEnd }
            }
            LucideIcon { name: "diamond"; light: !Theme.dark; anchors.centerIn: parent }
        }
        GlassLabel { text: "WebP Studio"; font.pixelSize: 16; font.weight: Font.DemiBold }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            MouseArea {
                anchors.fill: parent
                onPressed: root.host.startSystemMove()
                onDoubleClicked: root.host.visibility === Window.Maximized ? root.host.showNormal() : root.host.showMaximized()
            }
        }
        GlassButton { symbol: Theme.dark ? "sun" : "moon"; hint: Theme.dark ? "Use light appearance" : "Use dark appearance"; onClicked: root.toggleTheme() }
        GlassButton { symbol: "settings"; selected: root.inspectorOpen; hint: "Toggle conversion settings"; onClicked: root.toggleInspector() }
        Item { Layout.preferredWidth: 8 }
        GlassButton { symbol: "minus"; hint: "Minimize"; onClicked: root.host.showMinimized() }
        GlassButton { symbol: "square"; hint: "Maximize or restore"; onClicked: root.host.visibility === Window.Maximized ? root.host.showNormal() : root.host.showMaximized() }
        GlassButton { symbol: "x"; destructive: true; hint: "Close"; onClicked: root.host.close() }
    }
}
