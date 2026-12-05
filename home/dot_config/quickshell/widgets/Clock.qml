// Lesson 6: state and popups. Right click cycles through formats (state in a
// property); left click opens a calendar. The calendar uses the same
// PanelPopup + PanelHero as the other panels, so it looks and closes like them.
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
    cursorShape: Qt.PointingHandCursor
    onClicked: mouse => {
      if (mouse.button === Qt.RightButton)
        root.formatIndex = (root.formatIndex + 1) % root.formats.length
      else
        popup.visible = !popup.visible
    }
  }

  PanelPopup {
    id: popup
    bar: root.bar
    button: root

    PanelHero {
      icon: "󰃭"
      title: Qt.formatDate(clock.date, "dddd d MMMM")
      subtitle: Qt.formatDateTime(clock.date, "yyyy · HH:mm")
    }

    Rectangle { width: parent.width; height: 1; color: Theme.line }

    BarText {
      text: Qt.formatDate(clock.date, "MMMM")
      color: Theme.dim
      font { pixelSize: Theme.fontSize - 2; bold: true }
    }

    DayOfWeekRow {
      width: parent.width
      delegate: BarText {
        required property var model
        horizontalAlignment: Text.AlignHCenter
        text: model.shortName
        color: Theme.dim
        font.pixelSize: Theme.fontSize - 2
      }
    }

    MonthGrid {
      id: grid
      width: parent.width
      month: clock.date.getMonth()
      year: clock.date.getFullYear()
      delegate: Rectangle {
        id: day
        required property var model
        // MonthGrid sizes cells from the delegate's implicit size; zero hides them.
        implicitWidth: 40
        implicitHeight: 28
        // Today gets the same solid accent as the active scale pill.
        color: model.today ? Theme.accent : "transparent"

        BarText {
          anchors.centerIn: parent
          text: day.model.day
          opacity: day.model.month === grid.month ? 1 : 0.35
          color: day.model.today ? Theme.bg : Theme.fg
          font.bold: day.model.today
        }
      }
    }
  }
}
