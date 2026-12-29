import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WebPStudio
GlassPanel {
    id: root
    required property var backend
    signal addFiles()
    signal addFolder()
    signal inspectFile(string key)
    property var selectedKeys: []
    property string anchorKey: ""
    property string mode: "compact"
    property string sortKey: "name"
    property bool descending: false
    property string filter: ""
    property string contextKey: ""
    property var contextDetails: ({})
    readonly property bool compact: width < 565
    readonly property bool gridMode: mode==="grid"
    readonly property int gridColumns: Math.max(1,Math.floor(viewHost.width/152))
    highlighted: drop.containsDrag && !backend.busy
    function applyView(){backend.configureView(search.text,filter,sortKey,descending)}
    function select(key,modifiers,context){
        if(context && selectedKeys.indexOf(key)>=0){contextKey=key;contextDetails=backend.fileDetails(key);fileMenu.popup();return}
        var next=selectedKeys.slice()
        if((modifiers & Qt.ShiftModifier) && anchorKey!==""){
            var keys=backend.visibleKeys(),a=keys.indexOf(anchorKey),b=keys.indexOf(key)
            if(a>=0&&b>=0)next=keys.slice(Math.min(a,b),Math.max(a,b)+1)
            else next=[key]
        }else if(modifiers & Qt.ControlModifier){
            var i=next.indexOf(key);if(i>=0)next.splice(i,1);else next.push(key);anchorKey=key
        }else{next=[key];anchorKey=key}
        selectedKeys=next
        if(viewLoader.item)viewLoader.item.forceActiveFocus()
        if(context){contextKey=key;contextDetails=backend.fileDetails(key);fileMenu.popup()}
    }
    function clearSelection(){selectedKeys=[];anchorKey=""}
    function removeSelection(){backend.removeSelected(selectedKeys);clearSelection()}
    function selectAll(){selectedKeys=backend.visibleKeys()}
    function stepSelection(delta,extend){
        var keys=backend.visibleKeys();if(!keys.length)return
        var current=keys.indexOf(selectedKeys.length?selectedKeys[selectedKeys.length-1]:"")
        var next=Math.max(0,Math.min(keys.length-1,current<0?0:current+delta))
        select(keys[next],extend?Qt.ShiftModifier:0,false)
        if(viewLoader.item)viewLoader.item.positionViewAtIndex(next,root.gridMode?GridView.Contain:ListView.Contain)
    }
    DropArea {
        id: drop; anchors.fill: parent; z: 2; enabled: !root.backend.busy
        onDropped: function(event){if(event.hasUrls){root.backend.addUrls(event.urls);event.acceptProposedAction()}}
    }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: Theme.padding; spacing: 8
        RowLayout {
            Layout.fillWidth: true; spacing: 5
            GlassButton { text: "Add files"; symbol:"plus"; hint:"Add files (Ctrl+O)"; enabled: !root.backend.busy; onClicked:root.addFiles() }
            GlassButton { symbol:"folder"; hint:"Add folder"; enabled: !root.backend.busy; onClicked:root.addFolder() }
            TextField {
                id: search; Layout.fillWidth: true; Layout.minimumWidth: 55
                placeholderText: "Search files"; color: Theme.text; placeholderTextColor: Theme.muted
                font.pixelSize: Theme.textSize; padding: 7
                background: Rectangle { radius:Theme.controlRadius;color:Theme.surface;border.color:search.activeFocus?Theme.accent:Theme.line }
                onTextChanged: {root.clearSelection();searchDelay.restart()}
                Timer {id:searchDelay;interval:120;onTriggered:root.applyView()}
            }
            GlassButton { text: root.compact?"": "View"; symbol:"settings"; hint:"View and sort"; onClicked:viewMenu.popup() }
            GlassButton { symbol:"trash"; hint:root.selectedKeys.length?"Remove selected":"Clear queue"; enabled:!root.backend.busy&&root.backend.count>0; onClicked:root.selectedKeys.length?root.removeSelection():clearDialog.open() }
        }
        RowLayout {
            Layout.fillWidth: true; visible: root.backend.count>0
            GlassLabel { text: root.selectedKeys.length?root.selectedKeys.length+" selected":root.backend.visibleCount+" of "+root.backend.count+" files"; color:Theme.muted;font.pixelSize:Theme.smallText;Layout.fillWidth:true }
            GlassButton { visible:root.filter!==""; text:"Clear filter"; onClicked:{root.filter="";root.clearSelection();root.applyView()} }
            GlassButton { visible:root.selectedKeys.length>0; text:"Deselect"; onClicked:root.clearSelection() }
        }
        RowLayout {
            visible:!root.gridMode&&root.backend.count>0; Layout.fillWidth:true; spacing:8
            GlassButton { text:"Name"+(root.sortKey==="name"?(root.descending?" ↓":" ↑"):""); Layout.fillWidth:true; onClicked:root.sortBy("name") }
            GlassButton { visible:!root.compact; text:"Original"; Layout.preferredWidth:65; onClicked:root.sortBy("original") }
            GlassButton { visible:!root.compact; text:"WebP"; Layout.preferredWidth:65; onClicked:root.sortBy("output") }
            GlassButton { visible:!root.compact; text:"Saved"; Layout.preferredWidth:54; onClicked:root.sortBy("savings") }
            GlassButton { text:"Status"; Layout.preferredWidth:75; onClicked:root.sortBy("status") }
        }
        Item {
            id:viewHost; Layout.fillWidth:true;Layout.fillHeight:true
            Loader {id:viewLoader;anchors.fill:parent;sourceComponent:root.gridMode?gridComponent:listComponent}
            ColumnLayout {
                visible:root.backend.visibleCount===0;anchors.centerIn:parent;width:Math.min(parent.width,300);spacing:10
                LucideIcon {name:"upload";light:Theme.dark;Layout.preferredWidth:32;Layout.preferredHeight:32;Layout.alignment:Qt.AlignHCenter}
                GlassLabel {text:root.backend.importing?"Scanning images…":root.backend.count?"No matching files":"Drop images or folders";font.pixelSize:18;font.weight:Font.DemiBold;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap}
                GlassLabel {visible:!root.backend.count;text:"PNG, JPEG, BMP, TIFF and static GIF";color:Theme.muted;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap}
                GlassButton {visible:!root.backend.count;text:"Browse files";symbol:"plus";primary:true;enabled:!root.backend.busy;Layout.alignment:Qt.AlignHCenter;onClicked:root.addFiles()}
            }
        }
    }
    function sortBy(key){if(sortKey===key)descending=!descending;else{sortKey=key;descending=false}applyView()}
    Component {
        id:tileDelegate
        QueueTile {
            width:root.gridMode?Math.floor(viewHost.width/root.gridColumns)-5:viewHost.width-8
            gridMode:root.gridMode;compact:root.compact;comfortable:root.mode==="comfortable"
            selected:root.selectedKeys.indexOf(fileKey)>=0
            onChoose:function(key,modifiers,context){root.select(key,modifiers,context)}
            onInspect:function(key){root.inspectFile(key)}
        }
    }
    function handleKey(event){
        if(event.key===Qt.Key_A&&(event.modifiers&Qt.ControlModifier)){selectAll();event.accepted=true}
        else if(event.key===Qt.Key_Delete&&!backend.busy){removeSelection();event.accepted=true}
        else if(event.key===Qt.Key_Escape){clearSelection();event.accepted=true}
        else if(event.key===Qt.Key_Return&&selectedKeys.length===1){inspectFile(selectedKeys[0]);event.accepted=true}
        else if(event.key===Qt.Key_Up||event.key===Qt.Key_Down){
            stepSelection((event.key===Qt.Key_Up?-1:1)*(gridMode?gridColumns:1),Boolean(event.modifiers&Qt.ShiftModifier));event.accepted=true
        }
    }
    Component {
        id:listComponent
        ListView {
            clip:true;model:root.backend.queueModel;delegate:tileDelegate;spacing:2;reuseItems:true;cacheBuffer:150
            boundsBehavior:Flickable.StopAtBounds;ScrollBar.vertical:ScrollBar{}
            Keys.onPressed:function(event){root.handleKey(event)}
        }
    }
    Component {
        id:gridComponent
        GridView {
            clip:true;model:root.backend.queueModel;delegate:tileDelegate;cellWidth:Math.floor(width/root.gridColumns);cellHeight:155;cacheBuffer:150
            boundsBehavior:Flickable.StopAtBounds;ScrollBar.vertical:ScrollBar{}
            Keys.onPressed:function(event){root.handleKey(event)}
        }
    }
    Menu {
        id:viewMenu
        MenuItem{text:"Compact list";checkable:true;checked:root.mode==="compact";onTriggered:root.mode="compact"}
        MenuItem{text:"Comfortable list";checkable:true;checked:root.mode==="comfortable";onTriggered:root.mode="comfortable"}
        MenuItem{text:"Thumbnail grid";checkable:true;checked:root.mode==="grid";onTriggered:root.mode="grid"}
        MenuSeparator{}
        MenuItem {text:"Sort by Name";checkable:true;checked:root.sortKey==="name";onTriggered:root.sortBy("name")}
        MenuItem {text:"Sort by Original size";checkable:true;checked:root.sortKey==="original";onTriggered:root.sortBy("original")}
        MenuItem {text:"Sort by WebP size";checkable:true;checked:root.sortKey==="output";onTriggered:root.sortBy("output")}
        MenuItem {text:"Sort by Savings";checkable:true;checked:root.sortKey==="savings";onTriggered:root.sortBy("savings")}
        MenuItem {text:"Sort by Status";checkable:true;checked:root.sortKey==="status";onTriggered:root.sortBy("status")}
        MenuSeparator{}
        MenuItem {text:"Show all";checkable:true;checked:root.filter==="";onTriggered:{root.filter="";root.clearSelection();root.applyView()}}
        MenuItem {text:"Show converted";checkable:true;checked:root.filter==="Converted";onTriggered:{root.filter="Converted";root.clearSelection();root.applyView()}}
        MenuItem {text:"Show failed";checkable:true;checked:root.filter==="Failed";onTriggered:{root.filter="Failed";root.clearSelection();root.applyView()}}
        MenuItem {text:"Show skipped";checkable:true;checked:root.filter==="Skipped";onTriggered:{root.filter="Skipped";root.clearSelection();root.applyView()}}
        MenuItem {text:"Show cancelled";checkable:true;checked:root.filter==="Cancelled";onTriggered:{root.filter="Cancelled";root.clearSelection();root.applyView()}}
        MenuItem {text:"Show ready";checkable:true;checked:root.filter==="Ready";onTriggered:{root.filter="Ready";root.clearSelection();root.applyView()}}
        MenuItem {text:"Show waiting";checkable:true;checked:root.filter==="Waiting";onTriggered:{root.filter="Waiting";root.clearSelection();root.applyView()}}
        MenuItem {text:"Show encoding";checkable:true;checked:root.filter==="Encoding";onTriggered:{root.filter="Encoding";root.clearSelection();root.applyView()}}
    }
    Menu {
        id:fileMenu
        MenuItem{text:"Inspect image";onTriggered:root.inspectFile(root.contextKey)}
        MenuItem{text:"Open original";onTriggered:root.backend.openFile(root.contextKey,false,false)}
        MenuItem{text:"Reveal original";onTriggered:root.backend.openFile(root.contextKey,false,true)}
        MenuItem{text:"Open converted file";enabled:!!root.contextDetails.outputPath;onTriggered:root.backend.openFile(root.contextKey,true,false)}
        MenuItem{text:"Reveal converted file";enabled:!!root.contextDetails.outputPath;onTriggered:root.backend.openFile(root.contextKey,true,true)}
        MenuSeparator{}
        MenuItem{text:"Convert selected";enabled:!root.backend.busy;onTriggered:root.backend.convertSelected(root.selectedKeys)}
        MenuItem{text:"Retry failed";enabled:!root.backend.busy&&root.backend.failedCount>0;onTriggered:root.backend.retryFailed()}
        MenuItem{text:"Remove selected";enabled:!root.backend.busy;onTriggered:root.removeSelection()}
    }
    Dialog {
        id:clearDialog;title:"Clear file queue?";modal:true;anchors.centerIn:Overlay.overlay;standardButtons:Dialog.Ok|Dialog.Cancel
        GlassLabel{text:"Original and converted files will remain on disk."}
        onAccepted:{root.backend.clear();root.clearSelection()}
    }
}
