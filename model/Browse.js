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

function compare(a, b, sort) {
  if (a.isDir !== b.isDir) return a.isDir ? -1 : 1
  if (sort === "size") {
    if (a.size !== b.size) return b.size - a.size
  } else if (sort === "time") {
    if (a.mtime !== b.mtime) return b.mtime - a.mtime
  }
  return a.name.localeCompare(b.name, undefined, { numeric: true, sensitivity: "base" })
}

function sorted(entries, sort) {
  return entries.slice().sort(function (a, b) { return compare(a, b, sort) })
}

function filtered(entries, query, showHidden) {
  var q = String(query || "").toLowerCase()
  var out = []
  for (var i = 0; i < entries.length; i++) {
    var e = entries[i]
    if (!showHidden && e.hidden) continue
    if (q !== "" && e.name.toLowerCase().indexOf(q) === -1) continue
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
