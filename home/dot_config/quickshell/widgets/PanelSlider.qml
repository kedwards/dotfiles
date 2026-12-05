// A 0..1 slider in the panel style: 12% foreground track, solid fill, round knob.
// Click or drag to set; scroll steps by 5%; right click emits rightClicked (mute).
// `value` is bound by the owner; `moved(v)` asks the owner to change it.
import QtQuick
import ".."

Item {
  id: slider
  property real value
  property bool dimmed: false
  signal moved(real v)
  signal rightClicked()

  implicitHeight: 18
  opacity: dimmed ? 0.5 : 1

  function at(x) { return Math.max(0, Math.min(1, x / width)) }

  Rectangle {
    id: track
    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
    height: 6
    radius: 3
    color: Theme.line

    Rectangle {
      height: parent.height
      radius: parent.radius
      width: parent.width * Math.min(1, slider.value)
      color: Theme.fg
    }
  }
  Rectangle {
    width: 14; height: 14; radius: 7
    anchors.verticalCenter: parent.verticalCenter
    x: (slider.width - width) * Math.min(1, slider.value)
    color: area.pressed || area.containsMouse ? Theme.accent : Theme.fg
  }
  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onPressed: mouse => {
      if (mouse.button === Qt.RightButton) slider.rightClicked()
      else slider.moved(slider.at(mouse.x))
    }
    onPositionChanged: mouse => { if (pressed && pressedButtons & Qt.LeftButton) slider.moved(slider.at(mouse.x)) }
    onWheel: wheel => slider.moved(Math.max(0, Math.min(1, slider.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
  }
}
