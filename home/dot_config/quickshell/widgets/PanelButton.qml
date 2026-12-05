// Lesson 12: one component, many buttons. An icon that highlights on hover and
// emits clicked(mouse); each use decides what a click does. The menu button
// and the Monitors, Bluetooth, Wi-Fi, Sound and Battery panels all use it.
import QtQuick
import ".."

BarText {
  id: root
  property string icon
  readonly property alias hovered: area.containsMouse
  signal clicked(var mouse)
  signal wheeled(var wheel) // scroll on the icon (Sound uses it for volume)

  text: icon
  color: hovered ? Theme.accent : Theme.fg

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: mouse => root.clicked(mouse)
    onWheel: wheel => root.wheeled(wheel)
  }
}
