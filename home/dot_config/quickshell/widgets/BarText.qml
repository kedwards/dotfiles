// Lesson 4: a reusable component. Every widget's label uses this so font and
// colour come from Theme in one place. Use it as `BarText { text: "hi" }`.
import QtQuick
import ".."

Text {
  color: Theme.fg
  font { family: Theme.font; pixelSize: Theme.fontSize }
  verticalAlignment: Text.AlignVCenter
}
