import QtQuick
import qs.Commons
import qs.Ui

// Vantage Explorer's bar entry: one folder icon that toggles the explorer panel.
// The icon does not own any state. It sends the same toggle the CLI sends, so
// the panel stays the one place that knows whether it is open.
BarWidget {
  id: root
  moduleName: "wbrisenold.vantageexplorer"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function toggle() {
    if (!root.bar || !root.bar.shell) return
    root.bar.shell.toggle("wbrisenold.vantageexplorer", "{}")
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\uf07b"
    slotSize: Style.bar.statusSlot
    tooltipText: "Files"

    onPressed: function(b) {
      if (b === Qt.RightButton) return
      root.toggle()
    }
  }
}
