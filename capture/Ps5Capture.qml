import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

ApplicationWindow {
    id: root
    visible: true
    width: 1280; height: 800
    minimumWidth: 800; minimumHeight: 500
    title: "Veyra · PS5 Capture"
    color: "#0c1015"
    palette.window: "#151b23"
    palette.windowText: "#eef3fa"
    palette.base: "#121820"
    palette.button: "#253141"
    palette.buttonText: "#eef3fa"
    palette.text: "#eef3fa"
    palette.highlight: "#3569a0"
    readonly property bool fullscreen: visibility === Window.FullScreen
    readonly property bool fullscreenCursorHidden: fullscreen
    property int priorVisibility: Window.Windowed
    property string lastNotice: ""
    readonly property var physicalDevices: Array.from(veyra.captureDevices).filter(row => !row.virtual)
    readonly property bool hasPhysicalDevice: physicalDevices.some(row => row.id === veyra.captureDeviceId)
    function toggleFullscreen() {
        if (fullscreen) visibility = priorVisibility
        else { priorVisibility = visibility; showFullScreen() }
    }
    onFullscreenChanged: veyra.setPresentationFullscreen(fullscreen)
    Shortcut { sequences: ["F11", "Alt+Return"]; onActivated: root.toggleFullscreen() }
    Shortcut { sequence: "Escape"; enabled: root.fullscreen; onActivated: root.toggleFullscreen() }
    Connections {
        target: veyra
        function onNotice(message, error) { root.lastNotice = String(message) }
    }
    component Choice: ComboBox {
        id: choice
        required property string caption
        required property var selectedId
        signal picked(var key)
        Layout.fillWidth: true
        textRole: "label"
        valueRole: "id"
        Accessible.name: caption
        currentIndex: Array.from(model || []).findIndex(row => String(row.id) === String(selectedId))
        onActivated: index => { if (model[index]) picked(model[index].id) }
    }
    RowLayout {
        anchors.fill: parent
        spacing: 0
        Item {
            objectName: "videoHost"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Label {
                anchors.centerIn: parent
                visible: !veyra.hasSource
                text: veyra.openingSource ? "Opening capture…" : "PS5 capture preview"
                color: "#aab6c7"; font.pixelSize: 18
            }
        }
        Rectangle {
            visible: !root.fullscreen
            color: "#18202a"
            Layout.fillHeight: true
            Layout.preferredWidth: 316
            ScrollView {
                id: scroll
                anchors.fill: parent
                anchors.margins: 16
                contentWidth: availableWidth
                clip: true
                ColumnLayout {
                    width: scroll.availableWidth
                    spacing: 8
                    Label { text: "PS5 capture"; font.pixelSize: 24; font.bold: true }
                    Label { text: "Capture card" }
                    Choice {
                        caption: "Capture card"
                        model: root.physicalDevices
                        selectedId: veyra.captureDeviceId
                        onPicked: key => veyra.captureDeviceId = key
                    }
                    Button { text: "Refresh devices"; enabled: !veyra.captureQueryBusy; onClicked: veyra.refreshCaptureDevices() }
                    Label { text: "Resolution" }
                    Choice { caption: "Resolution"; model: veyra.captureResolutionOptions; selectedId: veyra.captureResolutionId; onPicked: key => veyra.captureResolutionId = key }
                    Label { text: "Capture frame rate" }
                    Choice { caption: "Capture frame rate"; model: veyra.captureFrameRateOptions; selectedId: veyra.captureFrameRateId; onPicked: key => veyra.captureFrameRateId = key }
                    Label { text: "Pixel format" }
                    Choice { caption: "Pixel format"; model: veyra.capturePixelOptions.filter(row => !row.disabled); selectedId: veyra.capturePixelId; onPicked: key => veyra.capturePixelId = key }
                    Label { text: "Audio input" }
                    Choice { caption: "Audio input"; model: veyra.captureAudioInputs.filter(row => !row.disabled); selectedId: veyra.captureAudioChoice; onPicked: key => veyra.captureAudioChoice = Number(key) }
                    Button {
                        Layout.fillWidth: true
                        text: veyra.hasSource ? "Stop capture" : "Start capture"
                        enabled: veyra.hasSource || (!veyra.captureQueryBusy && !veyra.openingSource && root.hasPhysicalDevice)
                        onClicked: { root.lastNotice = ""; if (veyra.hasSource) veyra.stopPlayback(); else veyra.startCaptureSession() }
                    }
                    Label {
                        text: root.lastNotice || (veyra.hasSource ? veyra.statusText : veyra.captureStatus)
                        visible: text.length > 0; wrapMode: Text.Wrap; Layout.fillWidth: true
                        font.pixelSize: 12; color: "#b4c5d9"
                    }
                    Label { text: "Video and display"; font.pixelSize: 18; font.bold: true; topPadding: 8 }
                    CheckBox { text: "NR enhancement"; checked: veyra.nrEnabled; onClicked: veyra.nrEnabled = checked }
                    CheckBox { text: "Super resolution"; checked: veyra.srEnabled; onClicked: veyra.srEnabled = checked }
                    CheckBox { text: "Frame generation"; checked: veyra.fgEnabled; onClicked: veyra.fgEnabled = checked }
                    Label { text: "Frame generator" }
                    Choice { caption: "Frame generator"; model: veyra.fgBackendChoices.filter(row => !row.disabled); selectedId: veyra.fgBackendName; onPicked: key => veyra.fgBackendName = key }
                    Label { text: "Multiplier" }
                    Choice { caption: "Multiplier"; model: veyra.fgMultiplierChoices.filter(row => !row.disabled); selectedId: veyra.fgMultiplier; onPicked: key => veyra.fgMultiplier = Number(key) }
                    Label { text: "VFG quality" }
                    Choice { caption: "VFG quality"; model: veyra.vfgQualityChoices.filter(row => !row.disabled); selectedId: veyra.vfgQuality; onPicked: key => veyra.vfgQuality = Number(key) }
                    Label { text: "Content cadence" }
                    Choice { caption: "Content cadence"; model: [{id:1,label:"Auto detect"},{id:5,label:"60→30 smart compatible"},{id:6,label:"Fixed 60→30"}]; selectedId: veyra.contentRate; onPicked: key => veyra.contentRate = Number(key) }
                    CheckBox { text: "FG Smooth"; checked: veyra.fgSmooth; onClicked: veyra.fgSmooth = checked }
                    CheckBox { text: "Low presentation queue"; checked: veyra.fgLowQueue; onClicked: veyra.fgLowQueue = checked }
                    CheckBox { text: "Variable refresh"; checked: veyra.variableRefresh; onClicked: veyra.variableRefresh = checked }
                    CheckBox { text: "Mute HDMI audio"; checked: veyra.muted; onClicked: veyra.muted = checked }
                    Slider { Layout.fillWidth: true; Accessible.name: "Playback volume"; from: 0; to: 2; value: veyra.volume; onMoved: veyra.volume = value }
                    Label { visible: veyra.scanoutFpsKnown; text: Math.round(veyra.scanoutFps) + " displayed FPS" }
                    Button { text: "Fullscreen (F11)"; onClicked: root.toggleFullscreen() }
                }
            }
        }
    }
    Component.onCompleted: Qt.callLater(() => veyra.refreshCaptureDevices())
}
