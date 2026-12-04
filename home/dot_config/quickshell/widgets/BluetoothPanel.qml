// Lesson 15: a panel over a D-Bus service. Quickshell.Bluetooth mirrors BlueZ:
// adapters and devices are live objects, and writing a property (enabled,
// discovering, trusted) or calling a method (connect, pair, forget) talks to
// bluetoothd directly — no bluetoothctl. Styled after Omarchy's panel
// (reference/omarchy/shell/plugins/panels/bluetooth/Panel.qml).
// Click a device: connect / disconnect / pair. Right click: disconnect / forget.
// Named BluetoothPanel so it can't be confused with the `Bluetooth` singleton.
import Quickshell.Bluetooth
import QtQuick
import ".."

PanelButton {
  id: root
  required property var bar

  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool on: adapter?.enabled ?? false
  readonly property var devices: adapter ? adapter.devices.values : []
  // Bindings re-run when any property they read changes, even inside filter(),
  // so a device moves between sections by itself when it connects or pairs.
  readonly property var connected: devices.filter(d => d.connected)
  readonly property var known: devices.filter(d => !d.connected && (d.paired || d.trusted))
  // Scans also find nameless beacons (BlueZ shows their address as the name); skip them.
  readonly property var available: devices.filter(d => !d.connected && !d.paired && !d.trusted && d.deviceName !== "")

  icon: !on ? "󰂲" : connected.length > 0 ? "󰂱" : "󰂯"
  onClicked: popup.visible = !popup.visible

  // Scan only while the panel is open and the adapter is on.
  Binding {
    target: root.adapter
    property: "discovering"
    value: popup.visible
    when: root.on
    restoreMode: Binding.RestoreNone
  }

  // After pairing, connect. Kept on root because the row is rebuilt when the
  // device moves from "Available" to "Paired".
  property var pairing: null
  Connections {
    target: root.pairing
    function onPairedChanged() {
      if (root.pairing.paired) root.pairing.connect()
      root.pairing = null
    }
  }

  // shortcut: no BlueZ agent is registered, so pairing is "Just Works" only;
  // devices that need a PIN or passkey (some keyboards) fail. Add an agent if one is needed.
  function activate(dev) {
    if (dev.connected) dev.disconnect()
    else if (dev.paired) dev.connect()
    else {
      dev.trusted = true // reconnect automatically later
      root.pairing = dev
      dev.pair()
    }
  }

  PanelPopup {
    id: popup
    bar: root.bar
    button: root

    PanelHero {
      icon: root.icon
      iconColor: root.on ? Theme.fg : Theme.dim
      title: "Bluetooth"
      subtitle: !root.adapter ? "No adapter"
              : root.adapter.state === BluetoothAdapterState.Blocked ? "Blocked (rfkill)"
              : !root.on ? "Off"
              : root.adapter.discovering ? "On · scanning" : "On"

      // On/off switch.
      Rectangle {
        visible: root.adapter !== null
        implicitWidth: 34
        implicitHeight: 18
        radius: 9
        color: root.on ? Theme.accent : "transparent"
        border { width: 1; color: root.on ? Theme.accent : Theme.dim }

        Rectangle {
          width: 12; height: 12; radius: 6
          anchors.verticalCenter: parent.verticalCenter
          x: root.on ? parent.width - width - 3 : 3
          color: root.on ? Theme.bg : Theme.dim
          Behavior on x { NumberAnimation { duration: 120 } }
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.adapter.enabled = !root.on
        }
      }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.line }

    // Capped height so a busy neighbourhood can't grow the popup off screen.
    Flickable {
      visible: root.on
      width: parent.width
      height: Math.min(contentHeight, 360)
      contentHeight: sections.implicitHeight
      clip: true
      interactive: contentHeight > height
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: sections
        width: parent.width
        spacing: 12
        Section { title: "Connected"; devices: root.connected }
        Section { title: "Paired"; devices: root.known }
        Section { title: "Available"; devices: root.available }
      }
    }

    BarText {
      visible: !root.on || root.devices.length === 0
      width: parent.width
      wrapMode: Text.WordWrap
      color: Theme.dim
      font.pixelSize: Theme.fontSize - 1
      text: !root.adapter ? "No Bluetooth adapter found."
          : !root.on ? "Turn Bluetooth on to see devices."
          : "Scanning for devices…"
    }
  }

  component Section: Column {
    id: section
    property string title
    property var devices
    visible: devices.length > 0
    width: parent.width
    spacing: 4

    BarText {
      text: section.title
      color: Theme.dim
      font { pixelSize: Theme.fontSize - 2; bold: true }
    }
    Repeater {
      model: section.devices
      DeviceRow {}
    }
  }

  component DeviceRow: Rectangle {
    id: row
    required property var modelData
    readonly property var dev: modelData
    readonly property string status:
        dev.pairing ? "Pairing…"
      : dev.state === BluetoothDeviceState.Connecting ? "Connecting…"
      : dev.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
      : dev.connected && dev.batteryAvailable ? `${Math.round(dev.battery * 100)}%`
      : ""

    width: parent.width
    implicitHeight: info.implicitHeight + 12
    color: area.containsMouse ? Theme.selected : "transparent"

    BarText {
      id: glyph
      text: row.dev.connected ? "󰂱" : "󰂯"
      color: row.dev.connected ? Theme.accent : Theme.fg
      font.pixelSize: Theme.fontSize + 3
      anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
    }
    Column {
      id: info
      anchors {
        left: glyph.right; leftMargin: 10
        right: parent.right; rightMargin: 10
        verticalCenter: parent.verticalCenter
      }
      BarText { width: parent.width; elide: Text.ElideRight; text: row.dev.name }
      BarText {
        visible: text !== ""
        text: row.status
        color: Theme.dim
        font.pixelSize: Theme.fontSize - 2
      }
    }
    MouseArea {
      id: area
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: mouse => {
        if (mouse.button === Qt.LeftButton) root.activate(row.dev)
        else if (row.dev.connected) row.dev.disconnect()
        else if (row.dev.paired || row.dev.trusted) row.dev.forget()
      }
    }
  }
}
