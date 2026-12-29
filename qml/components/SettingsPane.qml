import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WebPStudio
GlassPanel {
    id:root
    required property var backend
    property bool advancedOpen:false
    property bool processingOpen:true
    ColumnLayout {
        anchors.fill:parent;anchors.margins:Theme.padding;spacing:10
        RowLayout {
            Layout.fillWidth:true
            GlassLabel{text:"Conversion";font.pixelSize:17;font.weight:Font.DemiBold;Layout.fillWidth:true}
        }
        ScrollView {
            id:scroll;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;contentWidth:availableWidth;ScrollBar.horizontal.policy:ScrollBar.AlwaysOff
            ColumnLayout {
                width:Math.max(0,scroll.availableWidth-5);spacing:12;enabled:!root.backend.busy
                SectionLabel{text:"Encoding mode"}
                RowLayout {
                    Layout.fillWidth:true;spacing:4
                    Repeater {
                        model:[{v:"lossless",t:"Lossless"},{v:"near",t:"Near-lossless"},{v:"lossy",t:"Lossy"}]
                        GlassButton {required property var modelData;text:modelData.t;selected:root.backend.mode===modelData.v;Layout.fillWidth:true;Layout.minimumWidth:0;onClicked:root.backend.mode=modelData.v}
                    }
                }
                GlassLabel {
                    text:root.backend.mode==="lossless"?"Preserve decoded pixels.":root.backend.mode==="near"?"Allow small pixel changes for smaller files.":"Allow image quality to be reduced."
                    color:Theme.muted;font.pixelSize:Theme.smallText;wrapMode:Text.Wrap;Layout.fillWidth:true
                }
                GlassSlider{visible:root.backend.mode!=="lossless";Layout.fillWidth:true;label:root.backend.mode==="near"?"Pixel preservation":"Image quality";suffix:"%";value:root.backend.quality;onMoved:function(v){root.backend.quality=Math.round(v)}}
                GlassSlider{
                    Layout.fillWidth:true;label:"Compression effort";suffix:" / "+to;to:root.backend.mode==="lossy"?6:9;value:Math.min(to,root.backend.effort)
                    onMoved:function(v){root.backend.effort=Math.round(v)}
                }
                RowLayout {
                    Layout.fillWidth:true
                    GlassLabel{text:"Faster";font.pixelSize:Theme.smallText;color:Theme.muted;Layout.fillWidth:true}
                    GlassLabel{text:"Smaller files";font.pixelSize:Theme.smallText;color:Theme.muted}
                }
                GlassDivider{Layout.fillWidth:true}
                GlassButton{text:root.processingOpen?"Image processing  −":"Image processing  +";Layout.fillWidth:true;onClicked:root.processingOpen=!root.processingOpen}
                ColumnLayout {
                    visible:root.processingOpen;Layout.fillWidth:true;spacing:8
                    GlassToggle{Layout.fillWidth:true;text:"Remove white background";checked:root.backend.removeWhite;onToggled:root.backend.removeWhite=checked}
                    GlassSlider{visible:root.backend.removeWhite;Layout.fillWidth:true;label:"White tolerance";suffix:" / 255";value:root.backend.whiteTolerance;onMoved:function(v){root.backend.whiteTolerance=Math.round(v)}}
                    GlassToggle{Layout.fillWidth:true;text:"Skip larger results";description:root.backend.removeWhite?"Unavailable during background removal.":"";checked:root.backend.skipLarger;enabled:!root.backend.removeWhite;onToggled:root.backend.skipLarger=checked}
                }
                GlassDivider{Layout.fillWidth:true}
                GlassButton{text:root.advancedOpen?"Advanced options  −":"Advanced options  +";Layout.fillWidth:true;onClicked:root.advancedOpen=!root.advancedOpen}
                ColumnLayout {
                    visible:root.advancedOpen;Layout.fillWidth:true;spacing:8
                    GlassToggle{Layout.fillWidth:true;text:"Exact transparent RGB";description:"Preserve RGB values beneath transparency.";checked:root.backend.exactAlpha;onToggled:root.backend.exactAlpha=checked}
                    GlassToggle{Layout.fillWidth:true;text:"Verify lossless pixels";description:"Independently verify pixel equality before writing.";checked:root.backend.verifyLossless;enabled:root.backend.mode==="lossless";onToggled:root.backend.verifyLossless=checked}
                }
                Item {Layout.preferredHeight:4}
            }
        }
    }
}
