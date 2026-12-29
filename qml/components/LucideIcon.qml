import QtQuick
Image {
    property string name: ""
    property bool light: true
    source: name.length ? "qrc:/qt/qml/WebPStudio/assets/lucide/"+name+(light?"-light":"-dark")+".svg" : ""
    sourceSize.width: 48
    sourceSize.height: 48
    width: 18; height: 18
    fillMode: Image.PreserveAspectFit
    smooth: true
}
