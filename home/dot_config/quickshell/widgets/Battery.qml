// Lesson 17: a panel from one service. UPower.displayDevice is the combined
// battery (percentage 0..1, energy in Wh, rate in W, times in seconds) and
// PowerProfiles talks to power-profiles-daemon. Styled after Omarchy's power
// panel (reference/omarchy/shell/plugins/panels/power/Panel.qml), without its
// charge limit, 24-hour history and sleep stats, which need Omarchy's own scripts.
// Hidden on machines without a laptop battery (desktops, VMs).
import Quickshell.Services.UPower
import QtQuick
import ".."

PanelButton {
  id: root
  required property var bar
  function toggle() { popup.visible = !popup.visible } // keybinds, via Bar.togglePanel

  readonly property var dev: UPower.displayDevice
  // Health is only reported by the physical battery, not the combined display device.
  readonly property var cell: UPower.devices.values.find(d => d.isLaptopBattery) ?? null
  readonly property real level: dev?.percentage ?? 0
  readonly property int pct: Math.round(level * 100)
  readonly property bool full: dev?.state === UPowerDeviceState.FullyCharged
  readonly property bool charging: dev?.state === UPowerDeviceState.Charging
  readonly property bool low: pct <= 15 && UPower.onBattery

  function glyph() {
    if (charging) return "󰂄"
    return ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"][Math.round(level * 10)]
  }
  // Seconds -> "2h 05m"; 0 means UPower hasn't estimated yet.
  function duration(s) {
    if (!(s > 0)) return "—"
    const h = Math.floor(s / 3600), m = Math.round((s % 3600) / 60)
    return h > 0 ? `${h}h ${String(m).padStart(2, "0")}m` : `${m}m`
  }

  visible: dev?.isLaptopBattery ?? false
  icon: `${glyph()} ${pct}%`
  color: low ? Theme.urgent : hovered ? Theme.accent : Theme.fg
  onClicked: popup.visible = !popup.visible

  PanelPopup {
    id: popup
    bar: root.bar
    button: root

    PanelHero {
      icon: root.glyph()
      iconColor: root.low ? Theme.urgent : Theme.fg
      title: "Battery"
      subtitle: root.full ? "Fully charged"
              : root.charging ? `Charging · ${root.duration(root.dev.timeToFull)} to full`
              : UPower.onBattery ? `On battery · ${root.duration(root.dev.timeToEmpty)} left`
              : "Plugged in · not charging"

      BarText {
        text: `${root.pct}%`
        font { pixelSize: 28; bold: true }
      }
    }

    // Charge bar: track at 12% foreground, fill in foreground (red when low).
    Rectangle {
      width: parent.width
      height: 8
      radius: 4
      color: Theme.line

      Rectangle {
        height: parent.height
        radius: parent.radius
        width: Math.max(parent.height, parent.width * root.level)
        color: root.low ? Theme.urgent : Theme.fg
        Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
      }
    }

    Grid {
      width: parent.width
      columns: 2
      columnSpacing: 20
      rowSpacing: 6

      Stat { label: "Capacity"; value: root.dev ? `${root.dev.energyCapacity.toFixed(1)} Wh` : "—" }
      Stat { label: root.charging ? "Charging at" : "Drawing"; value: root.dev?.changeRate > 0 ? `${root.dev.changeRate.toFixed(1)} W` : "—" }
      Stat { label: "Health"; value: root.cell?.healthPercentage > 0 ? `${Math.round(root.cell.healthPercentage)}%` : "—" }
      Stat { label: "Energy"; value: root.dev ? `${root.dev.energy.toFixed(1)} Wh` : "—" }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.line }

    Column {
      width: parent.width
      spacing: 6

      BarText {
        text: "Power profile"
        color: Theme.dim
        font { pixelSize: Theme.fontSize - 2; bold: true }
      }
      Row {
        id: profiles
        width: parent.width
        spacing: 6
        // Performance only exists on hardware that supports it.
        readonly property var choices: [
          { name: "󰾆 Saver", value: PowerProfile.PowerSaver },
          { name: "󰾅 Balanced", value: PowerProfile.Balanced },
        ].concat(PowerProfiles.hasPerformanceProfile ? [{ name: "󰓅 Performance", value: PowerProfile.Performance }] : [])

        Repeater {
          model: profiles.choices
          PanelPill {
            required property var modelData
            width: (profiles.width - profiles.spacing * (profiles.choices.length - 1)) / profiles.choices.length
            text: modelData.name
            active: PowerProfiles.profile === modelData.value
            onClicked: PowerProfiles.profile = modelData.value
          }
        }
      }
    }
  }

  component Stat: Row {
    property string label
    property string value
    width: (parent.width - parent.columnSpacing) / 2
    BarText {
      id: statLabel
      text: parent.label
      color: Theme.dim
      font.pixelSize: Theme.fontSize - 1
    }
    Item { width: parent.width - statLabel.implicitWidth - statValue.implicitWidth; height: 1 }
    BarText {
      id: statValue
      text: parent.value
      font.pixelSize: Theme.fontSize - 1
    }
  }
}
