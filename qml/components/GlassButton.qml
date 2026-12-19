import QtQuick
import QtQuick.Controls

Rectangle {
    id: root
    property alias text: caption.text
    property string symbol: ""
    property bool primary: false
    property bool dark: false
    property bool enabledButton: true
    signal clicked()
    implicitWidth: caption.implicitWidth + (symbol.length ? 64 : 37)
    implicitHeight: 44
    radius: 16
    opacity: enabledButton ? 1 : 0.48
    color: primary ? (area.pressed ? "#225cd3" : area.containsMouse ? "#447cff" : "#326df1") : dark ? (area.containsMouse ? "#60748a" : "#35516a") : (area.containsMouse ? "#ffffff" : "#dbffffff")
    border.color: primary ? "#94c6ff" : dark ? "#78a2bc" : "#faffffff"
    border.width: 1
    Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 12; rightMargin: 12; topMargin: 1 } height: 1; color: "#80ffffff" }
    Row { anchors.centerIn: parent; spacing: 9
        LucideIcon { visible: root.symbol.length>0; name: root.symbol; light: root.primary || root.dark; anchors.verticalCenter: parent.verticalCenter }
        Text { id: caption; color: root.primary ? "#ffffff" : root.dark ? "#f1f8ff" : "#263d5a"; font.pixelSize: 13; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
    }
    scale: area.pressed && enabledButton ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    Behavior on opacity { NumberAnimation { duration: 150 } }
    Behavior on color { ColorAnimation { duration: 155 } }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: enabledButton ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if(enabledButton) root.clicked() }
}
