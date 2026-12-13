import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "model/Browse.js" as Browse

// Vantage Explorer: a floating file explorer panel for the Omarchy shell.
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
  // Recent is a view, not a folder: the list holds full paths from the
  // recently-used file and from what changed under the home folder.
  property bool recentMode: false
  property var recentRows: []
  readonly property string pluginDir: Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "").replace(/\/$/, "")

  // none | filter | content | rename | mkdir | confirm | openwith | agents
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
  property var agents: []
  property string agentDefault: "codex"

  readonly property string currentPath: (tabIndex >= 0 && tabIndex < tabs.length) ? tabs[tabIndex].path : home
  readonly property var current: (cursor >= 0 && cursor < listRows.length) ? listRows[cursor] : null
  readonly property int panelWidth: Style.space(560)
  readonly property int panelHeight: Style.space(560)
  readonly property int rowHeight: Style.space(30)

  // The tab strip shrinks its tabs before it scrolls. Two fixed buttons sit at
  // its right end, so neither the plus nor the terminal button can slide out.
  readonly property int pinnedTabButtons: 2
  function tabWidthFor(count) {
    if (count <= 0) return Style.space(98)
    var room = Math.max(Style.space(80), tabStrip.width - Style.space(24) * pinnedTabButtons - Style.space(10))
    var w = Math.floor((room - count * Style.space(2)) / count)
    return Math.max(Style.space(72), Math.min(Style.space(160), w))
  }
  readonly property int placeHeight: Style.space(24)
  readonly property bool promptVisible: (terminalMode && !kwiReady) || (inputMode !== "none" && inputMode !== "openwith" && inputMode !== "path")

  // ---- state -------------------------------------------------------------

  function setTab(path) {
    var next = tabs.slice()
    next[tabIndex] = { path: path, title: Browse.base(path), cursor: 0, query: "", hist: hist, hat: histAt }
    tabs = next
  }

  // ---- history -----------------------------------------------------------
  // A walk through folders keeps a trail: up and down the tree from the
  // keyboard (Backspace, places, a typed path) are all steps on it.

  property var hist: []
  property int histAt: -1

  function go(path) {
    if (!path) return
    if (path === currentPath && histAt >= 0) { refresh(); return }
    var h = hist.slice(0, histAt + 1)
    if (h.length === 0 || h[h.length - 1] !== path) h.push(path)
    hist = h
    histAt = h.length - 1
    loadFolder(path)
  }

  function loadFolder(path) {
    clearPicks()
    termIndex = -1
    recentMode = false
    cursor = 0
    query = ""
    setTab(path)
    saveSession()
    refresh()
  }

  function back() {
    if (terminalMode || histAt <= 0) return false
    histAt = histAt - 1
    loadFolder(hist[histAt])
    return true
  }

  function forward() {
    if (terminalMode || histAt >= hist.length - 1) return false
    histAt = histAt + 1
    loadFolder(hist[histAt])
    return true
  }

  // A row may carry its own full path (Recent), or a name inside the folder
  // on screen. Every action reads the path through here.
  function rowPath(entry) {
    if (!entry) return ""
    return entry.fullPath ? entry.fullPath : Browse.join(currentPath, entry.name)
  }

  // A tab keeps its listing, so a switch paints the old rows at once and the
  // fresh find swaps them in a moment later.
  function saveTabState() {
    if (tabIndex < 0 || tabIndex >= tabs.length) return
    var next = tabs.slice()
    var tab = tabs[tabIndex]
    var cache = entries.length <= 20000
    next[tabIndex] = {
      path: tab.path,
      title: tab.title,
      cursor: cursor,
      query: query,
      entries: cache ? entries : null,
      rows: cache ? listRows : null,
      raw: lastListing,
      hist: hist,
      hat: histAt
    }
    tabs = next
  }

  // Every tab has the same width, so the offset is arithmetic: no row lookup
  // and no dependence on the delegates existing yet.
  function revealTab() {
    if (!tabFlick || tabFlick.width <= 0) return
    var count = tabs.length + termSessions.length
    if (count <= 0) return
    var w = tabWidthFor(count)
    var i = termIndex >= 0 ? tabs.length + termIndex : tabIndex
    if (i < 0) return
    var x = i * (w + Style.space(2))
    if (x < tabFlick.contentX) tabFlick.contentX = x
    else if (x + w > tabFlick.contentX + tabFlick.width) tabFlick.contentX = x + w - tabFlick.width
    var maxX = Math.max(0, tabFlick.contentWidth - tabFlick.width)
    tabFlick.contentX = Math.max(0, Math.min(maxX, tabFlick.contentX))
  }

  function selectTab(index) {
    if (index < 0 || index >= tabs.length) return
    if (index === tabIndex && !terminalMode) return
    saveTabState()
    clearPicks()
    termIndex = -1
    recentMode = false
    var tab = tabs[index]
    tabIndex = index
    var trail = tab.hist && tab.hist.length > 0 ? tab.hist : [tab.path]
    hist = trail
    histAt = tab.hat === undefined ? trail.length - 1 : Math.max(0, Math.min(trail.length - 1, tab.hat))
    if (tab.entries) {
      setEntries(tab.entries)
      listRows = tab.rows || []
      cursor = Math.min(tab.cursor || 0, Math.max(0, listRows.length - 1))
      query = tab.query || ""
      showPreview()
    } else {
      cursor = tab.cursor || 0
      query = tab.query || ""
    }
    saveSession()
    refresh()
    Qt.callLater(root.revealTab)
  }

  function openTab(path) {
    if (!path) return
    clearPicks()
    hist = [path]
    histAt = 0
    termIndex = -1
    recentMode = false
    saveTabState()
    var next = tabs.slice()
    next.push({ path: path, title: Browse.base(path), cursor: 0, query: "", hist: [path], hat: 0 })
    tabs = next
    tabIndex = next.length - 1
    cursor = 0
    query = ""
    saveSession()
    refresh()
  }

  function closeTabAt(index) {
    if (index < 0 || index >= tabs.length) return
    // The last tab does not leave the panel empty: it goes home.
    if (tabs.length === 1) { closeTab(); return }
    if (index === tabIndex) { closeTab(); return }
    saveTabState()
    var next = tabs.slice()
    next.splice(index, 1)
    tabs = next
    tabIndex = Math.min(tabIndex, next.length - 1)
    saveSession()
  }

  function closeTab() {
    if (tabs.length === 0) return
    if (tabs.length === 1) {
      // Nothing else to show, so the panel returns to home in the same tab.
      if (!home) return
      clearPicks()
      hist = [home]
      histAt = 0
      loadFolder(home)
      return
    }
    recentMode = false
    var next = tabs.slice()
    next.splice(tabIndex, 1)
    tabs = next
    tabIndex = Math.max(0, Math.min(tabIndex, next.length - 1))
    cursor = 0
    query = ""
    saveSession()
    if (next.length > 0) refresh()
  }

  // ---- listing -----------------------------------------------------------

  function refresh() {
    if (recentMode) { loadRecent(); return }
    if (!currentPath) return
    busy = true
    status = ""
    listProc.command = ["find", "-L", currentPath, "-maxdepth", "1", "-mindepth", "1",
      "-printf", "%y\t%s\t%T@\t%f\n"]
    listProc.running = true
    loadFreeSpace()
  }

  function applyListing(text) {
    if (text === lastListing && listRows.length > 0) {
      busy = false
      return
    }
    lastListing = text
    setEntries(Browse.parseFind(text))
    busy = false
    rebuild()
  }

  function setEntries(list) {
    entries = list
    entriesSeq = entriesSeq + 1
  }

  // The sorted list is built once per listing and sort, so typing in the
  // filter only filters. A folder of thousands sorts once, not per keystroke.
  function rebuild() {
    var source = recentMode ? recentRows : entries
    if (sortedSeq !== entriesSeq || sortedMode !== sort) {
      sortedCache = Browse.sorted(source, sort)
      sortedSeq = entriesSeq
      sortedMode = sort
    }
    var rows = Browse.filtered(sortedCache, query, showHidden)
    cappedFrom = rows.length
    listRows = rows.length > displayCap ? rows.slice(0, displayCap) : rows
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
    return current ? rowPath(current) : ""
  }

  // ---- multi-select ------------------------------------------------------
  // Space picks the row under the cursor, Shift widens the range. Copy, cut,
  // trash and drag then use every picked path; with no picks they use the row
  // under the cursor, so single-file use is unchanged.

  property var picked: ({})
  property int pickedCount: 0
  property int pickAnchor: -1

  function isPicked(path) {
    return picked[path] === true
  }

  function pickCount(map) {
    var n = 0
    for (var k in map) n++
    return n
  }

  // Picked rows in list order, so a paste and a drag keep the screen order.
  function pickList() {
    var out = []
    for (var i = 0; i < listRows.length; i++) {
      var p = rowPath(listRows[i])
      if (picked[p] === true) out.push(p)
    }
    return out
  }

  function actionPaths() {
    var many = pickList()
    if (many.length > 0) return many
    var one = selectedPath()
    return one ? [one] : []
  }

  function clearPicks() {
    picked = ({})
    pickedCount = 0
    pickAnchor = -1
  }

  function togglePick() {
    if (terminalMode) return
    var p = selectedPath()
    if (!p) return
    var next = {}
    for (var k in picked) next[k] = true
    if (next[p] === true) delete next[p]
    else next[p] = true
    picked = next
    pickedCount = pickCount(next)
    pickAnchor = cursor
    status = pickedCount > 0 ? pickedCount + (pickedCount === 1 ? " picked" : " picked") : ""
  }

  function extendPick(to) {
    if (terminalMode || listRows.length === 0) return
    var from = pickAnchor >= 0 ? pickAnchor : cursor
    var a = Math.min(from, to)
    var b = Math.max(from, to)
    var next = {}
    for (var k in picked) next[k] = true
    for (var i = a; i <= b; i++) next[rowPath(listRows[i])] = true
    picked = next
    pickedCount = pickCount(next)
    cursor = to
    list.positionViewAtIndex(cursor, ListView.Contain)
    showPreview()
    status = pickedCount + " picked"
  }

  function activate() {
    var entry = current
    if (!entry) return
    var path = rowPath(entry)
    if (entry.isDir) go(path)
    else openFile(path)
  }

  // ---- drag and drop -----------------------------------------------------

  // Drag a row onto a folder or a place and the file moves there. This works
  // inside the panel only: a layer-shell surface cannot hand a file to another
  // application on Wayland.
  property bool dragging: false
  property var dragPaths: []
  property string dragPath: ""
  property string dragName: ""
  property real dragX: 0
  property real dragY: 0
  property int dropRow: -1
  property int dropPlace: -1
  property int dropTab: -1
  property string dropHint: ""
  property string pendingMoveFrom: ""
  property string pendingMoveTo: ""
  property string pendingMoveLabel: ""

  function startDrag(index) {
    var row = listRows[index]
    if (!row) return
    var paths = picked[rowPath(row)] === true ? pickList() : []
    if (paths.length === 0) paths = [rowPath(row)]
    dragging = true
    dropTab = -1
    dragPaths = paths
    dragPath = paths[0]
    dragName = paths.length > 1 ? paths.length + " items" : row.name
    dropRow = -1
    dropPlace = -1
    dropHint = ""
  }

  // Which folder or place sits under a point in the panel. Rows and places
  // have a fixed height, so the index is arithmetic: no hit test per row.
  function targetAt(x, y) {
    // A tab stands for the folder it shows, so a drop on a tab moves there.
    var s = tabFlick.mapFromItem(card, x, y)
    if (s.x >= 0 && s.y >= 0 && s.x < tabFlick.width && s.y < tabFlick.height) {
      var count = tabs.length + termSessions.length
      var step = tabWidthFor(count) + Style.space(2)
      var ti = Math.floor((s.x + tabFlick.contentX) / step)
      if (ti >= 0 && ti < count) {
        var dir = ti < tabs.length
          ? tabs[ti].path
          : (termSessions[ti - tabs.length] ? termSessions[ti - tabs.length].dir : "")
        return { place: -1, row: -1, tab: ti, path: dir }
      }
    }
    var p = placeList.mapFromItem(card, x, y)
    if (p.x >= 0 && p.y >= 0 && p.x < placeList.width && p.y < placeList.height) {
      var pi = Math.floor((p.y + placeList.contentY) / placeHeight)
      if (pi >= 0 && pi < places.length && places[pi].isDir !== false && places[pi].recent !== true && places[pi].path !== currentPath) {
        return { place: pi, row: -1, tab: -1, path: places[pi].path }
      }
      if (pi >= 0 && pi < places.length) return { place: pi, row: -1, tab: -1, path: "" }
    }
    var q = list.mapFromItem(card, x, y)
    if (q.x >= 0 && q.y >= 0 && q.x < list.width && q.y < list.height) {
      var ri = Math.floor((q.y + list.contentY) / rowHeight)
      if (ri >= 0 && ri < listRows.length) {
        if (listRows[ri].isDir) return { place: -1, row: ri, tab: -1, path: rowPath(listRows[ri]) }
        return { place: -1, row: ri, tab: -1, path: "" }
      }
    }
    return null
  }

  function updateDrag(x, y) {
    dragX = x
    dragY = y
    var t = targetAt(x, y)
    dropRow = t ? (t.row === undefined ? -1 : t.row) : -1
    dropPlace = t ? (t.place === undefined ? -1 : t.place) : -1
    dropTab = t && t.tab !== undefined ? t.tab : -1
    if (!t) dropHint = ""
    else if (t.path === "") dropHint = "Not a folder"
    else if (t.path === currentPath || t.path === Browse.parent(dragPath)) dropHint = "Already here"
    else if (dragPath === t.path || dragPath.indexOf(t.path + "/") === 0) dropHint = "Cannot move into itself"
    else if (t.tab !== undefined && t.tab >= 0) dropHint = "Move into tab " + Browse.base(t.path)
    else dropHint = "Move into " + Browse.base(t.path)
  }

  function finishDrag() {
    var t = targetAt(dragX, dragY)
    var src = dragPath
    var name = dragName
    var paths = dragPaths
    cancelDrag()
    if (!t || !src || t.path === "") { status = "Drop cancelled"; return }
    if (t.path === currentPath || t.path === Browse.parent(src)) { status = name + " is already here"; return }
    if (src === t.path || src.indexOf(t.path + "/") === 0) { status = "Cannot move a folder into itself"; return }
    // A drop on a tab shows that tab, so the moved file is in view.
    if (t.tab !== undefined && t.tab >= 0) {
      if (t.tab < tabs.length) selectTab(t.tab)
      else termIndex = t.tab - tabs.length
    }
    if (paths.length > 1) { moveMany(t.path, paths); return }
    moveTo(t.path, src)
  }

  // A multi-file drop checks every target name before the first move, so a
  // clash leaves the whole drop alone instead of half of it done.
  function moveMany(dir, paths) {
    var check = ["sh", "-c", "for p in \"$@\"; do [ -e \"$1/$(basename \"$p\")\" ] && exit 1; done; exit 0", "sh", dir]
    for (var i = 0; i < paths.length; i++) check.push(paths[i])
    moveCheckPaths = paths
    moveCheckDir = dir
    existsProc.command = check
    existsProc.running = true
  }

  property var moveCheckPaths: []
  property string moveCheckDir: ""

  function applyMoveMany(code) {
    var paths = moveCheckPaths
    var dir = moveCheckDir
    moveCheckPaths = []
    moveCheckDir = ""
    if (paths.length === 0) return
    if (code !== 0) { status = "A name already exists there"; return }
    var items = []
    for (var i = 0; i < paths.length; i++) {
      items.push({ cmd: ["mv", "--", paths[i], Browse.join(dir, Browse.base(paths[i]))], label: "Move " + Browse.base(paths[i]) })
    }
    runQueue(items, "Moved")
    journalPush({ kind: "move", pairs: pairs, label: "move " + pairs.length + " items" })
    clearPicks()
  }

  function cancelDrag() {
    dragging = false
    dropTab = -1
    dragPaths = []
    dragPath = ""
    dragName = ""
    dropRow = -1
    dropPlace = -1
    dropHint = ""
  }

  // A move never overwrites: the target is tested first and a clash stops it.
  // The name comes from the source path, not the row: a Recent row carries a
  // relative path, and joining that onto the target would nest it wrongly.
  function moveTo(dir, src) {
    var name = Browse.base(src)
    pendingMoveFrom = src
    pendingMoveTo = Browse.join(dir, name)
    pendingMoveLabel = name + " to " + Browse.base(dir)
    existsProc.command = ["sh", "-c", "test -e \"$1\" || test -L \"$1\"", "sh", pendingMoveTo]
    existsProc.running = true
  }

  function applyMoveCheck(code) {
    var from = pendingMoveFrom
    var to = pendingMoveTo
    var label = pendingMoveLabel
    pendingMoveFrom = ""
    pendingMoveTo = ""
    pendingMoveLabel = ""
    if (code === 0) { status = Browse.base(to) + " already exists there"; return }
    runQueue([{ cmd: ["mv", "--", from, to], label: label }], "Moved")
    journalPush({ kind: "move", pairs: [[from, to]], label: "move " + Browse.base(from) })
  }

  // ---- preview -----------------------------------------------------------

  function stopPreview() {
    thumbProc.running = false
    textProc.running = false
    mimeProc.running = false
  }

  // Moving the cursor used to start a process per row, which cost more than
  // the drawing. The preview waits for the cursor to settle, then reads once.
  function showPreview() {
    stopPreview()
    preview.imageSource = ""
    preview.text = ""
    preview.thumbPath = ""
    previewQueued = ""
    var entry = current
    if (!entry || !previewOn) return
    if (entry.isDir) {
      preview.kind = "folder"
      return
    }
    previewQueued = rowPath(entry)
    previewTimer.restart()
  }

  function applyPreview() {
    var entry = current
    if (!entry || !previewOn) return
    var path = rowPath(entry)
    if (path !== previewQueued) return
    preview.kind = Browse.kindOf(entry.name)
    if (preview.kind === "image") {
      preview.imageSource = "file://" + encodeURI(path)
    } else if (preview.kind === "video") {
      thumbProc.thumbFile = "/tmp/vantageexplorer-thumb.png"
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

  function startPathEdit() {
    if (terminalMode) return
    inputMode = "path"
    pathText.text = currentPath
    pathText.forceActiveFocus()
    pathText.selectAll()
  }

  function resolvePath(text) {
    var p = text.trim()
    if (p === "~") return home
    if (p.indexOf("~/") === 0) return Browse.join(home, p.substring(2))
    if (p.charAt(0) !== "/") return Browse.join(currentPath, p)
    return p
  }

  // The folder is tested before the list is torn down, so a typo leaves the
  // panel where it was and says why.
  function submitPath() {
    var raw = pathText.text.trim()
    var p = resolvePath(raw)
    endInput()
    if (raw === "") return
    pendingFolder = p
    pathCheckProc.command = ["sh", "-c", "test -d \"$1\"", "sh", p]
    pathCheckProc.running = true
  }

  property string pendingFolder: ""

  function applyPathCheck(code) {
    var p = pendingFolder
    pendingFolder = ""
    if (code !== 0) { status = "No such folder: " + p; return }
    go(p)
  }

  function endInput() {
    inputMode = "none"
    inputText = ""
    pathText.text = Qt.binding(function() { return root.currentPath })
    card.forceActiveFocus()
  }

  function submitInput() {
    // Agent mode wins over terminal mode: an agent is a full-screen program and
    // needs its own window, so its name never goes down the line-based shell.
    if (inputMode === "agents") { launchAgent(prompt.text); return }
    if (terminalMode) {
      var cmd = prompt.text
      prompt.text = ""
      termRun(cmd)
      prompt.forceActiveFocus()
      return
    }
    var value = prompt.text.trim()
    if (inputMode === "filter") { query = value; rebuild(); endInput(); return }
    if (inputMode === "content") { startContentSearch(value); return }
    if (inputMode === "deep") { startDeepSearch(value); return }
    if (inputMode === "mkdir") { makeFolder(value); return }
    if (inputMode === "rename") { renameTo(value); return }
    if (inputMode === "confirm") { resolveConfirm(value.toLowerCase() === "y" || value.toLowerCase() === "yes"); return }
    endInput()
  }

  function cancelInput() {
    if (terminalMode) { closeTerminalTab(); return }
    if (inputMode === "confirm") { resolveConfirm(false); return }
    if (inputMode === "filter") { query = ""; rebuild() }
    endInput()
  }

  // ---- file actions ------------------------------------------------------

  function makeFolder(name) {
    if (recentMode) { status = "Recent is a view; open a folder first"; endInput(); return }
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
    if (name === Browse.base(rowPath(entry))) { endInput(); return }
    for (var i = 0; !recentMode && i < entries.length; i++) {
      if (entries[i].name === name) { status = "already exists: " + name; endInput(); return }
    }
    var from = rowPath(entry)
    var to = Browse.join(Browse.parent(from), name)
    runQueue([{ cmd: ["mv", "--", from, to], label: "Rename" }], "Renamed to " + name)
    journalPush({ kind: "move", pairs: [[from, to]], label: "rename " + name })
    endInput()
  }

  function copyToClipboard(cut) {
    var paths = actionPaths()
    if (paths.length === 0) return
    pasteItems = paths
    pasteCut = cut
    status = (cut ? "Cut " : "Copied ") + paths.length + (paths.length === 1 ? " item" : " items")
    if (cut) clearPicks()
  }

  function paste() {
    if (recentMode) { status = "Recent is a view; open a folder first"; return }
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
    var made = []
    var moved = []
    var overwrite = pendingTargets.length > 0
    for (var i = 0; i < pasteItems.length; i++) {
      var src = pasteItems[i]
      var dst = overwrite ? pendingTargets[i] : Browse.join(currentPath, Browse.base(src))
      var cp = overwrite ? ["cp", "-a", "-f", "--", src, dst] : ["cp", "-a", "--", src, dst]
      items.push({ cmd: cp, label: (pasteCut ? "Move " : "Copy ") + Browse.base(src) })
      if (pasteCut) moved.push([src, dst])
      else made.push(dst)
      if (pasteCut) {
        // Move is copy first, then remove the source only after the copy exits 0.
        items.push({ cmd: ["rm", "-rf", "--", src], label: "Remove " + Browse.base(src) })
      }
    }
    pendingTargets = []
    if (pasteCut) journalPush({ kind: "move", pairs: moved, label: "cut " + moved.length + (moved.length === 1 ? " item" : " items") })
    else if (!overwrite) journalPush({ kind: "remove", paths: made, label: "paste " + made.length + (made.length === 1 ? " item" : " items") })
    runQueue(items, pasteCut ? "Moved" : "Copied")
    if (pasteCut) { pasteItems = []; pasteCut = false }
    endInput()
  }

  function trashSelected() {
    var paths = actionPaths()
    if (paths.length === 0) return
    var items = []
    for (var i = 0; i < paths.length; i++) {
      items.push({ cmd: ["gio", "trash", "--", paths[i]], label: "Trash " + Browse.base(paths[i]) })
    }
    runQueue(items, "Moved to trash")
    journalPush({ kind: "trash", paths: paths, label: "trash " + (paths.length === 1 ? Browse.base(paths[0]) : paths.length + " items") })
    clearPicks()
  }

  // ---- undo --------------------------------------------------------------
  // The panel keeps a small journal of the last file actions while it is
  // loaded. One Ctrl+Z steps back through it, newest first.

  property var journal: []
  property int journalMax: 20
  property string doneText: ""
  property var undoQueue: []
  property var undoEntry: null

  function journalPush(entry) {
    var next = journal.slice()
    next.push(entry)
    if (next.length > journalMax) next = next.slice(next.length - journalMax)
    journal = next
  }

  function journalHint() {
    if (journal.length === 0) return ""
    return "^z undo " + journal[journal.length - 1].label
  }

  function undoLast() {
    if (terminalMode || inputMode !== "none") return
    if (journal.length === 0) { status = "Nothing to undo"; return }
    var e = journal[journal.length - 1]
    var items = []
    var checks = []
    if (e.kind === "trash") {
      for (var i = 0; i < e.paths.length; i++) {
        items.push({ cmd: ["python3", pluginDir + "/model/trash.py", "restore", e.paths[i]], label: "Restore " + Browse.base(e.paths[i]) })
      }
    } else if (e.kind === "move") {
      for (var j = 0; j < e.pairs.length; j++) {
        items.push({ cmd: ["mv", "--", e.pairs[j][1], e.pairs[j][0]], label: "Move back " + Browse.base(e.pairs[j][0]) })
        checks.push(e.pairs[j][0])
      }
    } else if (e.kind === "remove") {
      for (var k = 0; k < e.paths.length; k++) {
        items.push({ cmd: ["rm", "-rf", "--", e.paths[k]], label: "Remove " + Browse.base(e.paths[k]) })
      }
    }
    if (items.length === 0) { status = "Nothing to undo"; return }
    undoEntry = e
    undoQueue = items
    if (checks.length === 0) { startUndo(); return }
    undoCheckProc.command = ["sh", "-c", "for p in \"$@\"; do [ -e \"$p\" ] && exit 1; done; exit 0", "sh"].concat(checks)
    undoCheckProc.running = true
  }

  function applyUndoCheck(code) {
    if (code !== 0) {
      undoEntry = null
      undoQueue = []
      status = "Undo stopped: a name is back already"
      return
    }
    startUndo()
  }

  function startUndo() {
    var e = undoEntry
    var items = undoQueue
    undoEntry = null
    undoQueue = []
    if (!e) return
    doneText = "Undid " + e.label
    journal = journal.slice(0, journal.length - 1)
    runQueue(items, "Undo")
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
      var done = doneText !== "" ? doneText : queueLabel + " done"
      doneText = ""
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

  // The path of what is selected, or of the pinned place under the cursor.
  function copyPath() {
    var path = focusArea === "places"
      ? (places[placeCursor] ? places[placeCursor].path : "")
      : selectedPath()
    if (!path) { status = "Nothing to copy"; return }
    copyProc.command = ["wl-copy", "--", path]
    copyProc.running = true
    status = "Copied path: " + path
  }

  // Omarchy's launcher takes the folder as an argument, so the terminal opens
  // here and not in the home folder.
  function openTerminal() {
    var dir = currentPath
    if (!dir) return
    launcher.command = ["omarchy-launch-terminal", "--dir=" + dir]
    launcher.startDetached()
    status = "Terminal opened in " + dir
  }

  // ---- terminal sessions -------------------------------------------------
  // One shell per terminal tab. Opening the terminal in a folder adds a tab
  // with its own session, so each tab keeps its own folder and its own history.

  function quotePath(p) {
    return "'" + String(p).replace(/'/g, "'\\''") + "'"
  }

  function activeSession() {
    return termIndex >= 0 && termIndex < termSessions.length ? termSessions[termIndex] : null
  }

  function sessionIndexById(id) {
    for (var i = 0; i < termSessions.length; i++) {
      if (termSessions[i].id === id) return i
    }
    return -1
  }

  function updateSessionById(id, changes) {
    var i = sessionIndexById(id)
    if (i < 0) return
    var next = termSessions.slice()
    var item = next[i]
    for (var k in changes) item[k] = changes[k]
    termSessions = next
  }

  function termClean(s) {
    s = s.replace(/\u001b\][^\u0007]*\u0007/g, "")
    s = s.replace(/\u001b\[[0-9;?]*[ -\/]*[@-~]/g, "")
    s = s.replace(/\u001b[()][A-Za-z0-9]/g, "")
    s = s.replace(/\u001b[=>]/g, "")
    s = s.replace(/\r\n/g, "\n").replace(/\r/g, "")
    s = s.replace(/[^\n]\u0008/g, "")
    s = s.replace(/[\u0000-\u0007\u000b-\u001f]/g, "")
    return s
  }

  function termAppendById(id, data) {
    var i = sessionIndexById(id)
    if (i < 0) return
    var text = termClean(String(termSessions[i].text || "") + data)
    if (text.length > 60000) text = text.slice(text.length - 60000)
    updateSessionById(id, { text: text })
  }

  function termWrite(text) {
    var session = activeSession()
    if (!session) return
    var proc = shellProcs[session.id]
    if (proc && proc.running) proc.write(text)
  }

  function termRun(line) {
    var session = activeSession()
    if (!session) return
    if (!line) { termWrite("\n"); return }
    var agent = agentNameInLine(line)
    if (agent) {
      launchAgent(agent, session.dir, true)
      status = agent + " opened in a terminal window"
      return
    }
    updateSessionById(session.id, { history: [line].concat(session.history || []).slice(0, 50), historyIndex: -1 })
    termWrite(line + "\n")
  }

  function termHistoryStep(delta) {
    var session = activeSession()
    if (!session) return
    var history = session.history || []
    if (history.length === 0) return
    var current = session.historyIndex === undefined ? -1 : session.historyIndex
    var i = Math.max(-1, Math.min(history.length - 1, current + delta))
    updateSessionById(session.id, { historyIndex: i })
    prompt.text = i < 0 ? "" : history[i]
  }

  function termInterrupt() {
    termWrite("\u0003")
    status = "Interrupt sent"
  }

  function termStartedById(id) {
    updateSessionById(id, { ready: true })
    var i = sessionIndexById(id)
    if (i < 0) return
    var session = termSessions[i]
    var proc = shellProcs[id]
    if (proc && proc.running && session.dir) proc.write("cd " + quotePath(session.dir) + "\n")
  }

  function termExitedById(id, code) {
    updateSessionById(id, { ready: false })
    termAppendById(id, "\n[shell exited with " + code + "]\n")
    shellProcs[id] = null
  }

  function startShell(id) {
    var i = sessionIndexById(id)
    if (i < 0) return
    if (kwiReady) {
      kwiLoader.item.start(id, termSessions[i].dir, shellBinary)
      kwiLoader.item.show(id)
      return
    }
    startTextShell(id)
  }

  function startTextShell(id) {
    var proc = shellComp.createObject(termHost, { sessionId: id })
    if (!proc) return
    shellProcs[id] = proc
    // TERM lets vim start in the text view too; `script` gives it a pty.
    proc.command = ["script", "-qfc", "TERM=xterm-256color exec " + shellBinary + " -i", "/dev/null"]
    proc.stdinEnabled = true
    proc.running = true
  }

  function kwiStatus(status) {
    if (status === Loader.Error) { kwiFailed = true; return }
    if (status !== Loader.Ready) return
    kwiFailed = false
    showTermSession()
  }

  // Point the visible terminal at the tab that is on screen.
  function showTermSession() {
    var session = activeSession()
    if (!session || !kwiReady) return
    kwiLoader.item.show(session.id)
  }

  // Keys go to the real terminal when it is up, else to the command line.
  function focusTermInput() {
    var session = activeSession()
    if (session && kwiReady) { kwiLoader.item.show(session.id); return }
    prompt.forceActiveFocus()
  }

  function openTerminalTab() {
    clearPicks()
    var dir = currentPath || home
    if (!dir) return
    // One tab per folder: a second press selects the tab that is already there.
    for (var i = 0; i < termSessions.length; i++) {
      if (termSessions[i].dir === dir) {
        termIndex = i
        Qt.callLater(root.revealTab)
        focusTermInput()
        return
      }
    }
    termSessionSeq = termSessionSeq + 1
    var id = termSessionSeq
    var next = termSessions.slice()
    next.push({ id: id, dir: dir, title: Browse.base(dir), text: "", ready: false, history: [], historyIndex: -1 })
    termSessions = next
    termIndex = next.length - 1
    startShell(id)
    focusTermInput()
  }

  function closeTerminalTab() {
    closeTerminalAt(termIndex)
  }

  function closeTerminalAt(index) {
    if (index < 0 || index >= termSessions.length) return
    var session = termSessions[index]
    if (kwiReady && kwiLoader.item) kwiLoader.item.stop(session.id)
    var proc = shellProcs[session.id]
    if (proc) {
      proc.running = false
      proc.destroy()
      shellProcs[session.id] = null
    }
    var next = termSessions.slice()
    next.splice(index, 1)
    termSessions = next
    if (next.length === 0) termIndex = -1
    else if (index < termIndex) termIndex = termIndex - 1
    else if (index === termIndex) termIndex = Math.min(index, next.length - 1)
    if (termIndex < 0) {
      inputText = ""
      prompt.text = ""
      card.forceActiveFocus()
    }
  }

  // ---- free space --------------------------------------------------------

  function loadFreeSpace() {
    if (recentMode || !currentPath) { freeSpace = ""; return }
    spaceProc.command = ["df", "-h", "--output=avail", currentPath]
    spaceProc.running = true
  }

  function applyFreeSpace(text) {
    // A df that started before Recent was opened can land after it.
    if (recentMode) { freeSpace = ""; return }
    var lines = text.split("\n")
    freeSpace = lines.length > 1 && lines[1].trim() !== "" ? lines[1].trim() : ""
  }

  // ---- deep name search --------------------------------------------------

  function startDeepSearch(value) {
    if (!value) { endInput(); return }
    deepQuery = value
    busy = true
    deepProc.command = ["find", "-L", currentPath, "-maxdepth", "4", "-mindepth", "1",
      "-iname", "*" + value + "*", "-printf", "%T@\t%s\t%y\t%p\n"]
    deepProc.running = true
    status = "Finding names with " + value + "…"
    endInput()
  }

  function applyDeepSearch(text) {
    var rows = []
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
      if (!lines[i]) continue
      var parts = lines[i].split("\t")
      if (parts.length < 4) continue
      var full = parts.slice(3).join("\t")
      var shown = full.indexOf(currentPath + "/") === 0 ? full.substring(currentPath.length + 1) : full
      rows.push({
        name: shown,
        fullPath: full,
        size: parseInt(parts[1], 10) || 0,
        mtime: parseFloat(parts[0]) || 0,
        isDir: parts[2] === "d",
        hidden: false
      })
    }
    setEntries(rows)
    listRows = rows
    busy = false
    cursor = 0
    list.positionViewAtIndex(0, ListView.Contain)
    showPreview()
    status = rows.length + (rows.length === 1 ? " name match for “" : " name matches for “") + deepQuery + "”"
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

  // ---- agents ------------------------------------------------------------
  // Agent CLIs are full-screen programs, so they start in a real terminal
  // window in this folder, not in the line-based tab inside the panel.

  function openAgents() {
    if (!currentPath) return
    agentsProc.command = ["bash", "-lc", "export PATH=\"$HOME/.local/bin:$HOME/.opencode/bin:$HOME/.local/share/omarchy/agent-accounts/bin:$PATH\"; for a in claude codex freebuff opencode aider gemini cursor-agent; do p=$(command -v \"$a\") && printf '%s\t%s\n' \"$a\" \"$p\"; done"]
    agentsProc.running = true
    startInput("agents", agentDefault)
  }

  function applyAgents(text) {
    agents = []
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
      if (lines[i] === "") continue
      var parts = lines[i].split("\t")
      if (parts.length < 2) continue
      agents.push({ name: parts[0], path: parts[1] })
    }
    if (agents.length === 0) { status = "No agent command on PATH"; return }
    if (inputMode === "agents" && prompt.text === agentDefault) {
      agentDefault = agents[0].name
      prompt.text = agentDefault
      prompt.cursorPosition = prompt.text.length
    }
  }

  // The panel's own terminal is line based, so an agent typed there is handed
  // to a real terminal window instead of failing to draw.
  function agentNameInLine(line) {
    var first = (line || "").trim().split(/\s+/)[0]
    var known = ["claude", "codex", "freebuff", "opencode", "aider", "gemini", "cursor-agent"]
    return known.indexOf(first) >= 0 ? first : ""
  }

  function agentArgv(name, dir) {
    var cmd = (name || "").trim()
    if (cmd === "") cmd = agentDefault
    if (cmd === "") return []
    for (var i = 0; i < agents.length; i++) {
      if (agents[i].name === cmd) { cmd = agents[i].path; break }
    }
    return ["omarchy-launch-terminal", "--dir=" + (dir || currentPath), cmd]
  }

  function launchAgent(name, dir, keepInput) {
    var argv = agentArgv(name, dir)
    if (argv.length === 0) { status = "Name an agent, for example codex"; return }
    launcher.command = argv
    launcher.startDetached()
    status = Browse.base(argv[argv.length - 1]) + " started in " + (dir || currentPath)
    if (!keepInput) endInput()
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
  property string deepQuery: ""
  property string freeSpace: ""

  // The terminal is a tab inside the panel: one shell session in a pty.
  property int termIndex: -1
  property int termSessionSeq: 0
  property var termSessions: []
  property var shellProcs: ({})
  readonly property bool terminalMode: termIndex >= 0
  property string shellBinary: Quickshell.env("SHELL") || "/bin/bash"
  // The real terminal (KDE Kwi). `kwiReady` means its file loaded, so the tab
  // draws it. If the module is missing, `kwiFailed` is set and the tab keeps
  // the plain text view, with the same shell behind it.
  property bool kwiFailed: false
  readonly property bool kwiReady: !kwiFailed && kwiLoader.status === Loader.Ready && kwiLoader.item !== null

  onTermIndexChanged: root.showTermSession()

  function applyContentSearch(text) {
    var found = []
    var lines = text.split("\n")
    for (var i = 0; i < lines.length && found.length < 200; i++) {
      if (!lines[i]) continue
      var path = lines[i]
      if (path.indexOf(currentPath) === 0) path = path.substring(currentPath.length + 1)
      found.push({ name: path, size: 0, mtime: 0, isDir: false, hidden: false })
    }
    setEntries(found)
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
    mountPlaces = list
    refreshPlaces()
  }

  property var basePlaces: []

  // ---- pins --------------------------------------------------------------

  // Pinned files and folders lead the Places list. They live in a JSON file
  // of their own, so they survive a shell restart and a plugin update.
  property var pins: []
  property var mountPlaces: []
  // A small scratchpad: text kept on disk so it survives a restart.
  property bool notesOpen: false
  property string notesText: ""
  property string notesFile: ""
  property string notesNote: ""

  function loadNotes() {
    notesLoad.command = ["cat", notesFile]
    notesLoad.running = true
  }

  function applyNotes(text) {
    notesText = text
    notesEdit.text = text
  }

  function saveNotes() {
    if (!notesFile) return
    var dir = notesFile.substring(0, notesFile.lastIndexOf("/"))
    notesSave.command = ["sh", "-c", "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$3\"", "sh", dir, notesText, notesFile]
    notesSave.running = true
  }

  function openNotes() {
    notesOpen = true
    notesEdit.text = notesText
    notesEdit.forceActiveFocus()
  }

  function closeNotes() {
    notesOpen = false
    notesSaveTimer.stop()
    saveNotes()
    card.forceActiveFocus()
  }

  function copyNotes() {
    if (notesText === "") { notesNote = "nothing to copy"; return }
    copyProc.command = ["wl-copy", "--", notesText]
    copyProc.running = true
    notesNote = "copied to clipboard"
    notesNoteTimer.restart()
  }

  property string pinsFile: ""

  // The last folder and tabs, so a shell restart does not send the user back
  // to the home folder.
  property string sessionFile: ""
  property string previewQueued: ""
  property var sortedCache: []
  property int entriesSeq: 0
  property int sortedSeq: -1
  property string sortedMode: ""
  property string lastListing: ""
  property int displayCap: 2000
  property int cappedFrom: 0

  function saveSession() {
    if (!sessionFile || tabs.length === 0) return
    sessionSaveTimer.restart()
  }

  function flushSession() {
    sessionSaveTimer.stop()
    writeSession()
  }

  function writeSession() {
    if (!sessionFile || tabs.length === 0) return
    var paths = []
    for (var i = 0; i < tabs.length; i++) paths.push(tabs[i].path)
    var dir = sessionFile.substring(0, sessionFile.lastIndexOf("/"))
    sessionWrite.command = ["sh", "-c", "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/session.json\"", "sh", dir,
      JSON.stringify({ tabs: paths, index: tabIndex })]
    sessionWrite.running = true
  }

  // A missing, empty or broken file opens home. A folder that was deleted in
  // the meantime falls back to home too, instead of an empty listing.
  function applySession(text) {
    var restored = false
    try {
      var saved = JSON.parse(text || "{}")
      if (saved && saved.tabs && saved.tabs.length) {
        var list = []
        for (var i = 0; i < saved.tabs.length; i++) {
          var path = String(saved.tabs[i] || "")
          if (path) list.push({ path: path, title: Browse.base(path), cursor: 0, query: "" })
        }
        if (list.length > 0) {
          tabs = list
          tabIndex = Math.min(Math.max(0, parseInt(saved.index, 10) || 0), list.length - 1)
          restored = true
        }
      }
    } catch (e) { restored = false }
    if (!restored || pendingPath !== "") {
      openAt(pendingPath || home)
      pendingPath = ""
      if (pendingMode === "recent") enterRecent()
      if (pendingMode === "terminal") openTerminalTab()
      pendingMode = ""
      return
    }
    sessionCheck.command = ["sh", "-c", "test -d \"$1\"", "sh", currentPath]
    sessionCheck.running = true
  }

  function afterSessionCheck(code) {
    if (code !== 0) {
      tabs = []
      tabIndex = 0
    }
    openAt(pendingPath || (tabs.length > 0 ? currentPath : home))
    pendingPath = ""
    if (pendingMode === "recent") enterRecent()
    if (pendingMode === "terminal") openTerminalTab()
    pendingMode = ""
  }

  function pinPlaces() {
    var out = []
    for (var i = 0; i < pins.length; i++) {
      out.push({
        name: Browse.base(pins[i].path),
        path: pins[i].path,
        removable: false,
        pinned: true,
        isDir: pins[i].dir !== false
      })
    }
    return out
  }

  function refreshPlaces() {
    places = pinPlaces()
      .concat([{ name: "Recent", path: "", recent: true, isDir: false }])
      .concat(basePlaces)
      .concat(mountPlaces)
    if (placeCursor >= places.length) placeCursor = Math.max(0, places.length - 1)
  }

  function applyPins(text) {
    if (!text || text.trim() === "") return
    try {
      var list = JSON.parse(text)
      if (!Array.isArray(list)) return
      var out = []
      for (var i = 0; i < list.length; i++) {
        var item = list[i]
        if (!item) continue
        if (typeof item === "string") out.push({ path: item, dir: true })
        else if (item.path) out.push({ path: String(item.path), dir: item.dir !== false })
      }
      pins = out
      refreshPlaces()
    } catch (e) {}
  }

  function savePins() {
    if (!pinsFile) return
    var dir = pinsFile.substring(0, pinsFile.lastIndexOf("/"))
    pinsWrite.command = ["sh", "-c", "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/pins.json\"", "sh", dir, JSON.stringify(pins)]
    pinsWrite.running = true
  }

  function setPinned(path, dir) {
    if (!path) return
    var idx = -1
    for (var i = 0; i < pins.length; i++) if (pins[i].path === path) idx = i
    var next = pins.slice()
    if (idx >= 0) {
      next.splice(idx, 1)
      status = "Unpinned " + Browse.base(path)
    } else {
      next.push({ path: path, dir: dir !== false })
      status = "Pinned " + Browse.base(path)
    }
    pins = next
    savePins()
    refreshPlaces()
  }

  // Ctrl+P pins the selected row, or unpins the pinned entry under the Places
  // cursor. Ctrl+Shift+P pins the folder that is open.
  function togglePin() {
    if (focusArea === "places") {
      var entry = places[placeCursor]
      if (entry && entry.pinned) { setPinned(entry.path, entry.isDir); return }
    }
    var row = current
    if (!row) return
    setPinned(Browse.join(currentPath, row.name), row.isDir)
  }

  // A pinned entry may be a file: open it, do not try to walk into it.
  function openPlace(entry) {
    if (!entry) return
    if (entry.recent) { enterRecent(); return }
    if (entry.isDir === false) openFile(entry.path)
    else go(entry.path)
  }

  // ---- recent ------------------------------------------------------------

  function enterRecent() {
    clearPicks()
    recentMode = true
    freeSpace = ""
    query = ""
    cursor = 0
    refresh()
  }

  function loadRecent() {
    if (!home) return
    busy = true
    status = ""
    recentProc.command = ["python3", pluginDir + "/model/recent.py", home]
    recentProc.running = true
  }

  function applyRecent(text) {
    var rows = []
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
      if (!lines[i]) continue
      var parts = lines[i].split("\t")
      if (parts.length < 4) continue
      var full = parts.slice(3).join("\t")
      var shown = full
      if (home && full.indexOf(home + "/") === 0) shown = full.substring(home.length + 1)
      rows.push({
        name: shown,
        fullPath: full,
        size: parseInt(parts[1], 10) || 0,
        mtime: parseFloat(parts[0]) || 0,
        isDir: parts[2] === "d",
        hidden: false
      })
    }
    recentRows = rows
    entriesSeq = entriesSeq + 1
    listRows = rows
    busy = false
    cursor = 0
    list.positionViewAtIndex(0, ListView.Contain)
    showPreview()
    status = rows.length + (rows.length === 1 ? " recent item" : " recent items")
  }

  // ---- keys --------------------------------------------------------------

  function handleKey(event) {
    if (notesOpen) {
      if (event.key === Qt.Key_Escape) { closeNotes(); event.accepted = true; return }
      if ((event.modifiers & Qt.ControlModifier) !== 0 && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
        copyNotes()
        event.accepted = true
        return
      }
      return
    }
    var key = event.key
    var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
    var shift = (event.modifiers & Qt.ShiftModifier) !== 0
    var alt = (event.modifiers & Qt.AltModifier) !== 0

    if (inputMode === "openwith") {
      if (key === Qt.Key_J || key === Qt.Key_Down) { openWithCursor = Math.min(openWith.length - 1, openWithCursor + 1); event.accepted = true; return }
      if (key === Qt.Key_K || key === Qt.Key_Up) { openWithCursor = Math.max(0, openWithCursor - 1); event.accepted = true; return }
      if (key === Qt.Key_Return || key === Qt.Key_Enter) { launchOpenWith(); event.accepted = true; return }
      if (key === Qt.Key_Escape || key === Qt.Key_Q) { openWith = []; endInput(); event.accepted = true; return }
      return
    }

    if (ctrl && alt && key === Qt.Key_T) { openTerminalTab(); event.accepted = true; return }
    if (ctrl && alt && key === Qt.Key_A) { openAgents(); event.accepted = true; return }
    // With the real terminal up the shell gets its own keys, so Esc still
    // reaches vim. Its shortcuts are on the card below.
    if (terminalMode && !kwiReady) {
      if (key === Qt.Key_Escape) { closeTerminalTab(); event.accepted = true; return }
      if (ctrl && key === Qt.Key_C) { termInterrupt(); event.accepted = true; return }
      if (ctrl && key === Qt.Key_Q) { close(); event.accepted = true; return }
      if (key === Qt.Key_Return || key === Qt.Key_Enter) {
        // A Return that reaches the card belongs to the command line, never to
        // the hidden file row. Opening the row would leave the tab.
        prompt.forceActiveFocus()
        event.accepted = true
        return
      }
    }
    if (!terminalMode && ctrl && alt && key === Qt.Key_N) { openNotes(); event.accepted = true; return }
    if (!terminalMode && ctrl && key === Qt.Key_Z) { undoLast(); event.accepted = true; return }
    if (!terminalMode && ctrl && key === Qt.Key_L) { startPathEdit(); event.accepted = true; return }
    if (!terminalMode && alt && key === Qt.Key_Left) { back(); event.accepted = true; return }
    if (!terminalMode && alt && key === Qt.Key_Right) { forward(); event.accepted = true; return }
    if (!terminalMode && key === Qt.Key_Space) { togglePick(); event.accepted = true; return }
    if (!terminalMode && shift && (key === Qt.Key_Down || key === Qt.Key_J)) {
      if (listRows.length > 0) extendPick(Math.min(listRows.length - 1, cursor + 1))
      event.accepted = true
      return
    }
    if (!terminalMode && shift && (key === Qt.Key_Up || key === Qt.Key_K)) {
      if (listRows.length > 0) extendPick(Math.max(0, cursor - 1))
      event.accepted = true
      return
    }
    if (!terminalMode && key === Qt.Key_Escape && pickedCount > 0) { clearPicks(); status = ""; event.accepted = true; return }
    if (ctrl && shift && key === Qt.Key_F) { startInput("deep", ""); event.accepted = true; return }
    if (ctrl && shift && key === Qt.Key_T) { openTerminal(); event.accepted = true; return }
    if (ctrl && shift && key === Qt.Key_C) { copyPath(); event.accepted = true; return }
    if (ctrl && shift && key === Qt.Key_P) { setPinned(currentPath, true); event.accepted = true; return }
    if (ctrl && key === Qt.Key_P) { togglePin(); event.accepted = true; return }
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
    var mode = ""
    try {
      var payload = JSON.parse(payloadJson || "{}")
      start = payload.path || ""
      mode = payload.mode || ""
    } catch (e) {}
    opened = true
    status = ""
    if (!home) {
      homeProc.running = true
      pendingPath = start
      pendingMode = mode
      return
    }
    openAt(start || (tabs.length > 0 ? currentPath : home))
    if (mode === "recent") enterRecent()
    if (mode === "terminal") openTerminalTab()
  }

  property string pendingPath: ""
  property string pendingMode: ""

  function openAt(path) {
    if (!path) path = home
    if (tabs.length === 0) openTab(path)
    else go(path)
    if (places.length === 0) placesProc.running = true
    card.forceActiveFocus()
  }

  function close() {
    opened = false
    if (notesOpen) closeNotes()
    else if (notesText !== "") saveNotes()
    flushSession()
    openWith = []
    agents = []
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
        root.basePlaces = [{ name: "Home", path: root.home, removable: false, isDir: true }]
        root.refreshPlaces()
        root.pinsFile = root.home + "/.local/share/vantageexplorer/pins.json"
        pinsLoad.command = ["cat", root.pinsFile]
        pinsLoad.running = true
        root.notesFile = root.home + "/.local/share/vantageexplorer/notes.txt"
        root.loadNotes()
        root.sessionFile = root.home + "/.local/share/vantageexplorer/session.json"
        sessionLoad.command = ["cat", root.sessionFile]
        sessionLoad.running = true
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
          fixed.push({ name: parts[0], path: parts[1], removable: parts[0] === "Drive", isDir: true })
        }
        root.basePlaces = fixed
        root.refreshPlaces()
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
    id: copyProc
    command: ["true"]
  }

  Process {
    id: pinsLoad
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: root.applyPins(this.text)
    }
  }

  Process {
    id: pinsWrite
    command: ["true"]
  }

  Timer {
    id: filterTimer
    interval: 80
    repeat: false
    onTriggered: root.rebuild()
  }

  Timer {
    id: previewTimer
    interval: 120
    repeat: false
    onTriggered: root.applyPreview()
  }

  Timer {
    id: sessionSaveTimer
    interval: 500
    repeat: false
    onTriggered: root.writeSession()
  }

  Process {
    id: spaceProc
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: root.applyFreeSpace(this.text)
    }
  }

  Process {
    id: deepProc
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: root.applyDeepSearch(this.text)
    }
  }

  // One Process per terminal tab, made with a component so each session owns
  // its own pty, its own collector and its own exit code.
  Component {
    id: shellComp

    Process {
      property int sessionId: -1
      command: ["true"]
      stdinEnabled: true
      stdout: StdioCollector {
        waitForEnd: false
        property int seen: 0
        onDataChanged: {
          var t = this.text
          if (t.length < seen) seen = 0
          if (t.length > seen) {
            root.termAppendById(sessionId, t.slice(seen))
            seen = t.length
          }
        }
      }
      stderr: StdioCollector {
        waitForEnd: false
        property int seen: 0
        onDataChanged: {
          var t = this.text
          if (t.length < seen) seen = 0
          if (t.length > seen) {
            root.termAppendById(sessionId, t.slice(seen))
            seen = t.length
          }
        }
      }
      onStarted: root.termStartedById(sessionId)
      onExited: function (code) { root.termExitedById(sessionId, code) }
    }
  }

  Item {
    id: termHost
    visible: false
  }

  Process {
    id: sessionLoad
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: root.applySession(this.text)
    }
  }

  Process {
    id: sessionCheck
    command: ["true"]
    onExited: function (code) { root.afterSessionCheck(code) }
  }

  Process {
    id: sessionWrite
    command: ["true"]
  }

  Process {
    id: recentProc
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: root.applyRecent(this.text)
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
    id: agentsProc
    command: ["true"]
    stdout: StdioCollector {
      onStreamFinished: root.applyAgents(this.text)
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

  Process {
    id: undoCheckProc
    command: ["true"]
    onExited: function (code) { root.applyUndoCheck(code) }
  }

  Process {
    id: notesLoad
    command: ["true"]
    stdout: StdioCollector { onStreamFinished: root.applyNotes(this.text) }
  }

  Process { id: notesSave; command: ["true"] }

  Timer { id: notesSaveTimer; interval: 600; repeat: false; onTriggered: root.saveNotes() }
  Timer { id: notesNoteTimer; interval: 1400; repeat: false; onTriggered: root.notesNote = "" }

  Process {
    id: pathCheckProc
    command: ["true"]
    onExited: function (code) { root.applyPathCheck(code) }
  }

  Process {
    id: existsProc
    command: ["true"]
    onExited: function (code) {
      if (root.moveCheckPaths.length > 0) root.applyMoveMany(code)
      else root.applyMoveCheck(code)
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
      right: true
    }
    margins {
      top: Style.space(16)
      right: Style.space(16)
    }
    implicitWidth: root.panelWidth
    implicitHeight: root.panelHeight
    color: "transparent"
    // Float over the tiled layout: reserve no space, so opening the panel
    // never resizes or reflows the windows behind it.
    exclusiveZone: 0
    // OnDemand, never Exclusive: the panel takes the keyboard only after a
    // click, so the windows behind it keep their keys while it is open.
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "omarchy-vantageexplorer"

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

      // The real terminal holds the keyboard, so the way out is a shortcut.
      Shortcut {
        sequence: "Ctrl+Alt+T"
        enabled: root.opened && root.terminalMode && root.kwiReady
        onActivated: root.closeTerminalTab()
      }

      Shortcut {
        sequence: "Ctrl+Q"
        enabled: root.opened && root.terminalMode && root.kwiReady
        onActivated: root.close()
      }

      MouseArea { anchors.fill: parent }

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: Style.space(14)
        spacing: Style.space(8)

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Text {
            text: "\uf07b"
            color: Commons.Color.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.title
          }

          Text {
            text: "Vantage Explorer"
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.title
            font.bold: true
          }

          Item { Layout.fillWidth: true }

          // Two actions that are easier to press than to remember: a terminal
          // here, and the path of what is selected.
          Rectangle {
            Layout.preferredWidth: Style.space(22)
            Layout.preferredHeight: Style.space(22)
            radius: Style.space(6)
            color: termMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.18) : "transparent"

            Text {
              anchors.centerIn: parent
              text: "\uf120"
              color: Util.alpha(Commons.Color.popups.text, 0.7)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            MouseArea {
              id: termMouse
              anchors.fill: parent
              hoverEnabled: true
              onClicked: root.openTerminalTab()
            }
          }

          Rectangle {
            Layout.preferredWidth: Style.space(22)
            Layout.preferredHeight: Style.space(22)
            radius: Style.space(6)
            color: copyMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.18) : "transparent"

            Text {
              anchors.centerIn: parent
              text: "\uf0c5"
              color: Util.alpha(Commons.Color.popups.text, 0.7)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            MouseArea {
              id: copyMouse
              anchors.fill: parent
              hoverEnabled: true
              onClicked: root.copyPath()
            }
          }

          Rectangle {
            Layout.preferredWidth: Style.space(22)
            Layout.preferredHeight: Style.space(22)
            radius: Style.space(6)
            color: notesMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.18) : "transparent"

            Text {
              anchors.centerIn: parent
              text: "\uf249"
              color: root.notesOpen ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.7)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            MouseArea {
              id: notesMouse
              anchors.fill: parent
              hoverEnabled: true
              onClicked: root.notesOpen ? root.closeNotes() : root.openNotes()
            }
          }

          Rectangle {
            visible: !root.terminalMode
            Layout.preferredHeight: Style.space(20)
            Layout.preferredWidth: countLabel.implicitWidth + Style.space(16)
            radius: height / 2
            color: Util.alpha(Commons.Color.accent, 0.14)
            border.width: 1
            border.color: Util.alpha(Commons.Color.accent, 0.3)

            Text {
              id: countLabel
              anchors.centerIn: parent
              text: root.busy
                ? "working…"
                : root.pickedCount > 0
                  ? String(root.pickedCount) + " picked"
                  : String(root.listRows.length) + (root.listRows.length === 1 ? " item" : " items")
              color: Commons.Color.accent
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }
        }

        // A hairline sets the header apart without a second box.
        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 1
          color: Util.alpha(Commons.Color.popups.border, 0.6)
        }

        // The tab strip. Folder tabs and the terminal tab sit on one row, with
        // the terminal as one of them rather than a section of the body.
        RowLayout {
          id: tabStrip
          Layout.fillWidth: true
          Layout.preferredHeight: Style.space(32)
          Layout.topMargin: Style.space(2)
          spacing: Style.space(2)

          Flickable {
            id: tabFlick
            Layout.fillWidth: true
            Layout.preferredHeight: Style.space(32)
            clip: true
            contentWidth: tabRow.width
            contentHeight: tabRow.height
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.HorizontalFlick
            WheelHandler {
              onWheel: function(e) {
                tabFlick.contentX = Math.max(0, Math.min(tabFlick.contentWidth - tabFlick.width, tabFlick.contentX - e.angleDelta.y * 0.6))
              }
            }
            Row {
              id: tabRow
              spacing: Style.space(2)

          Repeater {
            model: root.tabs
            Rectangle {
              required property var modelData
              required property int index
              readonly property bool active: index === root.tabIndex && !root.terminalMode

              width: root.tabWidthFor(root.tabs.length + root.termSessions.length)
              height: Style.space(28)
              radius: Style.space(5)
              color: index === root.dropTab
                ? Util.alpha(Commons.Color.accent, 0.4)
                : active
                  ? Util.alpha(Commons.Color.accent, 0.16)
                  : tabMouse.containsMouse ? Util.alpha(Commons.Color.popups.text, 0.06) : "transparent"

              Rectangle {
                visible: active
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: Style.space(6)
                anchors.rightMargin: Style.space(6)
                height: 2
                radius: 1
                color: Commons.Color.accent
              }

              RowLayout {
                // Above the tab's own MouseArea, or the close glyph never gets
                // the click and the tab just selects itself.
                z: 2
                anchors.fill: parent
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(4)
                spacing: Style.space(6)

                Text {
                  // A narrow tab gives its room to the name and the close button.
                  visible: parent.width > Style.space(96)
                  text: "\uf07b"
                  color: active ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.45)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }

                Text {
                  id: tabText
                  Layout.fillWidth: true
                  text: modelData.title
                  elide: Text.ElideMiddle
                  color: active ? Commons.Color.popups.text : Util.alpha(Commons.Color.popups.text, 0.6)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }

                Text {
                  id: tabCloseGlyph
                  text: "×"
                  color: tabClose.containsMouse ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.4)
                  font.family: Style.font.family
                  font.pixelSize: Math.round(Style.font.caption * 0.8)

                  MouseArea {
                    id: tabClose
                    anchors.fill: parent
                    anchors.margins: -Style.space(4)
                    hoverEnabled: true
                    onClicked: root.closeTabAt(index)
                  }
                }
              }

              MouseArea {
                id: tabMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: function (mouse) {
                  // The × sits at the right edge. A click there closes even if
                  // this area is the one that receives it.
                  if (mouse.x > width - Style.space(26)) root.closeTabAt(index)
                  else root.selectTab(index)
                }
              }
            }
          }

          // One tab per terminal session, each in the folder it was opened in.
          Repeater {
            model: root.termSessions

            Rectangle {
              required property var modelData
              required property int index
              readonly property bool active: index === root.termIndex

              width: root.tabWidthFor(root.tabs.length + root.termSessions.length)
              height: Style.space(28)
              radius: Style.space(5)
              color: root.tabs.length + index === root.dropTab
                ? Util.alpha(Commons.Color.accent, 0.4)
                : active
                  ? Util.alpha(Commons.Color.accent, 0.16)
                  : termTabMouse.containsMouse ? Util.alpha(Commons.Color.popups.text, 0.06) : "transparent"

              Rectangle {
                visible: active
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: Style.space(6)
                anchors.rightMargin: Style.space(6)
                height: 2
                radius: 1
                color: Commons.Color.accent
              }

              RowLayout {
                z: 2
                anchors.fill: parent
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(4)
                spacing: Style.space(6)

                Text {
                  text: "\uf120"
                  color: active ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.45)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }

                Text {
                  id: termTabLabel
                  Layout.fillWidth: true
                  text: modelData.title
                  elide: Text.ElideMiddle
                  color: active ? Commons.Color.popups.text : Util.alpha(Commons.Color.popups.text, 0.6)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }

                Text {
                  text: "×"
                  color: termTabClose.containsMouse ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.4)
                  font.family: Style.font.family
                  font.pixelSize: Math.round(Style.font.caption * 0.9)

                  MouseArea {
                    id: termTabClose
                    anchors.fill: parent
                    anchors.margins: -Style.space(4)
                    hoverEnabled: true
                    onClicked: root.closeTerminalAt(index)
                  }
                }
              }

              MouseArea {
                id: termTabMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: function (mouse) {
                  if (mouse.x > width - Style.space(26)) root.closeTerminalAt(index)
                  else root.termIndex = index
                }
              }
            }
          }


            }
          }

          Rectangle {
            Layout.alignment: Qt.AlignVCenter
            width: Style.space(24)
            height: Style.space(24)
            radius: Style.space(5)
            color: stripTermMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.2) : "transparent"

            Text {
              anchors.centerIn: parent
              text: "\uf120"
              color: root.terminalMode ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.5)
              font.family: Style.font.family
              font.pixelSize: Math.round(Style.font.caption * 0.9)
            }

            MouseArea {
              id: stripTermMouse
              anchors.fill: parent
              hoverEnabled: true
              onClicked: root.openTerminalTab()
            }
          }

          Rectangle {
            Layout.alignment: Qt.AlignVCenter
            width: Style.space(24)
            height: Style.space(24)
            radius: Style.space(5)
            color: plusMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.2) : "transparent"

            Text {
              anchors.centerIn: parent
              text: "\uf067"
              color: Util.alpha(Commons.Color.popups.text, 0.5)
              font.family: Style.font.family
              font.pixelSize: Math.round(Style.font.caption * 0.9)
            }

            MouseArea {
              id: plusMouse
              anchors.fill: parent
              hoverEnabled: true
              onClicked: root.openTab(root.currentPath)
            }
          }
        }

        RowLayout {
          id: bodyRow
          visible: !root.terminalMode
          Layout.fillWidth: true
          Layout.fillHeight: true
          spacing: Style.space(10)

          Rectangle {
            Layout.preferredWidth: Style.space(118)
            Layout.fillHeight: true
            color: Util.alpha(Commons.Color.background, 0.5)
            radius: Style.space(8)
            border.width: 1
            border.color: root.focusArea === "places"
              ? Util.alpha(Commons.Color.accent, 0.6)
              : Util.alpha(Commons.Color.popups.border, 0.5)

            ColumnLayout {
              anchors.fill: parent
              anchors.margins: Style.space(6)
              spacing: Style.space(4)

              Text {
                Layout.leftMargin: Style.space(6)
                text: "PLACES"
                color: Util.alpha(Commons.Color.popups.text, 0.38)
                font.family: Style.font.family
                font.pixelSize: Math.round(Style.font.caption * 0.85)
                font.letterSpacing: 1
              }

              ListView {
                id: placeList
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: root.places
                currentIndex: root.placeCursor
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                  required property var modelData
                  required property int index
                  width: placeList.width
                  height: root.placeHeight
                  radius: Style.space(5)
                  color: index === root.dropPlace
                    ? Util.alpha(Commons.Color.accent, 0.45)
                    : index === root.placeCursor && root.focusArea === "places"
                      ? Util.alpha(Commons.Color.accent, 0.2)
                      : placeMouse.containsMouse ? Util.alpha(Commons.Color.popups.text, 0.07) : "transparent"

                  Rectangle {
                    visible: index === root.placeCursor && root.focusArea === "places"
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 2
                    radius: 1
                    color: Commons.Color.accent
                  }

                  RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Style.space(8)
                    anchors.rightMargin: Style.space(6)
                    spacing: Style.space(6)

                    Text {
                      text: modelData.pinned ? "\uf005" : modelData.recent ? "\uf017" : "\uf07b"
                      color: modelData.pinned ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.55)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }

                    Text {
                      Layout.fillWidth: true
                      text: modelData.name
                      elide: Text.ElideRight
                      color: Util.alpha(Commons.Color.popups.text, 0.85)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }
                  }

                  MouseArea {
                    id: placeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.openPlace(modelData)
                    onDoubleClicked: if (modelData.isDir !== false) root.openTab(modelData.path)
                  }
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
            reuseItems: true
            cacheBuffer: root.rowHeight * 8
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
              required property var modelData
              required property int index
              width: list.width
              height: root.rowHeight
              radius: Style.space(4)
              color: index === root.dropRow
                ? Util.alpha(Commons.Color.accent, 0.4)
                : root.isPicked(root.rowPath(modelData))
                  ? Util.alpha(Commons.Color.accent, 0.28)
                  : index === root.cursor
                    ? Util.alpha(Commons.Color.accent, 0.2)
                    : rowMouse.containsMouse ? Util.alpha(Commons.Color.popups.text, 0.06) : "transparent"
              // Anchored text instead of a layout: a row costs a fraction of
              // the layout pass it used to, which shows while scrolling.
              Text {
                id: rowIcon
                anchors.left: parent.left
                anchors.leftMargin: Style.space(6)
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(16)
                horizontalAlignment: Text.AlignHCenter
                text: modelData.isDir ? "\uf07b" : (Browse.kindOf(modelData.name) === "image" ? "\uf1c5" : "\uf15b")
                color: modelData.isDir ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.7)
                font.family: Style.font.family
                font.pixelSize: Style.font.title
              }

              Text {
                id: rowTime
                visible: list.width > Style.space(460)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(6)
                anchors.verticalCenter: parent.verticalCenter
                text: Browse.time(modelData.mtime)
                color: Util.alpha(Commons.Color.popups.text, 0.45)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Text {
                id: rowSize
                anchors.right: rowTime.visible ? rowTime.left : parent.right
                anchors.rightMargin: Style.space(6)
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.isDir ? "" : Browse.size(modelData.size)
                color: Util.alpha(Commons.Color.popups.text, 0.55)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Text {
                id: rowName
                anchors.left: rowIcon.right
                anchors.leftMargin: Style.space(8)
                anchors.right: rowSize.left
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.name
                elide: Text.ElideMiddle
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                property point pressPos
                // A click selects; a press and a move drags the row onto a
                // folder or a place, which moves the file there.
                onClicked: function(m) {
                  if (m.modifiers & Qt.ShiftModifier) { root.extendPick(index); return }
                  root.cursor = index
                  root.showPreview()
                }
                onDoubleClicked: root.activate()
                onPressed: function(m) {
                  root.cursor = index
                  root.showPreview()
                  pressPos = Qt.point(m.x, m.y)
                }
                onPositionChanged: function(m) {
                  if (!pressed) return
                  if (!root.dragging) {
                    if (Math.abs(m.x - pressPos.x) < 8 && Math.abs(m.y - pressPos.y) < 8) return
                    root.startDrag(index)
                  }
                  var p = mapToItem(card, m.x, m.y)
                  root.updateDrag(p.x, p.y)
                }
                onReleased: if (root.dragging) root.finishDrag()
                onCanceled: if (root.dragging) root.cancelDrag()
              }
            }
          }

          Rectangle {
            visible: root.previewOn
            Layout.preferredWidth: root.previewOn ? Style.space(150) : 0
            Layout.fillHeight: true
            color: Util.alpha(Commons.Color.background, 0.5)
            radius: Style.space(8)
            border.width: 1
            border.color: Util.alpha(Commons.Color.popups.border, 0.5)
            clip: true

            Text {
              id: previewTitle
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: Style.space(8)
              text: root.current ? root.current.name : "Preview"
              elide: Text.ElideMiddle
              color: Util.alpha(Commons.Color.popups.text, 0.85)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: true
            }

            Text {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: previewTitle.bottom
              anchors.leftMargin: Style.space(8)
              anchors.rightMargin: Style.space(8)
              anchors.topMargin: Style.space(2)
              text: root.current
                ? (root.current.isDir ? "folder" : Browse.size(root.current.size) + " · " + Browse.time(root.current.mtime))
                : ""
              elide: Text.ElideRight
              color: Util.alpha(Commons.Color.popups.text, 0.42)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            Item {
              id: preview
              anchors.fill: parent
              anchors.margins: Style.space(8)
              anchors.topMargin: Style.space(46)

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
                    : preview.text
                  color: Util.alpha(Commons.Color.popups.text, 0.85)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.Wrap
                  textFormat: Text.PlainText
                }
              }

              Column {
                visible: preview.kind === "folder"
                anchors.centerIn: parent
                spacing: Style.space(6)
                width: parent.width

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "\uf07b"
                  color: Util.alpha(Commons.Color.accent, 0.7)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.title * 2
                }

                Text {
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  wrapMode: Text.Wrap
                  text: root.current ? root.current.name : "folder"
                  color: Util.alpha(Commons.Color.popups.text, 0.55)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }
            }
          }
        }

        // The terminal body. Its tab makes it active, and then it takes the
        // whole area below the tab strip; the prompt bar is its input line.
        Rectangle {
          id: termPane
          visible: root.terminalMode
          Layout.fillWidth: true
          Layout.fillHeight: true
          color: Util.alpha(Commons.Color.background, 0.55)
          radius: Style.space(8)
          border.width: 1
          border.color: Util.alpha(Commons.Color.popups.border, 0.5)
          clip: true

          ColumnLayout {
            anchors.fill: parent
            anchors.margins: Style.space(10)
            spacing: Style.space(6)

            Flickable {
              id: termFlick
              visible: !root.kwiReady
              Layout.fillWidth: true
              Layout.fillHeight: true
              clip: true
              contentWidth: width
              contentHeight: termArea.paintedHeight
              boundsBehavior: Flickable.StopAtBounds

              TextEdit {
                id: termArea
                width: termFlick.width
                text: root.activeSession() ? root.activeSession().text : ""
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.WrapAnywhere
                textFormat: TextEdit.PlainText
                color: Util.alpha(Commons.Color.popups.text, 0.85)
                selectionColor: Util.alpha(Commons.Color.accent, 0.35)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              onContentHeightChanged: contentY = Math.max(0, contentHeight - height)
            }

            // The real terminal, in its own file: if the Kwi module is missing,
            // only this loader fails and the text view above stays.
            Loader {
              id: kwiLoader
              Layout.fillWidth: true
              Layout.fillHeight: true
              visible: root.kwiReady
              active: true
              asynchronous: false
              source: "KwiTerminal.qml"
              onStatusChanged: root.kwiStatus(status)
            }
          }
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 1
          color: Util.alpha(Commons.Color.popups.border, 0.6)
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(6)

          Text {
            text: "\uf07c"
            color: Util.alpha(Commons.Color.accent, 0.75)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          TextInput {
            id: pathText
            Layout.fillWidth: true
            text: root.currentPath
            readOnly: root.inputMode !== "path"
            clip: true
            selectByMouse: root.inputMode === "path"
            color: root.inputMode === "path" ? Commons.Color.popups.text : Util.alpha(Commons.Color.popups.text, 0.6)
            selectionColor: Util.alpha(Commons.Color.accent, 0.35)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            verticalAlignment: TextInput.AlignVCenter
            onAccepted: root.submitPath()
            Keys.onEscapePressed: root.endInput()

            MouseArea {
              anchors.fill: parent
              enabled: root.inputMode !== "path"
              hoverEnabled: true
              cursorShape: Qt.IBeamCursor
              onClicked: root.startPathEdit()
            }
          }

          Text {
            visible: root.freeSpace !== ""
            text: root.freeSpace + " free"
            color: Util.alpha(Commons.Color.popups.text, 0.45)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        Text {
          Layout.fillWidth: true
          text: root.dragging
            ? (root.dropHint !== "" ? root.dropHint : "drop on a folder or a place")
            : root.status !== "" ? root.status + (root.journalHint() !== "" ? " · " + root.journalHint() : "")
            : root.cappedFrom > root.listRows.length ? "showing " + root.listRows.length + " of " + root.cappedFrom + " · type / to narrow"
            : root.terminalMode && root.kwiReady ? "type in the shell · ^⌥t back to files · ^q close"
            : root.terminalMode ? "enter runs · up/down history · ^c stops · esc back to files"
            : root.journalHint() !== "" ? root.journalHint()
            : "j/k move · space pick · shift+↑↓ · ^l path · ⌥←→ history · del trash · ^⌥a agent"
          elide: Text.ElideRight
          color: root.dragging || root.status !== "" ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        Rectangle {
          id: promptBar
          Layout.fillWidth: true
          Layout.preferredHeight: promptVisible ? Style.space(32) : 0
          visible: promptVisible
          color: Util.alpha(Commons.Color.accent, 0.1)
          radius: Style.space(6)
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
                filterTimer.restart()
              }
            }
            onAccepted: root.submitInput()
            Keys.onEscapePressed: root.cancelInput()
            Keys.onUpPressed: if (root.terminalMode) root.termHistoryStep(1)
            Keys.onDownPressed: if (root.terminalMode) root.termHistoryStep(-1)
            Keys.onPressed: function (event) {
              if (root.terminalMode && (event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C) {
                root.termInterrupt()
                event.accepted = true
              }
            }
          }

          Text {
            visible: prompt.text === ""
            anchors.left: parent.left
            anchors.leftMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            text: root.terminalMode ? "run a command, enter runs it"
              : root.inputMode === "rename" ? "new name, enter to rename"
              : root.inputMode === "mkdir" ? "folder name, enter to create"
              : root.inputMode === "content" ? "search content with rg"
              : root.inputMode === "deep" ? "search names in subfolders"
              : root.inputMode === "confirm" ? "overwrite? type y or n"
              : "filter by name"
            color: Util.alpha(Commons.Color.popups.text, 0.4)
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
        }
      }

      // The file that is being dragged, drawn under the pointer.
      Rectangle {
        visible: root.dragging
        enabled: false
        x: Math.max(Style.space(4), Math.min(card.width - width - Style.space(4), root.dragX + Style.space(14)))
        y: Math.max(Style.space(4), Math.min(card.height - height - Style.space(4), root.dragY + Style.space(14)))
        width: Math.min(Style.space(220), dragChipText.implicitWidth + Style.space(18)) + Style.space(12)
        height: Style.space(26)
        radius: Style.space(4)
        color: Util.alpha(Commons.Color.accent, 0.9)

        Text {
          id: dragChipText
          anchors.left: parent.left
          anchors.leftMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          width: Math.min(implicitWidth, parent.width - Style.space(12))
          text: root.dragName
          elide: Text.ElideMiddle
          color: Commons.Color.background
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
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

  
      // A scratchpad over the panel: text you keep for pasting elsewhere.
      Rectangle {
        id: notesPanel
        visible: root.notesOpen
        anchors.fill: parent
        anchors.margins: Style.space(10)
        anchors.topMargin: Style.space(46)
        radius: Style.space(8)
        // Solid, so the listing behind never shows through the notes.
        color: Commons.Color.background
        border.width: 1
        border.color: Util.alpha(Commons.Color.accent, 0.55)
        z: 60

        RowLayout {
          id: notesHead
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(10)
          height: Style.space(22)
          spacing: Style.space(8)

          Text {
            text: "Notes"
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            font.bold: true
          }

          Text {
            Layout.fillWidth: true
            text: root.notesNote !== "" ? root.notesNote : "^enter copies all · esc closes · saved as you type"
            elide: Text.ElideRight
            color: Util.alpha(Commons.Color.popups.text, 0.45)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          Rectangle {
            Layout.preferredHeight: Style.space(22)
            Layout.preferredWidth: copyAllLabel.implicitWidth + Style.space(16)
            radius: Style.space(5)
            color: copyAllMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.28) : Util.alpha(Commons.Color.accent, 0.14)

            Text {
              id: copyAllLabel
              anchors.centerIn: parent
              text: "copy all"
              color: Commons.Color.accent
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            MouseArea {
              id: copyAllMouse
              anchors.fill: parent
              hoverEnabled: true
              onClicked: root.copyNotes()
            }
          }
        }

        Flickable {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: notesHead.bottom
          anchors.bottom: parent.bottom
          anchors.leftMargin: Style.space(10)
          anchors.rightMargin: Style.space(10)
          anchors.topMargin: Style.space(6)
          anchors.bottomMargin: Style.space(10)
          clip: true
          contentWidth: width
          contentHeight: Math.max(height, notesEdit.contentHeight)
          boundsBehavior: Flickable.StopAtBounds

          Text {
            visible: notesEdit.text === ""
            text: "Keep a line or a whole block here. Select and copy, or press ^enter."
            color: Util.alpha(Commons.Color.popups.text, 0.35)
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          TextEdit {
            id: notesEdit
            width: parent.width
            textFormat: TextEdit.PlainText
            wrapMode: TextEdit.WrapAtWordBoundaryOrAnywhere
            selectByMouse: true
            persistentSelection: true
            color: Commons.Color.popups.text
            selectionColor: Util.alpha(Commons.Color.accent, 0.35)
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            onTextChanged: {
              root.notesText = text
              notesSaveTimer.restart()
            }
            Keys.onPressed: function (event) {
              if (event.key === Qt.Key_Escape) {
                root.closeNotes()
                event.accepted = true
              } else if ((event.modifiers & Qt.ControlModifier) !== 0 && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                root.copyNotes()
                event.accepted = true
              }
            }
          }
        }
      }
  }

  ShellIpc {
    target: "wbrisenold.vantageexplorer"
    function state(): string { return root.state() }
    function show(payloadJson: string): string {
      root.open(payloadJson)
      return "ok"
    }
    function close(): string {
      root.close()
      return "ok"
    }
    function recent(): string {
      root.open("{}")
      root.enterRecent()
      return "ok"
    }
    function ping(): string { return "ok" }

    // Test seam: drive the panel from the CLI so a change can be checked
    // without the user's keyboard. Remove before the first release.
  }
}
