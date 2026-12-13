import QtQuick
import org.kde.kwi.terminal

// The real terminal for the terminal tab, from the KDE Kwi module.
//
// `start` makes the session of one terminal tab, `show` puts it on screen with
// the keys, and `stop` ends it. The panel keeps one session per tab, so a
// shell stays alive while another tab is shown.
//
// TERM and COLORTERM are set so vim, less and the agents get colour and cursor
// keys. Without TERM, vim exits at once.
//
// If this file cannot load (no Kwi module), the panel keeps its plain text view.
Item {
  id: kwi

  property var current: null

  function start(dir, shell) {
    var session = sessionComp.createObject(kwi, {
      executable: shell,
      initialDirectory: dir,
      environmentChanges: ({ "TERM": "xterm-256color", "COLORTERM": "truecolor" })
    })
    if (!session) return null
    session.start()
    return session
  }

  // Returns true when a session took the keys.
  function show(session) {
    current = session ? session : null
    if (current) term.forceActiveFocus()
    return current !== null
  }

  function stop(session) {
    if (!session) return
    if (current === session) current = null
    session.close()
    session.destroy()
  }

  Component {
    id: sessionComp
    Session {}
  }

  Terminal {
    id: term
    anchors.fill: parent
    session: kwi.current
    visible: kwi.current !== null
  }
}
