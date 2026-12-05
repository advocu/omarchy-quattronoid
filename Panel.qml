// copied from quattrocell Panel.qml:1-8
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import QtMultimedia
import "Noid.js" as Noid
import "Rounds.js" as Rounds

// Retro neon brick-breaker for omarchy-shell.
// Toggled in-process through the shell host. All game rules live in Noid.js.
// copied from quattrocell Panel.qml:13-26
Item {
  id: root

  readonly property string buildTag: "0.2.0-c3"
  property bool opened: false
  readonly property string selfId: "io.github.advocu.quattronoid"

  property var shell: null
  onShellChanged: {
    if (!root.opened && root.shell && typeof root.shell.isPluginOpen === "function"
        && root.shell.isPluginOpen(root.selfId) === true)
      root.open("{}")
  }

  Component.onCompleted: {
    // quattronoid: build 0.2.0-c3
    console.log("quattronoid: build " + root.buildTag)
    root.rebuildBricks()
  }

  // copied from quattrocell Panel.qml:28-37
  // ------------------------------------------------------------------ theme
  property color background: Commons.Color.menu.background
  property color foreground: Commons.Color.menu.text
  property color border: Commons.Color.menu.border
  property var borderSpec: Border.surfaceSpec("menu", "border", border, Math.max(1, Style.space(2)))
  property color accent: Commons.Color.accent
  property color urgent: Commons.Color.urgent
  readonly property int cornerRadius: Style.cornerRadius
  property string fontFamily: Style.font.menuFamily
  property int contentMargin: Style.spacing.panelPadding

  function mix(a, b, t) {
    return Qt.rgba(a.r + (b.r - a.r) * t,
                   a.g + (b.g - a.g) * t,
                   a.b + (b.b - a.b) * t, 1)
  }

  // --------------------------------------------------------------- game state
  property var game: Noid.newGame(1)
  property string mode: "ready"
  property bool hasLaunched: false
  property int score: 0
  property int lives: 3
  property int round: 1
  property string roundName: game.roundName
  property real ballX: Noid.FIELD_W / 2
  property real ballY: Noid.BALL_HELD_Y
  property real paddleX: Noid.FIELD_W / 2
  property var brickView: []

  property bool keyLeft: false
  property bool keyRight: false
  property var pendingTargetX: null
  property double lastMs: Date.now()

  property bool debugInput: false
  property string lastInputSource: "none"
  property bool keyLogged: false
  property bool mouseLogged: false

  property var highScores: []
  property bool scoresLoaded: false
  property bool enteringInitials: false
  property bool scoreSavedThisGame: false

  property bool audioManifestOk: false
  property var audioManifest: ({})

  function logKeyOnce() {
    root.lastInputSource = "key"
    if (!root.keyLogged) {
      root.keyLogged = true
      console.log("quattronoid: input key ok")
    }
  }

  function logMouseOnce() {
    root.lastInputSource = "mouse"
    if (!root.mouseLogged) {
      root.mouseLogged = true
      console.log("quattronoid: input mouse ok")
    }
  }

  function syncFromGame() {
    if (!root.game) return
    root.mode = root.game.mode
    root.hasLaunched = root.game.hasLaunched
    root.score = root.game.score
    root.lives = root.game.lives
    root.round = root.game.round
    root.roundName = root.game.roundName
    root.ballX = root.game.ballX
    root.ballY = root.game.ballY
    root.paddleX = root.game.paddleX
  }

  function rebuildBricks() {
    if (!root.game || !root.game.bricks) {
      root.brickView = []
      return
    }
    var list = []
    for (var i = 0; i < root.game.bricks.length; i++) {
      var b = root.game.bricks[i]
      list.push({
        x: b.x,
        y: b.y,
        w: b.w,
        h: b.h,
        type: b.type,
        hp: b.hp,
        alive: b.alive,
        row: b.row
      })
    }
    root.brickView = list
  }

  function newGame() {
    root.game = Noid.newGame(Math.floor(Date.now() % 100000) + 1)
    root.keyLeft = false
    root.keyRight = false
    root.pendingTargetX = null
    root.enteringInitials = false
    root.scoreSavedThisGame = false
    root.lastMs = Date.now()
    root.syncFromGame()
    root.rebuildBricks()
    keyCatcher.forceActiveFocus()
  }

  function launchBall() {
    if (!root.game || root.mode !== "ready") return
    if (Noid.launch(root.game)) {
      console.log("quattronoid: launch")
      root.lastMs = Date.now()
      root.syncFromGame()
    }
  }

  function pauseGame() {
    if (!root.game || root.mode !== "play") return
    root.game.mode = "paused"
    root.mode = "paused"
    root.keyLeft = false
    root.keyRight = false
    root.stopAudio()
  }

  function resumeGame() {
    if (!root.game || root.mode !== "paused") return
    root.game.mode = "play"
    root.mode = "play"
    root.lastMs = Date.now()
    keyCatcher.forceActiveFocus()
  }

  function tick() {
    if (!root.game) return
    var now = Date.now()
    var dt = (now - root.lastMs) / 1000
    root.lastMs = now
    if (!isFinite(dt) || dt < 0) dt = 0
    if (dt > 0.05) dt = 0.05

    var ev = Noid.step(root.game, dt, {
      left: root.keyLeft,
      right: root.keyRight,
      targetX: root.pendingTargetX
    })
    root.pendingTargetX = null
    root.syncFromGame()

    if (ev.brickHit || ev.roundCleared) {
      root.rebuildBricks()
    }
    if (ev.paddleHit) root.sfx("paddle")
    if (ev.brickHit) root.sfx("brick")
    if (ev.wallHit) root.sfx("wall")
    if (ev.roundCleared) root.sfx("clear")
    if (ev.lifeLost) {
      console.log("quattronoid: life lost")
      root.sfx("lose")
    }
    if (ev.gameOver) {
      root.stopAudio()
      if (!root.scoreSavedThisGame && Noid.qualifies(root.highScores, root.score)) {
        root.enteringInitials = true
        initialsInput.text = ""
        Qt.callLater(function() { initialsInput.forceActiveFocus() })
      }
    }
  }

  function submitInitials() {
    if (!root.enteringInitials) return
    root.highScores = Noid.insertScore(root.highScores, initialsInput.text, root.score, root.round)
    root.enteringInitials = false
    root.scoreSavedThisGame = true
    root.saveScores()
    keyCatcher.forceActiveFocus()
  }

  function cancelInitials() {
    if (!root.enteringInitials) return
    root.enteringInitials = false
    root.scoreSavedThisGame = true
    keyCatcher.forceActiveFocus()
  }

  function bestScore() {
    var top = root.highScores.length > 0 ? root.highScores[0].score : 0
    return Math.max(top, root.score)
  }

  // ------------------------------------------------------------------ audio
  FileView {
    id: soundsManifestFile
    path: Qt.resolvedUrl("audio/sounds.json").toString().replace(/^file:\/\//, "")
    printErrors: false
    onLoaded: {
      try {
        var parsed = JSON.parse(soundsManifestFile.text())
        if (parsed && typeof parsed === "object") {
          root.audioManifest = parsed
          root.audioManifestOk = true
          return
        }
      } catch (e) {}
      root.audioManifestOk = false
    }
    onLoadFailed: function(err) {
      root.audioManifestOk = false
    }
  }

  Loader {
    id: audioLoader
    active: root.audioManifestOk
    sourceComponent: audioComponent
  }

  Component {
    id: audioComponent
    Item {
      id: audioRoot
      property alias paddle: sfxPaddle
      property alias brick: sfxBrick
      property alias wall: sfxWall
      property alias lose: sfxLose
      property alias clear: sfxClear
      property alias music: bgMusic

      function soundUrl(key) {
        var rel = root.audioManifest && root.audioManifest[key]
        return (typeof rel === "string" && rel.length > 0) ? Qt.resolvedUrl("audio/" + rel) : ""
      }

      SoundEffect { id: sfxPaddle; source: audioRoot.soundUrl("paddle") }
      SoundEffect { id: sfxBrick; source: audioRoot.soundUrl("brick") }
      SoundEffect { id: sfxWall; source: audioRoot.soundUrl("wall") }
      SoundEffect { id: sfxLose; source: audioRoot.soundUrl("lose") }
      SoundEffect { id: sfxClear; source: audioRoot.soundUrl("clear") }

      AudioOutput { id: musicOut }
      MediaPlayer {
        id: bgMusic
        audioOutput: musicOut
        source: audioRoot.soundUrl("music")
        loops: MediaPlayer.Infinite
      }
    }
  }

  function sfx(name) {
    if (!audioLoader.item) return
    var eff = audioLoader.item[name]
    if (eff && eff.status === SoundEffect.Ready) {
      eff.play()
    }
  }

  function stopAudio() {
    if (!audioLoader.item) return
    if (audioLoader.item.music) {
      audioLoader.item.music.stop()
    }
  }

  // copied from quattrocell Panel.qml:237-278
  // ------------------------------------------------------------- persistence
  readonly property string home: Quickshell.env("HOME")
  readonly property string statePath: root.home + "/.local/state/omarchy-quattronoid/scores.json"

  FileView {
    id: scoresFile
    path: root.statePath
    atomicWrites: true
    printErrors: false
    onLoaded: root.loadSavedScores(scoresFile.text())
    onLoadFailed: function(err) { root.loadSavedScores("") }
  }

  function loadSavedScores(raw) {
    if (raw && raw.length > 0) {
      try {
        root.highScores = Noid.cleanScores(JSON.parse(raw))
      } catch (e) {
        root.highScores = []
      }
    } else {
      root.highScores = []
    }
    root.scoresLoaded = true
  }

  function writeScores() {
    if (!root.scoresLoaded) return
    saveTimer.stop()
    var payload = JSON.stringify({
      version: 1,
      scores: root.highScores
    }, null, 2) + "\n"
    scoresFile.setText(payload)
  }

  function saveScores() {
    if (!root.scoresLoaded) return
    saveTimer.restart()
  }

  Timer {
    id: saveTimer
    interval: 400
    repeat: false
    onTriggered: root.writeScores()
  }

  // ------------------------------------------------------------------- loop
  Timer {
    id: loop
    objectName: "loop"
    interval: 16
    repeat: true
    running: root.opened && (root.mode === "ready" || root.mode === "play")
    onRunningChanged: {
      if (running) root.lastMs = Date.now()
    }
    onTriggered: root.tick()
  }

  Timer {
    id: focusRetryTimer
    interval: 150
    repeat: false
    onTriggered: {
      if (root.opened && !root.enteringInitials) {
        keyCatcher.forceActiveFocus()
      }
    }
  }

  // copied from quattrocell Panel.qml:313-345
  // ------------------------------------------------------------- open/close
  function open(payloadJson) {
    root.opened = true
    root.keyLeft = false
    root.keyRight = false
    root.lastMs = Date.now()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    focusRetryTimer.restart()
  }

  function close() {
    if (!root.opened) return
    if (root.mode === "play") root.pauseGame()
    root.stopAudio()
    root.keyLeft = false
    root.keyRight = false
    root.opened = false
    if (root.scoreSavedThisGame) root.writeScores()
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide(root.selfId)
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open("{}")
  }

  // copied from quattrocell Panel.qml:607-640
  // ------------------------------------------------------------------- panel
  PanelWindow {
    id: panel
    visible: root.opened
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omarchy-quattronoid"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    MouseArea {
      anchors.fill: parent
      onClicked: root.close()
    }

    BorderSurface {
      id: surface
      width: Math.min(Style.space(620), panel.width - Style.gapsOut * 2)
      height: Math.min(Style.space(760),
                       panel.height - Style.bar.sizeHorizontal - Style.gapsOut * 2)
      anchors.centerIn: parent
      radius: root.cornerRadius
      color: root.background
      borderSpec: root.borderSpec
      padding: root.contentMargin
      clip: true

      MouseArea { anchors.fill: parent; onClicked: {} }

      Item {
        id: keyCatcher
        objectName: "keyCatcher"
        anchors.fill: parent
        focus: true
        Keys.onPressed: function(event) {
          root.logKeyOnce()
          if (event.key === Qt.Key_Escape) {
            if (root.enteringInitials) {
              root.cancelInitials()
            } else {
              root.close()
            }
            event.accepted = true
            return
          }
          if (root.enteringInitials) return

          if (event.key === Qt.Key_Left || event.key === Qt.Key_A) {
            root.keyLeft = true
            event.accepted = true
          } else if (event.key === Qt.Key_Right || event.key === Qt.Key_D) {
            root.keyRight = true
            event.accepted = true
          } else if (event.key === Qt.Key_Space) {
            if (root.mode === "ready") root.launchBall()
            else if (root.mode === "paused") root.resumeGame()
            event.accepted = true
          } else if (event.key === Qt.Key_P) {
            if (root.mode === "play") root.pauseGame()
            else if (root.mode === "paused") root.resumeGame()
            event.accepted = true
          } else if (event.key === Qt.Key_F2) {
            root.newGame()
            event.accepted = true
          }
        }
        Keys.onReleased: function(event) {
          if (event.isAutoRepeat) return
          if (event.key === Qt.Key_Left || event.key === Qt.Key_A) {
            root.keyLeft = false
            event.accepted = true
          } else if (event.key === Qt.Key_Right || event.key === Qt.Key_D) {
            root.keyRight = false
            event.accepted = true
          }
        }

        // copied from quattrocell Panel.qml:683-687,914
        Column {
          anchors.fill: parent
          anchors.topMargin: surface.contentTopInset
          anchors.leftMargin: surface.contentLeftInset
          anchors.rightMargin: surface.contentRightInset
          anchors.bottomMargin: surface.contentBottomInset
          spacing: Style.spacing.sm

          // ------------------------------------------------------------ HUD
          Item {
            id: hudRow
            width: parent.width
            height: Math.max(leftHud.implicitHeight, rightHud.implicitHeight)

            Row {
              id: leftHud
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.spacing.md

              Text {
                text: "SCORE " + root.score
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                font.bold: true
              }

              Text {
                text: "ROUND " + root.round + " · " + root.roundName
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                font.bold: true
              }
            }

            Row {
              id: rightHud
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.spacing.md

              Row {
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter
                Text {
                  text: "LIVES"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }
                Repeater {
                  model: root.lives
                  Text {
                    text: "●"
                    color: root.accent
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                  }
                }
              }

              Text {
                text: "BEST " + root.bestScore()
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
              }
            }
          }

          // ------------------------------------------------------ Play field
          Item {
            id: fieldWrap
            width: parent.width
            height: parent.height - hudRow.height - Style.spacing.sm

            Rectangle {
              id: fieldItem
              objectName: "field"
              anchors.fill: parent
              radius: Math.max(4, root.cornerRadius * 0.6)
              antialiasing: true
              color: root.mix("#07080d", root.accent, 0.08)
              border.width: 1
              border.color: root.accent
              clip: true

              readonly property real k: Math.min(width / Noid.FIELD_W, height / Noid.FIELD_H)
              readonly property real ox: (width - Noid.FIELD_W * k) / 2
              readonly property real oy: (height - Noid.FIELD_H * k) / 2

              // Play-field MouseArea sits under overlays
              MouseArea {
                id: playMouse
                anchors.fill: parent
                z: 10
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                onPositionChanged: function(mouse) {
                  root.logMouseOnce()
                  if (!root.game || fieldItem.k <= 0) return
                  var gx = (mouse.x - fieldItem.ox) / fieldItem.k
                  Noid.setPaddleTarget(root.game, gx)
                  root.pendingTargetX = gx
                  root.paddleX = root.game.paddleX
                  if (root.mode === "ready") {
                    root.ballX = root.game.ballX
                    root.ballY = root.game.ballY
                  }
                }
                onPressed: function(mouse) {
                  root.logMouseOnce()
                  if (root.mode === "ready") root.launchBall()
                  else if (root.mode === "paused") root.resumeGame()
                  keyCatcher.forceActiveFocus()
                }
              }

              // Bricks
              Repeater {
                model: root.brickView.length
                delegate: Rectangle {
                  objectName: "brick"
                  property var b: (index >= 0 && index < root.brickView.length) ? root.brickView[index] : null
                  visible: b !== null && b.alive
                  x: b ? fieldItem.ox + b.x * fieldItem.k : 0
                  y: b ? fieldItem.oy + b.y * fieldItem.k : 0
                  width: b ? b.w * fieldItem.k : 0
                  height: b ? b.h * fieldItem.k : 0
                  radius: Math.max(2, 3 * fieldItem.k)
                  antialiasing: true
                  color: {
                    if (!b) return "transparent"
                    if (b.type === 9) return "#6b7280"
                    var tCycle = [0, 0.35, 0.7, 1.0]
                    var t = tCycle[b.row % 4]
                    var base = root.mix(root.accent, root.urgent, t)
                    base = root.mix(base, root.foreground, 0.12)
                    return b.type === 2 ? root.mix(base, "#ffffff", 0.28) : base
                  }
                  border.width: (b && b.type === 2 && b.hp === 2) ? 1 : 0
                  border.color: "#ffffff"

                  Rectangle {
                    visible: b !== null && b.type === 2 && b.hp === 2
                    anchors.fill: parent
                    anchors.margins: Math.max(2, 3 * fieldItem.k)
                    radius: Math.max(1, parent.radius - 2)
                    antialiasing: true
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.55)
                  }
                }
              }

              // Paddle + glow
              Item {
                id: paddleItem
                objectName: "paddle"
                visible: root.mode !== "over"
                width: Noid.PADDLE_W * fieldItem.k
                height: Noid.PADDLE_H * fieldItem.k
                x: fieldItem.ox + root.paddleX * fieldItem.k - width / 2
                y: fieldItem.oy + Noid.PADDLE_Y * fieldItem.k

                Rectangle {
                  anchors.centerIn: parent
                  width: parent.width + 12 * fieldItem.k
                  height: parent.height + 10 * fieldItem.k
                  radius: height / 2
                  antialiasing: true
                  color: root.accent
                  opacity: 0.14
                }
                Rectangle {
                  anchors.centerIn: parent
                  width: parent.width + 6 * fieldItem.k
                  height: parent.height + 5 * fieldItem.k
                  radius: height / 2
                  antialiasing: true
                  color: root.accent
                  opacity: 0.28
                }
                Rectangle {
                  anchors.fill: parent
                  radius: height / 2
                  antialiasing: true
                  color: root.accent
                }
              }

              // Ball (z: 100, held binding directly on paddleItem)
              Item {
                id: ballItem
                objectName: "ball"
                z: 100
                visible: root.mode === "ready" || root.mode === "play" || root.mode === "paused"
                width: Math.max(10, 12 * fieldItem.k)
                height: width
                x: root.mode === "ready"
                   ? paddleItem.x + paddleItem.width / 2 - width / 2
                   : fieldItem.ox + root.ballX * fieldItem.k - width / 2
                y: root.mode === "ready"
                   ? paddleItem.y - height
                   : fieldItem.oy + root.ballY * fieldItem.k - height / 2

                Rectangle {
                  anchors.centerIn: parent
                  width: parent.width * 1.9
                  height: width
                  radius: width / 2
                  antialiasing: true
                  color: root.accent
                  opacity: 0.15
                }
                Rectangle {
                  anchors.centerIn: parent
                  width: parent.width * 1.4
                  height: width
                  radius: width / 2
                  antialiasing: true
                  color: root.accent
                  opacity: 0.35
                }
                Rectangle {
                  anchors.fill: parent
                  radius: width / 2
                  antialiasing: true
                  color: "#ffffff"
                }
              }
            }

            // READY prompt between lives/rounds
            Text {
              z: 200
              visible: root.mode === "ready" && root.hasLaunched
              anchors.horizontalCenter: parent.horizontalCenter
              y: paddleItem.y - Style.space(42)
              text: "click or Space to launch"
              color: root.foreground
              opacity: 0.85
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }

            // START overlay
            Rectangle {
              z: 200
              visible: root.mode === "ready" && !root.hasLaunched
              anchors.centerIn: parent
              width: Math.min(parent.width - Style.space(32), Style.space(340))
              height: startCol.implicitHeight + Style.space(32)
              radius: root.cornerRadius
              antialiasing: true
              color: Qt.rgba(root.background.r, root.background.g, root.background.b, 0.92)
              border.width: 1
              border.color: root.accent

              MouseArea {
                anchors.fill: parent
                onClicked: {
                  root.logMouseOnce()
                  root.launchBall()
                  keyCatcher.forceActiveFocus()
                }
              }

              Column {
                id: startCol
                anchors.centerIn: parent
                width: parent.width - Style.space(32)
                spacing: Style.spacing.sm

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "QuattroNoid"
                  color: root.accent
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body + 8
                  font.bold: true
                }
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "click or Space to launch"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  wrapMode: Text.WordWrap
                  text: "Mouse or Left/Right/A/D to move · P pause · F2 new · Esc close"
                  color: root.foreground
                  opacity: 0.75
                  font.family: root.fontFamily
                  font.pixelSize: Math.max(10, Style.font.body - 2)
                }
              }
            }

            // PAUSED overlay
            Rectangle {
              z: 200
              visible: root.mode === "paused"
              anchors.centerIn: parent
              width: Math.min(parent.width - Style.space(32), Style.space(280))
              height: pauseCol.implicitHeight + Style.space(28)
              radius: root.cornerRadius
              antialiasing: true
              color: Qt.rgba(root.background.r, root.background.g, root.background.b, 0.92)
              border.width: 1
              border.color: root.accent

              MouseArea {
                anchors.fill: parent
                onClicked: {
                  root.logMouseOnce()
                  root.resumeGame()
                }
              }

              Column {
                id: pauseCol
                anchors.centerIn: parent
                spacing: Style.spacing.xs
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "PAUSED"
                  color: root.accent
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body + 4
                  font.bold: true
                }
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "P or click to resume"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }
              }
            }

            // GAME OVER overlay
            Rectangle {
              z: 200
              visible: root.mode === "over"
              anchors.centerIn: parent
              width: Math.min(parent.width - Style.space(24), Style.space(360))
              height: overCol.implicitHeight + Style.space(28)
              radius: root.cornerRadius
              antialiasing: true
              color: Qt.rgba(root.background.r, root.background.g, root.background.b, 0.95)
              border.width: 1
              border.color: root.urgent

              MouseArea {
                anchors.fill: parent
                onClicked: {}
              }

              Column {
                id: overCol
                anchors.centerIn: parent
                width: parent.width - Style.space(28)
                spacing: Style.spacing.sm

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "GAME OVER · " + root.score
                  color: root.urgent
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body + 4
                  font.bold: true
                }

                // copied from quattrocell Panel.qml:842-883
                Row {
                  visible: root.enteringInitials
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: Style.spacing.sm

                  Rectangle {
                    width: Style.space(90)
                    height: initialsInput.implicitHeight + Style.spacing.xs * 2
                    radius: Math.max(2, root.cornerRadius * 0.4)
                    antialiasing: true
                    color: root.background
                    border.width: 1
                    border.color: initialsInput.activeFocus ? root.accent : root.border
                    anchors.verticalCenter: parent.verticalCenter

                    TextInput {
                      id: initialsInput
                      anchors.fill: parent
                      anchors.leftMargin: Style.spacing.sm
                      anchors.rightMargin: Style.spacing.sm
                      verticalAlignment: TextInput.AlignVCenter
                      color: root.foreground
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      maximumLength: 3
                      onAccepted: root.submitInitials()
                      Keys.onEscapePressed: {
                        root.cancelInitials()
                      }
                    }
                  }

                  Button {
                    text: "Save"
                    bordered: true
                    fontFamily: root.fontFamily
                    onClicked: root.submitInitials()
                  }

                  Button {
                    text: "Skip"
                    bordered: true
                    fontFamily: root.fontFamily
                    onClicked: root.cancelInitials()
                  }
                }

                // Top 10 table
                Column {
                  width: parent.width
                  spacing: 2

                  Text {
                    text: "TOP SCORES"
                    textFormat: Text.PlainText
                    color: root.accent
                    font.family: root.fontFamily
                    font.pixelSize: Math.max(10, Style.font.body - 2)
                    font.bold: true
                  }

                  Repeater {
                    model: root.highScores.length
                    Row {
                      width: parent.width
                      spacing: Style.spacing.sm
                      property var entry: root.highScores[index]
                      Text {
                        width: Style.space(28)
                        text: (index + 1) + "."
                        color: root.foreground
                        font.family: root.fontFamily
                        font.pixelSize: Math.max(10, Style.font.body - 2)
                      }
                      Text {
                        width: Style.space(52)
                        text: entry ? entry.initials : "---"
                        textFormat: Text.PlainText
                        color: root.accent
                        font.family: root.fontFamily
                        font.pixelSize: Math.max(10, Style.font.body - 2)
                        font.bold: true
                      }
                      Text {
                        width: Style.space(80)
                        text: entry ? String(entry.score) : "0"
                        color: root.foreground
                        font.family: root.fontFamily
                        font.pixelSize: Math.max(10, Style.font.body - 2)
                      }
                      Text {
                        text: entry ? ("R" + entry.round) : ""
                        color: root.foreground
                        opacity: 0.7
                        font.family: root.fontFamily
                        font.pixelSize: Math.max(10, Style.font.body - 2)
                      }
                    }
                  }
                }

                Button {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "New Game (F2)"
                  bordered: true
                  fontFamily: root.fontFamily
                  onClicked: root.newGame()
                }
              }
            }

            // Optional debug indicator
            Text {
              z: 250
              visible: root.debugInput
              anchors.left: parent.left
              anchors.bottom: parent.bottom
              anchors.margins: 6
              text: root.lastInputSource + " | " + root.mode
              textFormat: Text.PlainText
              color: root.foreground
              opacity: 0.7
              font.family: root.fontFamily
              font.pixelSize: 10
            }
          }
        }
      }
    }
  }
}
