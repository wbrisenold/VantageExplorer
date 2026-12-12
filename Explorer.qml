import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "model/Browse.js" as Browse

// OmaExplorer: a floating file explorer panel for the Omarchy shell.
// The host loads this Item on summon and calls open(payloadJson) / close().
Item {
  id: root

  property bool opened: false
  property string home: ""
  property var tabs: []
  property int tabIndex: 0
  property var entries: []
  property var listRows: []
  property var places: []
  property int cursor: 0
  property string query: ""
  property int placeCursor: 0
  property string focusArea: "list"
  property string sort: "name"
  property bool showHidden: false
  property bool previewOn: true

  // none | filter | content | rename | mkdir | confirm | openwith
  property string inputMode: "none"
  property string inputText: ""
  property string status: ""
  property bool busy: false

  property var queue: []
  property int queueTotal: 0
  property string queueLabel: ""
  property var pasteItems: []
  property bool pasteCut: false
  property var openWith: []
  property int openWithCursor: 0

  readonly property string currentPath: (tabIndex >= 0 && tabIndex < tabs.length) ? tabs[tabIndex].path : home
  readonly property var current: (cursor >= 0 && cursor < listRows.length) ? listRows[cursor] : null
  readonly property int panelWidth: Style.space(620)
  readonly property bool promptVisible: inputMode !== "none" && inputMode !== "openwith"

  // ---- state -------------------------------------------------------------

  function setTab(path) {
    var next = tabs.slice()
    next[tabIndex] = { path: path, title: Browse.base(path), cursor: 0, query: "" }
    tabs = next
  }

  function go(path) {
    if (!path) return
    cursor = 0
    query = ""
    setTab(path)
    refresh()
  }

  function saveTabState() {
    if (tabIndex < 0 || tabIndex >= tabs.length) return
    var next = tabs.slice()
    next[tabIndex] = { path: tabs[tabIndex].path, title: tabs[tabIndex].title, cursor: cursor, query: query }
    tabs = next
  }

  function selectTab(index) {
    if (index < 0 || index >= tabs.length || index === tabIndex) return
    saveTabState()
    tabIndex = index
    cursor = tabs[index].cursor || 0
    query = tabs[index].query || ""
    refresh()
  }

  function openTab(path) {
    if (!path) return
    saveTabState()
    var next = tabs.slice()
    next.push({ path: path, title: Browse.base(path), cursor: 0, query: "" })
    tabs = next
    tabIndex = next.length - 1
    cursor = 0
    query = ""
    refresh()
  }

  function closeTab() {
    if (tabs.length === 0) return
    var next = tabs.slice()
    next.splice(tabIndex, 1)
    tabs = next
    tabIndex = Math.max(0, Math.min(tabIndex, next.length - 1))
    cursor = 0
    query = ""
    if (next.length > 0) refresh()
  }

  // ---- listing -----------------------------------------------------------

  function refresh() {
    if (!currentPath) return
    busy = true
    status = ""
    listProc.command = ["find", "-L", currentPath, "-maxdepth", "1", "-mindepth", "1",
      "-printf", "%y\t%s\t%T@\t%f\n"]
    listProc.running = true
  }

  function applyListing(text) {
    entries = Browse.parseFind(text)
    busy = false
    rebuild()
  }

  function rebuild() {
    listRows = Browse.filtered(Browse.sorted(entries, sort), query, showHidden)
    if (cursor >= listRows.length) cursor = Math.max(0, listRows.length - 1)
    if (cursor < 0) cursor = 0
    list.positionViewAtIndex(cursor, ListView.Contain)
    showPreview()
  }

  function move(delta) {
    if (listRows.length === 0) return
    cursor = Math.max(0, Math.min(listRows.length - 1, cursor + delta))
    list.positionViewAtIndex(cursor, ListView.Contain)
    showPreview()
  }

  function selectedPath() {
    return current ? Browse.join(currentPath, current.name) : ""
  }

  function activate() {
    var entry = current
    if (!entry) return
    var path = Browse.join(currentPath, entry.name)
    if (entry.isDir) go(path)
    else openFile(path)
  }

  // ---- preview -----------------------------------------------------------

  function stopPreview() {
    thumbProc.running = false
    textProc.running = false
    mimeProc.running = false
  }

  function showPreview() {
    stopPreview()
    preview.imageSource = ""
    preview.text = ""
    preview.thumbPath = ""
    var entry = current
    if (!entry || !previewOn) return
    var path = Browse.join(currentPath, entry.name)
    if (entry.isDir) {
      preview.kind = "folder"
      return
    }
    preview.kind = Browse.kindOf(entry.name)
    if (preview.kind === "image") {
      preview.imageSource = "file://" + encodeURI(path)
    } else if (preview.kind === "video") {
      thumbProc.thumbFile = "/tmp/omaexplorer-thumb.png"
      thumbProc.command = ["ffmpegthumbnailer", "-i", path, "-o",
        thumbProc.thumbFile, "-s", "512", "-q", "6", "-f"]
      thumbProc.running = true
    } else if (preview.kind === "text") {
      textProc.command = ["head", "-c", "4000", "--", path]
      textProc.running = true
    } else {
      mimeProc.command = ["file", "--mime-type", "-b", "--", path]
      mimeProc.running = true
    }
  }

  // ---- input -------------------------------------------------------------

  function startInput(mode, initial) {
    inputMode = mode
    inputText = initial || ""
    prompt.text = inputText
    prompt.forceActiveFocus()
    if (mode === "filter") prompt.selectAll()
  }

  function endInput() {
    inputMode = "none"
    inputText = ""
    card.forceActiveFocus()
  }

  function submitInput() {
    var value = prompt.text.trim()
    if (inputMode === "filter") { query = value; rebuild(); endInput(); return }
    if (inputMode === "content") { startContentSearch(value); return }
    if (inputMode === "mkdir") { makeFolder(value); return }
    if (inputMode === "rename") { renameTo(value); return }
    if (inputMode === "confirm") { resolveConfirm(value.toLowerCase() === "y" || value.toLowerCase() === "yes"); return }
    endInput()
  }

  function cancelInput() {
    if (inputMode === "confirm") { resolveConfirm(false); return }
    if (inputMode === "filter") { query = ""; rebuild() }
    endInput()
  }

  // ---- file actions ------------------------------------------------------

  function makeFolder(name) {
    if (!name || name.indexOf("/") !== -1) { status = "name must not contain /"; endInput(); return }
    var target = Browse.join(currentPath, name)
    for (var i = 0; i < entries.length; i++) {
      if (entries[i].name === name) { status = "already exists: " + name; endInput(); return }
    }
    runQueue([{ cmd: ["mkdir", "--", target], label: "New folder" }], "New folder created")
    endInput()
  }

  function renameTo(name) {
    var entry = current
    if (!entry || !name || name.indexOf("/") !== -1) { status = "name must not contain /"; endInput(); return }
    if (name === entry.name) { endInput(); return }
    for (var i = 0; i < entries.length; i++) {
      if (entries[i].name === name) { status = "already exists: " + name; endInput(); return }
    }
    var from = Browse.join(currentPath, entry.name)
    var to = Browse.join(currentPath, name)
    runQueue([{ cmd: ["mv", "--", from, to], label: "Rename" }], "Renamed to " + name)
    endInput()
  }

  function copyToClipboard(cut) {
    var entry = current
    if (!entry) return
    pasteItems = [Browse.join(currentPath, entry.name)]
    pasteCut = cut
    status = (cut ? "Cut " : "Copied ") + entry.name
  }

  function paste() {
    if (pasteItems.length === 0) { status = "Nothing to paste"; return }
    var targets = []
    var clash = false
    for (var i = 0; i < pasteItems.length; i++) {
      var name = Browse.base(pasteItems[i])
      targets.push(Browse.join(currentPath, name))
      for (var j = 0; j < entries.length; j++) {
        if (entries[j].name === name) clash = true
      }
    }
    if (clash) {
      pendingTargets = targets
      startInput("confirm", "")
      return
    }
    startPaste()
  }

  property var pendingTargets: []

  function resolveConfirm(overwrite) {
    if (!overwrite) { status = "Paste cancelled"; pendingTargets = []; endInput(); return }
    startPaste()
  }

  function startPaste() {
    var items = []
    var overwrite = pendingTargets.length > 0
    for (var i = 0; i < pasteItems.length; i++) {
      var src = pasteItems[i]
      var dst = overwrite ? pendingTargets[i] : Browse.join(currentPath, Browse.base(src))
      var cp = overwrite ? ["cp", "-a", "-f", "--", src, dst] : ["cp", "-a", "--", src, dst]
      items.push({ cmd: cp, label: (pasteCut ? "Move " : "Copy ") + Browse.base(src) })
      if (pasteCut) {
        // Move is copy first, then remove the source only after the copy exits 0.
        items.push({ cmd: ["rm", "-rf", "--", src], label: "Remove " + Browse.base(src) })
      }
    }
    pendingTargets = []
    runQueue(items, pasteCut ? "Moved" : "Copied")
    if (pasteCut) { pasteItems = []; pasteCut = false }
    endInput()
  }

  function trashSelected() {
    var entry = current
    if (!entry) return
    var path = Browse.join(currentPath, entry.name)
    runQueue([{ cmd: ["gio", "trash", "--", path], label: "Trash " + entry.name }], "Moved to trash")
  }

  function runQueue(items, label) {
    if (items.length === 0) return
    queue = items
    queueTotal = items.length
    queueLabel = label
    stepQueue()
  }

  function stepQueue() {
    if (queue.length === 0) {
      busy = false
      var done = queueLabel + " done"
      queueLabel = ""
      refresh()
      status = done
      return
    }
    busy = true
    var item = queue[0]
    status = item.label + " (" + (queueTotal - queue.length + 1) + "/" + queueTotal + ")"
    actionProc.command = item.cmd
    actionProc.running = true
  }

  function afterAction(code) {
    var item = queue[0]
    if (code !== 0) {
      queue = []
      queueTotal = 0
      busy = false
      refresh()
      status = "Failed: " + (item ? item.label : "action") + " (exit " + code + ")"
      return
    }
    queue = queue.slice(1)
    stepQueue()
  }

  // ---- open --------------------------------------------------------------

  function openFile(path) {
    launcher.command = ["xdg-open", path]
    launcher.startDetached()
  }

  function openWithMime() {
    var path = selectedPath()
    if (!path) return
    openWithPath = path
    mimeFindProc.command = ["file", "--mime-type", "-b", "--", path]
    mimeFindProc.running = true
  }

  property string openWithPath: ""

  function applyOpenWith(text) {
    openWith = []
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
      if (!lines[i]) continue
      var parts = lines[i].split("\t")
      if (parts.length < 2) continue
      openWith.push({ name: parts[0], file: parts[1] })
    }
    openWithCursor = 0
    if (openWith.length === 0) { status = "No app declares this type"; return }
    inputMode = "openwith"
    root.forceActiveFocus()
  }

  function launchOpenWith() {
    if (openWithCursor < 0 || openWithCursor >= openWith.length) return
    var app = openWith[openWithCursor]
    launcher.command = ["gio", "launch", app.file, openWithPath]
    launcher.startDetached()
    status = "Opened with " + app.name
    openWith = []
    endInput()
  }

  // ---- content search ----------------------------------------------------

  function startContentSearch(value) {
    if (!value) { endInput(); return }
    contentQuery = value
    contentProc.command = ["rg", "-l", "--no-messages", "-F", "--", value, currentPath]
    contentProc.running = true
    status = "Searching " + value + "…"
    endInput()
  }

  property string contentQuery: ""

  function applyContentSearch(text) {
    var found = []
    var lines = text.split("\n")
    for (var i = 0; i < lines.length && found.length < 200; i++) {
      if (!lines[i]) continue
      var path = lines[i]
      if (path.indexOf(currentPath) === 0) path = path.substring(currentPath.length + 1)
      found.push({ name: path, size: 0, mtime: 0, isDir: false, hidden: false })
    }
    entries = found
    status = found.length + " content matches for “" + contentQuery + "”"
    listRows = Browse.sorted(found, sort)
    cursor = 0
    list.positionViewAtIndex(0, ListView.Contain)
  }

  // ---- mounts ------------------------------------------------------------

  function applyMounts(text) {
    var list = []
    var seen = {}
    for (var b = 0; b < basePlaces.length; b++) seen[basePlaces[b].path] = true
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
      var parts = lines[i].split(" ")
      if (parts.length < 3) continue
      var mount = parts[1].replace(/\\040/g, " ")
      var fs = parts[2]
      if (mount === "/" || mount === "/boot" || mount === "/home" || mount === "/var" || mount === "/tmp") continue
      if (mount.indexOf("/run/media/") !== 0 && mount.indexOf("/media/") !== 0) continue
      if (seen[mount]) continue
      seen[mount] = true
      list.push({ name: "Drive: " + Browse.base(mount), path: mount, removable: fs !== "ext4" && fs !== "btrfs" && fs !== "xfs" })
    }
    places = basePlaces.concat(list)
  }

  property var basePlaces: []

  // ---- keys --------------------------------------------------------------

  function handleKey(event) {
    var key = event.key
    var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
    var shift = (event.modifiers & Qt.ShiftModifier) !== 0

    if (inputMode === "openwith") {
      if (key === Qt.Key_J || key === Qt.Key_Down) { openWithCursor = Math.min(openWith.length - 1, openWithCursor + 1); event.accepted = true; return }
      if (key === Qt.Key_K || key === Qt.Key_Up) { openWithCursor = Math.max(0, openWithCursor - 1); event.accepted = true; return }
      if (key === Qt.Key_Return || key === Qt.Key_Enter) { launchOpenWith(); event.accepted = true; return }
      if (key === Qt.Key_Escape || key === Qt.Key_Q) { openWith = []; endInput(); event.accepted = true; return }
      return
    }

    if (shift && ctrl && key === Qt.Key_N) { startInput("mkdir", ""); event.accepted = true; return }
    if (ctrl && key === Qt.Key_T) { openTab(selectedPath() || currentPath); event.accepted = true; return }
    if (ctrl && key === Qt.Key_W) { closeTab(); event.accepted = true; return }
    if (ctrl && key === Qt.Key_Tab) { selectTab((tabIndex + 1) % Math.max(1, tabs.length)); event.accepted = true; return }
    if (ctrl && key === Qt.Key_F) { startInput("content", ""); event.accepted = true; return }
    if (ctrl && key === Qt.Key_C) { copyToClipboard(false); event.accepted = true; return }
    if (ctrl && key === Qt.Key_X) { copyToClipboard(true); event.accepted = true; return }
    if (ctrl && key === Qt.Key_V) { paste(); event.accepted = true; return }
    if (ctrl && key === Qt.Key_O) { openWithMime(); event.accepted = true; return }
    if (key === Qt.Key_F2) { startInput("rename", current ? current.name : ""); event.accepted = true; return }
    if (key === Qt.Key_Delete) { trashSelected(); event.accepted = true; return }
    if (key === Qt.Key_Tab) { focusArea = focusArea === "list" ? "places" : "list"; event.accepted = true; return }
    if (key === Qt.Key_P) { previewOn = !previewOn; showPreview(); event.accepted = true; return }
    if (key === Qt.Key_Period) { showHidden = !showHidden; rebuild(); event.accepted = true; return }
    if (key === Qt.Key_S) { sort = Browse.nextSort(sort); rebuild(); event.accepted = true; return }

    if (focusArea === "places") {
      if (key === Qt.Key_J || key === Qt.Key_Down) { placeCursor = Math.min(places.length - 1, placeCursor + 1); event.accepted = true; return }
      if (key === Qt.Key_K || key === Qt.Key_Up) { placeCursor = Math.max(0, placeCursor - 1); event.accepted = true; return }
      if (key === Qt.Key_Return || key === Qt.Key_Enter) {
        if (placeCursor >= 0 && placeCursor < places.length) go(places[placeCursor].path)
        event.accepted = true
        return
      }
      if (key === Qt.Key_Slash) { startInput("filter", ""); event.accepted = true; return }
      if (key === Qt.Key_Q || key === Qt.Key_Escape) { close(); event.accepted = true; return }
      return
    }

    if (key === Qt.Key_J || key === Qt.Key_Down) { move(1); event.accepted = true; return }
    if (key === Qt.Key_K || key === Qt.Key_Up) { move(-1); event.accepted = true; return }
    if (key === Qt.Key_Home) { cursor = 0; list.positionViewAtIndex(0, ListView.Beginning); showPreview(); event.accepted = true; return }
    if (key === Qt.Key_End) { cursor = Math.max(0, listRows.length - 1); list.positionViewAtIndex(cursor, ListView.End); showPreview(); event.accepted = true; return }
    if (key === Qt.Key_PageDown) { move(10); event.accepted = true; return }
    if (key === Qt.Key_PageUp) { move(-10); event.accepted = true; return }
    if (key === Qt.Key_Return || key === Qt.Key_Enter) { activate(); event.accepted = true; return }
    if (key === Qt.Key_Backspace) { go(Browse.parent(currentPath)); event.accepted = true; return }
    if (key === Qt.Key_Slash) { startInput("filter", ""); event.accepted = true; return }
    if (key === Qt.Key_Q || key === Qt.Key_Escape) { close(); event.accepted = true; return }
  }

  // ---- IPC ---------------------------------------------------------------

  function open(payloadJson) {
    var start = ""
    try {
      var payload = JSON.parse(payloadJson || "{}")
      start = payload.path || ""
    } catch (e) {}
    opened = true
    status = ""
    if (!home) {
      homeProc.running = true
      pendingPath = start
      return
    }
    openAt(start || (tabs.length > 0 ? currentPath : home))
  }

  property string pendingPath: ""

  function openAt(path) {
    if (!path) path = home
    if (tabs.length === 0) openTab(path)
    else go(path)
    if (places.length === 0) placesProc.running = true
    card.forceActiveFocus()
  }

  function close() {
    opened = false
    openWith = []
    if (inputMode !== "none") endInput()
  }

  function state() {
    return opened ? "open" : "closed"
  }

  // ---- processes ---------------------------------------------------------

  Process {
    id: homeProc
    command: ["sh", "-c", "printf %s \"$HOME\""]
    stdout: StdioCollector {
      onStreamFinished: {
        root.home = this.text.trim()
        root.basePlaces = [{ name: "Home", path: root.home, removable: false }]
        root.openAt(root.pendingPath || root.home)
        root.pendingPath = ""
        placesProc.running = true
      }
    }
  }

  Process {
    id: placesProc
    command: ["sh", "-c", "printf 'Home\\t%s\\n' \"$HOME\"; for d in Downloads Pictures Documents; do [ -d \"$HOME/$d\" ] && printf '%s\\t%s\\n' \"$d\" \"$HOME/$d\"; done; [ -d \"$HOME/Projects\" ] && printf 'Projects\\t%s\\n' \"$HOME/Projects\"; awk '$2 ~ /^\\/run\\/media\\// { print \"Drive\\t\" $2 }' /proc/self/mounts"]
    stdout: StdioCollector {
      onStreamFinished: {
        var fixed = []
        var lines = this.text.split("\n")
        for (var i = 0; i < lines.length; i++) {
          if (!lines[i]) continue
          var parts = lines[i].split("\t")
          if (parts.length < 2) continue
          fixed.push({ name: parts[0], path: parts[1], removable: parts[0] === "Drive" })
        }
        root.basePlaces = fixed
        if (fixed.length > 0) { root.placeCursor = 0 }
        mountsProc.running = true
      }
    }
  }

  Process {
    id: mountsProc
    command: ["cat", "/proc/self/mounts"]
    stdout: StdioCollector {
      onStreamFinished: root.applyMounts(this.text)
    }
  }

  Process {
    id: listProc
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: root.applyListing(this.text)
    }
  }

  Process {
    id: actionProc
    onExited: function (code) { root.afterAction(code) }
  }

  Process {
    id: launcher
    command: ["true"]
  }

  Process {
    id: thumbProc
    property string thumbFile: ""
    command: ["true"]
    onExited: function (code) {
      if (code === 0 && root.previewOn) preview.thumbPath = "file://" + thumbProc.thumbFile
    }
  }

  Process {
    id: textProc
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: preview.text = this.text
    }
  }

  Process {
    id: mimeProc
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: preview.text = this.text.trim()
    }
  }

  Process {
    id: mimeFindProc
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: {
        var mime = this.text.trim()
        mimeListProc.command = ["sh", "-c", "m=$1; for f in /usr/share/applications/*.desktop \"$HOME\"/.local/share/applications/*.desktop; do [ -f \"$f\" ] || continue; case \"$(sed -n 's/^MimeType=//p' \"$f\" | head -1)\" in *\";$m;\"*) printf '%s\\t%s\\n' \"$(sed -n 's/^Name=//p' \"$f\" | head -1)\" \"$f\";; esac; done", "sh", mime]
        mimeListProc.running = true
      }
    }
  }

  Process {
    id: mimeListProc
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: root.applyOpenWith(this.text)
    }
  }

  Process {
    id: contentProc
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: root.applyContentSearch(this.text)
    }
    onExited: function (code) {
      if (code !== 0 && code !== 1) root.status = "rg failed (exit " + code + ")"
      if (code === 127) root.status = "ripgrep is not installed"
    }
  }

  // ---- window ------------------------------------------------------------

  // A right-edge panel window. One window; a multi-monitor spread is a later
  // setting. shortcut: single screen, add a screen selector when asked
  PanelWindow {
    id: win
    visible: root.opened
    anchors {
      top: true
      bottom: true
      right: true
    }
    margins {
      top: Style.space(16)
      bottom: Style.space(16)
      right: Style.space(16)
    }
    implicitWidth: root.panelWidth
    color: "transparent"
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "omarchy-omaexplorer"

    Rectangle {
      id: card
      focus: true
      anchors.fill: parent
      radius: Style.cornerRadius
      color: Util.alpha(Commons.Color.background, 0.98)
      border.width: Math.max(1, Style.space(1))
      border.color: Commons.Color.popups.border
      opacity: root.opened ? 1 : 0

      Keys.onPressed: function (event) { root.handleKey(event) }

      MouseArea { anchors.fill: parent }

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: Style.space(14)
        spacing: Style.space(8)

        RowLayout {
          Layout.fillWidth: true
          Text {
            text: "OmaExplorer"
            color: Commons.Color.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.title
            font.bold: true
          }
          Item { Layout.fillWidth: true }
          Text {
            text: root.busy ? "working…" : (root.listRows.length + " items")
            color: Util.alpha(Commons.Color.popups.text, 0.6)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        RowLayout {
          Layout.fillWidth: true
          visible: root.tabs.length > 0
          spacing: Style.space(4)
          Repeater {
            model: root.tabs
            Rectangle {
              required property var modelData
              required property int index
              Layout.preferredWidth: Math.min(Style.space(150), tabText.implicitWidth + Style.space(18))
              Layout.preferredHeight: Style.space(24)
              radius: Style.space(4)
              color: index === root.tabIndex ? Util.alpha(Commons.Color.accent, 0.22) : "transparent"
              Text {
                id: tabText
                anchors.centerIn: parent
                width: parent.width - Style.space(12)
                text: modelData.title
                elide: Text.ElideMiddle
                color: index === root.tabIndex ? Commons.Color.popups.text : Util.alpha(Commons.Color.popups.text, 0.6)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
              MouseArea {
                anchors.fill: parent
                onClicked: root.selectTab(index)
              }
            }
          }
          Item { Layout.fillWidth: true }
        }

        RowLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          spacing: Style.space(10)

          Rectangle {
            Layout.preferredWidth: Style.space(140)
            Layout.fillHeight: true
            color: Util.alpha(Commons.Color.background, 0.6)
            radius: Style.space(6)
            border.width: root.focusArea === "places" ? Math.max(1, Style.space(1)) : 0
            border.color: Commons.Color.accent

            ListView {
              id: placeList
              anchors.fill: parent
              anchors.margins: Style.space(4)
              model: root.places
              currentIndex: root.placeCursor
              clip: true
              delegate: Rectangle {
                required property var modelData
                required property int index
                width: placeList.width
                height: Style.space(24)
                radius: Style.space(4)
                color: index === root.placeCursor && root.focusArea === "places"
                  ? Util.alpha(Commons.Color.accent, 0.25) : "transparent"
                Text {
                  anchors.fill: parent
                  anchors.leftMargin: Style.space(6)
                  verticalAlignment: Text.AlignVCenter
                  text: (modelData.removable ? "◉ " : "") + modelData.name
                  elide: Text.ElideRight
                  color: Util.alpha(Commons.Color.popups.text, 0.85)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
                MouseArea {
                  anchors.fill: parent
                  onClicked: root.go(modelData.path)
                  onDoubleClicked: root.openTab(modelData.path)
                }
              }
            }
          }

          ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: root.listRows
            currentIndex: root.cursor
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
              required property var modelData
              required property int index
              width: list.width
              height: Style.space(30)
              radius: Style.space(4)
              color: index === root.cursor ? Util.alpha(Commons.Color.accent, 0.22) : "transparent"
              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Style.space(6)
                anchors.rightMargin: Style.space(6)
                spacing: Style.space(8)
                Text {
                  text: modelData.isDir ? "\uf07b" : (modelData.name.match(/\.(png|jpe?g|gif|webp)$/i) ? "\uf1c5" : "\uf15b")
                  color: modelData.isDir ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.7)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.title
                }
                Text {
                  Layout.fillWidth: true
                  text: modelData.name
                  elide: Text.ElideMiddle
                  color: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                }
                Text {
                  visible: list.width > Style.space(380)
                  text: modelData.isDir ? "" : Browse.size(modelData.size)
                  color: Util.alpha(Commons.Color.popups.text, 0.55)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
                Text {
                  visible: list.width > Style.space(460)
                  text: Browse.time(modelData.mtime)
                  color: Util.alpha(Commons.Color.popups.text, 0.45)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }
              MouseArea {
                anchors.fill: parent
                onClicked: { root.cursor = index; root.showPreview() }
                onDoubleClicked: root.activate()
              }
            }
          }

          Rectangle {
            visible: root.previewOn
            Layout.preferredWidth: root.previewOn ? Style.space(200) : 0
            Layout.fillHeight: true
            color: Util.alpha(Commons.Color.background, 0.6)
            radius: Style.space(6)
            clip: true

            Item {
              id: preview
              anchors.fill: parent
              anchors.margins: Style.space(8)

              property string kind: ""
              property string imageSource: ""
              property string thumbPath: ""
              property string text: ""

              Text {
                visible: preview.kind === "" || preview.kind === "failed"
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: preview.kind === "failed" ? "Cannot preview this file" : "No preview"
                color: Util.alpha(Commons.Color.popups.text, 0.4)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Image {
                visible: preview.kind === "image" && preview.imageSource !== ""
                anchors.fill: parent
                source: preview.imageSource
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectFit
                onStatusChanged: if (status === Image.Error && preview.kind === "image") preview.kind = "failed"
              }

              Image {
                visible: preview.kind === "video" && preview.thumbPath !== ""
                anchors.fill: parent
                source: preview.thumbPath
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectFit
                onStatusChanged: if (status === Image.Error && preview.kind === "video") preview.kind = "failed"
              }

              Text {
                visible: preview.kind === "video" && preview.thumbPath === ""
                anchors.centerIn: parent
                text: "video"
                color: Util.alpha(Commons.Color.popups.text, 0.35)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Flickable {
                visible: preview.kind === "text" || preview.kind === "unknown"
                anchors.fill: parent
                clip: true
                contentHeight: previewText.height
                Text {
                  id: previewText
                  width: parent.width
                  text: preview.kind === "text"
                    ? (preview.text === "" ? "loading…" : preview.text)
                    : (root.current ? root.current.name + "\n\n" + Browse.size(root.current.size) + "\n" + Browse.time(root.current.mtime) + "\n" + preview.text : "")
                  color: Util.alpha(Commons.Color.popups.text, 0.85)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.Wrap
                  textFormat: Text.PlainText
                }
              }

              Text {
                visible: preview.kind === "folder"
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: root.current ? "folder\n" + root.current.name : "folder"
                color: Util.alpha(Commons.Color.popups.text, 0.55)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
          }
        }

        Text {
          Layout.fillWidth: true
          text: root.currentPath
          elide: Text.ElideLeft
          color: Util.alpha(Commons.Color.popups.text, 0.7)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        Text {
          Layout.fillWidth: true
          text: root.status !== "" ? root.status : "j/k move · enter open · back up · / find · ^f content · ^t tab · ^c/^x/^v copy · del trash · . hidden · s sort · p preview"
          elide: Text.ElideRight
          color: root.status !== "" ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        Rectangle {
          id: promptBar
          Layout.fillWidth: true
          Layout.preferredHeight: promptVisible ? Style.space(30) : 0
          visible: promptVisible
          color: Util.alpha(Commons.Color.background, 0.9)
          radius: Style.space(4)
          border.width: Math.max(1, Style.space(1))
          border.color: Commons.Color.accent

          TextInput {
            id: prompt
            anchors.fill: parent
            anchors.leftMargin: Style.space(8)
            verticalAlignment: TextInput.AlignVCenter
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            selectByMouse: true
            onTextChanged: {
              if (root.inputMode === "filter") {
                root.query = text
                root.rebuild()
              }
            }
            onAccepted: root.submitInput()
            Keys.onEscapePressed: root.cancelInput()
          }

          Text {
            visible: prompt.text === ""
            anchors.left: parent.left
            anchors.leftMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            text: root.inputMode === "rename" ? "new name, enter to rename"
              : root.inputMode === "mkdir" ? "folder name, enter to create"
              : root.inputMode === "content" ? "search content with rg"
              : root.inputMode === "confirm" ? "overwrite? type y or n"
              : "filter by name"
            color: Util.alpha(Commons.Color.popups.text, 0.4)
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
        }
      }

      // open-with chooser
      Column {
        visible: root.inputMode === "openwith" && root.openWith.length > 0
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Style.space(14)
        width: Math.min(Style.space(260), parent.width - Style.space(28))
        spacing: Style.space(2)
        Repeater {
          model: root.openWith
          Rectangle {
            required property var modelData
            required property int index
            width: parent.width
            height: Style.space(26)
            radius: Style.space(4)
            color: index === root.openWithCursor ? Util.alpha(Commons.Color.accent, 0.3) : Util.alpha(Commons.Color.background, 0.95)
            Text {
              anchors.fill: parent
              anchors.leftMargin: Style.space(8)
              verticalAlignment: Text.AlignVCenter
              text: modelData.name
              elide: Text.ElideRight
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
            MouseArea {
              anchors.fill: parent
              onClicked: { root.openWithCursor = index; root.launchOpenWith() }
            }
          }
        }
      }
    }
  }

  ShellIpc {
    target: "wbrisenold.omaexplorer"
    function state(): string { return root.state() }
    function show(payloadJson: string): string {
      root.open(payloadJson)
      return "ok"
    }
    function close(): string {
      root.close()
      return "ok"
    }
    function ping(): string { return "ok" }

    // Test seam: drive the panel from the CLI so a change can be checked
    // without the user's keyboard. Remove before the first release.
  }
}
