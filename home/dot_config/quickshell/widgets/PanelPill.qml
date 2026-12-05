// Omarchy's pill button: faint fill, brighter on hover, solid outline when active.
// Used for the Monitors scale choices and the Battery power profiles.
import QtQuick
import ".."

Rectangle {
  id: pill
  property alias text: label.text
  property bool active: false
  signal clicked()

  implicitWidth: label.implicitWidth + 20
  implicitHeight: label.implicitHeight + 12
  color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, active ? 0.18 : area.containsMouse ? 0.08 : 0.04)
  border { width: 1; color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, active ? 1 : 0.4) }

  BarText {
    id: label
    anchors.centerIn: parent
    font.pixelSize: Theme.fontSize - 2
  }
  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: pill.clicked()
  }
}
