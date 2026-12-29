import QtQuick
Item {
    id: root
    property string name: ""
    property bool light: true
    implicitWidth: 18
    implicitHeight: 18
    Image {
        anchors.fill: parent
        source: root.name.length ? "qrc:/qt/qml/WebPStudio/assets/lucide/"+root.name+(root.light?"-light":"-dark")+".svg" : ""
        sourceSize: Qt.size(48,48)
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
