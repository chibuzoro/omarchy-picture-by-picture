import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Picture-by-picture on the bar: a button that turns it on and off and, while
// it is on, the pane's workspaces in a row built like Omarchy's own workspace
// row (numbers, half-faded when empty, the shown one drawn as a square, click
// to go there, scroll to move along). The row sits where the missing input's
// own bar began: at the pane's left edge, on a surface of its own over the
// bar. Where that can't work (a bar down the side of the screen, or a pane on
// the left, where the main input's row already is), it stays in the widget.
// All of it comes from the status file the Hyprland module writes.
BarWidget {
  id: root
  moduleName: "chibuzoro.picture-by-picture"

  property bool pbp: false
  property bool unplugged: false
  property string side: "right"
  property int key: 0
  property string input: "HDMI"
  property string main: "DP"
  // [{ index: 1..10 (the Super + 1..0 key), occupied: bool }]
  property var keys: []
  // The screen the pane is on, and the share of its width the pane takes.
  property string host: ""
  property real share: 0
  // Where the pane's row sits within the pane's part of the bar, and how far
  // it keeps from the bar's own widgets (pbp-settings.lua).
  property string rowPosition: "center"
  property int rowGap: 24

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // A connector name prefix; anything else falls back.
  function connector(value, fallback) {
    var text = String(value || "")
    return /^[A-Za-z-]{1,16}$/.test(text) ? text : fallback
  }

  function read(text) {
    var parsed = {}
    try { parsed = JSON.parse(text) } catch (e) { parsed = {} }
    root.pbp = parsed.pbp === true
    root.unplugged = parsed.cause === "unplugged"
    root.side = parsed.side === "left" ? "left" : "right"
    var k = Number(parsed.key)
    root.key = Number.isInteger(k) && k >= 0 && k <= 9 ? k : 0
    root.input = connector(parsed.input, "HDMI")
    root.main = connector(parsed.main, "DP")
    var next = []
    var list = Array.isArray(parsed.keys) ? parsed.keys.slice(0, 10) : []
    for (var i = 0; i < list.length; i++) {
      var index = Number(list[i] && list[i].index)
      if (Number.isInteger(index) && index >= 1 && index <= 10)
        next.push({ index: index, occupied: list[i].occupied === true })
    }
    root.keys = root.pbp ? next : []
    // A connector name such as DP-1 or HDMI-A-1.
    var host = String(parsed.host || "")
    root.host = /^[A-Za-z0-9-]{1,32}$/.test(host) ? host : ""
    var share = Number(parsed.share)
    root.share = isFinite(share) && share > 0 && share < 1 ? share : 0
    root.rowPosition = ["left", "center", "right"].indexOf(parsed.rowPosition) !== -1 ? parsed.rowPosition : "center"
    var gap = Number(parsed.rowGap)
    root.rowGap = Number.isInteger(gap) && gap >= 0 && gap <= 200 ? gap : 24
  }

  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/omarchy-pbp/status.json"
    watchChanges: true
    printErrors: false
    onLoaded: root.read(text())
    onLoadFailed: root.read("")
    onFileChanged: reload()
  }

  // The key's digit: Super + 0 is the tenth.
  function label(index) {
    return index === 10 ? "0" : String(index)
  }

  function showKey(index) {
    Hyprland.dispatch("pbp_keys.click[" + index + "]")
  }

  // A wheel notch moves one entry along the row, holding at either end.
  property real wheelAccumulator: 0

  function scrollKeys(delta) {
    var wheel = Util.wheelSteps(root.wheelAccumulator, delta)
    root.wheelAccumulator = wheel.remainder
    if (wheel.steps === 0 || root.keys.length === 0) return
    var current = -1
    for (var i = 0; i < root.keys.length; i++) {
      if (root.keys[i].index % 10 === root.key) current = i
    }
    if (current === -1) return
    var target = Util.clamp(current - wheel.steps, 0, root.keys.length - 1)
    if (target !== current) root.showKey(root.keys[target].index)
  }

  // This bar's screen, and whether the pane's row goes on its own surface
  // there rather than in the widget.
  readonly property var screen: root.QsWindow.window ? root.QsWindow.window.screen : null
  readonly property var monitor: root.screen ? Hyprland.monitorFor(root.screen) : null
  // Where the pane starts on this screen, as the bar measures it.
  readonly property real paneX: root.screen && root.side === "right" ? Math.round(root.screen.width * (1 - root.share)) : 0
  readonly property bool rowWanted: root.pbp && root.keys.length > 0 && !root.vertical && root.side === "right"
    && root.paneX > 0 && root.monitor !== null && root.monitor.name === root.host
  readonly property bool rowOnPane: root.rowWanted && root.rowFits
  readonly property bool fullscreen: root.monitor !== null && root.monitor.activeWorkspace !== null
    && root.monitor.activeWorkspace.hasFullscreen === true

  // Which section each of the bar's widgets is in, from the bar's layout:
  // { id: "left" | "center" | "right" }. Read from the user's shell.json, or
  // Omarchy's default when there is none, and again whenever it changes.
  property var sections: ({})

  function readSections(text) {
    var parsed = {}
    try { parsed = JSON.parse(text) } catch (e) { parsed = {} }
    var layout = parsed && parsed.bar && parsed.bar.layout ? parsed.bar.layout : {}
    var next = {}
    var groups = { left: ["left"], center: ["centerBegin", "center", "centerEnd"], right: ["right"] }
    for (var group in groups) {
      for (var i = 0; i < groups[group].length; i++) {
        var list = layout[groups[group][i]]
        if (!Array.isArray(list)) continue
        for (var j = 0; j < list.length; j++) {
          if (list[j] && typeof list[j].id === "string") next[list[j].id] = group
        }
      }
    }
    root.sections = next
    Qt.callLater(root.placeRow)
  }

  FileView {
    id: userLayout
    path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onLoaded: root.readSections(text())
    onLoadFailed: defaultLayout.reload()
    onFileChanged: reload()
  }

  FileView {
    id: defaultLayout
    path: (Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy") + "/config/omarchy/shell.json"
    printErrors: false
    onLoaded: root.readSections(text())
  }

  // Where the row goes. Two monitors give the second input a bar of its own;
  // here the pane shares the main input's, so the row takes a place among the
  // bar's own widgets (row_position): after the left section, after the
  // center sections, or before the right section. The bar's widgets can move
  // between sections and grow, so the row goes in the free stretch nearest
  // that place, keeping rowGap clear of every bar widget, and back beside the
  // button when no stretch is long enough.
  property real rowWidth: 0
  property real rowX: root.paneX + Style.space(8)
  property bool rowFits: true

  // Every bar widget's span on the bar, this button included.
  function barWidgetSpans() {
    var window = root.QsWindow.window
    var spans = []
    function walk(item) {
      if (!item || !item.visible) return
      if (typeof item.moduleName === "string" && item.moduleName !== "" && item.width > 0) {
        var at = item.mapToItem(null, 0, 0)
        spans.push({ id: item.moduleName, left: at.x, right: at.x + item.width })
        return
      }
      var children = item.children || []
      for (var i = 0; i < children.length; i++) walk(children[i])
    }
    if (window && window.contentItem) walk(window.contentItem)
    spans.sort(function(a, b) { return a.left - b.left })
    return spans
  }

  function placeRow() {
    if (!root.screen) return
    var indent = Style.space(8)
    var gap = Style.space(root.rowGap)
    var width = root.rowWidth
    var low = indent
    var high = root.screen.width - indent

    // The pane's part of the bar, less every widget and the gap around it.
    var free = []
    var cursor = low
    var spans = root.barWidgetSpans()
    for (var i = 0; i < spans.length && cursor < high; i++) {
      var from = spans[i].left - gap
      var to = spans[i].right + gap
      if (to <= cursor) continue
      if (from > cursor) free.push({ from: cursor, to: Math.min(from, high) })
      cursor = Math.max(cursor, to)
    }
    if (cursor < high) free.push({ from: cursor, to: high })

    // Each position follows a group of the bar's widgets, as measured now:
    // "left" after the left section (the main input's workspace row and the
    // menu button), "center" after the center sections (the clock and the
    // icons around it), "right" before the right section.
    var leftEnd = null, centerEnd = null, rightStart = null
    for (var k = 0; k < spans.length; k++) {
      var section = root.sections[spans[k].id]
      if (section === "left") leftEnd = leftEnd === null ? spans[k].right : Math.max(leftEnd, spans[k].right)
      else if (section === "center") centerEnd = centerEnd === null ? spans[k].right : Math.max(centerEnd, spans[k].right)
      else if (section === "right") rightStart = rightStart === null ? spans[k].left : Math.min(rightStart, spans[k].left)
    }
    var want = root.rowPosition === "left" ? (leftEnd === null ? low : leftEnd + gap)
      : root.rowPosition === "right" ? (rightStart === null ? high : rightStart - gap) - width
      : (centerEnd === null ? root.screen.width / 2 : centerEnd + gap)

    var best = null
    var bestDistance = Infinity
    for (var j = 0; j < free.length; j++) {
      if (free[j].to - free[j].from < width) continue
      var x = Math.min(Math.max(want, free[j].from), free[j].to - width)
      var distance = Math.abs(x - want)
      if (distance < bestDistance) { best = x; bestDistance = distance }
    }

    root.rowFits = best !== null
    if (best !== null) root.rowX = Math.round(best)
  }

  onPaneXChanged: Qt.callLater(root.placeRow)
  onRowWidthChanged: Qt.callLater(root.placeRow)
  onRowPositionChanged: Qt.callLater(root.placeRow)
  onRowGapChanged: Qt.callLater(root.placeRow)

  // Bar widgets change width, move between sections, come and go (the
  // clock's text, a weather reading, an update notice), so the row is placed
  // again every second while it is wanted.
  Timer {
    interval: 1000
    repeat: true
    running: root.rowWanted
    triggeredOnStart: true
    onTriggered: root.placeRow()
  }

  readonly property real trailingGap: root.vertical ? 0 : Style.spaceReal(1.5)

  implicitWidth: grid.implicitWidth + trailingGap
  implicitHeight: grid.implicitHeight

  // The pane's workspaces, one button each, as Omarchy's workspace row draws a
  // monitor's.
  //
  // A button given a bar registers with it as a click target, and the bar
  // matches clicks to its targets by their place on the bar. A button on the
  // pane's own surface is placed on that surface, so given the bar it would
  // answer clicks at the same spot on the bar instead (the main input's own
  // workspace numbers). There it takes no bar, handles its clicks itself,
  // and takes the bar's look by hand.
  component PaneRow: GridLayout {
    id: paneRowRoot
    property var hostBar: root.bar

    columns: root.vertical ? 1 : root.keys.length
    columnSpacing: root.vertical ? 0 : Style.space(1)
    rowSpacing: root.vertical ? Style.space(2) : 0

    Repeater {
      model: root.keys

      WidgetButton {
        required property var modelData

        readonly property bool shown: modelData.index % 10 === root.key

        bar: paneRowRoot.hostBar
        foreground: root.bar ? root.bar.barForeground : Commons.Color.foreground
        fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
        text: shown ? "󱓻" : root.label(modelData.index)
        opacity: modelData.occupied || shown ? 1 : 0.5
        horizontalMargin: 6
        verticalPadding: 6
        fixedWidth: root.vertical ? root.barSize : Style.space(20)
        fixedHeight: root.barSize
        tooltipText: strings.t("tooltip.key").arg(root.input).arg(root.label(modelData.index))
        onPressed: function() {
          if (!shown) root.showKey(modelData.index)
        }
        onWheelMoved: function(delta) { root.scrollKeys(delta) }
      }
    }
  }

  GridLayout {
    id: grid
    anchors.fill: parent
    anchors.rightMargin: root.trailingGap
    columns: root.vertical ? 1 : 2
    columnSpacing: root.vertical ? 0 : Style.space(1)
    rowSpacing: root.vertical ? Style.space(2) : 0

    WidgetButton {
      id: button
      bar: root.bar
      // md-view_split_vertical while on; md-monitor_multiple while off.
      text: root.pbp ? "\u{F0BCC}" : "\u{F037A}"
      tooltipText: !root.pbp ? strings.t("tooltip.off").arg(root.input)
        : root.unplugged ? strings.t("tooltip.unplugged").arg(root.input)
        : strings.t("tooltip.on").arg(strings.t("side." + root.side)).arg(root.input).arg(root.key).arg(root.main)
      onPressed: function(mouseButton) {
        Hyprland.dispatch("pbp_keys.toggle")
      }
    }

    PaneRow {
      visible: root.pbp && !root.rowOnPane
    }
  }

  // Where the missing input's bar began: the pane's left edge, indented as the
  // bar indents its left section. On the bar's layer, so a fullscreen window
  // covers it as it covers the bar, and hidden outright while one does.
  Loader {
    active: root.rowOnPane
    sourceComponent: Component {
      PanelWindow {
        screen: root.screen
        visible: !root.fullscreen
        color: "transparent"
        surfaceFormat.opaque: false
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "omarchy-pbp-pane-row"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        anchors {
          top: root.bar ? root.bar.position !== "bottom" : true
          bottom: root.bar ? root.bar.position === "bottom" : false
          left: true
        }
        margins.left: root.rowX
        implicitWidth: paneStart.implicitWidth
        implicitHeight: root.barSize

        // What the second input's own bar starts with: its workspace row, then
        // the Omarchy menu button, spaced as the bar spaces its left section.
        Row {
          id: paneStart
          onImplicitWidthChanged: root.rowWidth = implicitWidth
          Component.onCompleted: root.rowWidth = implicitWidth
          anchors.verticalCenter: parent.verticalCenter
          spacing: 0

          PaneRow {
            hostBar: null
            anchors.verticalCenter: parent.verticalCenter
          }

          Item {
            width: root.trailingGap
            height: 1
          }

          BarIconButton {
            anchors.verticalCenter: parent.verticalCenter
            bar: null
            foreground: root.bar ? root.bar.barForeground : Commons.Color.foreground
            text: "\ue900"
            fontFamily: "omarchy"
            onPressed: function(mouseButton) {
              if (!root.bar) return
              if (mouseButton === Qt.RightButton) root.bar.run("xdg-terminal-exec")
              else if (!root.bar.shell || typeof root.bar.shell.toggle !== "function"
                || !root.bar.shell.toggle("omarchy.menu", JSON.stringify({ menu: "root" })))
                root.bar.run("omarchy-shell shell toggle omarchy.menu '{\"menu\":\"root\"}'")
            }
          }
        }
      }
    }
  }
}
