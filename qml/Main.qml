import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtQuick.Window
import WebPStudio
import "components"

Window {
    id: window
    width: 1240; height: 810; minimumWidth: 965; minimumHeight: 665
    visible: true; title: "WebP Studio"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: window.dark ? "#14283d" : "#c3d6ed"
    readonly property bool dark: converter.dark
    property color ink: window.dark ? "#eff7ff" : "#213850"
    property color muted: window.dark ? "#a4b9d1" : "#435b73"
    palette.window: window.dark ? "#20334b" : "#eaf2fa"
    palette.windowText: ink
    palette.text: ink
    palette.buttonText: ink
    palette.base: window.dark ? "#263b52" : "#f4f8fc"
    palette.button: window.dark ? "#39516e" : "#dce8f5"
    palette.highlight: "#3976ed"
    palette.highlightedText: "#ffffff"
    palette.mid: window.dark ? "#7893ae" : "#738ba3"
    property bool showSettings: true
    property int selectedRow: -1
    readonly property string symbolFont: "Segoe UI Symbol"

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: window.dark ? "#14283d" : "#e3effa" }
            GradientStop { position: .57; color: window.dark ? "#22334f" : "#c8dff2" }
            GradientStop { position: 1; color: window.dark ? "#131e3b" : "#b3c5eb" }
        }
    }
    Rectangle { width: 550; height: 550; x: -180; y: -220; radius: width/2; opacity: window.dark ? .19 : .33; color: "#7de7e8" }
    Rectangle { width: 510; height: 510; x: window.width-310; y: window.height-310; radius: width/2; opacity: window.dark ? .20 : .39; color: "#a6a7fa" }
    Rectangle { width: 420; height: 420; x: window.width*.46; y: -270; radius: width/2; opacity: window.dark ? .07 : .22; color: "#ffffff" }

    // Frameless chrome: title bar drag region, resize edges, window controls.
    Item {
        id: chrome
        x: 24; y: 13; width: parent.width-48; height: 48
        Row { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 10
            Rectangle { width: 35; height: 35; radius: 12; gradient: Gradient { GradientStop {position:0;color:"#9fe7fb"} GradientStop {position:1;color:"#738bff"} }
                LucideIcon { name: "diamond"; light: true; anchors.centerIn: parent; width: 24; height: 24 }
            }
            Column { anchors.verticalCenter: parent.verticalCenter; spacing: 1
                Text { text: "WebP Studio"; color: ink; font.pixelSize: 15; font.weight: Font.DemiBold }
                Text { text: "CRAFTED IMAGE CONVERSION"; color: muted; font.pixelSize: 9; font.letterSpacing: 1.8; font.weight: Font.Medium }
            }
        }
        MouseArea { anchors { left: parent.left; right: controls.left; top: parent.top; bottom: parent.bottom } onPressed: window.startSystemMove(); onDoubleClicked: window.visibility===Window.Maximized?window.showNormal():window.showMaximized() }
        Row { id: controls; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
            Repeater { model: ["minus", "square", "x"]
                delegate: Rectangle { required property int index; required property string modelData; width: 34; height: 30; radius: 11; color: buttonArea.containsMouse ? (index===2 ? "#f36f7b" : (window.dark ?"#466079":"#e8ffffff")) : "#20ffffff";
                    LucideIcon { name: modelData; light: window.dark || (buttonArea.containsMouse && index===2); anchors.centerIn: parent; width: 16; height: 16 }
                    MouseArea { id: buttonArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if(index===0)window.showMinimized(); else if(index===1)window.visibility===Window.Maximized?window.showNormal():window.showMaximized(); else window.close(); } }
                }
            }
        }
    }
    MouseArea { x: 0; y: 0; width: 7; height: parent.height; cursorShape: Qt.SizeHorCursor; onPressed: window.startSystemResize(Qt.LeftEdge) }
    MouseArea { x: parent.width-7; y: 0; width: 7; height: parent.height; cursorShape: Qt.SizeHorCursor; onPressed: window.startSystemResize(Qt.RightEdge) }
    MouseArea { x: 7; y: parent.height-7; width: parent.width-14; height: 7; cursorShape: Qt.SizeVerCursor; onPressed: window.startSystemResize(Qt.BottomEdge) }
    MouseArea { x: 7; y: 0; width: parent.width-14; height: 7; cursorShape: Qt.SizeVerCursor; onPressed: window.startSystemResize(Qt.TopEdge) }

    RowLayout { id: header; x: 34; y: 86; width: parent.width-68; height: 67; spacing: 10
        Column { Layout.fillWidth: true; spacing: 4
            Text { text: "Make every pixel count."; font.pixelSize: 29; font.weight: Font.DemiBold; color: ink; font.letterSpacing: -.7 }
            Text { text: "Beautifully small. Immaculately preserved."; font.pixelSize: 13; color: muted }
        }
        GlassButton { text: window.dark ?"Light appearance":"Dark appearance"; symbol: window.dark ? "sun" : "moon"; dark: window.dark; onClicked: converter.dark=!window.dark }
        GlassButton { text: showSettings?"Hide inspector":"Show inspector"; symbol: "settings"; dark: window.dark; onClicked: showSettings=!showSettings }
    }

    RowLayout {
        id: body
        x: 32; y: 174; width: parent.width-64; height: parent.height-252; spacing: 17
        ColumnLayout { Layout.fillWidth: true; Layout.fillHeight: true; spacing: 15
            GlassPanel { id: upload; Layout.fillWidth: true; Layout.preferredHeight: converter.count===0?215:133; dark: window.dark
                border.color: drop.containsDrag ? "#4e8bff" : (window.dark ? "#51ffffff":"#ddffffff")
                Behavior on Layout.preferredHeight { NumberAnimation { duration: 210 } }
                Column { anchors.centerIn: parent; spacing: 8
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 48; height: 48; radius: 18; color: window.dark ?"#4a8cc7":"#dceaff"; border.color: "#b5ffffff"
                        LucideIcon { anchors.centerIn: parent; name: "upload"; light: window.dark; width: 26; height: 26 }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Drop images here, or browse"; font.pixelSize: converter.count===0?18:15; font.weight: Font.DemiBold; color: ink }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "PNG · JPEG · BMP · TIFF · static GIF   /   entire folders"; font.pixelSize: 11; color: muted }
                }
                DropArea { id: drop; anchors.fill: parent; onDropped: function(event) { converter.addUrls(event.urls); event.acceptProposedAction() } }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: fileDialog.open() }
            }
            GlassPanel { Layout.fillWidth: true; Layout.fillHeight: true; dark: window.dark
                ColumnLayout { anchors.fill: parent; anchors.margins: 19; spacing: 12
                    RowLayout { Layout.fillWidth: true
                        Text { text: "Your images"; font.pixelSize: 16; font.weight: Font.DemiBold; color: ink }
                        Rectangle { radius: 10; width: countLabel.implicitWidth+20; height: 24; color: window.dark ?"#39516e":"#e2edfa"
                            Text { id: countLabel; anchors.centerIn: parent; text: converter.count+" files"; color: ink; font.pixelSize: 11; font.weight: Font.DemiBold }
                        }
                        Item { Layout.fillWidth: true }
                        GlassButton { text: "Add files"; symbol: "plus"; dark: window.dark; enabledButton: !converter.busy; onClicked: fileDialog.open() }
                        GlassButton { text: "Add folder"; symbol: "folder"; dark: window.dark; enabledButton: !converter.busy; onClicked: folderDialog.open() }
                        GlassButton { text: "Clear"; symbol: "trash"; dark: window.dark; enabledButton: !converter.busy&&converter.count>0; onClicked: converter.clear() }
                    }
                    Rectangle { Layout.fillWidth: true; height: 1; color: window.dark ?"#43ffffff":"#8ac3d7e9" }
                    ListView { id: files; add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180 } } displaced: Transition { NumberAnimation { properties: "x,y"; duration: 160; easing.type: Easing.OutCubic } } Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 8; model: converter
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                        delegate: Rectangle { id: item; required property int index; required property string fileName; required property url thumbnail; required property string inputSize; required property string outputSize; required property string fileStatus; required property string dimensions; required property string fileError;
                            width: files.width-8; height: 74; radius: 16; color: window.dark ?"#99526a77":"#aaffffff"; border.width: 1; border.color: window.dark ?"#28ffffff":"#e1ffffff"
                            RowLayout { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 12; spacing: 12
                                Rectangle { width: 55; height: 55; radius: 11; color: window.dark ?"#2a4158":"#dfebf7"; clip:true; Image { anchors.fill: parent; source: item.thumbnail; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 100; sourceSize.height: 100 } }
                                ColumnLayout { Layout.fillWidth: true; spacing: 4
                                    Text { text: item.fileName; font.pixelSize: 13; font.weight: Font.DemiBold; color: ink; elide: Text.ElideMiddle; Layout.fillWidth: true }
                                    Text { text: item.dimensions+"  ·  "+item.inputSize+(item.outputSize!=="—"?"  →  "+item.outputSize:""); font.pixelSize: 11; color: muted }
                                }
                                Column { spacing: 3; Layout.alignment: Qt.AlignVCenter
                                    Text { text: item.fileStatus; color: item.fileStatus==="Failed"?(window.dark?"#ff9da8":"#a32439"):item.fileStatus==="Converted"?(window.dark?"#83e3c9":"#176b59"):muted; font.pixelSize: 11; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignRight; width: 85 }
                                    Text { text: item.fileError; visible: item.fileError!==""; color: muted; font.pixelSize: 9; elide: Text.ElideRight; width: 85; horizontalAlignment: Text.AlignRight }
                                }
                                GlassButton { text: ""; symbol: "x"; dark: window.dark; enabledButton: !converter.busy; implicitWidth: 30; implicitHeight: 31; onClicked: converter.removeAt(item.index) }
                            }
                        }
                        Column { anchors.centerIn: parent; visible: files.count===0; spacing: 7
                            LucideIcon { name: "image"; light: window.dark; width: 34; height: 34; anchors.horizontalCenter: parent.horizontalCenter }
                            Text { text: "Your workspace is ready"; color: ink; font.pixelSize: 16; font.weight: Font.DemiBold; anchors.horizontalCenter: parent.horizontalCenter }
                            Text { text: "Selected images will appear here with previews and file sizes."; color: muted; font.pixelSize: 12; anchors.horizontalCenter: parent.horizontalCenter }
                        }
                    }
                }
            }
        }
        GlassPanel { visible: showSettings; Layout.preferredWidth: 330; Layout.fillHeight: true; dark: window.dark
            Flickable { anchors.fill: parent; anchors.margins: 20; clip: true; contentHeight: inspector.implicitHeight+12; boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                Column { id: inspector; width: parent.width; spacing: 17
                    Row { spacing: 9
                        LucideIcon { name: "settings"; light: window.dark }
                        Text { text: "Conversion inspector"; color: ink; font.pixelSize: 17; font.weight: Font.DemiBold }
                    }
                    Text { text: "ONE-CLICK PRESETS"; font.pixelSize: 10; font.letterSpacing: 1.6; font.weight: Font.Bold; color: muted }
                    Row { spacing: 6
                        Repeater { model: ["Pixel Perfect","Web Optimised","Smallest File"]
                            delegate: Rectangle { required property string modelData; width: (inspector.width-12)/3; height: 55; radius: 13; color: presetArea.containsMouse?(window.dark ?"#5b779b":"#ffffff"):(window.dark ?"#34516a88":"#d8ffffff"); border.color: window.dark ?"#40ffffff":"#ffffff"
                                Text { anchors.centerIn: parent; width: parent.width-8; text: modelData; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; color: ink; font.pixelSize: 11; font.weight: Font.DemiBold }
                                MouseArea { id: presetArea; anchors.fill: parent; hoverEnabled: true; onClicked: converter.preset(modelData) }
                            }
                        }
                    }
                    Rectangle { width: parent.width; height: 1; color: window.dark ?"#40ffffff":"#a5e0eaf4" }
                    Text { text: "COMPRESSION MODE"; font.pixelSize: 10; font.letterSpacing: 1.6; font.weight: Font.Bold; color: muted }
                    Row { spacing: 5
                        Repeater { model: [{label:"Lossless",value:"lossless"},{label:"Near lossless",value:"near"},{label:"Lossy",value:"lossy"}]
                            delegate: Rectangle { required property var modelData; width: (inspector.width-10)/3; height: 38; radius: 12; color: converter.mode===modelData.value?"#3976ed":(window.dark ?"#36546b":"#d9e8f5"); border.color: converter.mode===modelData.value?"#9cc4ff":"#42ffffff"
                                Text { anchors.centerIn: parent; text: modelData.label; color: converter.mode===modelData.value?"white":ink; font.pixelSize: 11; font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; onClicked: converter.mode=modelData.value }
                            }
                        }
                    }
                    Column { width: parent.width; visible: converter.mode!=="lossless"; spacing: 4
                        Row { width: parent.width; Text { text: "Image quality"; color: ink; font.pixelSize: 13 } Item {width:parent.width-170;height:1} Text {text:converter.quality+"%";color:ink;font.pixelSize:12;font.weight:Font.Bold} }
                        Slider { width: parent.width; from:0;to:100;stepSize:1;value:converter.quality;onMoved:converter.quality=Math.round(value) }
                    }
                    Column { width: parent.width; spacing: 4
                        Row { width: parent.width; Text {text:"Compression effort";color:ink;font.pixelSize:13} Item {width:parent.width-186;height:1}Text{text:converter.effort+" / 9";color:ink;font.pixelSize:12;font.weight:Font.Bold} }
                        Slider { width:parent.width;from:0;to:9;stepSize:1;value:converter.effort;onMoved:converter.effort=Math.round(value) }
                        Text { text: "Higher effort reduces file size but takes longer."; font.pixelSize: 10; color: muted; wrapMode: Text.Wrap; width: parent.width }
                    }
                    Rectangle { width: parent.width; height: 1; color: window.dark ?"#40ffffff":"#a5e0eaf4" }
                    Text { text: "BACKGROUND REMOVAL"; font.pixelSize: 10; font.letterSpacing: 1.6; font.weight: Font.Bold; color: muted }
                    RowLayout { width: parent.width
                        Text { text: "Remove white backgrounds"; color: ink; font.pixelSize: 12; Layout.fillWidth: true }
                        Switch { checked: converter.removeWhite; enabled: !converter.busy; onToggled: converter.removeWhite=checked }
                    }
                    Column { width: parent.width; visible: converter.removeWhite; spacing: 4
                        Text { text: "White tolerance: "+converter.whiteTolerance+" / 255"; color: ink; font.pixelSize: 12 }
                        Slider { width: parent.width; from: 0; to: 100; stepSize: 1; value: converter.whiteTolerance; enabled: !converter.busy; onMoved: converter.whiteTolerance=Math.round(value) }
                        Text { text: "Removes edge-connected white and near-white pixels. Enclosed white details are retained. Skip larger results is bypassed."; color: muted; font.pixelSize: 11; width: parent.width; wrapMode: Text.Wrap }
                    }
                    Rectangle { width: parent.width; height: 1; color: window.dark ? "#40ffffff":"#a5e0eaf4" }
                    Text { text: "OUTPUT & SAFETY"; font.pixelSize: 10; font.letterSpacing: 1.6; font.weight: Font.Bold; color: muted }
                    Repeater { model: [ {name:"Skip larger results",key:"skipLarger",info:"Keep existing PNGs when WebP is larger"},{name:"Exact transparent RGB",key:"exactAlpha",info:"Preserve hidden RGB beneath transparency"},{name:"Include nested folders",key:"recursive",info:"Search subfolders when adding directories"} ]
                        delegate: RowLayout { required property var modelData; width: inspector.width; spacing: 8
                            Column { Layout.fillWidth: true; spacing: 3
                                Text {text:modelData.name;color:ink;font.pixelSize:12;font.weight:Font.DemiBold}
                                Text {text:modelData.info;color:muted;font.pixelSize:10;wrapMode:Text.Wrap;width:230}
                            }
                            Switch { checked: converter[modelData.key]; onToggled: converter[modelData.key]=checked; scale:.76; Layout.preferredWidth:48 }
                        }
                    }
                    Text { text: "OUTPUT FOLDER"; font.pixelSize: 10; font.letterSpacing: 1.6; font.weight: Font.Bold; color: muted }
                    Rectangle {width:parent.width;height:47;radius:13;color:window.dark ?"#30506b":"#bbffffff";border.color:"#66ffffff"
                        RowLayout {anchors.fill:parent;anchors.leftMargin:11;anchors.rightMargin:7
                            Text {text:converter.outputFolder===""?"Alongside original images":converter.outputFolder;Layout.fillWidth:true;elide:Text.ElideMiddle;color:ink;font.pixelSize:11}
                            GlassButton {text:"Choose";symbol:"folder";dark:window.dark;implicitHeight:32;enabledButton:!converter.busy;onClicked:outputDialog.open()}
                        }
                    }
                    GlassButton { text: "Use source folders"; symbol: "folder"; dark: window.dark; enabledButton: !converter.busy && converter.outputFolder!==""; onClicked: converter.outputFolder="" }
                    Text { text: "Pixel Perfect verifies decoded RGBA values against the prepared image before writing your WebP."; color: muted; font.pixelSize: 11; width: parent.width; wrapMode: Text.Wrap }
                }
            }
        }
    }
    GlassPanel { id: footer; x: 32; y: window.height-64; width: window.width-64; height: 51; radius: 19; dark: window.dark
        RowLayout { anchors.fill: parent; anchors.leftMargin: 15; anchors.rightMargin: 7; spacing: 12
            Rectangle { width: 8;height:8;radius:4;color:converter.busy?"#e1ad60":"#54c7ae" }
            Text { text: converter.summary; color: ink; font.pixelSize: 11; Layout.fillWidth: true; elide: Text.ElideRight }
            Text { text: converter.busy ? Math.round(converter.progress*100)+"%" : "LIBWEBP 1.6"; color: muted; font.pixelSize: 10; font.weight: Font.DemiBold }
            GlassButton { text:"Output folder"; symbol:"folder"; dark:window.dark; implicitHeight:38; enabledButton:!converter.busy; onClicked:outputDialog.open() }
            GlassButton { text:"Open output"; symbol:"external"; dark:window.dark; implicitHeight:38; onClicked:converter.revealOutput() }
            GlassButton { text:converter.busy?"Cancel":"Convert to WebP"; symbol:converter.busy?"stop":"zap"; primary:true; dark:window.dark; enabledButton:converter.busy||converter.count>0; implicitHeight:38; onClicked:converter.busy?converter.cancel():converter.convertAll() }
        }
        Rectangle { anchors {left:parent.left;bottom:parent.bottom;right:parent.right} height: 3; radius: 2; visible:converter.busy; color:"#20ffffff"
            Rectangle {width:parent.width*converter.progress;height:3;radius:2;color:"#4a83f4";Behavior on width {NumberAnimation{duration:170}}}
        }
    }
    FileDialog {id:fileDialog;title:"Add images";fileMode:FileDialog.OpenFiles;nameFilters:["Images (*.png *.jpg *.jpeg *.bmp *.tif *.tiff *.gif)","All files (*)"];onAccepted:converter.addUrls(selectedFiles)}
    FolderDialog {id:folderDialog;title:"Add image folder";onAccepted:converter.addUrls([selectedFolder])}
    FolderDialog {id:outputDialog;title:"Choose output folder";onAccepted:converter.outputFolder=selectedFolder.toLocalFile()}
    Connections {target:converter;function onNotice(message){toast.text=message;toast.visible=true;toastTimer.restart()}}
    Rectangle {id:toast;visible:false;anchors.horizontalCenter:parent.horizontalCenter;y:window.height-121;width:toastText.implicitWidth+38;height:44;radius:17;color:window.dark ?"#d42d455f":"#f6ffffff";border.color:"#ccffffff";property alias text:toastText.text
        Text {id:toastText;anchors.centerIn:parent;color:ink;font.pixelSize:12;font.weight:Font.DemiBold}
        Timer {id:toastTimer;interval:3100;onTriggered:toast.visible=false}
    }
}
