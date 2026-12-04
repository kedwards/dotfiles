// Lesson 12: one component, many buttons. An icon that highlights on hover and
// emits clicked(mouse); each use decides what a click does. The menu button and
// the Bluetooth / Wi-Fi / Monitors placeholders (future panels, as in Omarchy) all use it.
import QtQuick
import ".."

BarText {
  id: root
  property string icon
  signal clicked(var mouse)

  text: icon
  color: area.containsMouse ? Theme.accent : Theme.fg

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: mouse => root.clicked(mouse)
  }
}
