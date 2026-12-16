import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "model/Browse.js" as Browse

// Vantage Explorer: a floating file explorer panel for the Omarchy shell.
// It follows the design and keys of Flea (github.com/thisisgm/flea): a path
// bar with breadcrumbs, a rail of places and devices, four views (list,
// columns, grid, dual pane), Quick Look on Space, colour tags, ranked search,
// tabs, a status bar, and a terminal tab in the folder on screen.
// The host loads this Item on summon and calls open(payloadJson) / close().
Item {
  id: root

  property bool opened: false
  property string home: ""
  readonly property string pluginDir: Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "").replace(/\/$/, "")

  // ---- state -------------------------------------------------------------

  property var tabs: []
  property int tabIndex: 0
  property string view: "list" // list | columns | grid | dual
  property bool sidebarOn: true
  property var entries: []
  property var listRows: []
  property var places: []
  property int cursor: 0
  property string query: ""
  property int placeCursor: 0
  property string focusArea: "list" // list | places
  property string sort: "name"
  property bool showHidden: false
  property string status: ""
  property string freeSpace: ""
  property bool busy: false

  // bottom prompt: none | filter | path | rename | mkdir
  property string inputMode: "none"
  property string inputText: ""

  // Flea's four views and dual pane
  property string pane2Path: ""
  property var pane2Entries: []
  property var pane2Rows: []
  property int pane2Cursor: 0
  property string pane2For: ""
  property string activePane: "left"
  // columns view: the children of the selected folder
  property string col2Path: ""
  property var col2Rows: []
  property string col2For: ""

  // quick look, search, key sheet, context menu
  property bool quickLook: false
  property bool searchOpen: false
  property string searchMode: "name" // name | content
  property string searchQuery: ""
  property var searchRows: []
  property int searchCursor: 0
  property string searchFor: ""
  property bool keySheet: false
  property bool menuOpen: false
  property int menuCursor: 0
  property var menuItems: []
  property string menuPinPath: ""
  property bool menuPinIsDir: false
  property string menuPinOrigin: "pin"
  property string renameTargetPath: ""
  property string renameCheckFrom: ""
  property string renameCheckTo: ""
  property string renameCheckName: ""

  // LocalSend: nearby devices over the localsend-cli command
  property bool sendOpen: false
  property int sendCursor: 0
  property var sendPeers: []
  property bool sendScanning: false
  property string sendMessage: ""
  property var sendPaths: []
  property double sendAskedAt: 0
  property string sendTargetName: ""

  // pinned folders and files, shown at the top of the rail
  property var pins: []
  property string pinsFile: ""

  // tags: full path -> colour name
  property var tags: ({})
  property string tagsFile: ""
  property string pendingTag: ""
  property var pendingTagPaths: []
  property bool pendingTrash: false
  readonly property var tagDefs: [
    { name: "red", color: "#e06c75" },
    { name: "orange", color: "#d19a66" },
    { name: "yellow", color: "#e5c07b" },
    { name: "green", color: "#98c379" },
    { name: "blue", color: "#61afef" },
    { name: "purple", color: "#c678dd" },
    { name: "gray", color: "#8a8f98" }
  ]

  // clipboard and queue
  property var pasteItems: []
  property bool pasteCut: false
  property var queue: []
  property int queueTotal: 0
  property string queueLabel: ""
  property string doneText: ""
  // undo journal
  property var journal: []
  property int journalMax: 20
  property var undoQueue: []
  property var undoEntry: null

  // preview
  property string previewKind: ""
  property string previewImage: ""
  property string previewThumb: ""
  property string previewText: ""
  property string previewMime: ""
  property string previewQueued: ""
  property string previewName: ""
  property string previewFacts: ""
  property int thumbSeq: 0

  readonly property int panelWidth: Style.space(560)
  readonly property int panelHeight: Style.space(560)
  readonly property int rowHeight: Style.space(26)
  readonly property int placeHeight: Style.space(24)
  readonly property int tabStripHeight: Style.space(26)
  readonly property int totalTabs: tabs.length + termSessions.length

  readonly property string currentPath: (tabIndex >= 0 && tabIndex < tabs.length) ? tabs[tabIndex].path : home
  readonly property var current: (cursor >= 0 && cursor < listRows.length) ? listRows[cursor] : null
  readonly property var currentPane2: (pane2Cursor >= 0 && pane2Cursor < pane2Rows.length) ? pane2Rows[pane2Cursor] : null
  readonly property bool promptVisible: (terminalMode && !kwiReady) || (inputMode !== "none" && !searchOpen)

  readonly property var keyHelp: [
    { a: "Move / parent / open", k: "j k / h / l" },
    { a: "Open with default app", k: "Enter" },
    { a: "Quick Look", k: "Space" },
    { a: "Select / extend selection", k: "v / Shift+↑↓" },
    { a: "Copy / cut / paste", k: "y x p  ·  ^c ^x ^v" },
    { a: "Rename / trash", k: "r or F2 / dd or Del" },
    { a: "Undo", k: "z  ·  ^z" },
    { a: "Tag selection", k: "T, then 1 to 7" },
    { a: "New folder", k: "^⇧n" },
    { a: "Search names", k: "f  ·  ^f" },
    { a: "Search inside files", k: "^g" },
    { a: "Filter the list", k: "/" },
    { a: "Enter a path", k: ":" },
    { a: "List / columns / grid / dual", k: "^1 ^2 ^3 ^4" },
    { a: "New / close / switch tab", k: "t / w / 1 to 9" },
    { a: "Terminal tab here", k: "^t" },
    { a: "Terminal window here", k: "^⇧t" },
    { a: "Context menu", k: "m or right click" },
    { a: "Pin or LocalSend", k: "menu: Pin / Send with LocalSend" },
    { a: "Show hidden files", k: "." },
    { a: "Cycle the sort", k: "s" },
    { a: "Sidebar / copy path", k: "^b / ^⇧c" },
    { a: "Close panel", k: "q or Esc" }
  ]

  // ---- helpers -----------------------------------------------------------

  function tabWidthFor(count) {
    if (count <= 0) return Style.space(100)
    var room = Math.max(Style.space(90), tabStrip.width - Style.space(2) * count)
    return Math.max(Style.space(74), Math.min(Style.space(150), Math.floor(room / count)))
  }

  function iconForPlace(name) {
    if (name === "Home") return "\uf015"
    if (name === "Downloads") return "\uf019"
    if (name === "Documents") return "\uf15c"
    if (name === "Music") return "\uf001"
    if (name === "Pictures") return "\uf03e"
    if (name === "Videos") return "\uf008"
    if (name === "Projects") return "\uf07b"
    if (name === "Trash") return "\uf1f8"
    return "\uf0a0"
  }

  function iconForEntry(entry) {
    if (!entry) return "\uf15b"
    if (entry.isDir) return "\uf07b"
    var ext = Browse.extension(entry.name)
    if (ext === "pdf") return "\uf1c1"
    if (ext === "zip" || ext === "gz" || ext === "xz" || ext === "tar" || ext === "zst" || ext === "7z" || ext === "rar") return "\uf1c6"
    if (ext === "png" || ext === "jpg" || ext === "jpeg" || ext === "gif" || ext === "webp" || ext === "svg" || ext === "bmp" || ext === "avif" || ext === "heic") return "\uf03e"
    if (ext === "mp4" || ext === "mkv" || ext === "webm" || ext === "mov" || ext === "avi") return "\uf008"
    if (ext === "mp3" || ext === "flac" || ext === "wav" || ext === "ogg" || ext === "m4a") return "\uf001"
    if (Browse.kindOf(entry.name) === "text") return "\uf15c"
    return "\uf15b"
  }

  function kindLabel(entry) {
    if (!entry) return ""
    if (entry.isDir) return "Folder"
    var k = Browse.kindOf(entry.name)
    if (k === "image") return "Image"
    if (k === "video") return "Video"
    if (k === "text") return "Text"
    var ext = Browse.extension(entry.name)
    return ext ? ext.toUpperCase() + " file" : "File"
  }

  function factsLine(entry) {
    if (!entry) return ""
    var parts = [kindLabel(entry)]
    if (!entry.isDir) parts.push(Browse.size(entry.size))
    if (entry.mtime) parts.push(Browse.time(entry.mtime))
    return parts.join(" · ")
  }

  // Breadcrumbs for the path bar: each piece carries the path it opens.
  function pathParts(path) {
    var p = String(path || "/")
    if (p === "/") return [{ name: "/", path: "/" }]
    var clean = p.replace(/\/+$/, "")
    var pieces = clean.split("/")
    var out = []
    var acc = ""
    for (var i = 0; i < pieces.length; i++) {
      if (pieces[i] === "") continue
      acc += "/" + pieces[i]
      out.push({ name: pieces[i], path: acc })
    }
    return out
  }

  function scrollCrumbs() {
    if (!crumbFlick) return
    crumbFlick.contentX = Math.max(0, crumbFlick.contentWidth - crumbFlick.width)
  }

  function promptPrefix() {
    if (terminalMode) return "$"
    if (inputMode === "filter") return "/"
    if (inputMode === "path") return ":"
    if (inputMode === "rename") return "rename:"
    if (inputMode === "mkdir") return "folder:"
    if (inputMode === "newfile") return "file:"
    return ""
  }

  // ---- tabs and history --------------------------------------------------

  function setTab(path) {
    var next = tabs.slice()
    next[tabIndex] = { path: path, title: Browse.base(path), cursor: 0, query: "", hist: hist, hat: histAt }
    tabs = next
  }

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
    cursor = 0
    query = ""
    setTab(path)
    saveSession()
    refresh()
  }

  function upFolder() {
    if (terminalMode) return
    go(Browse.parent(currentPath))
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

  function rowPath(entry) {
    if (!entry) return ""
    return entry.fullPath ? entry.fullPath : Browse.join(currentPath, entry.name)
  }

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

  function revealTab() {
    if (!tabFlick || tabFlick.width <= 0) return
    var count = totalTabs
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
      revealCursor()
      showPreview()
      loadColumn2()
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
    saveTabState()
    var next = tabs.slice()
    next.push({ path: path, title: Browse.base(path), cursor: 0, query: "", hist: [path], hat: 0 })
    tabs = next
    tabIndex = next.length - 1
    cursor = 0
    query = ""
    saveSession()
    refresh()
    Qt.callLater(root.revealTab)
  }

  function closeTabAt(index) {
    if (index < 0 || index >= tabs.length) return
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
      if (!home) return
      clearPicks()
      hist = [home]
      histAt = 0
      loadFolder(home)
      return
    }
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

  property string lastListing: ""
  property var sortedCache: []
  property int entriesSeq: 0
  property int sortedSeq: -1
  property string sortedMode: ""
  property int displayCap: 2000
  property int cappedFrom: 0

  function refresh() {
    if (!currentPath) return
    busy = true
    status = ""
    listProc.command = ["find", "-L", currentPath, "-maxdepth", "1", "-mindepth", "1",
      "-printf", "%y\t%s\t%T@\t%f\n"]
    listProc.running = true
    if (view === "dual" && !pane2Path) { pane2Path = currentPath; refreshPane2() }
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

  function rebuild() {
    if (sortedSeq !== entriesSeq || sortedMode !== sort) {
      sortedCache = Browse.sorted(entries, sort)
      sortedSeq = entriesSeq
      sortedMode = sort
    }
    var rows = []
    if (query.indexOf("tag:") === 0) {
      var want = query.substring(4).trim().toLowerCase()
      for (var i = 0; i < sortedCache.length; i++) {
        var e = sortedCache[i]
        if (!showHidden && e.hidden) continue
        if (String(tags[rowPath(e)] || "").toLowerCase() === want) rows.push(e)
      }
    } else {
      rows = Browse.filtered(sortedCache, query, showHidden)
    }
    cappedFrom = rows.length
    listRows = rows.length > displayCap ? rows.slice(0, displayCap) : rows
    if (cursor >= listRows.length) cursor = Math.max(0, listRows.length - 1)
    if (cursor < 0) cursor = 0
    revealCursor()
    loadColumn2()
    showPreview()
  }

  function move(delta) {
    if (listRows.length === 0) return
    cursor = Math.max(0, Math.min(listRows.length - 1, cursor + delta))
    revealCursor()
    loadColumn2()
    showPreview()
  }

  function revealCursor() {
    if (view === "grid") grid.positionViewAtIndex(cursor, GridView.Contain)
    else if (view !== "dual" || activePane === "left") list.positionViewAtIndex(cursor, ListView.Contain)
  }

  function selectedPath() {
    return current ? rowPath(current) : ""
  }

  // ---- four views --------------------------------------------------------

  function setView(v) {
    if (v !== "list" && v !== "columns" && v !== "grid" && v !== "dual") return
    view = v
    saveSession()
    if (v === "columns") loadColumn2()
    if (v === "dual") {
      if (!pane2Path) pane2Path = currentPath
      refreshPane2()
    }
    if (v === "grid") Qt.callLater(function() { grid.positionViewAtIndex(cursor, GridView.Contain) })
    else if (v === "list") Qt.callLater(function() { list.positionViewAtIndex(cursor, ListView.Contain) })
    card.forceActiveFocus()
  }

  // Columns view: the selected folder opens its children in the next column.
  function loadColumn2() {
    if (view !== "columns") return
    var e = current
    if (!e || !e.isDir) { col2Path = ""; col2For = ""; col2Rows = []; return }
    var p = rowPath(e)
    if (p === col2Path || p === col2For) return
    col2For = p
    col2Proc.command = ["find", "-L", p, "-maxdepth", "1", "-mindepth", "1",
      "-printf", "%y\t%s\t%T@\t%f\n"]
    col2Proc.running = true
  }

  function applyListingCol2(text) {
    if (col2For === "") return
    col2Path = col2For
    var rows = Browse.filtered(Browse.sorted(Browse.parseFind(text), sort), "", showHidden)
    col2Rows = rows.slice(0, 200)
  }

  // Dual pane: the right pane is its own folder with its own cursor.
  function refreshPane2() {
    if (!pane2Path) { pane2Entries = []; pane2Rows = []; pane2Cursor = 0; return }
    pane2For = pane2Path
    list2Proc.command = ["find", "-L", pane2Path, "-maxdepth", "1", "-mindepth", "1",
      "-printf", "%y\t%s\t%T@\t%f\n"]
    list2Proc.running = true
  }

  function applyListing2(text) {
    if (pane2For === "") return
    pane2Entries = Browse.parseFind(text)
    rebuildPane2()
  }

  function rebuildPane2() {
    var rows = Browse.filtered(Browse.sorted(pane2Entries, sort), "", showHidden)
    pane2Rows = rows.length > displayCap ? rows.slice(0, displayCap) : rows
    if (pane2Cursor >= pane2Rows.length) pane2Cursor = Math.max(0, pane2Rows.length - 1)
    if (pane2Cursor < 0) pane2Cursor = 0
  }

  function pane2PathOf(entry) {
    return entry ? Browse.join(pane2Path, entry.name) : ""
  }

  function movePane2(delta) {
    if (pane2Rows.length === 0) return
    pane2Cursor = Math.max(0, Math.min(pane2Rows.length - 1, pane2Cursor + delta))
    list2.positionViewAtIndex(pane2Cursor, ListView.Contain)
  }

  function goPane2(path) {
    if (!path) return
    pane2Path = path
    pane2Cursor = 0
    refreshPane2()
  }

  function activatePane2() {
    var e = currentPane2
    if (!e) return
    var p = pane2PathOf(e)
    if (e.isDir) goPane2(p)
    else openFile(p)
  }

  // ---- multi-select ------------------------------------------------------

  property var picked: ({})
  property int pickedCount: 0
  property int pickAnchor: -1

  function pickCount(map) {
    var n = 0
    for (var k in map) n++
    return n
  }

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
    status = pickedCount > 0 ? pickedCount + " picked" : ""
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
    revealCursor()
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

  property bool dragging: false
  property var dragPaths: []
  property string dragName: ""
  property real dragX: 0
  property real dragY: 0
  property int dropRow: -1
  property int dropPlace: -1
  property string dropPath: ""
  property string dropHint: ""
  property var moveCheckPaths: []
  property string moveCheckDir: ""

  function startDrag(index) {
    var row = listRows[index]
    if (!row) return
    var paths = picked[rowPath(row)] === true ? pickList() : []
    if (paths.length === 0) paths = [rowPath(row)]
    dragging = true
    dragPaths = paths
    dragName = paths.length > 1 ? paths.length + " items" : row.name
    dropRow = -1
    dropPlace = -1
    dropPath = ""
    dropHint = ""
  }

  function targetAt(x, y) {
    if (sidebarOn) {
      if (pins.length > 0) {
        var pn = pinList.mapFromItem(card, x, y)
        if (pn.x >= 0 && pn.y >= 0 && pn.x < pinList.width && pn.y < pinList.height) {
          var ni = Math.floor((pn.y + pinList.contentY) / placeHeight)
          if (ni >= 0 && ni < pins.length && pins[ni].isDir && pins[ni].path !== currentPath) {
            return { place: ni, row: -1, path: pins[ni].path }
          }
        }
      }
      var p = placeList.mapFromItem(card, x, y)
      if (p.x >= 0 && p.y >= 0 && p.x < placeList.width && p.y < placeList.height) {
        var pi = Math.floor((p.y + placeList.contentY) / placeHeight)
        if (pi >= 0 && pi < basePlaces.length && basePlaces[pi].path !== currentPath) {
          return { place: pins.length + pi, row: -1, path: basePlaces[pi].path }
        }
      }
      var d = deviceList.mapFromItem(card, x, y)
      if (d.x >= 0 && d.y >= 0 && d.x < deviceList.width && d.y < deviceList.height) {
        var di = Math.floor((d.y + deviceList.contentY) / placeHeight)
        if (di >= 0 && di < mountPlaces.length && mountPlaces[di].path !== currentPath) {
          return { place: pins.length + basePlaces.length + di, row: -1, path: mountPlaces[di].path }
        }
      }
    }
    var q = list.mapFromItem(card, x, y)
    if (q.x >= 0 && q.y >= 0 && q.x < list.width && q.y < list.height) {
      var ri = Math.floor((q.y + list.contentY) / rowHeight)
      if (ri >= 0 && ri < listRows.length) {
        if (listRows[ri].isDir) return { place: -1, row: ri, path: rowPath(listRows[ri]) }
        return { place: -1, row: -1, path: "" }
      }
    }
    return null
  }

  function updateDrag(x, y) {
    dragX = x
    dragY = y
    var t = targetAt(x, y)
    dropRow = t && t.row !== undefined ? t.row : -1
    dropPlace = t && t.place !== undefined ? t.place : -1
    dropPath = t && t.path ? t.path : ""
    dropHint = dropPath !== "" ? "Move to " + Browse.base(dropPath) : ""
  }

  function finishDrag() {
    var dir = dropPath
    var paths = dragPaths
    var ok = []
    for (var i = 0; i < paths.length; i++) {
      // A folder cannot move into itself or into its own subfolder.
      if (dir === paths[i]) continue
      if (dir.indexOf(paths[i] + "/") === 0) continue
      ok.push(paths[i])
    }
    dragging = false
    dropRow = -1
    dropPlace = -1
    dropPath = ""
    dropHint = ""
    dragPaths = []
    dragName = ""
    if (dir !== "" && ok.length > 0) moveMany(dir, ok)
  }

  function cancelDrag() {
    dragging = false
    dropRow = -1
    dropPlace = -1
    dropPath = ""
    dropHint = ""
    dragPaths = []
    dragName = ""
  }

  function moveMany(dir, paths) {
    if (!dir || paths.length === 0) return
    var targets = []
    for (var i = 0; i < paths.length; i++) targets.push(Browse.join(dir, Browse.base(paths[i])))
    moveCheckPaths = paths
    moveCheckDir = dir
    existsProc.command = ["sh", "-c",
      "for p in \"$@\"; do if [ -e \"$p\" ] || [ -L \"$p\" ]; then exit 0; fi; done; exit 1", "sh"].concat(targets)
    existsProc.running = true
  }

  function applyMoveMany(code) {
    var paths = moveCheckPaths
    var dir = moveCheckDir
    moveCheckPaths = []
    moveCheckDir = ""
    if (paths.length === 0) return
    if (code === 0) { status = "A name already exists there"; return }
    var items = []
    var pairs = []
    for (var i = 0; i < paths.length; i++) {
      var to = Browse.join(dir, Browse.base(paths[i]))
      items.push({ cmd: ["mv", "--", paths[i], to], label: "Move " + Browse.base(paths[i]) })
      pairs.push([paths[i], to])
    }
    journalPush({ kind: "move", pairs: pairs, label: "move " + pairs.length + (pairs.length === 1 ? " item" : " items") })
    renamePins(pairs)
    runQueue(items, "Moved")
    clearPicks()
  }

  // ---- preview -----------------------------------------------------------

  function stopPreview() {
    thumbProc.running = false
    textProc.running = false
    mimeProc.running = false
  }

  function runPreviewFor(entry, path, name, facts) {
    stopPreview()
    previewImage = ""
    previewText = ""
    previewThumb = ""
    previewMime = ""
    previewQueued = ""
    previewName = name || ""
    previewFacts = facts || ""
    if (!entry) { previewKind = ""; return }
    if (entry.isDir) { previewKind = "folder"; return }
    previewQueued = path
    previewKind = Browse.kindOf(entry.name)
    previewTimer.restart()
  }

  function showPreview() {
    var entry = current
    if (!entry) { runPreviewFor(null, "", "", ""); return }
    runPreviewFor(entry, rowPath(entry), entry.name, factsLine(entry))
  }

  function showPreviewTarget(item) {
    if (!item) return
    var entry = { name: Browse.base(item.path), isDir: item.isDir === true, size: 0, mtime: 0 }
    runPreviewFor(entry, item.path, entry.name, kindLabel(entry))
  }

  function applyPreview() {
    var path = previewQueued
    if (!path || previewKind === "folder") return
    if (previewKind === "image") {
      previewImage = "file://" + encodeURI(path)
    } else if (previewKind === "video") {
      thumbSeq = thumbSeq + 1
      thumbProc.thumbFile = "/tmp/vantageexplorer-thumb.png"
      thumbProc.command = ["ffmpegthumbnailer", "-i", path, "-o",
        thumbProc.thumbFile, "-s", "512", "-q", "6", "-f"]
      thumbProc.running = true
    } else if (previewKind === "text") {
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
    if (mode === "filter" || mode === "path" || mode === "rename") prompt.selectAll()
  }

  function startPathEdit() {
    if (terminalMode) return
    inputMode = "path"
    inputText = currentPath
    prompt.text = currentPath
    prompt.forceActiveFocus()
    prompt.selectAll()
  }

  function resolvePath(text) {
    var p = text.trim()
    if (p === "~") return home
    if (p.indexOf("~/") === 0) return Browse.join(home, p.substring(2))
    if (p.charAt(0) !== "/") return Browse.join(currentPath, p)
    return p
  }

  property string pendingFolder: ""

  function submitPath() {
    var raw = prompt.text.trim()
    var p = resolvePath(raw)
    endInput()
    if (raw === "") return
    pendingFolder = p
    pathCheckProc.command = ["sh", "-c", "test -d \"$1\"", "sh", p]
    pathCheckProc.running = true
  }

  function applyPathCheck(code) {
    var p = pendingFolder
    pendingFolder = ""
    if (code !== 0) { status = "No such folder: " + p; return }
    go(p)
  }

  function endInput() {
    inputMode = "none"
    inputText = ""
    renameTargetPath = ""
    prompt.text = ""
    card.forceActiveFocus()
  }

  function submitInput() {
    var value = prompt.text.trim()
    if (inputMode === "filter") { query = value; rebuild(); endInput(); return }
    if (inputMode === "path") { submitPath(); return }
    if (inputMode === "mkdir") { makeFolder(value); return }
    if (inputMode === "newfile") { makeFile(value); return }
    if (inputMode === "rename") { renameTo(value); return }
    endInput()
  }

  function cancelInput() {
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

  function makeFile(name) {
    if (!name || name.indexOf("/") !== -1) { status = "name must not contain /"; endInput(); return }
    var target = Browse.join(currentPath, name)
    for (var i = 0; i < entries.length; i++) {
      if (entries[i].name === name) { status = "already exists: " + name; endInput(); return }
    }
    runQueue([{ cmd: ["touch", "--", target], label: "New file" }], "New file created")
    endInput()
  }

  function renameTo(name) {
    var from = renameTargetPath !== "" ? renameTargetPath : (current ? rowPath(current) : "")
    if (!from || !name || name.indexOf("/") !== -1) { status = "name must not contain /"; endInput(); return }
    if (name === Browse.base(from)) { endInput(); return }
    if (Browse.parent(from) === currentPath) {
      for (var i = 0; i < entries.length; i++) {
        if (entries[i].name === name) { status = "already exists: " + name; endInput(); return }
      }
    }
    var to = Browse.join(Browse.parent(from), name)
    renameCheckFrom = from
    renameCheckTo = to
    renameCheckName = name
    renameCheckProc.command = ["sh", "-c", "[ -e \"$1\" ] || [ -L \"$1\" ]", "sh", to]
    renameCheckProc.running = true
  }

  function applyRenameCheck(code) {
    var from = renameCheckFrom
    var to = renameCheckTo
    var name = renameCheckName
    renameCheckFrom = ""
    renameCheckTo = ""
    renameCheckName = ""
    if (!from) return
    if (code === 0) { status = "already exists: " + name; endInput(); return }
    runQueue([{ cmd: ["mv", "--", from, to], label: "Rename" }], "Renamed to " + name)
    journalPush({ kind: "move", pairs: [[from, to]], label: "rename " + name })
    renamePins([[from, to]])
    endInput()
  }

  function copyToClipboard(cut, paths) {
    if (!paths) paths = actionPaths()
    if (paths.length === 0) return
    pasteItems = paths
    pasteCut = cut
    status = (cut ? "Cut " : "Copied ") + paths.length + (paths.length === 1 ? " item" : " items")
    if (cut) clearPicks()
  }

  function paste() {
    if (pasteItems.length === 0) { status = "Nothing to paste"; return }
    var items = []
    var made = []
    var moved = []
    for (var i = 0; i < pasteItems.length; i++) {
      var src = pasteItems[i]
      var dst = Browse.join(currentPath, Browse.base(src))
      for (var j = 0; j < entries.length; j++) {
        if (entries[j].name === Browse.base(src)) { status = "already exists: " + Browse.base(src); return }
      }
      items.push({ cmd: pasteCut ? ["mv", "--", src, dst] : ["cp", "-a", "--", src, dst],
        label: (pasteCut ? "Move " : "Copy ") + Browse.base(src) })
      if (pasteCut) moved.push([src, dst])
      else made.push(dst)
    }
    if (pasteCut) journalPush({ kind: "move", pairs: moved, label: "cut " + moved.length + (moved.length === 1 ? " item" : " items") })
    else journalPush({ kind: "remove", paths: made, label: "paste " + made.length + (made.length === 1 ? " item" : " items") })
    if (pasteCut) renamePins(moved)
    runQueue(items, pasteCut ? "Moved" : "Copied")
    if (pasteCut) { pasteItems = []; pasteCut = false }
  }

  function trashSelected() {
    trashPaths(actionPaths())
  }

  function trashPaths(paths) {
    if (!paths || paths.length === 0) return
    var removedPins = pinsUnder(paths)
    var items = []
    for (var i = 0; i < paths.length; i++) {
      items.push({ cmd: ["gio", "trash", "--", paths[i]], label: "Trash " + Browse.base(paths[i]) })
    }
    runQueue(items, "Moved to trash")
    journalPush({ kind: "trash", paths: paths, pins: removedPins, label: "trash " + (paths.length === 1 ? Browse.base(paths[0]) : paths.length + " items") })
    removePinsUnder(paths)
    clearPicks()
  }

  // ---- undo --------------------------------------------------------------

  function journalPush(entry) {
    var next = journal.slice()
    next.push(entry)
    if (next.length > journalMax) next = next.slice(next.length - journalMax)
    journal = next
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
    if (e.kind === "trash" && e.pins && e.pins.length > 0) restorePins(e.pins)
    else if (e.kind === "move") {
      var back = []
      for (var i = 0; i < e.pairs.length; i++) back.push([e.pairs[i][1], e.pairs[i][0]])
      renamePins(back)
    } else if (e.kind === "remove") removePinsUnder(e.paths)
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

  // ---- tags --------------------------------------------------------------

  function tagColor(path) {
    var name = tags[path]
    if (!name) return ""
    for (var i = 0; i < tagDefs.length; i++) if (tagDefs[i].name === name) return tagDefs[i].color
    return ""
  }

  function setTagOnSelection(name, paths) {
    if (!paths || paths.length === 0) paths = actionPaths()
    if (paths.length === 0) return
    var next = {}
    for (var k in tags) next[k] = tags[k]
    for (var i = 0; i < paths.length; i++) {
      if (next[paths[i]] === name) delete next[paths[i]]
      else next[paths[i]] = name
    }
    tags = next
    saveTags()
    rebuild()
    status = "Tag " + name + " on " + paths.length + (paths.length === 1 ? " item" : " items")
  }

  function applyTags(text) {
    if (!text || text.trim() === "") return
    try {
      var data = JSON.parse(text)
      if (data && typeof data === "object") { tags = data; rebuild() }
    } catch (e) {}
  }

  function saveTags() {
    if (!tagsFile) return
    var dir = tagsFile.substring(0, tagsFile.lastIndexOf("/"))
    tagsWrite.command = ["sh", "-c", "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/tags.json\"", "sh", dir, JSON.stringify(tags)]
    tagsWrite.running = true
  }

  // ---- search ------------------------------------------------------------

  function openSearch(mode) {
    if (!currentPath) return
    searchMode = mode
    searchQuery = ""
    searchRows = []
    searchCursor = 0
    searchFor = ""
    searchOpen = true
    searchInput.text = ""
    searchInput.forceActiveFocus()
  }

  function closeSearch() {
    searchOpen = false
    searchQuery = ""
    searchRows = []
    searchCursor = 0
    status = ""
    card.forceActiveFocus()
  }

  function runSearch() {
    var q = searchQuery.trim()
    if (q === "") { searchRows = []; searchCursor = 0; return }
    if (searchMode === "name" && q.indexOf("tag:") === 0) {
      var want = q.substring(4).trim().toLowerCase()
      var found = []
      for (var i = 0; i < listRows.length; i++) {
        if (String(tags[rowPath(listRows[i])] || "").toLowerCase() === want) {
          found.push({ name: listRows[i].name, fullPath: rowPath(listRows[i]), relPath: Browse.base(currentPath),
            isDir: listRows[i].isDir, size: listRows[i].size, mtime: listRows[i].mtime })
        }
      }
      searchRows = found
      searchCursor = 0
      return
    }
    searchFor = searchMode
    if (searchMode === "content") {
      searchProc.command = ["rg", "-l", "--no-messages", "-F", "--", q, currentPath]
    } else {
      searchProc.command = ["sh", "-c",
        "find \"$1\" \\( -name .git -o -name node_modules \\) -prune -o -iname \"*$2*\" -printf '%y\\t%s\\t%T@\\t%p\\n' 2>/dev/null | head -400",
        "sh", currentPath, q]
    }
    searchProc.running = true
  }

  function applySearch(text) {
    var q = searchQuery.trim().toLowerCase()
    var rows = []
    if (searchFor === "content") {
      var cl = text.split("\n")
      for (var c = 0; c < cl.length && rows.length < 200; c++) {
        if (!cl[c]) continue
        var full = cl[c]
        var rel = full.indexOf(currentPath + "/") === 0 ? full.substring(currentPath.length + 1) : full
        rows.push({ name: Browse.base(full), fullPath: full, relPath: rel, isDir: false, size: 0, mtime: 0 })
      }
    } else {
      var lines = text.split("\n")
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i]) continue
        var parts = lines[i].split("\t")
        if (parts.length < 4) continue
        var path = parts.slice(3).join("\t")
        var relPath = path.indexOf(currentPath + "/") === 0 ? path.substring(currentPath.length + 1) : path
        var base = Browse.base(path).toLowerCase()
        var score = base.indexOf(q) === 0 ? 0 : (base.indexOf(q) !== -1 ? 1 : 2)
        rows.push({ name: Browse.base(path), fullPath: path, relPath: relPath,
          isDir: parts[0] === "d", size: parseInt(parts[1], 10) || 0, mtime: parseFloat(parts[2]) || 0, score: score })
      }
      rows.sort(function(a, b) {
        if (a.score !== b.score) return a.score - b.score
        return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1
      })
    }
    searchRows = rows.slice(0, 200)
    searchCursor = 0
    if (rows.length === 0) status = "No matches for “" + searchQuery.trim() + "”"
    else status = rows.length + (rows.length === 1 ? " match" : " matches")
  }

  function moveSearch(delta) {
    if (searchRows.length === 0) return
    searchCursor = Math.max(0, Math.min(searchRows.length - 1, searchCursor + delta))
    searchList.positionViewAtIndex(searchCursor, ListView.Contain)
  }

  function activateSearch() {
    var row = searchRows[searchCursor]
    if (!row) return
    var path = row.fullPath
    var isDir = row.isDir
    closeSearch()
    if (isDir) go(path)
    else openFile(path)
  }

  // ---- open / context menu / external programs ---------------------------

  function openFile(path) {
    launcher.command = ["xdg-open", path]
    launcher.startDetached()
  }

  function copyPath() {
    var path = focusArea === "places"
      ? (places[placeCursor] ? places[placeCursor].path : "")
      : selectedPath()
    copyPathValue(path)
  }

  function copyPathValue(path) {
    if (!path) { status = "Nothing to copy"; return }
    copyProc.command = ["wl-copy", "--", path]
    copyProc.running = true
    status = "Copied path: " + path
  }

  function openTerminal() {
    openTerminalIn(currentPath)
  }

  function openTerminalIn(dir) {
    if (!dir) return
    launcher.command = ["omarchy-launch-terminal", "--dir=" + dir]
    launcher.startDetached()
    status = "Terminal opened in " + dir
  }

  // ---- pinned folders and files ------------------------------------------

  function isPinned(path) {
    for (var i = 0; i < pins.length; i++) if (pins[i].path === path) return true
    return false
  }

  function entryIsDirForPath(path) {
    for (var i = 0; i < listRows.length; i++) if (rowPath(listRows[i]) === path) return listRows[i].isDir === true
    for (var j = 0; j < pane2Rows.length; j++) if (pane2PathOf(pane2Rows[j]) === path) return pane2Rows[j].isDir === true
    for (var k = 0; k < col2Rows.length; k++) if (Browse.join(col2Path, col2Rows[k].name) === path) return col2Rows[k].isDir === true
    for (var s = 0; s < searchRows.length; s++) if (searchRows[s].fullPath === path) return searchRows[s].isDir === true
    for (var p = 0; p < pins.length; p++) if (pins[p].path === path) return pins[p].isDir === true
    for (var b = 0; b < basePlaces.length; b++) if (basePlaces[b].path === path) return basePlaces[b].isDir === true
    for (var m = 0; m < mountPlaces.length; m++) if (mountPlaces[m].path === path) return mountPlaces[m].isDir === true
    return false
  }

  function applyPins(text) {
    var out = []
    if (text && text.trim() !== "") {
      try {
        var data = JSON.parse(text)
        if (data && !Array.isArray(data) && data.items) data = data.items
        if (Array.isArray(data)) {
          for (var i = 0; i < data.length; i++) {
            var item = data[i]
            if (!item) continue
            var path = typeof item === "string" ? item : String(item.path || "")
            if (!path) continue
            var seen = false
            for (var j = 0; j < out.length; j++) if (out[j].path === path) { seen = true; break }
            if (seen) continue
            out.push({ path: path, name: typeof item === "string" ? Browse.base(path) : String(item.name || Browse.base(path)),
              isDir: item.isDir === true || item.folder === true })
          }
        }
      } catch (e) { out = [] }
    }
    pins = out
    refreshPlaces()
  }

  function savePins() {
    if (!pinsFile) return
    var dir = pinsFile.substring(0, pinsFile.lastIndexOf("/"))
    pinsWrite.command = ["sh", "-c", "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/pins.json\"", "sh", dir, JSON.stringify(pins)]
    pinsWrite.running = true
  }

  function togglePinPaths(paths) {
    if (!paths || paths.length === 0) { status = "Nothing to pin"; return }
    var every = true
    for (var i = 0; i < paths.length; i++) if (!isPinned(paths[i])) every = false
    if (every) {
      var left = []
      for (var j = 0; j < pins.length; j++) if (paths.indexOf(pins[j].path) === -1) left.push(pins[j])
      pins = left
      status = "Unpinned " + paths.length + (paths.length === 1 ? " item" : " items")
    } else {
      var next = pins.slice()
      var added = 0
      for (var k = 0; k < paths.length; k++) {
        if (isPinned(paths[k])) continue
        next.push({ path: paths[k], name: Browse.base(paths[k]), isDir: entryIsDirForPath(paths[k]) })
        added++
      }
      pins = next
      status = "Pinned " + added + (added === 1 ? " item" : " items")
    }
    savePins()
    refreshPlaces()
  }

  function unpinPath(path) {
    var next = []
    for (var i = 0; i < pins.length; i++) if (pins[i].path !== path) next.push(pins[i])
    pins = next
    savePins()
    refreshPlaces()
    status = "Unpinned " + Browse.base(path)
  }

  function renamePins(pairs) {
    if (!pairs || pairs.length === 0 || pins.length === 0) return
    var changed = false
    var next = []
    for (var i = 0; i < pins.length; i++) {
      var pin = pins[i]
      var p = pin.path
      var name = pin.name
      var moved = false
      for (var j = 0; j < pairs.length; j++) {
        var from = pairs[j][0]
        var to = pairs[j][1]
        if (p === from) {
          p = to
          name = Browse.base(to)
          moved = true
          break
        }
        if (p.indexOf(from + "/") === 0) {
          p = to + p.substring(from.length)
          name = Browse.base(p)
          moved = true
          break
        }
      }
      if (moved) changed = true
      next.push({ path: p, name: name, isDir: pin.isDir === true })
    }
    if (changed) {
      pins = next
      savePins()
      refreshPlaces()
    }
  }

  function pinIsUnder(pinPath, paths) {
    for (var i = 0; i < paths.length; i++) {
      if (pinPath === paths[i] || pinPath.indexOf(paths[i] + "/") === 0) return true
    }
    return false
  }

  function pinsUnder(paths) {
    var out = []
    for (var i = 0; i < pins.length; i++) {
      if (pinIsUnder(pins[i].path, paths)) out.push(pins[i])
    }
    return out
  }

  function removePinsUnder(paths) {
    if (!paths || paths.length === 0 || pins.length === 0) return
    var next = []
    for (var i = 0; i < pins.length; i++) {
      if (!pinIsUnder(pins[i].path, paths)) next.push(pins[i])
    }
    if (next.length !== pins.length) {
      pins = next
      savePins()
      refreshPlaces()
    }
  }

  function restorePins(list) {
    if (!list || list.length === 0) return
    var next = pins.slice()
    var changed = false
    for (var i = 0; i < list.length; i++) {
      if (isPinned(list[i].path)) continue
      next.push({ path: list[i].path, name: list[i].name || Browse.base(list[i].path), isDir: list[i].isDir === true })
      changed = true
    }
    if (changed) {
      pins = next
      savePins()
      refreshPlaces()
    }
  }

  function openItemMenu(item, origin) {
    if (!item) return
    menuPinPath = item.path
    menuPinIsDir = item.isDir === true
    menuPinOrigin = origin || "pin"
    var pinned = isPinned(item.path)
    var railPlace = (origin || "") === "place" || (origin || "") === "device"
    var items = []
    if (railPlace) {
      items.push({ label: "Open folder", key: "l", action: "itemopen" })
      items.push({ label: "Quick Look", key: "space", action: "itemquicklook" })
      items.push({ label: "Copy path", key: "^⇧c", action: "itempath" })
      items.push({ label: pinned ? "Unpin from rail" : "Pin to rail", key: "", action: "itempin" })
      items.push({ label: "Terminal tab here", key: "^t", action: "itemterminal" })
      items.push({ label: "Terminal window here", key: "^⇧t", action: "itemterminalwin" })
    } else {
      items = [
        { label: item.isDir ? "Open folder" : "Open", key: "l", action: "itemopen" },
        { label: "Quick Look", key: "space", action: "itemquicklook" },
        { label: "Rename", key: "r", action: "itemrename" },
        { label: "Copy", key: "y", action: "itemcopy" },
        { label: "Cut", key: "x", action: "itemcut" },
        { label: "Paste", key: "p", action: "paste" },
        { label: "Copy path", key: "^⇧c", action: "itempath" },
        { label: pinned ? "Unpin from rail" : "Pin to rail", key: "", action: "itempin" }
      ]
      if (!item.isDir) items.push({ label: "Send with LocalSend…", key: "", action: "itemsend" })
      items.push({ label: "Tag…", key: "T 1–7", action: "itemtag" })
      items.push({ label: "Trash", key: "dd", action: "itemtrash" })
      items.push({ label: "Terminal tab here", key: "^t", action: "itemterminal" })
      items.push({ label: "Terminal window here", key: "^⇧t", action: "itemterminalwin" })
    }
    menuItems = items
    menuCursor = 0
    menuOpen = true
    card.forceActiveFocus()
  }

  function openMenu() {
    menuPinPath = ""
    menuPinIsDir = false
    var row = current
    var paths = actionPaths()
    var everyPinned = paths.length > 0
    for (var i = 0; i < paths.length; i++) if (!isPinned(paths[i])) everyPinned = false
    menuItems = [
      { label: row ? (row.isDir ? "Open folder" : "Open") : "Open", key: "l", action: "activate" },
      { label: "Quick Look", key: "space", action: "quicklook" },
      { label: "New folder", key: "^⇧n", action: "mkdir" },
      { label: "New file", key: "", action: "newfile" },
      { label: "Rename", key: "r", action: "rename" },
      { label: "Copy", key: "y", action: "copy" },
      { label: "Cut", key: "x", action: "cut" },
      { label: "Paste", key: "p", action: "paste" },
      { label: "Copy path", key: "^⇧c", action: "copypath" },
      { label: everyPinned ? "Unpin from rail" : "Pin to rail", key: "", action: "pin" },
      { label: "Send with LocalSend…", key: "", action: "localsend" },
      { label: "Tag…", key: "T 1–7", action: "tag" },
      { label: "Trash", key: "dd", action: "trash" },
      { label: "Terminal tab here", key: "^t", action: "terminal" },
      { label: "Terminal window here", key: "^⇧t", action: "external" }
    ]
    menuCursor = 0
    menuOpen = true
    card.forceActiveFocus()
  }

  function openBackgroundMenu() {
    menuPinPath = ""
    menuPinIsDir = false
    menuItems = [
      { label: "New folder", key: "^⇧n", action: "mkdir" },
      { label: "New file", key: "", action: "newfile" },
      { label: "Paste", key: "p", action: "paste" },
      { label: showHidden ? "Hide hidden files" : "Show hidden files", key: ".", action: "togglehidden" },
      { label: "Sort: " + sort, key: "s", action: "sort" },
      { label: "Terminal tab here", key: "^t", action: "terminal" },
      { label: "Terminal window here", key: "^⇧t", action: "external" }
    ]
    menuCursor = 0
    menuOpen = true
    card.forceActiveFocus()
  }

  function runMenu(index) {
    var item = menuItems[index]
    menuOpen = false
    if (!item) { menuPinPath = ""; return }
    var action = item.action
    var pinPath = menuPinPath
    var pinIsDir = menuPinIsDir
    var pinOrigin = menuPinOrigin
    menuPinPath = ""
    menuPinIsDir = false
    var inputAction = false
    if (action === "itemopen") {
      if (pinPath) {
        if (pinOrigin === "pane2") { if (pinIsDir) goPane2(pinPath); else openFile(pinPath) }
        else if (pinIsDir) go(pinPath)
        else openFile(pinPath)
      }
    }
    else if (action === "itemquicklook") {
      if (pinPath) { showPreviewTarget({ path: pinPath, isDir: pinIsDir }); quickLook = true }
    }
    else if (action === "itemrename") {
      renameTargetPath = pinPath
      startInput("rename", Browse.base(pinPath))
      inputAction = true
    }
    else if (action === "itemcopy") copyToClipboard(false, [pinPath])
    else if (action === "itemcut") copyToClipboard(true, [pinPath])
    else if (action === "itempath") copyPathValue(pinPath)
    else if (action === "itempin") {
      if (isPinned(pinPath)) unpinPath(pinPath)
      else togglePinPaths([pinPath])
    }
    else if (action === "itemsend") startLocalSend([pinPath])
    else if (action === "itemtag") {
      pendingTagPaths = [pinPath]
      pendingTag = "menu"
      status = "Tag: 1 red · 2 orange · 3 yellow · 4 green · 5 blue · 6 purple · 7 gray"
    }
    else if (action === "itemtrash") trashPaths([pinPath])
    else if (action === "itemterminal") {
      if (pinPath) openTerminalTab(pinIsDir ? pinPath : Browse.parent(pinPath))
    }
    else if (action === "itemterminalwin") {
      if (pinPath) openTerminalIn(pinIsDir ? pinPath : Browse.parent(pinPath))
    }
    else if (action === "pin") togglePinPaths(actionPaths())
    else if (action === "localsend") startLocalSend(actionPaths())
    else if (action === "newfile") { startInput("newfile", ""); inputAction = true }
    else if (action === "togglehidden") { showHidden = !showHidden; rebuild(); status = showHidden ? "Showing hidden files" : "Hiding hidden files" }
    else if (action === "sort") { sort = Browse.nextSort(sort); rebuild(); status = "Sort: " + sort }
    else if (action === "activate") activate()
    else if (action === "quicklook") quickLook = true
    else if (action === "mkdir") { startInput("mkdir", ""); inputAction = true }
    else if (action === "rename") { renameTargetPath = ""; startInput("rename", current ? current.name : ""); inputAction = true }
    else if (action === "copy") copyToClipboard(false)
    else if (action === "cut") copyToClipboard(true)
    else if (action === "paste") paste()
    else if (action === "copypath") copyPath()
    else if (action === "tag") {
      pendingTagPaths = []
      pendingTag = "menu"
      status = "Tag: 1 red · 2 orange · 3 yellow · 4 green · 5 blue · 6 purple · 7 gray"
    }
    else if (action === "trash") trashSelected()
    else if (action === "terminal") openTerminalTab()
    else if (action === "external") openTerminal()
    if (!inputAction && pendingTag === "") card.forceActiveFocus()
  }

  // ---- LocalSend ---------------------------------------------------------

  function stripAnsi(raw) {
    var out = ""
    var s = String(raw || "")
    for (var i = 0; i < s.length; i++) {
      var c = s.charAt(i)
      if (c !== String.fromCharCode(27)) { out += c; continue }
      if (s.charAt(i + 1) === "[") {
        i += 2
        while (i < s.length) {
          var code = s.charCodeAt(i)
          if (code >= 64 && code <= 126) break
          i++
        }
      }
    }
    return out
  }

  function startLocalSend(paths) {
    if (!paths || paths.length === 0) paths = actionPaths()
    if (paths.length === 0) { status = "LocalSend: nothing to send"; return }
    for (var i = 0; i < paths.length; i++) {
      if (entryIsDirForPath(paths[i])) { status = "LocalSend sends only files"; return }
    }
    sendPaths = paths
    sendCursor = 0
    sendMessage = ""
    sendOpen = true
    if (sendPeers.length > 0 && sendAskedAt > 0 && Date.now() - sendAskedAt < 15000) {
      sendScanning = false
      status = "LocalSend: " + sendPeers.length + (sendPeers.length === 1 ? " device found" : " devices found")
      card.forceActiveFocus()
      return
    }
    sendPeers = []
    sendScanning = true
    status = "LocalSend: looking for devices…"
    localSendPeersProc.command = ["sh", "-c",
      "timeout 4 localsend-cli send --to \"$1\" --text x 2>&1", "sh", "vantage-discover-" + Date.now()]
    localSendPeersProc.running = true
    card.forceActiveFocus()
  }

  function parseLocalSendPeers(text) {
    sendAskedAt = Date.now()
    sendScanning = false
    var clean = stripAnsi(text).split("\r").join("")
    var lines = clean.split("\n")
    var found = []
    var seen = {}
    var error = ""
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i].trim()
      if (line.indexOf("Error:") === 0 || line.indexOf("error:") === 0) {
        error = line.substring(line.indexOf(":") + 1).trim()
        continue
      }
      if (line.indexOf("D ") !== 0) continue
      if (line.charAt(line.length - 1) !== ")") continue
      var body = line.substring(2, line.length - 1)
      var cut = body.lastIndexOf(" (")
      if (cut <= 0) continue
      var name = body.substring(0, cut).trim()
      var addr = body.substring(cut + 2).trim()
      if (!name || name.indexOf("): Announced itself") !== -1) continue
      if (addr === "::1" || addr.indexOf("127.") === 0) continue
      if (seen[addr]) continue
      seen[addr] = true
      found.push({ name: name, address: addr })
    }
    found.sort(function (a, b) {
      var an = a.name.toLowerCase()
      var bn = b.name.toLowerCase()
      return an < bn ? -1 : (an > bn ? 1 : 0)
    })
    sendPeers = found
    sendCursor = 0
    if (found.length > 0) {
      sendMessage = ""
      if (sendOpen) status = "LocalSend: " + found.length + (found.length === 1 ? " device found" : " devices found")
      return
    }
    if (clean.indexOf("localsend-cli: not found") >= 0 || clean.indexOf("localsend-cli: No such file") >= 0)
      sendMessage = "localsend-cli is not installed."
    else if (error.indexOf("Address already in use") >= 0)
      sendMessage = "LocalSend is already running. Close it, then try again."
    else if (error && error.indexOf("Destination") !== 0)
      sendMessage = "LocalSend could not start: " + error
    else
      sendMessage = "No devices are answering on this network."
    if (sendOpen) status = "LocalSend: " + sendMessage
  }

  function chooseSendPeer(index) {
    var peer = sendPeers[index]
    if (!peer || sendPaths.length === 0) return
    var paths = sendPaths
    sendPaths = []
    sendOpen = false
    sendMessage = ""
    sendTargetName = peer.name
    status = "Sending " + (paths.length === 1 ? Browse.base(paths[0]) : paths.length + " items") + " to " + peer.name + " with LocalSend"
    localSendProc.command = ["sh", "-c",
      "to=\"$1\"; shift; localsend-cli send --to \"$to\" -- \"$@\" 2>&1; rc=$?; echo; echo \"__LS_EXIT__$rc\"",
      "sh", peer.address || peer.name].concat(paths)
    localSendProc.running = true
    card.forceActiveFocus()
  }

  function finishLocalSendText(text) {
    var body = String(text || "")
    var code = 1
    var marker = body.lastIndexOf("__LS_EXIT__")
    if (marker >= 0) {
      code = parseInt(body.substring(marker + 11).trim(), 10)
      body = body.substring(0, marker)
    }
    body = stripAnsi(body).split("\r").join("")
    var lines = body.split("\n")
    var event = ""
    var err = ""
    for (var i = 0; i < lines.length; i++) {
      var l = lines[i].trim()
      if (!l) continue
      if (l.indexOf("Error:") === 0 || l.indexOf("error:") === 0) err = l.substring(l.indexOf(":") + 1).trim()
      var suffix = ""
      if (l.indexOf("S ") === 0) {
        var idx = l.lastIndexOf(": ")
        if (idx >= 0) suffix = l.substring(idx + 2).trim()
      }
      if (suffix.indexOf("Sent ") === 0 || suffix === "Declined" || suffix === "all files were declined"
          || suffix === "Blocked by another session" || suffix.indexOf("PIN required") === 0 || suffix === "Too many requests") {
        event = suffix
      }
    }
    var name = sendTargetName || "the device"
    if (code === 0) status = "LocalSend finished the transfer."
    else if (event === "Declined" || event === "all files were declined") status = "LocalSend: " + name + " declined the transfer."
    else if (event === "Blocked by another session") status = "LocalSend: " + name + " is busy with another transfer. Try again when it ends."
    else if (event.indexOf("PIN required") === 0) status = "LocalSend: " + name + " requires a PIN, which LocalSend CLI does not support."
    else if (event === "Too many requests") status = "LocalSend: " + name + " rejected the transfer: too many requests."
    else if (err && err.indexOf("Destination") !== 0) status = "LocalSend: " + err
    else if (err.indexOf("Destination") === 0) status = "LocalSend: " + name + " is not answering on this network any more."
    else if (event && event.indexOf("Sent ") !== 0) status = "LocalSend: " + name + ": " + event
    else status = "LocalSend could not finish the transfer."
    sendTargetName = ""
  }

  function closeSend(refocus) {
    sendOpen = false
    sendPeers = []
    sendMessage = ""
    sendPaths = []
    sendScanning = false
    if (refocus !== false) card.forceActiveFocus()
  }

  function closeMenu(refocus) {
    menuOpen = false
    menuPinPath = ""
    menuPinIsDir = false
    if (refocus !== false) card.forceActiveFocus()
  }

  // ---- terminal sessions -------------------------------------------------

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
    var session = kwiReady ? kwiLoader.item.start(termSessions[i].dir, shellBinary) : null
    if (!session) { startTextShell(id); return }
    updateSessionById(id, { kwi: session })
    kwiLoader.item.show(session)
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

  function showTermSession() {
    var session = activeSession()
    if (!session || !session.kwi) return false
    return kwiLoader.item.show(session.kwi)
  }

  function focusTermInput() {
    if (!showTermSession()) prompt.forceActiveFocus()
  }

  function openTerminalTab(startDir) {
    clearPicks()
    var dir = startDir || currentPath || home
    if (!dir) return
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
    Qt.callLater(root.revealTab)
    focusTermInput()
  }

  function closeTerminalTab() {
    closeTerminalAt(termIndex)
  }

  function closeTerminalAt(index) {
    if (index < 0 || index >= termSessions.length) return
    var session = termSessions[index]
    if (session.kwi && kwiLoader.item) kwiLoader.item.stop(session.kwi)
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
      prompt.text = ""
      card.forceActiveFocus()
    }
  }

  property int termIndex: -1
  property int termSessionSeq: 0
  property var termSessions: []
  property var shellProcs: ({})
  readonly property bool terminalMode: termIndex >= 0
  property string shellBinary: Quickshell.env("SHELL") || "/bin/bash"
  readonly property bool kwiReady: kwiLoader.status === Loader.Ready && kwiLoader.item !== null

  onTermIndexChanged: {
    if (terminalMode) Qt.callLater(root.showTermSession)
  }

  // ---- free space, mounts, places ----------------------------------------

  function loadFreeSpace() {
    if (!currentPath) { freeSpace = ""; return }
    spaceProc.command = ["df", "-h", "--output=avail", currentPath]
    spaceProc.running = true
  }

  function applyFreeSpace(text) {
    var lines = text.split("\n")
    freeSpace = lines.length > 1 && lines[1].trim() !== "" ? lines[1].trim() : ""
  }

  function applyMounts(text) {
    var list = []
    var seen = {}
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
      var parts = lines[i].split(" ")
      if (parts.length < 3) continue
      var mount = parts[1].replace(/\\040/g, " ")
      if (mount.indexOf("/run/media/") !== 0 && mount.indexOf("/media/") !== 0) continue
      if (seen[mount]) continue
      seen[mount] = true
      list.push({ name: Browse.base(mount), path: mount, icon: "\uf0a0", kind: "device", isDir: true, removable: true })
    }
    mountPlaces = list
    refreshPlaces()
  }

  property var basePlaces: []
  property var mountPlaces: []

  function refreshPlaces() {
    places = pins.concat(basePlaces).concat(mountPlaces)
    if (placeCursor >= places.length) placeCursor = Math.max(0, places.length - 1)
  }

  function applyBasePlaces(text) {
    var fixed = []
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
      if (!lines[i]) continue
      var parts = lines[i].split("\t")
      if (parts.length < 2) continue
      fixed.push({ name: parts[0], path: parts[1], icon: iconForPlace(parts[0]),
        kind: parts[0] === "Trash" ? "trash" : "place", isDir: true })
    }
    basePlaces = fixed
    refreshPlaces()
  }

  function openPlace(entry) {
    if (!entry) return
    if (entry.isDir === false) openFile(entry.path)
    else go(entry.path)
  }

  function placeIndexIn(list, modelIndex) {
    if (list === "pins") return modelIndex
    if (list === "places") return pins.length + modelIndex
    return pins.length + basePlaces.length + modelIndex
  }

  function placeSelected(index, which) {
    return focusArea === "places" && placeCursor === placeIndexIn(which, index)
  }

  function placeDropped(index, which) {
    return dropPlace === placeIndexIn(which, index)
  }

  // ---- session -----------------------------------------------------------

  property string sessionFile: ""
  property string pendingPath: ""
  property string pendingMode: ""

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
      JSON.stringify({ tabs: paths, index: tabIndex, view: view })]
    sessionWrite.running = true
  }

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
          if (saved.view === "list" || saved.view === "columns" || saved.view === "grid" || saved.view === "dual") view = saved.view
          restored = true
        }
      }
    } catch (e) { restored = false }
    if (!restored || pendingPath !== "") {
      openAt(pendingPath || home)
      pendingPath = ""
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
    if (pendingMode === "terminal") openTerminalTab()
    pendingMode = ""
  }

  // ---- keys --------------------------------------------------------------

  function handleKey(event) {
    var key = event.key
    var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
    var shift = (event.modifiers & Qt.ShiftModifier) !== 0
    var alt = (event.modifiers & Qt.AltModifier) !== 0

    if (keySheet) {
      if (key === Qt.Key_Escape || key === Qt.Key_Question || key === Qt.Key_Q) keySheet = false
      event.accepted = true
      return
    }
    if (quickLook) {
      if (key === Qt.Key_Escape || key === Qt.Key_Space || key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Q) {
        quickLook = false
        showPreview()
      }
      event.accepted = true
      return
    }
    if (sendOpen) {
      if (key === Qt.Key_J || key === Qt.Key_Down) sendCursor = Math.min(Math.max(0, sendPeers.length - 1), sendCursor + 1)
      else if (key === Qt.Key_K || key === Qt.Key_Up) sendCursor = Math.max(0, sendCursor - 1)
      else if (key === Qt.Key_Return || key === Qt.Key_Enter) chooseSendPeer(sendCursor)
      else if (key === Qt.Key_Escape || key === Qt.Key_Q || key === Qt.Key_M) closeSend()
      event.accepted = true
      return
    }
    if (menuOpen) {
      if (key === Qt.Key_J || key === Qt.Key_Down) menuCursor = Math.min(menuItems.length - 1, menuCursor + 1)
      else if (key === Qt.Key_K || key === Qt.Key_Up) menuCursor = Math.max(0, menuCursor - 1)
      else if (key === Qt.Key_Return || key === Qt.Key_Enter) runMenu(menuCursor)
      else if (key === Qt.Key_Escape || key === Qt.Key_M || key === Qt.Key_Q) { menuOpen = false; menuPinPath = ""; card.forceActiveFocus() }
      event.accepted = true
      return
    }
    if (searchOpen) {
      if (key === Qt.Key_Escape) closeSearch()
      return
    }

    if (ctrl && alt && key === Qt.Key_T) { openTerminalTab(); event.accepted = true; return }
    if (terminalMode) {
      if (kwiReady) return
      if (key === Qt.Key_Escape) { closeTerminalTab(); event.accepted = true; return }
      if (ctrl && key === Qt.Key_C) { termInterrupt(); event.accepted = true; return }
      if (ctrl && key === Qt.Key_Q) { close(); event.accepted = true; return }
      return
    }
    if (inputMode !== "none") return

    if (pendingTag !== "") {
      var tagPaths = pendingTagPaths
      pendingTag = ""
      pendingTagPaths = []
      var d = key - Qt.Key_1
      if (d >= 0 && d < tagDefs.length) setTagOnSelection(tagDefs[d].name, tagPaths.length > 0 ? tagPaths : null)
      else status = ""
      event.accepted = true
      return
    }
    if (pendingTrash) {
      pendingTrash = false
      if (key === Qt.Key_D) trashSelected()
      else status = ""
      event.accepted = true
      return
    }

    if (ctrl && key === Qt.Key_1) { setView("list"); event.accepted = true; return }
    if (ctrl && key === Qt.Key_2) { setView("columns"); event.accepted = true; return }
    if (ctrl && key === Qt.Key_3) { setView("grid"); event.accepted = true; return }
    if (ctrl && key === Qt.Key_4) { setView("dual"); event.accepted = true; return }
    if (ctrl && shift && key === Qt.Key_N) { startInput("mkdir", ""); event.accepted = true; return }
    if (ctrl && shift && key === Qt.Key_C) { copyPath(); event.accepted = true; return }
    if (ctrl && shift && key === Qt.Key_T) { openTerminal(); event.accepted = true; return }
    if (ctrl && key === Qt.Key_T) { openTerminalTab(); event.accepted = true; return }
    if (ctrl && key === Qt.Key_W) { closeTab(); event.accepted = true; return }
    if (ctrl && key === Qt.Key_Tab) { selectTab((tabIndex + 1) % Math.max(1, tabs.length)); event.accepted = true; return }
    if (ctrl && key === Qt.Key_B) { sidebarOn = !sidebarOn; event.accepted = true; return }
    if (ctrl && key === Qt.Key_L) { startPathEdit(); event.accepted = true; return }
    if (ctrl && key === Qt.Key_F) { openSearch("name"); event.accepted = true; return }
    if (ctrl && key === Qt.Key_G) { openSearch("content"); event.accepted = true; return }
    if (ctrl && key === Qt.Key_Z) { undoLast(); event.accepted = true; return }
    if (ctrl && key === Qt.Key_C) { copyToClipboard(false); event.accepted = true; return }
    if (ctrl && key === Qt.Key_X) { copyToClipboard(true); event.accepted = true; return }
    if (ctrl && key === Qt.Key_V) { paste(); event.accepted = true; return }
    if (alt && key === Qt.Key_Left) { back(); event.accepted = true; return }
    if (alt && key === Qt.Key_Right) { forward(); event.accepted = true; return }

    if (key === Qt.Key_F2) { startInput("rename", current ? current.name : ""); event.accepted = true; return }
    if (key === Qt.Key_Delete) { trashSelected(); event.accepted = true; return }
    if (key === Qt.Key_Period) { showHidden = !showHidden; rebuild(); event.accepted = true; return }
    if (key === Qt.Key_Question || (shift && key === Qt.Key_Slash)) { keySheet = true; event.accepted = true; return }
    if (key === Qt.Key_Slash) { startInput("filter", query); event.accepted = true; return }
    if (key === Qt.Key_Colon || (shift && key === Qt.Key_Semicolon)) { startPathEdit(); event.accepted = true; return }
    if (key === Qt.Key_M && !shift) { openMenu(); event.accepted = true; return }
    if (key === Qt.Key_T) {
      if (shift) {
        pendingTag = "key"
        status = "Tag: 1 red · 2 orange · 3 yellow · 4 green · 5 blue · 6 purple · 7 gray"
      } else openTab(currentPath || home)
      event.accepted = true
      return
    }
    if (key === Qt.Key_W) { closeTab(); event.accepted = true; return }
    if (key === Qt.Key_F) { openSearch("name"); event.accepted = true; return }
    if (key >= Qt.Key_1 && key <= Qt.Key_9) { selectTab(key - Qt.Key_1); event.accepted = true; return }
    if (key === Qt.Key_V) { togglePick(); event.accepted = true; return }
    if (key === Qt.Key_Y) { copyToClipboard(false); event.accepted = true; return }
    if (key === Qt.Key_X) { copyToClipboard(true); event.accepted = true; return }
    if (key === Qt.Key_P) { paste(); event.accepted = true; return }
    if (key === Qt.Key_R) { startInput("rename", current ? current.name : ""); event.accepted = true; return }
    if (key === Qt.Key_D) { pendingTrash = true; status = "Press d again to move to Trash"; event.accepted = true; return }
    if (key === Qt.Key_Z) { undoLast(); event.accepted = true; return }
    if (key === Qt.Key_S) { sort = Browse.nextSort(sort); rebuild(); status = "Sort: " + sort; event.accepted = true; return }

    if (focusArea === "places") {
      if (key === Qt.Key_J || key === Qt.Key_Down) { placeCursor = Math.min(places.length - 1, placeCursor + 1); event.accepted = true; return }
      if (key === Qt.Key_K || key === Qt.Key_Up) { placeCursor = Math.max(0, placeCursor - 1); event.accepted = true; return }
      if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_L) {
        if (places[placeCursor]) openPlace(places[placeCursor])
        event.accepted = true
        return
      }
      if (key === Qt.Key_Right || key === Qt.Key_Tab || key === Qt.Key_H || key === Qt.Key_Escape || key === Qt.Key_Q) {
        if (key === Qt.Key_Q) close()
        else focusArea = "list"
        event.accepted = true
        return
      }
      return
    }

    if (view === "dual" && activePane === "right") {
      if (key === Qt.Key_J || key === Qt.Key_Down) { movePane2(1); event.accepted = true; return }
      if (key === Qt.Key_K || key === Qt.Key_Up) { movePane2(-1); event.accepted = true; return }
      if (key === Qt.Key_H || key === Qt.Key_Backspace) { goPane2(Browse.parent(pane2Path)); event.accepted = true; return }
      if (key === Qt.Key_L || key === Qt.Key_Return || key === Qt.Key_Enter) { activatePane2(); event.accepted = true; return }
      if (key === Qt.Key_Tab) { activePane = "left"; event.accepted = true; return }
      if (key === Qt.Key_Space) { quickLook = true; event.accepted = true; return }
      if (key === Qt.Key_Q) close()
      event.accepted = true
      return
    }

    if (shift && (key === Qt.Key_Down || key === Qt.Key_J)) {
      if (listRows.length > 0) extendPick(Math.min(listRows.length - 1, cursor + 1))
      event.accepted = true
      return
    }
    if (shift && (key === Qt.Key_Up || key === Qt.Key_K)) {
      if (listRows.length > 0) extendPick(Math.max(0, cursor - 1))
      event.accepted = true
      return
    }
    if (key === Qt.Key_J || key === Qt.Key_Down) { move(1); event.accepted = true; return }
    if (key === Qt.Key_K || key === Qt.Key_Up) { move(-1); event.accepted = true; return }
    if (key === Qt.Key_Home) { cursor = 0; revealCursor(); loadColumn2(); showPreview(); event.accepted = true; return }
    if (key === Qt.Key_End) { cursor = Math.max(0, listRows.length - 1); revealCursor(); loadColumn2(); showPreview(); event.accepted = true; return }
    if (key === Qt.Key_PageDown) { move(10); event.accepted = true; return }
    if (key === Qt.Key_PageUp) { move(-10); event.accepted = true; return }
    if (key === Qt.Key_L || key === Qt.Key_Return || key === Qt.Key_Enter) { activate(); event.accepted = true; return }
    if (key === Qt.Key_H || key === Qt.Key_Backspace) { upFolder(); event.accepted = true; return }
    if (key === Qt.Key_Space) { quickLook = true; event.accepted = true; return }
    if (key === Qt.Key_Tab) {
      if (view === "dual") activePane = "right"
      else focusArea = "places"
      event.accepted = true
      return
    }
    if (key === Qt.Key_Escape) {
      if (pickedCount > 0 || query !== "") {
        clearPicks()
        if (query !== "") { query = ""; rebuild() }
        status = ""
      } else close()
      event.accepted = true
      return
    }
    if (key === Qt.Key_Q) { close(); event.accepted = true; return }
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
    if (mode === "terminal") openTerminalTab()
  }

  function openAt(path) {
    if (!path) path = home
    if (tabs.length === 0) openTab(path)
    else go(path)
    card.forceActiveFocus()
  }

  function close() {
    opened = false
    flushSession()
    quickLook = false
    keySheet = false
    menuOpen = false
    menuPinPath = ""
    menuPinIsDir = false
    pendingTagPaths = []
    renameTargetPath = ""
    sendOpen = false
    sendPeers = []
    sendPaths = []
    sendMessage = ""
    sendScanning = false
    if (searchOpen) searchOpen = false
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
        root.basePlaces = [{ name: "Home", path: root.home, icon: "\uf015", kind: "place", isDir: true }]
        root.refreshPlaces()
        root.pinsFile = root.home + "/.local/share/vantageexplorer/pins.json"
        pinsLoad.command = ["cat", root.pinsFile]
        pinsLoad.running = true
        root.tagsFile = root.home + "/.local/share/vantageexplorer/tags.json"
        tagsLoad.command = ["cat", root.tagsFile]
        tagsLoad.running = true
        root.sessionFile = root.home + "/.local/share/vantageexplorer/session.json"
        sessionLoad.command = ["cat", root.sessionFile]
        sessionLoad.running = true
        placesProc.running = true
      }
    }
  }

  Process {
    id: placesProc
    command: ["sh", "-c",
      "printf 'Home\\t%s\\n' \"$HOME\"; for d in Downloads Documents Music Pictures Videos; do [ -d \"$HOME/$d\" ] && printf '%s\\t%s\\n' \"$d\" \"$HOME/$d\"; done; [ -d \"$HOME/Projects\" ] && printf 'Projects\\t%s\\n' \"$HOME/Projects\"; [ -d \"$HOME/.local/share/Trash/files\" ] && printf 'Trash\\t%s\\n' \"$HOME/.local/share/Trash/files\""]
    stdout: StdioCollector {
      onStreamFinished: {
        root.applyBasePlaces(this.text)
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

  Process { id: copyProc; command: ["true"] }
  Process { id: pinsLoad; command: ["true"]; stdout: StdioCollector { onStreamFinished: root.applyPins(this.text) } }
  Process { id: pinsWrite; command: ["true"] }
  Process { id: tagsLoad; command: ["true"]; stdout: StdioCollector { onStreamFinished: root.applyTags(this.text) } }
  Process { id: tagsWrite; command: ["true"] }
  Process { id: listProc; command: ["true"]; stdout: StdioCollector { onStreamFinished: root.applyListing(this.text) } }
  Process { id: list2Proc; command: ["true"]; stdout: StdioCollector { onStreamFinished: root.applyListing2(this.text) } }
  Process { id: col2Proc; command: ["true"]; stdout: StdioCollector { onStreamFinished: root.applyListingCol2(this.text) } }
  Process { id: actionProc; onExited: function (code) { root.afterAction(code) } }
  Process { id: launcher; command: ["true"] }

  Process {
    id: localSendPeersProc
    command: ["true"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.parseLocalSendPeers(this.text) }
  }

  Process {
    id: localSendProc
    command: ["true"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.finishLocalSendText(this.text) }
  }

  Process {
    id: thumbProc
    property string thumbFile: ""
    command: ["true"]
    onExited: function (code) {
      if (code === 0) root.previewThumb = "file://" + thumbProc.thumbFile + "?v=" + root.thumbSeq
    }
  }

  Process {
    id: textProc
    command: ["true"]
    stdout: StdioCollector { onStreamFinished: root.previewText = this.text }
  }

  Process {
    id: mimeProc
    command: ["true"]
    stdout: StdioCollector { onStreamFinished: root.previewMime = this.text.trim() }
  }

  Process {
    id: searchProc
    command: ["true"]
    stdout: StdioCollector { onStreamFinished: root.applySearch(this.text) }
  }

  Process {
    id: spaceProc
    command: ["true"]
    stdout: StdioCollector { onStreamFinished: root.applyFreeSpace(this.text) }
  }

  Process {
    id: undoCheckProc
    command: ["true"]
    onExited: function (code) { root.applyUndoCheck(code) }
  }

  Process {
    id: pathCheckProc
    command: ["true"]
    onExited: function (code) { root.applyPathCheck(code) }
  }

  Process {
    id: existsProc
    command: ["true"]
    onExited: function (code) { root.applyMoveMany(code) }
  }

  Process {
    id: renameCheckProc
    command: ["true"]
    onExited: function (code) { root.applyRenameCheck(code) }
  }

  Process {
    id: sessionLoad
    command: ["true"]
    stdout: StdioCollector { onStreamFinished: root.applySession(this.text) }
  }

  Process {
    id: sessionCheck
    command: ["true"]
    onExited: function (code) { root.afterSessionCheck(code) }
  }

  Process { id: sessionWrite; command: ["true"] }

  Timer { id: filterTimer; interval: 80; repeat: false; onTriggered: root.rebuild() }
  Timer { id: previewTimer; interval: 120; repeat: false; onTriggered: root.applyPreview() }
  Timer { id: sessionSaveTimer; interval: 500; repeat: false; onTriggered: root.writeSession() }
  Timer { id: searchTimer; interval: 150; repeat: false; onTriggered: root.runSearch() }

  // One Process per terminal tab in the text fallback, made with a component
  // so each session owns its own pty, collector and exit code.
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

  // ---- window ------------------------------------------------------------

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
    exclusiveZone: 0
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

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function (mouse) {
          if (root.menuOpen) { root.closeMenu(); return }
          if (root.sendOpen) { root.closeSend(); return }
          if (mouse.button === Qt.RightButton && root.opened && !root.terminalMode && !root.searchOpen
              && !root.quickLook && !root.keySheet) {
            root.openBackgroundMenu()
          } else if (mouse.button === Qt.LeftButton) card.forceActiveFocus()
        }
      }

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: Style.space(10)
        spacing: Style.space(4)

        // ---- path bar ----------------------------------------------------
        RowLayout {
          id: pathBar
          Layout.fillWidth: true
          Layout.fillHeight: false
          Layout.preferredHeight: Style.space(26)
          implicitHeight: Style.space(26)
          spacing: Style.space(1)

          Rectangle {
            Layout.preferredWidth: Style.space(22)
            Layout.preferredHeight: Style.space(22)
            radius: Style.space(4)
            color: backMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.1) : "transparent"
            Text {
              anchors.centerIn: parent
              text: "\uf060"
              color: Util.alpha(Commons.Color.popups.text, root.histAt > 0 ? 0.75 : 0.25)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
            MouseArea { id: backMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.back() }
          }

          Rectangle {
            Layout.preferredWidth: Style.space(22)
            Layout.preferredHeight: Style.space(22)
            radius: Style.space(4)
            color: fwdMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.1) : "transparent"
            Text {
              anchors.centerIn: parent
              text: "\uf061"
              color: Util.alpha(Commons.Color.popups.text, root.histAt < root.hist.length - 1 ? 0.75 : 0.25)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
            MouseArea { id: fwdMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.forward() }
          }

          // Breadcrumbs: every piece opens the folder it names.
          Flickable {
            id: crumbFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: crumbs.width
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            onWidthChanged: root.scrollCrumbs()
            onContentWidthChanged: root.scrollCrumbs()

            Row {
              id: crumbs
              height: crumbFlick.height
              spacing: 0

              Repeater {
                model: root.pathParts(root.currentPath)

                Row {
                  required property var modelData
                  required property int index
                  height: crumbs.height

                  Text {
                    visible: index > 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: " / "
                    color: Util.alpha(Commons.Color.popups.text, 0.3)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  Rectangle {
                    width: crumbLabel.implicitWidth + Style.space(8)
                    height: parent.height
                    radius: Style.space(4)
                    color: crumbMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.08) : "transparent"
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                      id: crumbLabel
                      anchors.centerIn: parent
                      text: modelData.name
                      color: index === root.pathParts(root.currentPath).length - 1
                        ? Commons.Color.popups.text
                        : Util.alpha(Commons.Color.popups.text, 0.62)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      font.bold: index === root.pathParts(root.currentPath).length - 1
                    }

                    MouseArea {
                      id: crumbMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      onClicked: root.go(modelData.path)
                    }
                  }
                }
              }
            }
          }

          // New tab and the terminal tab.
          Rectangle {
            Layout.preferredWidth: Style.space(22)
            Layout.preferredHeight: Style.space(22)
            radius: Style.space(4)
            color: plusMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.1) : "transparent"
            Text {
              anchors.centerIn: parent
              text: "\uf067"
              color: Util.alpha(Commons.Color.popups.text, 0.55)
              font.family: Style.font.family
              font.pixelSize: Math.round(Style.font.caption * 0.85)
            }
            MouseArea { id: plusMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.openTab(root.currentPath || root.home) }
          }

          Rectangle {
            Layout.preferredWidth: Style.space(22)
            Layout.preferredHeight: Style.space(22)
            radius: Style.space(4)
            color: termBtnMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.1) : "transparent"
            Text {
              anchors.centerIn: parent
              text: "\uf120"
              color: root.terminalMode ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.55)
              font.family: Style.font.family
              font.pixelSize: Math.round(Style.font.caption * 0.9)
            }
            MouseArea { id: termBtnMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.openTerminalTab() }
          }

          Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: Style.space(16)
            Layout.leftMargin: Style.space(4)
            Layout.rightMargin: Style.space(4)
            color: Util.alpha(Commons.Color.popups.border, 0.5)
          }

          // The four view buttons.
          Repeater {
            model: [
              { v: "list", icon: "\uf03a" },
              { v: "columns", icon: "\uf0db" },
              { v: "grid", icon: "\uf009" },
              { v: "dual", icon: "\uf0c9" }
            ]

            Rectangle {
              required property var modelData
              readonly property bool on: root.view === modelData.v
              Layout.preferredWidth: Style.space(22)
              Layout.preferredHeight: Style.space(22)
              radius: Style.space(4)
              color: on ? Util.alpha(Commons.Color.accent, 0.24)
                : viewMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.1) : "transparent"
              Text {
                anchors.centerIn: parent
                text: modelData.icon
                color: on ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.6)
                font.family: Style.font.family
                font.pixelSize: Math.round(Style.font.caption * 0.9)
              }
              MouseArea { id: viewMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.setView(modelData.v) }
            }
          }
        }

        // ---- tab strip ---------------------------------------------------
        RowLayout {
          id: tabStrip
          visible: root.totalTabs > 1
          Layout.fillWidth: true
          Layout.fillHeight: false
          Layout.preferredHeight: visible ? root.tabStripHeight : 0
          implicitHeight: visible ? root.tabStripHeight : 0
          spacing: Style.space(2)

          Flickable {
            id: tabFlick
            Layout.fillWidth: true
            Layout.preferredHeight: Style.space(24)
            contentWidth: tabRow.width
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Row {
              id: tabRow
              spacing: Style.space(2)

              Repeater {
                model: root.tabs

                Rectangle {
                  required property var modelData
                  required property int index
                  readonly property bool active: index === root.tabIndex && !root.terminalMode
                  width: root.tabWidthFor(root.totalTabs)
                  height: Style.space(24)
                  radius: Style.space(4)
                  color: active ? Util.alpha(Commons.Color.accent, 0.16)
                    : foldMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.07) : "transparent"

                  Rectangle {
                    visible: active
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Style.space(4)
                    anchors.rightMargin: Style.space(4)
                    height: 2
                    radius: 1
                    color: Commons.Color.accent
                  }

                  Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(6)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\uf07b"
                    color: active ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.4)
                    font.family: Style.font.family
                    font.pixelSize: Math.round(Style.font.caption * 0.85)
                  }

                  Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(20)
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(18)
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.title
                    elide: Text.ElideRight
                    color: active ? Commons.Color.popups.text : Util.alpha(Commons.Color.popups.text, 0.6)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  Text {
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(4)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "×"
                    color: foldClose.containsMouse ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.4)
                    font.family: Style.font.family
                    font.pixelSize: Math.round(Style.font.caption * 0.85)

                    MouseArea {
                      id: foldClose
                      anchors.fill: parent
                      anchors.margins: -Style.space(4)
                      hoverEnabled: true
                      onClicked: root.closeTabAt(index)
                    }
                  }

                  MouseArea {
                    id: foldMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: function (mouse) {
                      if (mouse.x > width - Style.space(22)) root.closeTabAt(index)
                      else root.selectTab(index)
                    }
                  }
                }
              }

              Repeater {
                model: root.termSessions

                Rectangle {
                  required property var modelData
                  required property int index
                  readonly property bool active: index === root.termIndex
                  width: root.tabWidthFor(root.totalTabs)
                  height: Style.space(24)
                  radius: Style.space(4)
                  color: active ? Util.alpha(Commons.Color.accent, 0.16)
                    : termTabMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.07) : "transparent"

                  Rectangle {
                    visible: active
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Style.space(4)
                    anchors.rightMargin: Style.space(4)
                    height: 2
                    radius: 1
                    color: Commons.Color.accent
                  }

                  Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(6)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\uf120"
                    color: active ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.4)
                    font.family: Style.font.family
                    font.pixelSize: Math.round(Style.font.caption * 0.85)
                  }

                  Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(20)
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(18)
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.title
                    elide: Text.ElideRight
                    color: active ? Commons.Color.popups.text : Util.alpha(Commons.Color.popups.text, 0.6)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  Text {
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(4)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "×"
                    color: termClose.containsMouse ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.4)
                    font.family: Style.font.family
                    font.pixelSize: Math.round(Style.font.caption * 0.85)

                    MouseArea {
                      id: termClose
                      anchors.fill: parent
                      anchors.margins: -Style.space(4)
                      hoverEnabled: true
                      onClicked: root.closeTerminalAt(index)
                    }
                  }

                  MouseArea {
                    id: termTabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: function (mouse) {
                      if (mouse.x > width - Style.space(22)) root.closeTerminalAt(index)
                      else { root.termIndex = index; root.showTermSession(); root.focusTermInput() }
                    }
                  }
                }
              }
            }
          }

          Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: Style.space(16)
            color: Util.alpha(Commons.Color.popups.border, 0.5)
          }
        }

        // ---- body --------------------------------------------------------
        Item {
          Layout.fillWidth: true
          Layout.fillHeight: true

          // Folder views and the rail.
          RowLayout {
            id: bodyRow
            anchors.fill: parent
            spacing: Style.space(6)
            visible: !root.terminalMode && !root.searchOpen

            // ---- rail ----------------------------------------------------
            Rectangle {
              id: rail
              visible: root.sidebarOn
              Layout.preferredWidth: root.sidebarOn ? Style.space(102) : 0
              Layout.fillHeight: true
              color: "transparent"

              ColumnLayout {
                anchors.fill: parent
                spacing: Style.space(2)

                Text {
                  visible: root.pins.length > 0
                  Layout.leftMargin: Style.space(6)
                  Layout.topMargin: Style.space(2)
                  text: "PINNED"
                  color: Util.alpha(Commons.Color.popups.text, 0.38)
                  font.family: Style.font.family
                  font.pixelSize: Math.round(Style.font.caption * 0.8)
                  font.letterSpacing: 1
                }

                ListView {
                  id: pinList
                  visible: root.pins.length > 0
                  Layout.fillWidth: true
                  Layout.preferredHeight: visible ? root.pins.length * root.placeHeight : 0
                  model: root.pins
                  interactive: false
                  clip: true

                  delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool active: root.currentPath === modelData.path && !root.terminalMode
                    width: pinList.width
                    height: root.placeHeight
                    radius: Style.space(4)
                    color: root.placeDropped(index, "pins") ? Util.alpha(Commons.Color.accent, 0.45)
                      : root.placeSelected(index, "pins") ? Util.alpha(Commons.Color.accent, 0.24)
                      : active ? Util.alpha(Commons.Color.accent, 0.14)
                      : pinMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.06) : "transparent"

                    Rectangle {
                      visible: root.placeSelected(index, "pins")
                      anchors.left: parent.left
                      anchors.verticalCenter: parent.verticalCenter
                      width: 2
                      height: parent.height - 8
                      radius: 1
                      color: Commons.Color.accent
                    }

                    Text {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(6)
                      anchors.verticalCenter: parent.verticalCenter
                      text: root.iconForEntry(modelData)
                      color: modelData.isDir ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.55)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }

                    Text {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(22)
                      anchors.right: parent.right
                      anchors.rightMargin: Style.space(4)
                      anchors.verticalCenter: parent.verticalCenter
                      text: modelData.name
                      elide: Text.ElideRight
                      color: root.currentPath === modelData.path ? Commons.Color.popups.text : Util.alpha(Commons.Color.popups.text, 0.78)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }

                    MouseArea {
                      id: pinMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      acceptedButtons: Qt.LeftButton | Qt.RightButton
                      onClicked: function (mouse) {
                        root.placeCursor = root.placeIndexIn("pins", index)
                        if (mouse.button === Qt.RightButton) { root.openItemMenu(modelData, "pin"); return }
                        root.focusArea = "list"
                        root.openPlace(modelData)
                      }
                    }
                  }
                }

                Text {
                  Layout.leftMargin: Style.space(6)
                  Layout.topMargin: Style.space(2)
                  text: "PLACES"
                  color: Util.alpha(Commons.Color.popups.text, 0.38)
                  font.family: Style.font.family
                  font.pixelSize: Math.round(Style.font.caption * 0.8)
                  font.letterSpacing: 1
                }

                ListView {
                  id: placeList
                  Layout.fillWidth: true
                  Layout.preferredHeight: root.basePlaces.length * root.placeHeight
                  model: root.basePlaces
                  interactive: false
                  clip: true

                  delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool active: root.currentPath === modelData.path && !root.terminalMode
                    width: placeList.width
                    height: root.placeHeight
                    radius: Style.space(4)
                    color: root.placeDropped(index, "places") ? Util.alpha(Commons.Color.accent, 0.45)
                      : root.placeSelected(index, "places") ? Util.alpha(Commons.Color.accent, 0.24)
                      : active ? Util.alpha(Commons.Color.accent, 0.14)
                      : placeMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.06) : "transparent"

                    Rectangle {
                      visible: root.placeSelected(index, "places")
                      anchors.left: parent.left
                      anchors.verticalCenter: parent.verticalCenter
                      width: 2
                      height: parent.height - 8
                      radius: 1
                      color: Commons.Color.accent
                    }

                    Text {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(6)
                      anchors.verticalCenter: parent.verticalCenter
                      text: modelData.icon
                      color: root.currentPath === modelData.path ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.55)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }

                    Text {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(22)
                      anchors.right: parent.right
                      anchors.rightMargin: Style.space(4)
                      anchors.verticalCenter: parent.verticalCenter
                      text: modelData.name
                      elide: Text.ElideRight
                      color: root.currentPath === modelData.path ? Commons.Color.popups.text : Util.alpha(Commons.Color.popups.text, 0.78)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }

                    MouseArea {
                      id: placeMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      acceptedButtons: Qt.LeftButton | Qt.RightButton
                      onClicked: function (mouse) {
                        root.placeCursor = root.placeIndexIn("places", index)
                        if (mouse.button === Qt.RightButton) { root.openItemMenu(modelData, "place"); return }
                        root.focusArea = "list"
                        root.openPlace(modelData)
                      }
                    }
                  }
                }

                Text {
                  visible: root.mountPlaces.length > 0
                  Layout.leftMargin: Style.space(6)
                  Layout.topMargin: Style.space(4)
                  text: "DEVICES"
                  color: Util.alpha(Commons.Color.popups.text, 0.38)
                  font.family: Style.font.family
                  font.pixelSize: Math.round(Style.font.caption * 0.8)
                  font.letterSpacing: 1
                }

                ListView {
                  id: deviceList
                  visible: root.mountPlaces.length > 0
                  Layout.fillWidth: true
                  Layout.preferredHeight: root.mountPlaces.length * root.placeHeight
                  model: root.mountPlaces
                  interactive: false
                  clip: true

                  delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool active: root.currentPath === modelData.path
                    width: deviceList.width
                    height: root.placeHeight
                    radius: Style.space(4)
                    color: root.placeDropped(index, "devices") ? Util.alpha(Commons.Color.accent, 0.45)
                      : root.placeSelected(index, "devices") ? Util.alpha(Commons.Color.accent, 0.24)
                      : active ? Util.alpha(Commons.Color.accent, 0.14)
                      : deviceMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.06) : "transparent"

                    Text {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(6)
                      anchors.verticalCenter: parent.verticalCenter
                      text: modelData.icon
                      color: Util.alpha(Commons.Color.popups.text, 0.55)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }

                    Text {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(22)
                      anchors.right: parent.right
                      anchors.rightMargin: Style.space(4)
                      anchors.verticalCenter: parent.verticalCenter
                      text: modelData.name
                      elide: Text.ElideRight
                      color: Util.alpha(Commons.Color.popups.text, 0.78)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }

                    MouseArea {
                      id: deviceMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      acceptedButtons: Qt.LeftButton | Qt.RightButton
                      onClicked: function (mouse) {
                        root.placeCursor = root.placeIndexIn("devices", index)
                        if (mouse.button === Qt.RightButton) { root.openItemMenu(modelData, "device"); return }
                        root.focusArea = "list"
                        root.openPlace(modelData)
                      }
                    }
                  }
                }

                Item { Layout.fillHeight: true }
              }
            }

            // ---- views ---------------------------------------------------
            RowLayout {
              id: viewRow
              Layout.fillWidth: true
              Layout.fillHeight: true
              spacing: Style.space(6)

              // List view (also the first column of columns and dual views).
              ListView {
                id: list
                visible: root.view === "list" || root.view === "columns" || root.view === "dual"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: root.view === "columns" ? Style.space(170) : 0
                model: root.listRows
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                spacing: 0

                delegate: Rectangle {
                  id: row
                  required property var modelData
                  required property int index
                  readonly property bool active: index === root.cursor
                  readonly property string path: root.rowPath(modelData)
                  readonly property string tagCol: root.tagColor(path)
                  width: list.width
                  height: root.rowHeight
                  radius: Style.space(4)
                  color: root.dropRow === index && root.dragging ? Util.alpha(Commons.Color.accent, 0.38)
                    : active ? Util.alpha(Commons.Color.accent, 0.22)
                    : rowMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.06) : "transparent"

                  Rectangle {
                    visible: row.active
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2
                    height: parent.height - 8
                    radius: 1
                    color: Commons.Color.accent
                  }

                  Text {
                    id: rowIcon
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.iconForEntry(row.modelData)
                    color: row.modelData.isDir ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.55)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  Text {
                    id: rowTime
                    visible: root.view !== "columns" && root.view !== "dual"
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Style.space(98)
                    horizontalAlignment: Text.AlignRight
                    text: Browse.time(row.modelData.mtime)
                    elide: Text.ElideRight
                    color: Util.alpha(Commons.Color.popups.text, 0.42)
                    font.family: Style.font.family
                    font.pixelSize: Math.round(Style.font.caption * 0.88)
                  }

                  Text {
                    id: rowSize
                    visible: root.view !== "columns" && root.view !== "dual"
                    anchors.right: rowTime.left
                    anchors.rightMargin: Style.space(6)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Style.space(46)
                    horizontalAlignment: Text.AlignRight
                    text: row.modelData.isDir ? "" : Browse.size(row.modelData.size)
                    color: Util.alpha(Commons.Color.popups.text, 0.5)
                    font.family: Style.font.family
                    font.pixelSize: Math.round(Style.font.caption * 0.88)
                  }

                  Rectangle {
                    visible: row.tagCol !== ""
                    anchors.right: rowSize.left
                    anchors.rightMargin: Style.space(4)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: row.tagCol
                  }

                  Text {
                    anchors.left: rowIcon.right
                    anchors.leftMargin: Style.space(7)
                    anchors.right: (root.view === "columns" || root.view === "dual") ? parent.right : rowSize.left
                    anchors.rightMargin: (root.view === "columns" || root.view === "dual") ? Style.space(4) : Style.space(14)
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.name
                    elide: Text.ElideRight
                    color: row.modelData.hidden ? Util.alpha(Commons.Color.popups.text, 0.45) : Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    property point pressPos: Qt.point(0, 0)
                    onClicked: function (mouse) {
                      root.cursor = index
                      root.loadColumn2()
                      root.showPreview()
                      if (mouse.button === Qt.RightButton) {
                        if (root.pickedCount > 0 && root.picked[row.path] !== true) root.clearPicks()
                        root.openMenu()
                      }
                    }
                    onDoubleClicked: function (mouse) {
                      if (mouse.button === Qt.RightButton) return
                      root.cursor = index
                      root.activate()
                    }
                    onPressed: function (m) {
                      if (m.button === Qt.RightButton) return
                      root.cursor = index
                      root.loadColumn2()
                      root.showPreview()
                      pressPos = Qt.point(m.x, m.y)
                    }
                    onPositionChanged: function (m) {
                      if (!pressed || (m.buttons & Qt.LeftButton) === 0) return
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

              // Columns view: the children of the selected folder.
              ListView {
                id: col2List
                visible: root.view === "columns"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: visible ? Style.space(120) : 0
                model: root.col2Rows
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                  required property var modelData
                  width: col2List.width
                  height: root.rowHeight
                  radius: Style.space(4)
                  color: col2Mouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.06) : "transparent"

                  Text {
                    id: col2Icon
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(6)
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.iconForEntry(modelData)
                    color: modelData.isDir ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.5)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  Text {
                    anchors.left: col2Icon.right
                    anchors.leftMargin: Style.space(6)
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(4)
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name
                    elide: Text.ElideRight
                    color: Util.alpha(Commons.Color.popups.text, 0.8)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  MouseArea {
                    id: col2Mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function (mouse) {
                      if (mouse.button === Qt.RightButton) {
                        var p = Browse.join(root.col2Path, modelData.name)
                        root.openItemMenu({ path: p, name: modelData.name, isDir: modelData.isDir === true }, "col2")
                      }
                    }
                    onDoubleClicked: function (mouse) {
                      if (mouse.button === Qt.RightButton) return
                      var p = Browse.join(root.col2Path, modelData.name)
                      if (modelData.isDir) root.go(p)
                      else root.openFile(p)
                    }
                  }
                }
              }

              // Columns view: preview beside the columns.
              Rectangle {
                visible: root.view === "columns"
                Layout.preferredWidth: visible ? Style.space(148) : 0
                Layout.fillHeight: true
                color: "transparent"
                border.width: 1
                border.color: Util.alpha(Commons.Color.popups.border, 0.35)
                radius: Style.space(5)
                clip: true

                ColumnLayout {
                  anchors.fill: parent
                  anchors.margins: Style.space(6)
                  spacing: Style.space(4)

                  Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Image {
                      visible: root.previewKind === "image" && root.previewImage !== ""
                      anchors.fill: parent
                      source: root.previewImage
                      asynchronous: true
                      cache: false
                      fillMode: Image.PreserveAspectFit
                      onStatusChanged: if (status === Image.Error) root.previewKind = "failed"
                    }

                    Image {
                      visible: root.previewKind === "video" && root.previewThumb !== ""
                      anchors.fill: parent
                      source: root.previewThumb
                      asynchronous: true
                      cache: false
                      fillMode: Image.PreserveAspectFit
                    }

                    Flickable {
                      visible: root.previewKind === "text"
                      anchors.fill: parent
                      clip: true
                      contentWidth: width
                      contentHeight: colText.height
                      boundsBehavior: Flickable.StopAtBounds

                      Text {
                        id: colText
                        width: parent.width
                        text: root.previewText === "" ? "loading…" : root.previewText
                        color: Util.alpha(Commons.Color.popups.text, 0.85)
                        font.family: Style.font.family
                        font.pixelSize: Math.round(Style.font.caption * 0.9)
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                      }
                    }

                    Column {
                      visible: root.previewKind === "folder"
                      anchors.centerIn: parent
                      spacing: Style.space(4)
                      width: parent.width

                      Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "\uf07b"
                        color: Util.alpha(Commons.Color.accent, 0.7)
                        font.family: Style.font.family
                        font.pixelSize: Style.font.title * 2
                      }
                    }

                    Text {
                      visible: root.previewKind === "unknown" || root.previewKind === "video"
                      anchors.centerIn: parent
                      width: parent.width
                      horizontalAlignment: Text.AlignHCenter
                      wrapMode: Text.Wrap
                      text: root.previewKind === "video"
                        ? "video"
                        : (root.previewMime !== "" ? root.previewMime : "No preview")
                      color: Util.alpha(Commons.Color.popups.text, 0.45)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }

                    Text {
                      visible: root.previewKind === "" || root.previewKind === "failed"
                      anchors.centerIn: parent
                      width: parent.width
                      horizontalAlignment: Text.AlignHCenter
                      wrapMode: Text.Wrap
                      text: root.previewKind === "failed" ? "Cannot preview this file" : "No preview"
                      color: Util.alpha(Commons.Color.popups.text, 0.4)
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }
                  }

                  Text {
                    Layout.fillWidth: true
                    text: root.current ? root.current.name : ""
                    elide: Text.ElideMiddle
                    color: Util.alpha(Commons.Color.popups.text, 0.85)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    font.bold: true
                  }

                  Text {
                    Layout.fillWidth: true
                    text: root.factsLine(root.current)
                    elide: Text.ElideRight
                    color: Util.alpha(Commons.Color.popups.text, 0.42)
                    font.family: Style.font.family
                    font.pixelSize: Math.round(Style.font.caption * 0.85)
                  }
                }
              }

              // Dual pane: the second folder.
              Rectangle {
                visible: root.view === "dual"
                Layout.preferredWidth: visible ? 1 : 0
                Layout.fillHeight: true
                color: Util.alpha(Commons.Color.popups.border, 0.45)
              }

              ListView {
                id: list2
                visible: root.view === "dual"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 0
                model: root.pane2Rows
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                  id: row2
                  required property var modelData
                  required property int index
                  readonly property bool active: index === root.pane2Cursor && root.activePane === "right"
                  width: list2.width
                  height: root.rowHeight
                  radius: Style.space(4)
                  color: active ? Util.alpha(Commons.Color.accent, 0.22)
                    : row2Mouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.06) : "transparent"

                  Rectangle {
                    visible: row2.active
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2
                    height: parent.height - 8
                    radius: 1
                    color: Commons.Color.accent
                  }

                  Text {
                    id: row2Icon
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(6)
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.iconForEntry(row2.modelData)
                    color: row2.modelData.isDir ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.55)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  Text {
                    id: row2Size
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(6)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Style.space(44)
                    horizontalAlignment: Text.AlignRight
                    text: row2.modelData.isDir ? "" : Browse.size(row2.modelData.size)
                    color: Util.alpha(Commons.Color.popups.text, 0.5)
                    font.family: Style.font.family
                    font.pixelSize: Math.round(Style.font.caption * 0.88)
                  }

                  Text {
                    anchors.left: row2Icon.right
                    anchors.leftMargin: Style.space(6)
                    anchors.right: row2Size.left
                    anchors.rightMargin: Style.space(6)
                    anchors.verticalCenter: parent.verticalCenter
                    text: row2.modelData.name
                    elide: Text.ElideRight
                    color: row2.modelData.hidden ? Util.alpha(Commons.Color.popups.text, 0.45) : Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  MouseArea {
                    id: row2Mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function (mouse) {
                      root.activePane = "right"
                      root.pane2Cursor = index
                      if (mouse.button === Qt.RightButton)
                        root.openItemMenu({ path: root.pane2PathOf(modelData), name: modelData.name, isDir: modelData.isDir === true }, "pane2")
                    }
                    onDoubleClicked: function (mouse) {
                      if (mouse.button === Qt.RightButton) return
                      root.pane2Cursor = index
                      root.activatePane2()
                    }
                  }
                }
              }

              // Grid view: thumbnails with the name below.
              GridView {
                id: grid
                visible: root.view === "grid"
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: root.listRows
                clip: true
                cellWidth: Math.max(Style.space(70), Math.floor(width / 4))
                cellHeight: cellWidth + Style.space(24)
                boundsBehavior: Flickable.StopAtBounds

                delegate: Item {
                  id: cell
                  required property var modelData
                  required property int index
                  readonly property bool active: index === root.cursor
                  readonly property string path: root.rowPath(modelData)
                  readonly property string tagCol: root.tagColor(path)
                  width: grid.cellWidth
                  height: grid.cellHeight

                  Rectangle {
                    id: tile
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: Style.space(5)
                    anchors.rightMargin: Style.space(5)
                    anchors.topMargin: Style.space(4)
                    height: width
                    radius: Style.space(5)
                    color: Util.alpha(Commons.Color.background, 0.5)
                    border.width: cell.active ? Math.max(1, Style.space(1)) : 1
                    border.color: cell.active ? Commons.Color.accent : Util.alpha(Commons.Color.popups.border, 0.3)
                    clip: true

                    Image {
                      visible: Browse.kindOf(cell.modelData.name) === "image" && !cell.modelData.isDir
                      anchors.fill: parent
                      anchors.margins: 2
                      source: visible ? "file://" + encodeURI(root.rowPath(cell.modelData)) : ""
                      asynchronous: true
                      cache: false
                      sourceSize.width: 160
                      sourceSize.height: 160
                      fillMode: Image.PreserveAspectCrop
                    }

                    Text {
                      visible: !(Browse.kindOf(cell.modelData.name) === "image" && !cell.modelData.isDir)
                      anchors.centerIn: parent
                      text: root.iconForEntry(cell.modelData)
                      color: cell.modelData.isDir ? Util.alpha(Commons.Color.accent, 0.85) : Util.alpha(Commons.Color.popups.text, 0.5)
                      font.family: Style.font.family
                      font.pixelSize: Math.round(Style.font.title * 1.6)
                    }

                    Rectangle {
                      visible: cell.tagCol !== ""
                      anchors.right: parent.right
                      anchors.top: parent.top
                      anchors.margins: Style.space(4)
                      width: 7
                      height: 7
                      radius: 3.5
                      color: cell.tagCol
                    }

                    MouseArea {
                      anchors.fill: parent
                      hoverEnabled: true
                      acceptedButtons: Qt.LeftButton | Qt.RightButton
                      onClicked: function (mouse) {
                        root.cursor = index
                        root.showPreview()
                        if (mouse.button === Qt.RightButton) {
                          if (root.pickedCount > 0 && root.picked[cell.path] !== true) root.clearPicks()
                          root.openMenu()
                        }
                      }
                      onDoubleClicked: function (mouse) {
                        if (mouse.button === Qt.RightButton) return
                        root.cursor = index
                        root.activate()
                      }
                    }
                  }

                  Text {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Style.space(3)
                    anchors.rightMargin: Style.space(3)
                    anchors.bottomMargin: Style.space(2)
                    horizontalAlignment: Text.AlignHCenter
                    text: cell.modelData.name
                    elide: Text.ElideMiddle
                    color: cell.active ? Commons.Color.popups.text : Util.alpha(Commons.Color.popups.text, 0.7)
                    font.family: Style.font.family
                    font.pixelSize: Math.round(Style.font.caption * 0.9)
                  }
                }
              }
            }
          }

          // ---- search view ---------------------------------------------
          ColumnLayout {
            visible: root.searchOpen
            anchors.fill: parent
            spacing: Style.space(4)

            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: Style.space(28)
              radius: Style.space(5)
              color: Util.alpha(Commons.Color.background, 0.85)
              border.width: 1
              border.color: Util.alpha(Commons.Color.accent, 0.6)

              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                text: root.searchMode === "content" ? "\uf002  inside files" : "\uf002"
                color: Commons.Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              TextInput {
                id: searchInput
                anchors.left: parent.left
                anchors.leftMargin: Style.space(30)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                color: Commons.Color.popups.text
                selectionColor: Util.alpha(Commons.Color.accent, 0.35)
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                onTextChanged: {
                  if (!root.searchOpen) return
                  root.searchQuery = text
                  searchTimer.restart()
                }
                onAccepted: root.activateSearch()
                Keys.onPressed: function (event) {
                  if (event.key === Qt.Key_Escape) {
                    root.closeSearch()
                    event.accepted = true
                  } else if (event.key === Qt.Key_Down) {
                    root.moveSearch(1)
                    event.accepted = true
                  } else if (event.key === Qt.Key_Up) {
                    root.moveSearch(-1)
                    event.accepted = true
                  }
                }

                Text {
                  visible: searchInput.text === ""
                  anchors.verticalCenter: parent.verticalCenter
                  text: root.searchMode === "content"
                    ? "Search inside the files here…"
                    : "Search names under this folder, or tag:red…"
                  color: Util.alpha(Commons.Color.popups.text, 0.35)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                }
              }
            }

            ListView {
              id: searchList
              Layout.fillWidth: true
              Layout.fillHeight: true
              model: root.searchRows
              clip: true
              boundsBehavior: Flickable.StopAtBounds

              delegate: Rectangle {
                required property var modelData
                required property int index
                readonly property bool active: index === root.searchCursor
                width: searchList.width
                height: root.rowHeight
                radius: Style.space(4)
                color: active ? Util.alpha(Commons.Color.accent, 0.22)
                  : searchMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.06) : "transparent"

                Text {
                  id: searchIcon
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  text: root.iconForEntry(modelData)
                  color: modelData.isDir ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.55)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }

                Text {
                  id: searchName
                  anchors.left: searchIcon.right
                  anchors.leftMargin: Style.space(7)
                  anchors.right: searchPath.left
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  text: modelData.name
                  elide: Text.ElideRight
                  color: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }

                Text {
                  id: searchPath
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  width: Math.min(Style.space(220), implicitWidth)
                  horizontalAlignment: Text.AlignRight
                  text: modelData.relPath === modelData.name ? "" : modelData.relPath
                  elide: Text.ElideMiddle
                  color: Util.alpha(Commons.Color.popups.text, 0.4)
                  font.family: Style.font.family
                  font.pixelSize: Math.round(Style.font.caption * 0.85)
                }

                MouseArea {
                  id: searchMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  acceptedButtons: Qt.LeftButton | Qt.RightButton
                  onClicked: function (mouse) {
                    root.searchCursor = index
                    if (mouse.button === Qt.RightButton) {
                      if (modelData.fullPath)
                        root.openItemMenu({ path: modelData.fullPath, name: modelData.name, isDir: modelData.isDir === true }, "search")
                    } else root.activateSearch()
                  }
                }
              }
            }
          }

          // ---- terminal pane -------------------------------------------
          Rectangle {
            id: termPane
            visible: root.terminalMode && !root.searchOpen
            anchors.fill: parent
            color: Util.alpha(Commons.Color.background, 0.55)
            radius: Style.space(6)
            border.width: 1
            border.color: Util.alpha(Commons.Color.popups.border, 0.5)
            clip: true

            ColumnLayout {
              anchors.fill: parent
              anchors.margins: Style.space(8)
              spacing: Style.space(4)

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

              // The real terminal, in its own file: if the Kwi module is
              // missing, only this loader fails and the text view stays.
              Loader {
                id: kwiLoader
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.kwiReady
                active: true
                asynchronous: false
                source: "KwiTerminal.qml"
                onStatusChanged: if (status === Loader.Ready) root.showTermSession()
              }
            }
          }

          // ---- quick look ----------------------------------------------
          Rectangle {
            visible: root.quickLook
            anchors.fill: parent
            z: 5
            radius: Style.space(6)
            color: Util.alpha(Commons.Color.background, 0.97)
            border.width: 1
            border.color: Util.alpha(Commons.Color.accent, 0.4)
            clip: true

            ColumnLayout {
              anchors.fill: parent
              anchors.margins: Style.space(12)
              spacing: Style.space(6)

              RowLayout {
                Layout.fillWidth: true
                spacing: Style.space(8)

                Text {
                  Layout.fillWidth: true
                  text: root.previewName !== "" ? root.previewName : "Quick Look"
                  elide: Text.ElideMiddle
                  color: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.subtitle
                  font.bold: true
                }

                Text {
                  text: root.previewFacts
                  color: Util.alpha(Commons.Color.popups.text, 0.45)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }

                Text {
                  text: "esc"
                  color: Util.alpha(Commons.Color.popups.text, 0.35)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }

              Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Util.alpha(Commons.Color.popups.border, 0.4)
              }

              Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Image {
                  visible: root.previewKind === "image" && root.previewImage !== ""
                  anchors.fill: parent
                  source: root.previewImage
                  asynchronous: true
                  cache: false
                  fillMode: Image.PreserveAspectFit
                  onStatusChanged: if (status === Image.Error) root.previewKind = "failed"
                }

                Image {
                  visible: root.previewKind === "video" && root.previewThumb !== ""
                  anchors.fill: parent
                  source: root.previewThumb
                  asynchronous: true
                  cache: false
                  fillMode: Image.PreserveAspectFit
                }

                Flickable {
                  visible: root.previewKind === "text"
                  anchors.fill: parent
                  clip: true
                  contentWidth: width
                  contentHeight: quickText.height
                  boundsBehavior: Flickable.StopAtBounds

                  Text {
                    id: quickText
                    width: parent.width
                    text: root.previewText === "" ? "loading…" : root.previewText
                    color: Util.alpha(Commons.Color.popups.text, 0.9)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                  }
                }

                Column {
                  visible: root.previewKind === "folder"
                  anchors.centerIn: parent
                  spacing: Style.space(8)

                  Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "\uf07b"
                    color: Util.alpha(Commons.Color.accent, 0.75)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.title * 3
                  }

                  Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.previewName
                    color: Util.alpha(Commons.Color.popups.text, 0.6)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                  }
                }

                Text {
                  visible: root.previewKind === "unknown" || root.previewKind === "video"
                  anchors.centerIn: parent
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  wrapMode: Text.Wrap
                  text: root.previewKind === "video"
                    ? "video"
                    : (root.previewMime !== "" ? root.previewMime : "No preview")
                  color: Util.alpha(Commons.Color.popups.text, 0.5)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                }

                Text {
                  visible: root.previewKind === "" || root.previewKind === "failed"
                  anchors.centerIn: parent
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  wrapMode: Text.Wrap
                  text: root.previewKind === "failed" ? "Cannot preview this file" : "No preview"
                  color: Util.alpha(Commons.Color.popups.text, 0.45)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                }
              }
            }
          }

          // Click outside an open menu closes it, on left or right click.
          MouseArea {
            visible: root.menuOpen || root.sendOpen
            enabled: visible
            z: 5
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function (mouse) {
              if (root.menuOpen) root.closeMenu()
              else root.closeSend()
            }
          }

          // ---- context menu --------------------------------------------
          Rectangle {
            visible: root.menuOpen
            z: 6
            anchors.right: parent.right
            anchors.rightMargin: Style.space(4)
            anchors.top: parent.top
            anchors.topMargin: Style.space(4)
            width: Style.space(205)
            height: menuColumn.height + Style.space(10)
            radius: Style.space(6)
            color: Util.alpha(Commons.Color.background, 0.98)
            border.width: 1
            border.color: Util.alpha(Commons.Color.popups.border, 0.7)

            Column {
              id: menuColumn
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.topMargin: Style.space(5)

              Repeater {
                model: root.menuItems

                Rectangle {
                  required property var modelData
                  required property int index
                  width: menuColumn.width
                  height: Style.space(22)
                  color: index === root.menuCursor ? Util.alpha(Commons.Color.accent, 0.22) : "transparent"

                  Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(10)
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.label
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  Text {
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.key
                    color: Util.alpha(Commons.Color.popups.text, 0.4)
                    font.family: Style.font.family
                    font.pixelSize: Math.round(Style.font.caption * 0.85)
                  }

                  MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onEntered: root.menuCursor = index
                    onClicked: function (mouse) {
                      if (mouse.button === Qt.RightButton) root.closeMenu()
                      else root.runMenu(index)
                    }
                  }
                }
              }
            }
          }

          // ---- LocalSend picker ----------------------------------------
          Rectangle {
            visible: root.sendOpen
            z: 6
            anchors.right: parent.right
            anchors.rightMargin: Style.space(4)
            anchors.top: parent.top
            anchors.topMargin: Style.space(4)
            width: Style.space(220)
            height: sendColumn.height + Style.space(12)
            radius: Style.space(6)
            color: Util.alpha(Commons.Color.background, 0.98)
            border.width: 1
            border.color: Util.alpha(Commons.Color.popups.border, 0.7)

            Column {
              id: sendColumn
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.topMargin: Style.space(6)
              spacing: Style.space(2)

              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                text: "Send with LocalSend"
                color: Commons.Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                font.bold: true
              }

              Text {
                visible: root.sendScanning
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(10)
                text: "Looking for devices…"
                color: Util.alpha(Commons.Color.popups.text, 0.6)
                font.family: Style.font.family
                font.pixelSize: Math.round(Style.font.caption * 0.9)
              }

              Text {
                visible: !root.sendScanning && root.sendMessage !== ""
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(10)
                text: root.sendMessage
                wrapMode: Text.Wrap
                color: Util.alpha(Commons.Color.popups.text, 0.7)
                font.family: Style.font.family
                font.pixelSize: Math.round(Style.font.caption * 0.9)
              }

              Repeater {
                model: root.sendPeers

                Rectangle {
                  required property var modelData
                  required property int index
                  width: sendColumn.width
                  height: Style.space(24)
                  color: index === root.sendCursor ? Util.alpha(Commons.Color.accent, 0.22) : "transparent"

                  Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(10)
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(10)
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name
                    elide: Text.ElideRight
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }

                  MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onEntered: root.sendCursor = index
                    onClicked: function (mouse) {
                      if (mouse.button === Qt.RightButton) root.closeSend()
                      else root.chooseSendPeer(index)
                    }
                  }
                }
              }

              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                text: "Enter send · Esc close"
                color: Util.alpha(Commons.Color.popups.text, 0.4)
                font.family: Style.font.family
                font.pixelSize: Math.round(Style.font.caption * 0.85)
              }
            }
          }

          // ---- key sheet -----------------------------------------------
          Rectangle {
            visible: root.keySheet
            z: 7
            anchors.fill: parent
            radius: Style.space(6)
            color: Util.alpha(Commons.Color.background, 0.98)
            border.width: 1
            border.color: Util.alpha(Commons.Color.accent, 0.4)
            clip: true

            ColumnLayout {
              anchors.fill: parent
              anchors.margins: Style.space(12)
              spacing: Style.space(6)

              Text {
                text: "Keys"
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle
                font.bold: true
              }

              Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: keysGrid.height
                boundsBehavior: Flickable.StopAtBounds

                Column {
                  id: keysGrid
                  width: parent.width
                  spacing: Style.space(3)

                  Repeater {
                    model: root.keyHelp

                    RowLayout {
                      required property var modelData
                      width: keysGrid.width
                      spacing: Style.space(10)

                      Text {
                        Layout.fillWidth: true
                        text: modelData.a
                        elide: Text.ElideRight
                        color: Util.alpha(Commons.Color.popups.text, 0.75)
                        font.family: Style.font.family
                        font.pixelSize: Style.font.caption
                      }

                      Text {
                        text: modelData.k
                        color: Commons.Color.accent
                        font.family: Style.font.family
                        font.pixelSize: Style.font.caption
                      }
                    }
                  }
                }
              }

              Text {
                Layout.alignment: Qt.AlignRight
                text: "esc or ? closes"
                color: Util.alpha(Commons.Color.popups.text, 0.35)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
          }

          // ---- drag chip -----------------------------------------------
          Rectangle {
            visible: root.dragging
            z: 12
            x: root.dragX + Style.space(10)
            y: root.dragY + Style.space(8)
            width: dragChipText.implicitWidth + Style.space(16)
            height: Style.space(22)
            radius: Style.space(4)
            color: Util.alpha(Commons.Color.accent, 0.3)
            border.width: 1
            border.color: Commons.Color.accent

            Text {
              id: dragChipText
              anchors.centerIn: parent
              text: root.dragName + (root.dropHint !== "" ? "  →  " + root.dropHint : "")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }
        }

        // ---- status bar --------------------------------------------------
        RowLayout {
          Layout.fillWidth: true
          Layout.fillHeight: false
          Layout.preferredHeight: Style.space(18)
          implicitHeight: Style.space(18)
          spacing: Style.space(8)

          Text {
            text: root.pickedCount > 0
              ? String(root.pickedCount) + " picked"
              : String(root.listRows.length) + (root.listRows.length === 1 ? " item" : " items")
            color: Util.alpha(Commons.Color.popups.text, 0.45)
            font.family: Style.font.family
            font.pixelSize: Math.round(Style.font.caption * 0.9)
          }

          Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.status !== "" ? root.status : (root.query !== "" ? "filter: " + root.query : "")
            elide: Text.ElideRight
            color: Util.alpha(Commons.Color.popups.text, 0.62)
            font.family: Style.font.family
            font.pixelSize: Math.round(Style.font.caption * 0.9)
          }

          Text {
            text: root.freeSpace !== "" ? root.freeSpace + " free" : ""
            color: Util.alpha(Commons.Color.popups.text, 0.45)
            font.family: Style.font.family
            font.pixelSize: Math.round(Style.font.caption * 0.9)
          }
        }

        // ---- prompt ------------------------------------------------------
        Rectangle {
          visible: root.promptVisible
          Layout.fillWidth: true
          Layout.fillHeight: false
          Layout.preferredHeight: visible ? Style.space(28) : 0
          implicitHeight: visible ? Style.space(28) : 0
          radius: Style.space(5)
          color: Util.alpha(Commons.Color.background, 0.85)
          border.width: 1
          border.color: Util.alpha(Commons.Color.accent, 0.55)

          Text {
            id: promptHint
            anchors.left: parent.left
            anchors.leftMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            text: root.promptPrefix()
            color: Commons.Color.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          TextInput {
            id: prompt
            anchors.left: promptHint.right
            anchors.leftMargin: Style.space(6)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            color: Commons.Color.popups.text
            selectionColor: Util.alpha(Commons.Color.accent, 0.35)
            font.family: Style.font.family
            font.pixelSize: Style.font.body

            onTextChanged: {
              if (root.inputMode === "filter") {
                root.query = text
                root.rebuild()
              }
            }

            Keys.onPressed: function (event) {
              if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                event.accepted = true
                if (root.terminalMode && !root.kwiReady) {
                  var cmd = prompt.text
                  prompt.text = ""
                  root.termRun(cmd)
                  prompt.forceActiveFocus()
                } else root.submitInput()
              } else if (event.key === Qt.Key_Escape) {
                if (root.terminalMode && !root.kwiReady) root.closeTerminalTab()
                else root.cancelInput()
                event.accepted = true
              } else if (root.terminalMode && !root.kwiReady && event.key === Qt.Key_Up) {
                root.termHistoryStep(1)
                event.accepted = true
              } else if (root.terminalMode && !root.kwiReady && event.key === Qt.Key_Down) {
                root.termHistoryStep(-1)
                event.accepted = true
              }
            }
          }
        }
      }
    }
  }

  // A click outside the panel clears this grab and closes the menu or picker.
  // Do not refocus the panel here, so the click keeps focus on its target.
  HyprlandFocusGrab {
    active: root.opened && (root.menuOpen || root.sendOpen)
    windows: [win]
    onCleared: {
      if (root.menuOpen) root.closeMenu(false)
      if (root.sendOpen) root.closeSend(false)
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
    function ping(): string { return "ok" }
  }
}
