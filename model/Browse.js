.pragma library

// Parse the output of `find <dir> -L -maxdepth 1 -mindepth 1 -printf ...`.
// One entry per line: type, size, mtime, name, separated by tabs. A name may
// contain a tab or a newline; such an entry is split wrongly and skipped.
// shortcut: names with a tab or newline, read the directory with a JSON lister
function parseFind(text) {
  var out = []
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i]
    if (line.length === 0) continue
    var parts = line.split("\t")
    if (parts.length < 4) continue
    var name = parts.slice(3).join("\t")
    var type = parts[0]
    if (type === "l") continue
    out.push({
      name: name,
      size: Number(parts[1]) || 0,
      mtime: Number(parts[2]) || 0,
      isDir: type === "d",
      hidden: name.charAt(0) === "."
    })
  }
  return out
}

// A collation key per name, computed once. `localeCompare` with an options
// object per comparison costs more than the whole listing on a big folder.
var keyCache = Object.create(null)
var keyCount = 0

function sortKey(name) {
  var cached = keyCache[name]
  if (cached !== undefined) return cached
  if (keyCount > 50000) { keyCache = Object.create(null); keyCount = 0 }
  // Lowercase, and pad digit runs so file_2 sorts before file_10.
  cached = String(name).toLowerCase().replace(/\d+/g, function (run) {
    return run.length < 10 ? "0000000000".slice(run.length) + run : run
  })
  keyCache[name] = cached
  keyCount++
  return cached
}

function compare(a, b, sort) {
  if (a.isDir !== b.isDir) return a.isDir ? -1 : 1
  if (sort === "size") {
    if (a.size !== b.size) return b.size - a.size
  } else if (sort === "time") {
    if (a.mtime !== b.mtime) return b.mtime - a.mtime
  }
  var ak = sortKey(a.name)
  var bk = sortKey(b.name)
  return ak < bk ? -1 : (ak > bk ? 1 : 0)
}

function byKey(a, b) {
  return a._k < b._k ? -1 : (a._k > b._k ? 1 : 0)
}

function bySize(a, b) {
  if (a.size !== b.size) return b.size - a.size
  return byKey(a, b)
}

function byTime(a, b) {
  if (a.mtime !== b.mtime) return b.mtime - a.mtime
  return byKey(a, b)
}

// Dirs first, then one specialised comparator: no branch per comparison.
function sorted(entries, sort) {
  var dirs = []
  var files = []
  for (var i = 0; i < entries.length; i++) {
    var e = entries[i]
    if (e._k === undefined) e._k = sortKey(e.name)
    if (e.isDir) dirs.push(e)
    else files.push(e)
  }
  var cmp = sort === "size" ? bySize : (sort === "time" ? byTime : byKey)
  dirs.sort(cmp)
  files.sort(cmp)
  return dirs.concat(files)
}

function filtered(entries, query, showHidden) {
  var q = String(query || "").toLowerCase()
  var n = entries.length
  var out = []
  for (var i = 0; i < n; i++) {
    var e = entries[i]
    if (!showHidden && e.hidden) continue
    if (q !== "" && (e._k === undefined ? sortKey(e.name) : e._k).indexOf(q) === -1) continue
    out.push(e)
  }
  return out
}

function nextSort(sort) {
  return sort === "name" ? "size" : (sort === "size" ? "time" : "name")
}

function join(dir, name) {
  if (dir.charAt(dir.length - 1) === "/") return dir + name
  return dir + "/" + name
}

function parent(dir) {
  if (dir === "/" || dir === "") return "/"
  var trimmed = dir.replace(/\/+$/, "")
  var cut = trimmed.lastIndexOf("/")
  if (cut <= 0) return "/"
  return trimmed.substring(0, cut)
}

function extension(name) {
  var dot = name.lastIndexOf(".")
  if (dot <= 0) return ""
  return name.substring(dot + 1).toLowerCase()
}

var IMAGE = ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "avif", "heic", "tif", "tiff"]
var VIDEO = ["mp4", "mkv", "webm", "mov", "avi", "m4v", "wmv", "flv"]
var TEXT = ["txt", "md", "markdown", "json", "js", "jsx", "ts", "tsx", "qml", "css", "html",
  "xml", "yml", "yaml", "toml", "ini", "cfg", "conf", "sh", "bash", "zsh", "py", "rs", "go",
  "c", "h", "cpp", "hpp", "java", "kt", "rb", "php", "lua", "sql", "csv", "tsv", "log",
  "gitignore", "env", "desktop", "service", "lock"]

function kindOf(name) {
  var ext = extension(name)
  if (IMAGE.indexOf(ext) !== -1) return "image"
  if (VIDEO.indexOf(ext) !== -1) return "video"
  if (TEXT.indexOf(ext) !== -1) return "text"
  if (ext === "") return "unknown"
  return "unknown"
}

function size(bytes) {
  var units = ["B", "K", "M", "G", "T"]
  var value = Number(bytes) || 0
  var unit = 0
  while (value >= 1024 && unit < units.length - 1) {
    value = value / 1024
    unit++
  }
  if (unit === 0) return value + " B"
  return (value < 10 ? value.toFixed(1) : Math.round(value)) + " " + units[unit]
}

function time(epoch) {
  if (!epoch) return ""
  var d = new Date(epoch * 1000)
  function pad(n) { return n < 10 ? "0" + n : String(n) }
  return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) +
    " " + pad(d.getHours()) + ":" + pad(d.getMinutes())
}

function base(path) {
  var trimmed = String(path || "").replace(/\/+$/, "")
  if (trimmed === "") return "/"
  var cut = trimmed.lastIndexOf("/")
  return cut === -1 ? trimmed : trimmed.substring(cut + 1)
}
