// Lesson 16: typing into a panel. Quickshell.Networking mirrors NetworkManager
// the way Quickshell.Bluetooth mirrors BlueZ: devices and networks are live
// objects with connect() / disconnect() / forget(). New secured networks get an
// inline password field (TextInput, echoMode Password) — which only works
// because PanelPopup is a layer window that can take keyboard focus.
// Styled after Omarchy's panel (reference/omarchy/shell/plugins/panels/network/Panel.qml).
// Click: connect / disconnect / ask for a password. Right click: forget.
import Quickshell.Networking
import QtQuick
import ".."

PanelButton {
  id: root
  required property var bar

  readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
  readonly property bool wired: Networking.devices.values.some(d => d.type === DeviceType.Wired && d.connected)
  readonly property bool on: Networking.wifiEnabled
  readonly property var networks: wifi ? wifi.networks.values : []
  readonly property var current: networks.find(n => n.connected) ?? null
  readonly property var known: networks.filter(n => !n.connected && n.known)
  readonly property var available: networks.filter(n => !n.connected && !n.known && n.name !== "")
                                           .sort((a, b) => b.signalStrength - a.signalStrength)

  property var asking: null // network whose password field is open
  property string failure: "" // why the last connect failed

  function bars(strength) {
    const s = strength * 100
    return ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"][s >= 60 ? 4 : s >= 50 ? 3 : s >= 40 ? 2 : s >= 15 ? 1 : 0]
  }

  function activate(net) {
    root.failure = ""
    if (net.connected) net.disconnect()
    else if (net.known || net.security === WifiSecurityType.Open) net.connect()
    else root.asking = root.asking === net ? null : net
  }

  icon: current ? bars(current.signalStrength) : wired ? "󰈀" : "󰤮"
  onClicked: popup.visible = !popup.visible

  // Scan only while the panel is open and Wi-Fi is on.
  Binding {
    target: root.wifi
    property: "scannerEnabled"
    value: popup.visible
    when: root.on && root.wifi !== null
    restoreMode: Binding.RestoreNone
  }

  PanelPopup {
    id: popup
    bar: root.bar
    button: root
    // However it closes (button, click outside, another panel), drop a half-typed password.
    onVisibleChanged: if (!visible) root.asking = null

    PanelHero {
      icon: root.icon
      iconColor: root.on || root.wired ? Theme.fg : Theme.dim
      title: root.current ? root.current.name : root.wired ? "Ethernet" : "Wi-Fi"
      subtitle: !root.wifi ? (root.wired ? "Wired · no Wi-Fi adapter" : "No Wi-Fi adapter")
              : !Networking.wifiHardwareEnabled ? "Blocked (rfkill)"
              : !root.on ? "Off"
              : root.current ? `Connected · ${Math.round(root.current.signalStrength * 100)}%`
              : "Not connected"

      // On/off switch, same as the Bluetooth panel's.
      Rectangle {
        visible: root.wifi !== null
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
          onClicked: Networking.wifiEnabled = !root.on
        }
      }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.line }

    // Capped height so a crowded area can't grow the panel off screen.
    Flickable {
      visible: root.on && root.networks.length > 0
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
        Section { title: "Connected"; networks: root.current ? [root.current] : [] }
        Section { title: "Known"; networks: root.known }
        Section { title: "Available"; networks: root.available }
      }
    }

    // One password field for the whole panel, outside the Repeaters: scan results
    // rebuild the rows, and a field inside a row lost its text on every rebuild.
    Column {
      visible: root.asking !== null
      width: parent.width
      spacing: 6

      BarText {
        width: parent.width
        elide: Text.ElideRight
        text: `Password for ${root.asking?.name ?? ""}` + (root.failure ? ` (failed: ${root.failure})` : "")
        color: Theme.dim
        font { pixelSize: Theme.fontSize - 2; bold: true }
      }
      Rectangle {
        width: parent.width
        height: psk.implicitHeight + 14
        color: "transparent"
        border { width: 1; color: Theme.accent }

        TextInput {
          id: psk
          anchors { left: parent.left; right: parent.right; margins: 10; verticalCenter: parent.verticalCenter }
          echoMode: TextInput.Password
          color: Theme.fg
          font { family: Theme.font; pixelSize: Theme.fontSize }
          clip: true
          onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
          onAccepted: {
            root.failure = ""
            root.asking.connectWithPsk(text)
            root.asking = null
          }
          Keys.onEscapePressed: root.asking = null
        }
        BarText {
          visible: psk.text === ""
          text: "Enter to connect, Esc to cancel"
          color: Theme.dim
          anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
        }
      }
    }

    BarText {
      visible: !root.on || root.networks.length === 0
      width: parent.width
      wrapMode: Text.WordWrap
      color: Theme.dim
      font.pixelSize: Theme.fontSize - 1
      text: !root.wifi ? "No Wi-Fi adapter found."
          : !root.on ? "Turn Wi-Fi on to see networks."
          : "Scanning for networks…"
    }
  }

  component Section: Column {
    id: section
    property string title
    property var networks
    visible: networks.length > 0
    width: parent.width
    spacing: 4

    BarText {
      text: section.title
      color: Theme.dim
      font { pixelSize: Theme.fontSize - 2; bold: true }
    }
    Repeater {
      model: section.networks
      NetworkRow {}
    }
  }

  component NetworkRow: Column {
    id: row
    required property var modelData
    readonly property var net: modelData
    readonly property bool secured: net.security !== WifiSecurityType.Open
    width: parent.width
    spacing: 4

    // NetworkManager says why a connect failed; missing or wrong secrets reopen the password field.
    Connections {
      target: row.net
      function onConnectionFailed(reason) {
        root.failure = ConnectionFailReason.toString(reason)
        if (reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiClientFailed)
          root.asking = row.net
      }
    }

    Rectangle {
      width: parent.width
      implicitHeight: info.implicitHeight + 12
      color: area.containsMouse ? Theme.selected : "transparent"

      BarText {
        id: glyph
        text: root.bars(row.net.signalStrength)
        color: row.net.connected ? Theme.accent : Theme.fg
        font.pixelSize: Theme.fontSize + 3
        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
      }
      Column {
        id: info
        anchors {
          left: glyph.right; leftMargin: 10
          right: lock.left; rightMargin: 8
          verticalCenter: parent.verticalCenter
        }
        BarText { width: parent.width; elide: Text.ElideRight; text: row.net.name }
        BarText {
          readonly property string status:
              row.net.state === ConnectionState.Connecting ? "Connecting…"
            : row.net.state === ConnectionState.Disconnecting ? "Disconnecting…"
            : root.asking === row.net && root.failure !== "" ? `Failed: ${root.failure}`
            : ""
          visible: status !== ""
          text: status
          color: Theme.dim
          font.pixelSize: Theme.fontSize - 2
        }
      }
      BarText {
        id: lock
        text: row.secured ? "󰌾" : ""
        color: Theme.dim
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
      }
      MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
          if (mouse.button === Qt.LeftButton) root.activate(row.net)
          else if (row.net.known) row.net.forget()
        }
      }
    }

  }
}
