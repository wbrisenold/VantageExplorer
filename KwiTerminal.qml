import QtQuick
import org.kde.kwi.terminal

// The real terminal for the terminal tab, from the KDE Kwi module.
//
// One Kwi session per terminal tab lives in the hidden `host`, so a shell keeps
// its state while another tab is shown. The single `term` item draws the
// session that is currently on screen.
//
// TERM and COLORTERM are set so vim, less and the agents get colour and cursor
// keys. Without TERM, vim exits at once with a terminfo error.
//
// If this file cannot load (no Kwi module), the panel keeps its plain text view.
Item {
  id: kwi

  property var sessions: ({})
  property var current: null
  property bool ok: false

  signal exited(int id, int code)

  function start(id, dir, shell) {
    stop(id)
    var session = sessionComp.createObject(host, {
      sessionId: id,
      executable: shell,
      initialDirectory: dir,
      environmentChanges: ({
        "TERM": "xterm-256color",
        "COLORTERM": "truecolor"
      })
    })
    if (!session) return null
    var next = {}
    for (var k in sessions) next[k] = sessions[k]
    next[id] = session
    sessions = next
    session.start()
    return session
  }

  function stop(id) {
    var session = sessions[id]
    if (!session) return
    var next = {}
    for (var k in sessions) if (String(k) !== String(id)) next[k] = sessions[k]
    sessions = next
    if (current === session) current = null
    session.close()
    session.destroy()
  }

  // Show the session of the active tab, and give it the keys.
  function show(id) {
    var session = sessions[id] ? sessions[id] : null
    current = session
    if (session) term.forceActiveFocus()
  }

  function write(id, text) {
    var session = sessions[id]
    if (session) session.sendInput(text)
  }

  function focusTerm() {
    if (current) term.forceActiveFocus()
  }

  Component {
    id: sessionComp

    Session {
      property int sessionId: -1
      onStarted: kwi.ok = true
      onExited: kwi.exited(sessionId, exitCode)
    }
  }

  Item {
    id: host
    visible: false
  }

  Terminal {
    id: term
    anchors.fill: parent
    session: kwi.current
    visible: kwi.current !== null
    focus: false
  }
}
