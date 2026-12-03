// Lesson 6: state and popups. Right click cycles through formats (state in a
// property); left click opens a calendar in a PopupWindow attached to the bar.
// The popup is part of the same process, which is why it opens instantly.
import Quickshell
import QtQuick
import QtQuick.Controls
import ".."

BarText {
  id: root
  required property var bar

  readonly property var formats: ["HH:mm", "ddd d MMM  HH:mm", "yyyy-MM-dd HH:mm"]
  property int formatIndex: 1

  text: Qt.formatDateTime(clock.date, formats[formatIndex])

  SystemClock { id: clock; precision: SystemClock.Minutes }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: mouse => {
      if (mouse.button === Qt.RightButton)
        root.formatIndex = (root.formatIndex + 1) % root.formats.length
      else
        popup.visible = !popup.visible
    }
  }

  PopupWindow {
    id: popup
    anchor.window: root.bar
    // Place it under the clock, horizontally centred on it.
    anchor.rect.x: root.mapToItem(null, 0, 0).x + root.width / 2 - width / 2
    anchor.rect.y: root.bar.height + 4
    implicitWidth: 240
    implicitHeight: 220
    color: Theme.bgAlt

    Column {
      anchors { fill: parent; margins: 10 }
      spacing: 6

      BarText {
        text: Qt.formatDate(clock.date, "MMMM yyyy")
        font.bold: true
        color: Theme.accent
      }

      MonthGrid {
        width: parent.width
        month: clock.date.getMonth()
        year: clock.date.getFullYear()
        delegate: BarText {
          required property var model
          horizontalAlignment: Text.AlignHCenter
          text: model.day
          opacity: model.month === clock.date.getMonth() ? 1 : 0.35
          color: model.today ? Theme.accent : Theme.fg
          font.bold: model.today
        }
      }
    }
  }
}
