// Lesson 9: widgets that only show up when they have something to say.
// `visible: false` takes it out of the Row, so desktops and VMs with no
// battery (or no upower) just don't show it.
import Quickshell.Services.UPower
import QtQuick
import ".."

BarText {
  readonly property var dev: UPower.displayDevice
  readonly property int pct: Math.round((dev?.percentage ?? 0) * 100)
  readonly property bool charging: dev?.state === UPowerDeviceState.Charging

  visible: dev?.isLaptopBattery ?? false
  text: (charging ? "󰂄 " : "󰁹 ") + pct + "%"
  color: pct <= 15 && !charging ? Theme.urgent : Theme.fg
}
