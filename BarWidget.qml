import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Shows the split state the Hyprland module writes to its status file, and
// switches the second input off and on when clicked.
BarWidget {
  id: root
  moduleName: "chibuzoro.split-pane"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool split: false
  property string side: "right"
  property int key: 0
  property string input: ""

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function read(text) {
    var parsed = {}
    try { parsed = JSON.parse(text) } catch (e) { parsed = {} }
    root.split = parsed.split === true
    root.side = parsed.side === "left" ? "left" : "right"
    var k = Number(parsed.key)
    root.key = Number.isInteger(k) && k >= 0 && k <= 9 ? k : 0
    // A connector name prefix; anything else is not shown.
    root.input = /^[A-Za-z-]{1,16}$/.test(String(parsed.input || "")) ? String(parsed.input) : ""
  }

  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/omarchy-split-pane/status.json"
    watchChanges: true
    printErrors: false
    onLoaded: root.read(text())
    onLoadFailed: root.read("")
    onFileChanged: reload()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // md-view_split_vertical and the pane's key while split; md-monitor_multiple otherwise.
    text: root.split ? "\u{F0BCC} " + root.key : "\u{F037A}"
    tooltipText: root.split
      ? strings.t("tooltip.split").arg(root.input).arg(root.key).arg(strings.t("side." + root.side))
      : strings.t("tooltip.dual")
    onPressed: function(mouseButton) {
      if (root.bar) root.bar.run("hyprctl dispatch 'pane_keys.toggle()'")
    }
  }
}
