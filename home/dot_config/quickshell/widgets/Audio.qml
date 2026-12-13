// Lesson 18: a panel over a node graph. Pipewire.nodes lists every device and
// app stream; PwNodeType tells them apart. Nodes are read-only until a
// PwObjectTracker binds them, so everything shown here is tracked. Writing
// .audio.volume / .audio.muted changes the real volume; setting
// Pipewire.preferredDefaultAudioSink/Source switches devices (WirePlumber
// remembers it). Styled after Omarchy's audio panel
// (reference/omarchy/shell/plugins/panels/audio/Panel.qml), without its
// helper scripts (sink availability, speaker tuning) and media-player matching.
// Bar: click opens the panel, right click mutes, scroll changes volume.
import Quickshell.Services.Pipewire
import QtQuick
import ".."

PanelButton {
  id: root
  required property var bar
  function toggle() { popup.visible = !popup.visible } // keybinds, via Bar.togglePanel

  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  readonly property var nodes: Pipewire.nodes.values
  readonly property var sinks: nodes.filter(n => n.type === PwNodeType.AudioSink)
  readonly property var sources: nodes.filter(n => n.type === PwNodeType.AudioSource)
  readonly property var apps: nodes.filter(n => n.type === PwNodeType.AudioOutStream)

  readonly property real volume: sink?.audio?.volume ?? 0
  readonly property bool muted: sink?.audio?.muted ?? false
  readonly property real micVolume: source?.audio?.volume ?? 0
  readonly property bool micMuted: source?.audio?.muted ?? false

  function glyph(vol, mute) {
    return mute ? "󰝟" : vol <= 0 ? "󰕿" : vol < 0.5 ? "󰖀" : "󰕾"
  }
  function label(n) { return n?.nickname || n?.description || n?.name || "Unknown" }
  function appLabel(n) { return n?.properties["application.name"] || n?.description || n?.name || "App" }
  function setVolume(n, v) { if (n?.audio) { n.audio.muted = false; n.audio.volume = v } }
  function toggleMute(n) { if (n?.audio) n.audio.muted = !n.audio.muted }

  PwObjectTracker { objects: root.sinks.concat(root.sources, root.apps) }

  visible: sink !== null
  icon: `${glyph(volume, muted)} ${muted ? "muted" : Math.round(volume * 100) + "%"}`
  color: muted ? Theme.dim : hovered ? Theme.accent : Theme.fg
  onClicked: mouse => {
    if (mouse.button === Qt.RightButton) toggleMute(sink)
    else popup.visible = !popup.visible
  }
  onWheeled: wheel => setVolume(sink, Math.max(0, Math.min(1, volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))

  PanelPopup {
    id: popup
    bar: root.bar
    button: root

    PanelHero {
      icon: root.glyph(root.volume, root.muted)
      iconColor: root.muted ? Theme.dim : Theme.fg
      title: "Sound"
      subtitle: root.muted ? "Muted" : `${Math.round(root.volume * 100)}% · ${root.label(root.sink)}`

      PanelSwitch {
        checked: !root.muted
        onToggled: root.toggleMute(root.sink)
      }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.line }

    Section {
      title: "Output"
      node: root.sink
      devices: root.sinks
      onPick: n => Pipewire.preferredDefaultAudioSink = n
    }

    Rectangle { visible: root.source !== null; width: parent.width; height: 1; color: Theme.line }

    Section {
      visible: root.source !== null
      title: "Input"
      node: root.source
      devices: root.sources
      onPick: n => Pipewire.preferredDefaultAudioSource = n

      // Live mic level, only measured while the panel is open.
      PwNodePeakMonitor {
        id: meter
        node: root.source
        enabled: popup.visible && !root.micMuted
      }
      Rectangle {
        width: parent.width
        height: 3
        radius: 1.5
        color: Theme.line
        Rectangle {
          height: parent.height
          radius: parent.radius
          width: parent.width * Math.min(1, meter.peak)
          color: Theme.accent
        }
      }
    }

    Rectangle { visible: root.apps.length > 0; width: parent.width; height: 1; color: Theme.line }

    Column {
      visible: root.apps.length > 0
      width: parent.width
      spacing: 8

      BarText {
        text: "Apps"
        color: Theme.dim
        font { pixelSize: Theme.fontSize - 2; bold: true }
      }
      Repeater {
        model: root.apps

        Column {
          id: app
          required property var modelData
          readonly property bool appMuted: modelData.audio?.muted ?? false
          readonly property real appVolume: modelData.audio?.volume ?? 0
          width: parent.width
          spacing: 2

          Item {
            width: parent.width
            implicitHeight: appName.implicitHeight
            BarText {
              id: appIcon
              text: root.glyph(app.appVolume, app.appMuted)
              opacity: app.appMuted ? 0.5 : 1
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleMute(app.modelData)
              }
            }
            BarText {
              id: appName
              anchors { left: appIcon.right; leftMargin: 8; right: appPct.left; rightMargin: 8 }
              elide: Text.ElideRight
              text: root.appLabel(app.modelData)
            }
            BarText {
              id: appPct
              anchors.right: parent.right
              text: `${Math.round(app.appVolume * 100)}%`
              color: Theme.dim
              font.pixelSize: Theme.fontSize - 2
            }
          }
          PanelSlider {
            width: parent.width
            value: app.appVolume
            dimmed: app.appMuted
            onMoved: v => root.setVolume(app.modelData, v)
            onRightClicked: root.toggleMute(app.modelData)
          }
        }
      }
    }
  }

  // Header with percentage and mute toggle, a volume slider, then the devices;
  // clicking a device makes it the default. Anything inside goes under the slider.
  component Section: Column {
    id: section
    property string title
    property var node
    property var devices: []
    default property alias extra: extras.data
    signal pick(var n)

    readonly property bool sectionMuted: node?.audio?.muted ?? false
    readonly property real sectionVolume: node?.audio?.volume ?? 0

    width: parent.width
    spacing: 6

    Item {
      width: parent.width
      implicitHeight: heading.implicitHeight
      BarText {
        id: heading
        text: section.title
        color: Theme.dim
        font { pixelSize: Theme.fontSize - 2; bold: true }
      }
      BarText {
        anchors.right: parent.right
        text: section.sectionMuted ? "muted" : `${Math.round(section.sectionVolume * 100)}%`
        color: Theme.dim
        font { pixelSize: Theme.fontSize - 2; bold: true }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.toggleMute(section.node)
        }
      }
    }
    PanelSlider {
      width: parent.width
      value: section.sectionVolume
      dimmed: section.sectionMuted
      onMoved: v => root.setVolume(section.node, v)
      onRightClicked: root.toggleMute(section.node)
    }
    Column {
      id: extras
      width: parent.width
    }
    Repeater {
      model: section.devices

      Rectangle {
        id: dev
        required property var modelData
        readonly property bool current: modelData === section.node
        width: section.width
        implicitHeight: devName.implicitHeight + 10
        color: devArea.containsMouse ? Theme.selected : "transparent"

        BarText {
          id: devMark
          anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
          text: dev.current ? "󰄬" : ""
          color: Theme.accent
          width: 16
        }
        BarText {
          id: devName
          anchors { left: devMark.right; leftMargin: 6; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
          elide: Text.ElideRight
          text: root.label(dev.modelData)
          color: dev.current ? Theme.fg : Theme.dim
        }
        MouseArea {
          id: devArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: section.pick(dev.modelData)
        }
      }
    }
  }
}
