// The header at the top of a panel, as in Omarchy: big glyph, bold title, and a
// dim caps status line. Anything written inside it (a switch) sits at the right.
import QtQuick
import ".."

Item {
  id: hero
  property alias icon: glyph.text
  property alias iconColor: glyph.color
  property alias title: titleText.text
  property alias subtitle: sub.text
  default property alias trailing: trail.data

  width: parent.width
  implicitHeight: Math.max(glyph.implicitHeight, labels.implicitHeight, trail.implicitHeight)

  BarText {
    id: glyph
    font.pixelSize: 24
    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
  }

  Column {
    id: labels
    spacing: 2
    anchors {
      left: glyph.right; leftMargin: 14
      right: trail.left; rightMargin: trail.implicitWidth > 0 ? 12 : 0
      verticalCenter: parent.verticalCenter
    }
    BarText {
      id: titleText
      width: parent.width
      elide: Text.ElideRight
      font { pixelSize: Theme.fontSize + 1; bold: true }
    }
    BarText {
      id: sub
      width: parent.width
      elide: Text.ElideRight
      visible: text !== ""
      color: Theme.dim
      font { pixelSize: Theme.fontSize - 2; bold: true; letterSpacing: 1.2; capitalization: Font.AllUppercase }
    }
  }

  Row {
    id: trail
    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
  }
}
