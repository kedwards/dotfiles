// The on/off switch in a panel header (Bluetooth, Wi-Fi, Sound). It only reports
// clicks; the owner decides what "on" means and binds `checked` to the real state.
import QtQuick
import ".."

Rectangle {
  id: sw
  property bool checked
  signal toggled()

  implicitWidth: 34
  implicitHeight: 18
  radius: 9
  color: checked ? Theme.accent : "transparent"
  border { width: 1; color: checked ? Theme.accent : Theme.dim }

  Rectangle {
    width: 12; height: 12; radius: 6
    anchors.verticalCenter: parent.verticalCenter
    x: sw.checked ? parent.width - width - 3 : 3
    color: sw.checked ? Theme.bg : Theme.dim
    Behavior on x { NumberAnimation { duration: 120 } }
  }
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: sw.toggled()
  }
}
