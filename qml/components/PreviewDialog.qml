import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WebPStudio
Dialog {
    id:root
    required property var backend
    property string fileKey:""
    property var details:({})
    property real zoom:1
    property bool compare:true
    modal:true;anchors.centerIn:Overlay.overlay
    width:Math.min(960,Overlay.overlay.width-32);height:Math.min(660,Overlay.overlay.height-32)
    padding:12
    background:GlassPanel{}
    function inspect(key){fileKey=key;details=backend.fileDetails(key);compare=!!details.outputPath;zoom=1;open()}
    header:RowLayout{
        spacing:8
        GlassLabel{text:root.details.name||"Image preview";font.pixelSize:16;font.weight:Font.DemiBold;elide:Text.ElideMiddle;Layout.fillWidth:true;Layout.leftMargin:12}
        GlassButton{symbol:"x";hint:"Close preview";onClicked:root.close();Layout.rightMargin:12;Layout.topMargin:8}
    }
    contentItem:ColumnLayout{
        spacing:8
        RowLayout{
            Layout.fillWidth:true
            GlassLabel{text:(root.details.dimensions||"")+" · "+(root.details.inputSize||"");color:Theme.muted;Layout.fillWidth:true;elide:Text.ElideRight}
            GlassButton{text:root.compare?"Original only":"Compare";visible:!!root.details.outputPath;onClicked:root.compare=!root.compare}
        }
        RowLayout{
            Layout.fillWidth:true;Layout.fillHeight:true;spacing:8
            Repeater{
                model:root.compare?2:1
                delegate:ColumnLayout{
                    required property int index
                    Layout.fillWidth:true;Layout.fillHeight:true
                    SectionLabel{text:index===0?"Original":"WebP · "+(root.details.outputSize||"")}
                    Rectangle{
                        id:viewport;Layout.fillWidth:true;Layout.fillHeight:true;color:Theme.surface;radius:6;clip:true
                        Flickable{
                            anchors.fill:parent;clip:true;contentWidth:Math.max(width,picture.width);contentHeight:Math.max(height,picture.height)
                            Image{
                                id:picture;source:index===0?(root.details.source||""):(root.details.output||"");asynchronous:true
                                width:viewport.width*root.zoom;height:viewport.height*root.zoom;fillMode:Image.PreserveAspectFit
                                // Bounded decode size protects RAM when inspecting large render assets.
                                sourceSize:Qt.size(2048,2048)
                            }
                        }
                    }
                }
            }
        }
        RowLayout{
            Layout.fillWidth:true
            GlassLabel{text:"View scale";color:Theme.muted}
            Slider{from:1;to:3;stepSize:.25;value:root.zoom;onMoved:root.zoom=value;Layout.fillWidth:true}
            GlassLabel{text:Math.round(root.zoom*100)+"%"}
            GlassButton{text:"Reveal original";symbol:"folder";onClicked:root.backend.openFile(root.fileKey,false,true)}
            GlassButton{text:"Reveal WebP";symbol:"external";visible:!!root.details.outputPath;onClicked:root.backend.openFile(root.fileKey,true,true)}
        }
        GlassLabel{visible:!!root.details.error;text:root.details.error||"";color:Theme.warning;wrapMode:Text.Wrap;Layout.fillWidth:true}
    }
}
