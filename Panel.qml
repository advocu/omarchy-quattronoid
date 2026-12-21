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

  readonly property string buildTag: "0.2.0-c9"
  property bool opened: false
  readonly property string selfId: "io.github.advocu.quattronoid"

  property var shell: null
  onShellChanged: {
    if (!root.opened && root.shell && typeof root.shell.isPluginOpen === "function"
        && root.shell.isPluginOpen(root.selfId) === true)
      root.open("{}")
  }

  Component.onCompleted: {
    // quattronoid: build 0.2.0-c9
    console.log("quattronoid: build " + root.buildTag)
    root.initPools()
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

  onAccentChanged: {
    root.updatePoolColors()
    backdropCanvas.requestPaint()
    titleLogoCanvas.requestPaint()
  }

  function mix(a, b, t) {
    return Qt.rgba(a.r + (b.r - a.r) * t,
                   a.g + (b.g - a.g) * t,
                   a.b + (b.b - a.b) * t, 1)
  }

  function rgbaStr(c, alpha) {
    var r = Math.round(c.r * 255)
    var g = Math.round(c.g * 255)
    var b = Math.round(c.b * 255)
    return "rgba(" + r + "," + g + "," + b + "," + alpha + ")"
  }

  component BrickFace: Rectangle {
    id: bf
    property int brickType: 1
    property int brickHp: 1
    property int brickMaxHp: 1
    property int brickIndex: 0
    property real unitScale: 1

    readonly property int lostHp: brickType === 9 ? 0 : Math.max(0, brickMaxHp - brickHp)

    radius: Math.max(2, 3 * unitScale)
    antialiasing: true
    color: {
      if (brickType === 9) return root.mix(root.foreground, root.background, 0.55)
      if (brickType === 3) return root.urgent
      if (brickType === 2) return root.mix(root.accent, root.urgent, 0.5)
      return root.accent
    }
    opacity: brickType === 9 ? 1.0 : (lostHp === 0 ? 1.0 : (lostHp === 1 ? 0.78 : 0.6))
    border.width: brickType === 2 ? 1 : 0
    border.color: root.foreground

    Rectangle {
      visible: bf.brickType === 2
      anchors.fill: parent
      anchors.margins: Math.max(2, 3 * bf.unitScale)
      radius: Math.max(1, parent.radius - 2)
      antialiasing: true
      color: "transparent"
      border.width: 1
      border.color: root.foreground
      opacity: 0.65
    }

    Repeater {
      model: bf.brickType === 3 ? 4 : 0
      Rectangle {
        readonly property real dotSize: Math.max(2, 3 * bf.unitScale)
        width: dotSize
        height: dotSize
        radius: dotSize / 2
        antialiasing: true
        color: root.foreground
        opacity: 0.85
        x: (index % 2 === 0) ? Math.max(2, 3 * bf.unitScale) : bf.width - width - Math.max(2, 3 * bf.unitScale)
        y: (index < 2) ? Math.max(2, 2.5 * bf.unitScale) : bf.height - height - Math.max(2, 2.5 * bf.unitScale)
      }
    }
    Repeater {
      model: bf.brickType === 3 ? 2 : 0
      Rectangle {
        width: Math.max(2, 2 * bf.unitScale)
        height: Math.max(6, bf.height * 0.75)
        radius: 1
        antialiasing: true
        color: root.foreground
        opacity: 0.55
        anchors.verticalCenter: parent.verticalCenter
        x: bf.width * (index === 0 ? 0.35 : 0.65) - width / 2
        rotation: 28
      }
    }

    Repeater {
      model: bf.brickType === 9 ? 2 : 0
      Rectangle {
        anchors.centerIn: parent
        width: Math.max(2, 2 * bf.unitScale)
        height: Math.max(8, bf.height * 0.95)
        radius: 1
        antialiasing: true
        color: root.foreground
        opacity: 0.5
        rotation: index === 0 ? 45 : -45
      }
    }

    Repeater {
      model: bf.lostHp
      Rectangle {
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: (index - (bf.lostHp - 1) * 0.5) * Math.max(4, 6 * bf.unitScale)
        width: Math.max(1.5, 2 * bf.unitScale)
        height: Math.max(6, bf.height * 0.9)
        radius: 1
        antialiasing: true
        color: "#ffffff"
        opacity: 0.7
        rotation: [28, -32, 14][(bf.brickIndex + index) % 3]
      }
    }
  }

  // --------------------------------------------------------------- game state
  property bool showTitle: true
  property var attractGame: Noid.newGame(42)
  property double attractLastMs: Date.now()

  property var game: Noid.newGame(1)
  property string mode: "ready"
  property bool paused: false
  property bool hasLaunched: false
  property int score: 0
  property int lives: 3
  property int round: 1
  property string roundName: game.roundName
  property real ballX: Noid.FIELD_W / 2
  property real ballY: Noid.BALL_HELD_Y
  property real paddleX: Noid.FIELD_W / 2
  property real paddleW: Noid.PADDLE_W
  property real aimAngle: 0.25
  property int combo: 0
  property int comboMult: 1
  property real comboTimer: 0
  property bool shieldActive: false
  property bool laserActive: false
  property var activePowerupList: []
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

  property bool sfxEnabled: true
  property bool musicEnabled: true
  property bool reduceEffects: false
  property bool settingsDirty: false

  property var savedRunData: null
  readonly property bool hasSavedRun: savedRunData !== null

  // --------------------------------------------------------------- pooled juice
  readonly property int maxParticles: 192
  readonly property int maxPopups: 24
  readonly property int trailSlots: 8
  property var px: []
  property var py: []
  property var pvx: []
  property var pvy: []
  property var plife: []
  property var pmax: []
  property var pcolIdx: []
  property var psize: []
  property int pCursor: 0
  property var pColors: ["#89b4fa", "#f38ba8", "#cdd6f4", "#ffffff"]

  property var popX: []
  property var popY: []
  property var popText: []
  property var popLife: []
  property var popMax: []
  property var popColIdx: []
  property int popCursor: 0

  property var trailX: []
  property var trailY: []
  property var trailA: []
  property int trailHead: 0

  property real hitstopTimer: 0
  property real shakeX: 0
  property real shakeY: 0
  property real shakeTime: 0
  property real shakeMag: 0
  property real paddleRecoil: 0
  property real paddleGlowPulse: 0
  property real tensionPhase: 0

  function updatePoolColors() {
    root.pColors = [
      root.rgbaStr(root.accent, 1.0),
      root.rgbaStr(root.urgent, 1.0),
      root.rgbaStr(root.foreground, 1.0),
      "rgba(255,255,255,1.0)"
    ]
  }

  function initPools() {
    var n = root.maxParticles
    root.px = new Array(n); root.py = new Array(n)
    root.pvx = new Array(n); root.pvy = new Array(n)
    root.plife = new Array(n); root.pmax = new Array(n)
    root.pcolIdx = new Array(n); root.psize = new Array(n)
    for (var i = 0; i < n; i++) {
      root.px[i] = 0; root.py[i] = 0; root.pvx[i] = 0; root.pvy[i] = 0
      root.plife[i] = 0; root.pmax[i] = 1; root.pcolIdx[i] = 0; root.psize[i] = 2
    }
    var m = root.maxPopups
    root.popX = new Array(m); root.popY = new Array(m); root.popText = new Array(m)
    root.popLife = new Array(m); root.popMax = new Array(m); root.popColIdx = new Array(m)
    for (var j = 0; j < m; j++) {
      root.popX[j] = 0; root.popY[j] = 0; root.popText[j] = ""
      root.popLife[j] = 0; root.popMax[j] = 1; root.popColIdx[j] = 0
    }
    var ts = root.trailSlots * 3
    root.trailX = new Array(ts); root.trailY = new Array(ts); root.trailA = new Array(ts)
    for (var k = 0; k < ts; k++) {
      root.trailX[k] = 0; root.trailY[k] = 0; root.trailA[k] = 0
    }
    root.updatePoolColors()
  }

  function clearJuice() {
    for (var i = 0; i < root.px.length; i++) root.plife[i] = 0
    for (var j = 0; j < root.popLife.length; j++) root.popLife[j] = 0
    for (var k = 0; k < root.trailA.length; k++) root.trailA[k] = 0
    root.hitstopTimer = 0
    root.shakeX = 0; root.shakeY = 0; root.shakeTime = 0; root.shakeMag = 0
    root.paddleRecoil = 0; root.paddleGlowPulse = 0
  }

  function spawnBurst(gx, gy, count, colIdx, speedScale) {
    if (root.px.length === 0) return
    var n = root.reduceEffects ? Math.max(2, Math.floor(count / 3)) : count
    for (var i = 0; i < n; i++) {
      var idx = root.pCursor
      root.pCursor = (idx + 1) % root.maxParticles
      var ang = (i / n) * Math.PI * 2 + (idx % 7) * 0.13
      var spd = (60 + ((idx * 37) % 140)) * (speedScale || 1)
      root.px[idx] = gx
      root.py[idx] = gy
      root.pvx[idx] = Math.cos(ang) * spd
      root.pvy[idx] = Math.sin(ang) * spd - 35
      root.pmax[idx] = 0.35 + ((idx % 5) * 0.05)
      root.plife[idx] = root.pmax[idx]
      root.pcolIdx[idx] = colIdx
      root.psize[idx] = (i % 3 === 0) ? 3.5 : 2.2
    }
  }

  function spawnPopup(gx, gy, txt, colIdx) {
    if (root.popLife.length === 0) return
    var idx = root.popCursor
    root.popCursor = (idx + 1) % root.maxPopups
    root.popX[idx] = gx
    root.popY[idx] = gy
    root.popText[idx] = txt
    root.popMax[idx] = 0.7
    root.popLife[idx] = 0.7
    root.popColIdx[idx] = colIdx
  }

  function triggerShake(mag) {
    if (root.reduceEffects) return
    root.shakeMag = Math.min(4.0, Math.max(root.shakeMag, mag))
    root.shakeTime = 0.12
  }

  function stepJuice(dt) {
    for (var i = 0; i < root.px.length; i++) {
      if (root.plife[i] > 0) {
        root.px[i] += root.pvx[i] * dt
        root.py[i] += root.pvy[i] * dt
        root.pvy[i] += 220 * dt
        root.plife[i] = Math.max(0, root.plife[i] - dt)
      }
    }
    for (var j = 0; j < root.popLife.length; j++) {
      if (root.popLife[j] > 0) {
        root.popY[j] -= 28 * dt
        root.popLife[j] = Math.max(0, root.popLife[j] - dt)
      }
    }
    if (root.shakeTime > 0) {
      root.shakeTime = Math.max(0, root.shakeTime - dt)
      var frac = root.shakeTime / 0.12
      var m = root.shakeMag * frac
      root.shakeX = Math.max(-4, Math.min(4, Math.sin(root.shakeTime * 190) * m))
      root.shakeY = Math.max(-4, Math.min(4, Math.cos(root.shakeTime * 230) * m))
      if (root.shakeTime === 0) {
        root.shakeX = 0; root.shakeY = 0; root.shakeMag = 0
      }
    }
    if (root.paddleRecoil > 0) root.paddleRecoil = Math.max(0, root.paddleRecoil - 20 * dt)
    if (root.paddleGlowPulse > 0) root.paddleGlowPulse = Math.max(0, root.paddleGlowPulse - 6 * dt)
    root.tensionPhase += 5.5 * dt

    if (root.game && root.mode === "play" && root.trailX.length > 0) {
      var head = root.trailHead
      var gballs = root.game.balls || []
      for (var bi = 0; bi < 3; bi++) {
        var slot = bi * root.trailSlots + head
        if (bi < gballs.length && !gballs[bi].caught) {
          root.trailX[slot] = gballs[bi].x
          root.trailY[slot] = gballs[bi].y
          root.trailA[slot] = 1.0
        } else {
          root.trailA[slot] = 0
        }
      }
      root.trailHead = (head + 1) % root.trailSlots
    }
  }

  function processJuiceEvents(evList) {
    if (!evList) return
    var kindLabels = { W: "WIDE!", M: "SPLIT!", L: "PULSE!", C: "CATCH!", S: "SLOW!", F: "SHIELD!", "+": "1UP!" }
    for (var i = 0; i < evList.length; i++) {
      var e = evList[i]
      if (e.type === "brick_hit") {
        root.spawnBurst(e.x, e.y, 6, e.tier === 3 ? 1 : 0, 0.8)
        if (e.tier === 9 || e.tier === 5) root.playSfx(sfxSteel)
        else if (e.tier === 3) root.playSfx(sfxArmored)
        else if (e.tier === 2 || e.tier === 6) root.playSfx(sfxTough)
        else root.playComboSfx(e.comboStep || 1)
      } else if (e.type === "brick_break") {
        var cIdx = e.tier === 3 ? 1 : (e.tier === 2 ? 2 : 0)
        root.spawnBurst(e.x, e.y, 12, cIdx, 1.1)
        var pts = (e.tier === 3 ? 200 : (e.tier === 2 ? 100 : (e.tier === 6 ? 150 : 50))) * (root.comboMult || 1)
        root.spawnPopup(e.x, e.y, "+" + pts, cIdx)
        if (root.comboMult >= 2) root.spawnPopup(e.x, e.y - 12, "×" + root.comboMult + "!", 1)
        if (e.tier === 9 || e.tier === 5) root.playSfx(sfxSteel)
        else root.playComboSfx(e.comboStep || 1)
        if (e.tier === 3) {
          if (!root.reduceEffects) root.hitstopTimer = 0.025
          root.triggerShake(2.5)
        }
      } else if (e.type === "prism_hit") {
        root.playSfx(sfxSteel)
      } else if (e.type === "fuse_explode") {
        root.spawnBurst(e.x, e.y, 24, 1, 1.5)
        root.spawnPopup(e.x, e.y, "BLAST!", 1)
        root.playSfx(sfxExplode)
        if (!root.reduceEffects) root.hitstopTimer = 0.025
        root.triggerShake(3.5)
      } else if (e.type === "powerup_drop") {
        root.playSfx(sfxPowDrop)
      } else if (e.type === "powerup_catch") {
        root.spawnBurst(e.x, e.y, 14, 0, 1.2)
        root.spawnPopup(e.x, e.y - 14, kindLabels[e.kind] || "POWER!", 0)
        root.playSfx(sfxPowCatch)
      } else if (e.type === "extra_life") {
        root.playSfx(sfxPowAct)
      } else if (e.type === "laser_fire") {
        root.playSfx(sfxLaser)
      } else if (e.type === "shield_bounce") {
        root.spawnBurst(e.x, e.y, 14, 0, 1.1)
        root.playSfx(sfxShield)
        root.triggerShake(2.0)
      } else if (e.type === "paddle_hit") {
        root.paddleRecoil = 2.0
        root.paddleGlowPulse = 1.0
        root.playSfx(sfxPaddle)
      } else if (e.type === "wall_hit") {
        root.playSfx(sfxWall)
      } else if (e.type === "life_lost") {
        root.playSfx(sfxLifeLost)
        root.triggerShake(4.0)
      } else if (e.type === "round_clear") {
        root.playSfx(sfxRoundClear)
      } else if (e.type === "game_over") {
        root.playSfx(sfxGameOver)
      }
    }
  }

  readonly property real musicVolume: 0.55
  property string currentMusicTrack: ""
  property string activeDeck: "A"
  property real xfadeElapsed: 0
  readonly property bool musicActive: (musicDeckA.playbackState === MediaPlayer.PlayingState) || (musicDeckB.playbackState === MediaPlayer.PlayingState)

  function persistMidGame() {
    if (!root.showTitle && root.game && (root.mode === "play" || (root.mode === "ready" && root.hasLaunched))) {
      root.savedRunData = Noid.serializeState(root.game)
      root.writeScores()
    }
  }

  function resumeSavedRun() {
    if (!root.savedRunData) return
    root.playSfx(sfxUiClick)
    var restored = Noid.deserializeState(root.savedRunData)
    if (!restored) {
      root.savedRunData = null
      root.writeScores()
      return
    }
    root.game = restored
    root.showTitle = false
    root.keyLeft = false
    root.keyRight = false
    root.pendingTargetX = null
    root.enteringInitials = false
    root.scoreSavedThisGame = false
    root.clearJuice()
    root.lastMs = Date.now()
    if (root.game.mode === "play") {
      Noid.pause(root.game)
    }
    root.syncFromGame()
    root.rebuildBricks()
    root.syncMusic()
    gameCanvas.requestPaint()
    keyCatcher.forceActiveFocus()
  }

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
    root.paused = !!root.game.paused
    root.hasLaunched = root.game.hasLaunched
    root.score = root.game.score
    root.lives = root.game.lives
    root.round = root.game.round
    root.roundName = root.game.roundName
    root.ballX = root.game.ballX
    root.ballY = root.game.ballY
    root.paddleX = root.game.paddleX
    root.paddleW = root.game.paddleW || Noid.PADDLE_W
    root.aimAngle = root.game.aimAngle
    root.combo = root.game.combo || 0
    root.comboMult = root.game.comboMult || 1
    root.comboTimer = root.game.comboTimer || 0
    root.shieldActive = !!root.game.shieldActive
    var t = root.game.timers || {}
    root.laserActive = (t.laser || 0) > 0
    var pills = []
    if ((t.wide || 0) > 0) pills.push("W " + Math.ceil(t.wide) + "s")
    if ((t.laser || 0) > 0) pills.push("L " + Math.ceil(t.laser) + "s")
    if ((t.catch || 0) > 0) pills.push("C " + Math.ceil(t.catch) + "s")
    if ((t.slow || 0) > 0) pills.push("S " + Math.ceil(t.slow) + "s")
    if ((t.shield || 0) > 0) pills.push("F " + Math.ceil(t.shield) + "s")
    root.activePowerupList = pills
    root.syncMusic()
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
        maxHp: b.maxHp,
        alive: b.alive,
        row: b.row
      })
    }
    root.brickView = list
    gameCanvas.requestPaint()
  }

  function startFromTitle() {
    root.playSfx(sfxUiClick)
    root.showTitle = false
    root.newGame()
    keyCatcher.forceActiveFocus()
  }

  function newGame() {
    root.game = Noid.newGame(Math.floor(Date.now() % 100000) + 1)
    root.keyLeft = false
    root.keyRight = false
    root.pendingTargetX = null
    root.enteringInitials = false
    root.scoreSavedThisGame = false
    root.clearJuice()
    if (root.savedRunData !== null) {
      root.savedRunData = null
      root.saveScores()
    }
    root.lastMs = Date.now()
    root.syncFromGame()
    root.rebuildBricks()
    root.syncMusic()
    gameCanvas.requestPaint()
    keyCatcher.forceActiveFocus()
  }

  function launchBall() {
    if (root.showTitle || !root.game || root.mode !== "ready") return
    if (Noid.launch(root.game)) {
      console.log("quattronoid: launch")
      root.lastMs = Date.now()
      root.syncFromGame()
      gameCanvas.requestPaint()
    }
  }

  function pauseGame() {
    if (root.showTitle || !root.game || !Noid.pause(root.game)) return
    root.paused = true
    root.keyLeft = false
    root.keyRight = false
    root.syncMusic()
    root.persistMidGame()
    console.log("quattronoid: pause")
  }

  function resumeGame() {
    if (!root.game || !Noid.resume(root.game)) return
    root.paused = false
    root.lastMs = Date.now()
    root.syncMusic()
    console.log("quattronoid: resume")
    keyCatcher.forceActiveFocus()
  }

  function attractTick() {
    if (!root.opened || !root.showTitle || !root.attractGame) return
    var now = Date.now()
    var dt = (now - root.attractLastMs) / 1000
    root.attractLastMs = now
    if (!isFinite(dt) || dt < 0) dt = 0
    if (dt > 0.05) dt = 0.05

    if (root.attractGame.mode === "over") {
      root.attractGame = Noid.newGame(42)
    }
    if (Noid.isHeld(root.attractGame)) {
      Noid.launch(root.attractGame)
    }
    Noid.step(root.attractGame, dt, {
      left: false,
      right: false,
      targetX: root.attractGame.ballX
    })
    gameCanvas.requestPaint()
  }

  function tick() {
    if (!root.game || root.showTitle) return
    var now = Date.now()
    var dt = (now - root.lastMs) / 1000
    root.lastMs = now
    if (!isFinite(dt) || dt < 0) dt = 0
    if (dt > 0.05) dt = 0.05

    if (root.hitstopTimer > 0) {
      root.hitstopTimer = Math.max(0, root.hitstopTimer - dt)
      root.stepJuice(dt)
      gameCanvas.requestPaint()
      return
    }

    var ev = Noid.step(root.game, dt, {
      left: root.keyLeft,
      right: root.keyRight,
      targetX: root.pendingTargetX
    })
    root.pendingTargetX = null
    root.syncFromGame()
    root.processJuiceEvents(root.game.events)
    root.stepJuice(dt)

    if (ev.brickHit || ev.roundCleared) {
      root.rebuildBricks()
    } else {
      gameCanvas.requestPaint()
    }
    if (ev.lifeLost) {
      console.log("quattronoid: life lost")
    }
    if (ev.gameOver) {
      root.syncMusic()
      if (root.savedRunData !== null) {
        root.savedRunData = null
        root.saveScores()
      }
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

  function bestRound() {
    var top = 1
    for (var i = 0; i < root.highScores.length; i++) {
      if (root.highScores[i].round > top) top = root.highScores[i].round
    }
    return Math.max(top, root.round)
  }

  function toggleSetting(key) {
    root.playSfx(sfxUiClick)
    if (key === "sfx") root.sfxEnabled = !root.sfxEnabled
    else if (key === "music") {
      root.musicEnabled = !root.musicEnabled
      root.syncMusic()
    } else if (key === "reduceEffects") {
      root.reduceEffects = !root.reduceEffects
      backdropCanvas.requestPaint()
      gameCanvas.requestPaint()
    }
    root.settingsDirty = true
    root.saveScores()
    keyCatcher.forceActiveFocus()
  }

  // ------------------------------------------------------------------ audio
  AudioOutput { id: musicOutA; volume: 0 }
  AudioOutput { id: musicOutB; volume: 0 }

  MediaPlayer {
    id: musicDeckA
    objectName: "musicDeckA"
    audioOutput: musicOutA
    loops: MediaPlayer.Infinite
  }

  MediaPlayer {
    id: musicDeckB
    objectName: "musicDeckB"
    audioOutput: musicOutB
    loops: MediaPlayer.Infinite
  }

  Timer {
    id: xfadeTimer
    interval: 20
    repeat: true
    onTriggered: {
      root.xfadeElapsed += 0.02
      var t = Math.min(1.0, root.xfadeElapsed / 0.4)
      var inVol = root.musicVolume * t
      var outVol = root.musicVolume * (1.0 - t)
      if (root.activeDeck === "B") {
        musicOutB.volume = inVol
        musicOutA.volume = outVol
        if (t >= 1.0) {
          musicDeckA.stop()
          musicOutA.volume = 0
          xfadeTimer.stop()
        }
      } else {
        musicOutA.volume = inVol
        musicOutB.volume = outVol
        if (t >= 1.0) {
          musicDeckB.stop()
          musicOutB.volume = 0
          xfadeTimer.stop()
        }
      }
    }
  }

  function desiredMusicTrack() {
    if (!root.opened || !root.musicEnabled || root.paused) return ""
    if (root.showTitle) return "title"
    if (root.mode === "over") return "game_over"
    if (root.round >= 7 || root.lives === 1) return "play_drive"
    return "play_calm"
  }

  function trackUrl(name) {
    if (name === "title") return Qt.resolvedUrl("audio/music/title.ogg")
    if (name === "play_calm") return Qt.resolvedUrl("audio/music/play_calm.ogg")
    if (name === "play_drive") return Qt.resolvedUrl("audio/music/play_drive.ogg")
    if (name === "game_over") return Qt.resolvedUrl("audio/music/game_over.ogg")
    return ""
  }

  function stopAudio() {
    xfadeTimer.stop()
    musicDeckA.stop()
    musicDeckB.stop()
    musicOutA.volume = 0
    musicOutB.volume = 0
    root.currentMusicTrack = ""
  }

  function syncMusic() {
    var target = root.desiredMusicTrack()
    if (target === "") {
      root.stopAudio()
      return
    }
    if (target === root.currentMusicTrack && root.musicActive) return
    var wasPlaying = root.musicActive && root.currentMusicTrack !== ""
    root.currentMusicTrack = target
    var url = root.trackUrl(target)
    if (!wasPlaying) {
      xfadeTimer.stop()
      root.activeDeck = "A"
      musicDeckB.stop()
      musicOutB.volume = 0
      musicDeckA.source = url
      musicOutA.volume = root.musicVolume
      musicDeckA.play()
    } else {
      var nextDeck = root.activeDeck === "A" ? "B" : "A"
      root.activeDeck = nextDeck
      root.xfadeElapsed = 0
      if (nextDeck === "B") {
        musicDeckB.source = url
        musicOutB.volume = 0
        musicDeckB.play()
      } else {
        musicDeckA.source = url
        musicOutA.volume = 0
        musicDeckA.play()
      }
      xfadeTimer.restart()
    }
  }

  SoundEffect { id: sfxPaddle; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/paddle_hit.wav") }
  SoundEffect { id: sfxWall; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/wall_tick.wav") }
  SoundEffect { id: sfxHit1; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_01.wav") }
  SoundEffect { id: sfxHit2; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_02.wav") }
  SoundEffect { id: sfxHit3; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_03.wav") }
  SoundEffect { id: sfxHit4; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_04.wav") }
  SoundEffect { id: sfxHit5; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_05.wav") }
  SoundEffect { id: sfxHit6; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_06.wav") }
  SoundEffect { id: sfxHit7; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_07.wav") }
  SoundEffect { id: sfxHit8; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_08.wav") }
  SoundEffect { id: sfxTough; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_tough.wav") }
  SoundEffect { id: sfxArmored; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_armored.wav") }
  SoundEffect { id: sfxSteel; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_steel.wav") }
  SoundEffect { id: sfxExplode; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_explode.wav") }
  SoundEffect { id: sfxPowDrop; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/powerup_drop.wav") }
  SoundEffect { id: sfxPowCatch; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/powerup_catch.wav") }
  SoundEffect { id: sfxPowAct; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/powerup_activate.wav") }
  SoundEffect { id: sfxLaser; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/laser_pulse.wav") }
  SoundEffect { id: sfxShield; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/shield_bounce.wav") }
  SoundEffect { id: sfxLifeLost; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/life_lost.wav") }
  SoundEffect { id: sfxRoundClear; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/round_clear.wav") }
  SoundEffect { id: sfxGameOver; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/game_over_sfx.wav") }
  SoundEffect { id: sfxUiClick; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/ui_click.wav") }

  function playSfx(eff) {
    if (!root.sfxEnabled || !root.opened || !eff) return
    if (eff.status === SoundEffect.Ready) eff.play()
  }

  function playComboSfx(stepNum) {
    var s = Math.max(1, Math.min(8, Math.floor(stepNum || 1)))
    var arr = [sfxHit1, sfxHit2, sfxHit3, sfxHit4, sfxHit5, sfxHit6, sfxHit7, sfxHit8]
    root.playSfx(arr[s - 1])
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
        var parsed = JSON.parse(raw)
        root.highScores = Noid.cleanScores(parsed)
        if (parsed && parsed.settings && typeof parsed.settings === "object") {
          if (typeof parsed.settings.sfxEnabled === "boolean") root.sfxEnabled = parsed.settings.sfxEnabled
          if (typeof parsed.settings.musicEnabled === "boolean") root.musicEnabled = parsed.settings.musicEnabled
          if (typeof parsed.settings.reduceEffects === "boolean") root.reduceEffects = parsed.settings.reduceEffects
        }
        if (parsed && parsed.savedRun && Noid.deserializeState(parsed.savedRun) !== null) {
          root.savedRunData = parsed.savedRun
        } else {
          root.savedRunData = null
        }
      } catch (e) {
        root.highScores = []
        root.savedRunData = null
      }
    } else {
      root.highScores = []
      root.savedRunData = null
    }
    root.scoresLoaded = true
    root.syncMusic()
    backdropCanvas.requestPaint()
  }

  function writeScores() {
    if (!root.scoresLoaded) return
    saveTimer.stop()
    var payload = JSON.stringify({
      version: 1,
      settings: {
        sfxEnabled: root.sfxEnabled,
        musicEnabled: root.musicEnabled,
        reduceEffects: root.reduceEffects
      },
      savedRun: root.savedRunData,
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

  // ------------------------------------------------------------------- loops
  Timer {
    id: attractLoop
    objectName: "attractLoop"
    interval: 16
    repeat: true
    running: root.opened && root.showTitle
    onRunningChanged: {
      if (running) root.attractLastMs = Date.now()
    }
    onTriggered: root.attractTick()
  }

  Timer {
    id: loop
    objectName: "loop"
    interval: 16
    repeat: true
    running: root.opened && !root.showTitle && !root.paused && (root.mode === "ready" || root.mode === "play")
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
    root.attractLastMs = Date.now()
    root.syncMusic()
    backdropCanvas.requestPaint()
    gameCanvas.requestPaint()
    titleLogoCanvas.requestPaint()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    focusRetryTimer.restart()
  }

  function close() {
    if (!root.opened) return
    if (!root.showTitle && (root.mode === "play" || (root.mode === "ready" && root.hasLaunched))) {
      root.pauseGame()
    }
    root.keyLeft = false
    root.keyRight = false
    root.opened = false
    root.syncMusic()
    if (root.scoreSavedThisGame || root.settingsDirty) {
      root.writeScores()
      root.settingsDirty = false
    }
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
            if (event.isAutoRepeat) { event.accepted = true; return }
            if (root.enteringInitials) {
              root.cancelInitials()
            } else if (root.showTitle || root.mode === "over") {
              root.close()
            } else if (root.paused) {
              root.resumeGame()
            } else {
              root.pauseGame()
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
            if (event.isAutoRepeat) { event.accepted = true; return }
            if (root.showTitle) root.startFromTitle()
            else if (root.paused) root.resumeGame()
            else if (root.mode === "ready") root.launchBall()
            else if (root.mode === "play") {
              Noid.launch(root.game)
              root.syncFromGame()
              gameCanvas.requestPaint()
            }
            event.accepted = true
          } else if (event.key === Qt.Key_P) {
            if (event.isAutoRepeat) { event.accepted = true; return }
            if (root.showTitle) return
            if (root.paused) root.resumeGame()
            else if (root.mode === "play" || (root.mode === "ready" && root.hasLaunched)) root.pauseGame()
            event.accepted = true
          } else if (event.key === Qt.Key_R) {
            if (event.isAutoRepeat) { event.accepted = true; return }
            if (root.showTitle && root.hasSavedRun) root.resumeSavedRun()
            event.accepted = true
          } else if (event.key === Qt.Key_F2) {
            if (event.isAutoRepeat) { event.accepted = true; return }
            if (root.showTitle) root.startFromTitle()
            else root.newGame()
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (event.isAutoRepeat) { event.accepted = true; return }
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

              // Combo badge + decay bar
              Rectangle {
                visible: root.combo >= 2
                anchors.verticalCenter: parent.verticalCenter
                width: comboText.implicitWidth + 10
                height: Style.font.body + 4
                radius: 4
                color: root.mix(root.background, root.urgent, 0.28)
                border.width: 1
                border.color: root.urgent

                Text {
                  id: comboText
                  anchors.centerIn: parent
                  text: "×" + root.comboMult
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Math.max(10, Style.font.body - 2)
                  font.bold: true
                }
                Rectangle {
                  anchors.left: parent.left
                  anchors.bottom: parent.bottom
                  height: 2
                  width: parent.width * Math.max(0, Math.min(1, root.comboTimer / Noid.COMBO_WINDOW))
                  color: root.urgent
                }
              }

              // Active power-up timer pills
              Repeater {
                model: root.activePowerupList
                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: pillTxt.implicitWidth + 10
                  height: Style.font.body + 2
                  radius: 4
                  color: root.mix(root.background, root.accent, 0.22)
                  border.width: 1
                  border.color: root.accent
                  Text {
                    id: pillTxt
                    anchors.centerIn: parent
                    text: modelData
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                  }
                }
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

              Rectangle {
                id: pauseButton
                objectName: "pauseButton"
                readonly property bool canToggle: !root.showTitle && (root.paused || root.mode === "play" || (root.mode === "ready" && root.hasLaunched))
                width: pauseBtnRow.implicitWidth + Style.spacing.sm * 2
                height: Math.max(Style.font.body + 8, 22)
                radius: Math.max(4, root.cornerRadius * 0.4)
                antialiasing: true
                color: root.mix(root.background, root.accent, canToggle ? 0.16 : 0.06)
                border.width: 1
                border.color: canToggle ? root.accent : root.border
                opacity: canToggle ? 1.0 : 0.45

                Row {
                  id: pauseBtnRow
                  anchors.centerIn: parent
                  spacing: 5

                  Item {
                    width: 8
                    height: 10
                    anchors.verticalCenter: parent.verticalCenter

                    Row {
                      visible: !root.paused
                      anchors.centerIn: parent
                      spacing: 2
                      Rectangle { width: 2; height: 9; radius: 1; antialiasing: true; color: root.foreground }
                      Rectangle { width: 2; height: 9; radius: 1; antialiasing: true; color: root.foreground }
                    }
                    Text {
                      visible: root.paused
                      anchors.centerIn: parent
                      text: "▶"
                      color: root.accent
                      font.family: root.fontFamily
                      font.pixelSize: 9
                    }
                  }

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.paused ? "Resume" : "Pause"
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Math.max(10, Style.font.body - 2)
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  enabled: pauseButton.canToggle
                  onClicked: {
                    root.logMouseOnce()
                    root.playSfx(sfxUiClick)
                    if (root.paused) root.resumeGame()
                    else root.pauseGame()
                    keyCatcher.forceActiveFocus()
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
              border.width: (!root.showTitle && root.mode !== "over" && root.lives === 1) ? 2 : 1
              border.color: (!root.showTitle && root.mode !== "over" && root.lives === 1)
                            ? root.mix(root.accent, root.urgent, root.reduceEffects ? 0.65 : (0.5 + 0.5 * Math.sin(root.tensionPhase)))
                            : root.accent
              clip: true
              transform: Translate { x: root.shakeX; y: root.shakeY }

              readonly property real k: Math.min(width / Noid.FIELD_W, height / Noid.FIELD_H)
              readonly property real ox: (width - Noid.FIELD_W * k) / 2
              readonly property real oy: (height - Noid.FIELD_H * k) / 2

              // Static holographic backdrop Canvas (repainted ONLY on resize/theme/reduceEffects)
              Canvas {
                id: backdropCanvas
                objectName: "backdropCanvas"
                anchors.fill: parent
                z: 1
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                  var ctx = getContext("2d")
                  var w = width
                  var h = height
                  if (w <= 0 || h <= 0) return
                  ctx.clearRect(0, 0, w, h)

                  // Deep obsidian/space background
                  ctx.fillStyle = "#07080d"
                  ctx.fillRect(0, 0, w, h)

                  var k = fieldItem.k
                  var ox = fieldItem.ox
                  var oy = fieldItem.oy
                  var fw = Noid.FIELD_W * k
                  var fh = Noid.FIELD_H * k

                  // Subtle holographic perspective grid
                  ctx.strokeStyle = root.rgbaStr(root.accent, root.reduceEffects ? 0.07 : 0.12)
                  ctx.lineWidth = 1
                  ctx.beginPath()
                  var cols = 12
                  for (var c = 0; c <= cols; c++) {
                    var gxTop = ox + (c / cols) * fw
                    var gxBot = ox + ((c / cols - 0.5) * 1.18 + 0.5) * fw
                    ctx.moveTo(gxTop, oy)
                    ctx.lineTo(gxBot, oy + fh)
                  }
                  var rows = 15
                  for (var r = 0; r <= rows; r++) {
                    var gy = oy + Math.pow(r / rows, 1.12) * fh
                    ctx.moveTo(ox, gy)
                    ctx.lineTo(ox + fw, gy)
                  }
                  ctx.stroke()

                  // Subtle scanline sheen (skipped when reduceEffects is enabled)
                  if (!root.reduceEffects) {
                    ctx.fillStyle = root.rgbaStr(root.foreground, 0.025)
                    for (var sy = 0; sy < h; sy += 4) {
                      ctx.fillRect(0, sy, w, 1)
                    }
                  }

                  // Framed inner neon border (2-layer alpha stroke)
                  ctx.strokeStyle = root.rgbaStr(root.accent, 0.22)
                  ctx.lineWidth = 3
                  ctx.strokeRect(ox + 1.5, oy + 1.5, fw - 3, fh - 3)
                  ctx.strokeStyle = root.rgbaStr(root.accent, 0.55)
                  ctx.lineWidth = 1
                  ctx.strokeRect(ox + 1.5, oy + 1.5, fw - 3, fh - 3)
                }
              }

              // Dynamic gameplay Canvas (no blur, no per-frame CanvasGradient)
              Canvas {
                id: gameCanvas
                objectName: "gameCanvas"
                anchors.fill: parent
                z: 5
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                  var ctx = getContext("2d")
                  var w = width
                  var h = height
                  if (w <= 0 || h <= 0) return
                  ctx.clearRect(0, 0, w, h)

                  var k = fieldItem.k
                  var ox = fieldItem.ox
                  var oy = fieldItem.oy
                  if (k <= 0) return

                  var bricks = root.showTitle
                    ? (root.attractGame ? root.attractGame.bricks : [])
                    : (root.game ? root.game.bricks : root.brickView)

                  var cNormal = root.rgbaStr(root.accent, 1.0)
                  var cTough = root.rgbaStr(root.mix(root.accent, root.urgent, 0.5), 1.0)
                  var cArmored = root.rgbaStr(root.urgent, 1.0)
                  var cFuse = root.rgbaStr(root.mix(root.urgent, root.foreground, 0.22), 1.0)
                  var cPrism = root.rgbaStr(root.mix(root.accent, root.foreground, 0.35), 1.0)
                  var cSlider = root.rgbaStr(root.mix(root.accent, root.urgent, 0.28), 1.0)
                  var cSteel = root.rgbaStr(root.mix(root.foreground, root.background, 0.55), 1.0)
                  var cEdge = root.rgbaStr(root.foreground, 0.65)
                  var cGlint = "rgba(255,255,255,0.28)"
                  var cCrack = "rgba(255,255,255,0.72)"

                  for (var i = 0; i < bricks.length; i++) {
                    var b = bricks[i]
                    if (!b || !b.alive) continue
                    var bx = ox + b.x * k
                    var by = oy + b.y * k
                    var bw = b.w * k
                    var bh = b.h * k
                    var unbreakable = (b.type === 9 || b.type === 5)
                    var lost = unbreakable ? 0 : Math.max(0, b.maxHp - b.hp)
                    var alpha = unbreakable ? 1.0 : (lost === 0 ? 1.0 : (lost === 1 ? 0.78 : 0.6))

                    ctx.save()
                    ctx.globalAlpha = alpha
                    ctx.fillStyle = b.type === 9 ? cSteel
                                  : (b.type === 6 ? cSlider
                                  : (b.type === 5 ? cPrism
                                  : (b.type === 4 ? cFuse
                                  : (b.type === 3 ? cArmored
                                  : (b.type === 2 ? cTough : cNormal)))))
                    ctx.fillRect(bx, by, bw, bh)

                    // Beveled specular top-edge glint
                    ctx.fillStyle = cGlint
                    ctx.fillRect(bx + 1, by + 1, Math.max(1, bw - 2), Math.max(1.5, 2 * k))

                    if (b.type === 2) {
                      ctx.strokeStyle = cEdge
                      ctx.lineWidth = 1
                      ctx.strokeRect(bx + 0.5, by + 0.5, bw - 1, bh - 1)
                      ctx.strokeRect(bx + 3 * k, by + 3 * k, Math.max(1, bw - 6 * k), Math.max(1, bh - 6 * k))
                    } else if (b.type === 3) {
                      var dot = Math.max(2, 2.5 * k)
                      ctx.fillStyle = cEdge
                      ctx.fillRect(bx + 2 * k, by + 2 * k, dot, dot)
                      ctx.fillRect(bx + bw - 2 * k - dot, by + 2 * k, dot, dot)
                      ctx.fillRect(bx + 2 * k, by + bh - 2 * k - dot, dot, dot)
                      ctx.fillRect(bx + bw - 2 * k - dot, by + bh - 2 * k - dot, dot, dot)
                      ctx.strokeStyle = cEdge
                      ctx.lineWidth = Math.max(1, 1.5 * k)
                      ctx.beginPath()
                      ctx.moveTo(bx + bw * 0.30, by + bh * 0.8)
                      ctx.lineTo(bx + bw * 0.42, by + bh * 0.2)
                      ctx.moveTo(bx + bw * 0.58, by + bh * 0.8)
                      ctx.lineTo(bx + bw * 0.70, by + bh * 0.2)
                      ctx.stroke()
                    } else if (b.type === 4) {
                      // Fuse: hazard diamond
                      ctx.strokeStyle = "#ffffff"
                      ctx.lineWidth = Math.max(1, 1.4 * k)
                      ctx.beginPath()
                      ctx.moveTo(bx + bw * 0.5, by + 2 * k)
                      ctx.lineTo(bx + bw * 0.5 + 5 * k, by + bh * 0.5)
                      ctx.lineTo(bx + bw * 0.5, by + bh - 2 * k)
                      ctx.lineTo(bx + bw * 0.5 - 5 * k, by + bh * 0.5)
                      ctx.closePath()
                      ctx.stroke()
                    } else if (b.type === 5) {
                      // Prism: diamond chevron bumper
                      ctx.strokeStyle = cEdge
                      ctx.lineWidth = Math.max(1, 1.4 * k)
                      ctx.strokeRect(bx + 0.5, by + 0.5, bw - 1, bh - 1)
                      ctx.beginPath()
                      ctx.moveTo(bx + 4 * k, by + bh * 0.5)
                      ctx.lineTo(bx + bw * 0.5, by + 2 * k)
                      ctx.lineTo(bx + bw - 4 * k, by + bh * 0.5)
                      ctx.lineTo(bx + bw * 0.5, by + bh - 2 * k)
                      ctx.closePath()
                      ctx.stroke()
                    } else if (b.type === 6) {
                      // Slider: dual-arrow rail bar
                      ctx.strokeStyle = cEdge
                      ctx.lineWidth = Math.max(1, 1.4 * k)
                      ctx.beginPath()
                      ctx.moveTo(bx + 5 * k, by + bh * 0.5)
                      ctx.lineTo(bx + bw - 5 * k, by + bh * 0.5)
                      ctx.moveTo(bx + 8 * k, by + 3 * k)
                      ctx.lineTo(bx + 4 * k, by + bh * 0.5)
                      ctx.lineTo(bx + 8 * k, by + bh - 3 * k)
                      ctx.moveTo(bx + bw - 8 * k, by + 3 * k)
                      ctx.lineTo(bx + bw - 4 * k, by + bh * 0.5)
                      ctx.lineTo(bx + bw - 8 * k, by + bh - 3 * k)
                      ctx.stroke()
                    } else if (b.type === 9) {
                      ctx.strokeStyle = cEdge
                      ctx.lineWidth = Math.max(1, 1.5 * k)
                      ctx.beginPath()
                      ctx.moveTo(bx + 4 * k, by + 3 * k)
                      ctx.lineTo(bx + bw - 4 * k, by + bh - 3 * k)
                      ctx.moveTo(bx + bw - 4 * k, by + 3 * k)
                      ctx.lineTo(bx + 4 * k, by + bh - 3 * k)
                      ctx.stroke()
                    }

                    if (lost > 0) {
                      ctx.strokeStyle = cCrack
                      ctx.lineWidth = Math.max(1, 1.6 * k)
                      ctx.beginPath()
                      for (var cr = 0; cr < lost; cr++) {
                        var cx0 = bx + bw * (0.35 + cr * 0.28)
                        ctx.moveTo(cx0 - 3 * k, by + 2 * k)
                        ctx.lineTo(cx0 + 3 * k, by + bh - 2 * k)
                      }
                      ctx.stroke()
                    }
                    ctx.restore()
                  }

                  if (!root.showTitle && root.game) {
                    // Floor Shield barrier
                    if (root.shieldActive) {
                      var sy = oy + Noid.SHIELD_Y * k
                      ctx.strokeStyle = root.rgbaStr(root.accent, 0.3)
                      ctx.lineWidth = 4 * k
                      ctx.beginPath()
                      ctx.moveTo(ox, sy)
                      ctx.lineTo(ox + Noid.FIELD_W * k, sy)
                      ctx.stroke()
                      ctx.strokeStyle = "#ffffff"
                      ctx.lineWidth = 1.5 * k
                      ctx.beginPath()
                      ctx.moveTo(ox, sy)
                      ctx.lineTo(ox + Noid.FIELD_W * k, sy)
                      ctx.stroke()
                    }

                    // Falling power-up capsules
                    var caps = root.game.capsules || []
                    ctx.textAlign = "center"
                    ctx.textBaseline = "middle"
                    ctx.font = "bold " + Math.max(9, Math.round(9 * k)) + "px " + (root.fontFamily || "sans-serif")
                    for (var ci = 0; ci < caps.length; ci++) {
                      var cap = caps[ci]
                      var cw = Noid.CAPSULE_W * k
                      var ch = Noid.CAPSULE_H * k
                      var cx = ox + cap.x * k - cw / 2
                      var cy = oy + cap.y * k - ch / 2
                      var isUrg = (cap.kind === "M" || cap.kind === "L" || cap.kind === "+")
                      ctx.fillStyle = root.rgbaStr(isUrg ? root.urgent : root.accent, 0.92)
                      ctx.fillRect(cx, cy, cw, ch)
                      ctx.strokeStyle = "#ffffff"
                      ctx.lineWidth = 1
                      ctx.strokeRect(cx + 0.5, cy + 0.5, cw - 1, ch - 1)
                      ctx.fillStyle = "#ffffff"
                      ctx.fillText(cap.kind, cx + cw / 2, cy + ch / 2 + 0.5)
                    }

                    // Laser bolts
                    var bolts = root.game.bolts || []
                    ctx.fillStyle = root.rgbaStr(root.urgent, 0.95)
                    for (var li = 0; li < bolts.length; li++) {
                      var bolt = bolts[li]
                      ctx.fillRect(ox + (bolt.x - Noid.BOLT_W / 2) * k, oy + bolt.y * k, Noid.BOLT_W * k, Noid.BOLT_H * k)
                    }

                    // Ball motion trail (ring buffer, zero GC churn)
                    var gballs = root.game.balls || []
                    var trailMax = root.reduceEffects ? 3 : root.trailSlots
                    for (var ti = 0; ti < trailMax; ti++) {
                      var tIdx = (root.trailHead - 1 - ti + root.trailSlots) % root.trailSlots
                      var tAlpha = (1 - ti / trailMax) * 0.28
                      for (var tbi = 0; tbi < gballs.length; tbi++) {
                        var tSlot = tbi * root.trailSlots + tIdx
                        if (root.trailA[tSlot] > 0) {
                          ctx.save()
                          ctx.globalAlpha = tAlpha
                          ctx.fillStyle = root.pColors[0]
                          ctx.beginPath()
                          ctx.arc(ox + root.trailX[tSlot] * k, oy + root.trailY[tSlot] * k, Math.max(2, (Noid.BALL_R - ti * 0.5) * k), 0, Math.PI * 2)
                          ctx.fill()
                          ctx.restore()
                        }
                      }
                    }

                    // Extra balls (g.balls[1..]) for multiball
                    for (var gi = 1; gi < gballs.length; gi++) {
                      var gb = gballs[gi]
                      var gbx = ox + gb.x * k
                      var gby = oy + gb.y * k
                      var gbr = Math.max(5, Noid.BALL_R * k)
                      ctx.fillStyle = root.rgbaStr(root.accent, 0.35)
                      ctx.beginPath()
                      ctx.arc(gbx, gby, gbr * 1.4, 0, Math.PI * 2)
                      ctx.fill()
                      ctx.fillStyle = "#ffffff"
                      ctx.beginPath()
                      ctx.arc(gbx, gby, gbr, 0, Math.PI * 2)
                      ctx.fill()
                    }

                    // 192-particle pooled sparks & shards
                    for (var pi = 0; pi < root.px.length; pi++) {
                      if (root.plife[pi] > 0) {
                        var pa = root.plife[pi] / root.pmax[pi]
                        var ps = root.psize[pi] * k
                        ctx.save()
                        ctx.globalAlpha = pa
                        ctx.fillStyle = root.pColors[root.pcolIdx[pi]]
                        ctx.fillRect(ox + root.px[pi] * k - ps / 2, oy + root.py[pi] * k - ps / 2, ps, ps)
                        ctx.restore()
                      }
                    }

                    // 24-slot floating score & combo popups
                    ctx.textAlign = "center"
                    ctx.textBaseline = "middle"
                    ctx.font = "bold " + Math.max(10, Math.round(11 * k)) + "px " + (root.fontFamily || "sans-serif")
                    for (var ppi = 0; ppi < root.popLife.length; ppi++) {
                      if (root.popLife[ppi] > 0) {
                        ctx.save()
                        ctx.globalAlpha = root.popLife[ppi] / root.popMax[ppi]
                        ctx.fillStyle = root.pColors[root.popColIdx[ppi]]
                        ctx.fillText(root.popText[ppi], ox + root.popX[ppi] * k, oy + root.popY[ppi] * k)
                        ctx.restore()
                      }
                    }
                  }

                  // Dotted holographic launch aim line in ready mode or when ball caught
                  var anyCaught = false
                  if (root.game && root.game.balls) {
                    for (var bi = 0; bi < root.game.balls.length; bi++) {
                      if (root.game.balls[bi].caught) { anyCaught = true; break }
                    }
                  }
                  if (!root.showTitle && (root.mode === "ready" || anyCaught)) {
                    var ax = ox + root.paddleX * k
                    var ay = oy + Noid.BALL_HELD_Y * k
                    var dx = Math.sin(root.aimAngle)
                    var dy = -Math.cos(root.aimAngle)
                    ctx.fillStyle = root.rgbaStr(root.accent, 0.75)
                    for (var d = 1; d <= 9; d++) {
                      var dist = d * 10 * k
                      var px = ax + dx * dist
                      var py = ay + dy * dist
                      var rad = Math.max(1.5, (3.2 - d * 0.2) * k)
                      ctx.beginPath()
                      ctx.arc(px, py, rad, 0, Math.PI * 2)
                      ctx.fill()
                    }
                  }

                  // Attract-mode demo paddle & ball when title screen is active
                  if (root.showTitle && root.attractGame) {
                    var ag = root.attractGame
                    var apw = Noid.PADDLE_W * k
                    var aph = Noid.PADDLE_H * k
                    var apx = ox + ag.paddleX * k - apw / 2
                    var apy = oy + Noid.PADDLE_Y * k
                    ctx.fillStyle = root.rgbaStr(root.accent, 0.22)
                    ctx.fillRect(apx - 4 * k, apy - 3 * k, apw + 8 * k, aph + 6 * k)
                    ctx.fillStyle = root.rgbaStr(root.accent, 0.85)
                    ctx.fillRect(apx, apy, apw, aph)

                    var abx = ox + ag.ballX * k
                    var aby = oy + ag.ballY * k
                    var abr = Math.max(5, Noid.BALL_R * k)
                    ctx.fillStyle = root.rgbaStr(root.accent, 0.3)
                    ctx.beginPath()
                    ctx.arc(abx, aby, abr * 1.6, 0, Math.PI * 2)
                    ctx.fill()
                    ctx.fillStyle = "#ffffff"
                    ctx.beginPath()
                    ctx.arc(abx, aby, abr, 0, Math.PI * 2)
                    ctx.fill()
                  }
                }
              }

              // Play-field MouseArea sits under overlays
              MouseArea {
                id: playMouse
                anchors.fill: parent
                z: 10
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                onPositionChanged: function(mouse) {
                  root.logMouseOnce()
                  if (root.showTitle || root.paused || root.mode === "over") return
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
                  if (root.showTitle) return
                  if (root.paused) root.resumeGame()
                  else if (root.mode === "ready") root.launchBall()
                  else if (root.mode === "play") {
                    if (!Noid.launch(root.game)) root.pauseGame()
                    else { root.syncFromGame(); gameCanvas.requestPaint() }
                  }
                  keyCatcher.forceActiveFocus()
                }
              }

              // Paddle + glow + sweet-spot markers + laser emitters
              Item {
                id: paddleItem
                objectName: "paddle"
                z: 20
                visible: !root.showTitle && root.mode !== "over"
                width: root.paddleW * fieldItem.k
                height: Noid.PADDLE_H * fieldItem.k
                x: fieldItem.ox + root.paddleX * fieldItem.k - width / 2
                y: fieldItem.oy + (Noid.PADDLE_Y + root.paddleRecoil) * fieldItem.k

                Rectangle {
                  visible: !root.reduceEffects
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
                  opacity: 0.28 + root.paddleGlowPulse * 0.35
                }
                Rectangle {
                  anchors.fill: parent
                  radius: height / 2
                  antialiasing: true
                  color: root.accent
                }
                // Sweet-spot tick markers (±35%..±55% from center)
                Rectangle {
                  width: parent.width * 0.10
                  height: Math.max(2, parent.height * 0.45)
                  radius: 1
                  antialiasing: true
                  color: root.foreground
                  opacity: 0.75
                  anchors.verticalCenter: parent.verticalCenter
                  x: parent.width * 0.225
                }
                Rectangle {
                  width: parent.width * 0.10
                  height: Math.max(2, parent.height * 0.45)
                  radius: 1
                  antialiasing: true
                  color: root.foreground
                  opacity: 0.75
                  anchors.verticalCenter: parent.verticalCenter
                  x: parent.width * 0.675
                }
                // Twin pulse laser emitters when Pulse active
                Rectangle {
                  visible: root.laserActive
                  width: Math.max(3, 4 * fieldItem.k)
                  height: Math.max(4, 6 * fieldItem.k)
                  radius: 1
                  color: root.urgent
                  anchors.bottom: parent.top
                  x: 4 * fieldItem.k
                }
                Rectangle {
                  visible: root.laserActive
                  width: Math.max(3, 4 * fieldItem.k)
                  height: Math.max(4, 6 * fieldItem.k)
                  radius: 1
                  color: root.urgent
                  anchors.bottom: parent.top
                  x: parent.width - width - 4 * fieldItem.k
                }
              }

              // Ball (z: 100, held binding directly on paddleItem)
              Item {
                id: ballItem
                objectName: "ball"
                z: 100
                visible: !root.showTitle && (root.mode === "ready" || root.mode === "play")
                width: Math.max(10, 12 * fieldItem.k)
                height: width
                x: root.mode === "ready"
                   ? paddleItem.x + paddleItem.width / 2 - width / 2
                   : fieldItem.ox + root.ballX * fieldItem.k - width / 2
                y: root.mode === "ready"
                   ? paddleItem.y - height
                   : fieldItem.oy + root.ballY * fieldItem.k - height / 2

                Rectangle {
                  visible: !root.reduceEffects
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

            // Round Intro banner + launch prompt (mode === "ready" && !paused && !showTitle)
            Column {
              z: 200
              visible: !root.showTitle && root.mode === "ready" && !root.paused
              anchors.horizontalCenter: parent.horizontalCenter
              y: paddleItem.y - Style.space(64)
              spacing: 4

              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "ROUND " + root.round + " — " + root.roundName.toUpperCase()
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: Style.font.body + 2
                font.bold: true
              }
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "click or Space to launch"
                color: root.foreground
                opacity: 0.85
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
              }
            }

            // TITLE / OPENING overlay
            Rectangle {
              id: titleOverlay
              objectName: "titleOverlay"
              z: 200
              visible: root.showTitle
              anchors.centerIn: parent
              width: Math.min(parent.width - Style.space(28), Style.space(420))
              height: titleCol.implicitHeight + Style.space(32)
              radius: root.cornerRadius
              antialiasing: true
              color: Qt.rgba(root.background.r, root.background.g, root.background.b, 0.88)
              border.width: 1
              border.color: root.accent

              MouseArea {
                anchors.fill: parent
                onClicked: keyCatcher.forceActiveFocus()
              }

              Column {
                id: titleCol
                anchors.centerIn: parent
                width: parent.width - Style.space(28)
                spacing: Style.spacing.sm

                // Custom Canvas holographic QUATTRONOID title banner
                Canvas {
                  id: titleLogoCanvas
                  width: parent.width
                  height: 46
                  onWidthChanged: requestPaint()
                  onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    ctx.textAlign = "center"
                    ctx.textBaseline = "middle"
                    ctx.font = "bold 28px " + (root.fontFamily || "sans-serif")
                    var cx = width / 2
                    var cy = height / 2

                    // Layered cyan / magenta / accent neon stroke glow
                    ctx.lineWidth = 5
                    ctx.strokeStyle = root.rgbaStr(root.accent, 0.25)
                    ctx.strokeText("QUATTRONOID", cx - 1.5, cy)
                    ctx.strokeStyle = root.rgbaStr(root.urgent, 0.28)
                    ctx.strokeText("QUATTRONOID", cx + 1.5, cy)
                    ctx.lineWidth = 1.5
                    ctx.strokeStyle = root.rgbaStr(root.accent, 0.9)
                    ctx.strokeText("QUATTRONOID", cx, cy)
                    ctx.fillStyle = root.rgbaStr(root.foreground, 0.98)
                    ctx.fillText("QUATTRONOID", cx, cy)
                  }
                }

                // High Score & Best Round badge
                Rectangle {
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: badgeRow.implicitWidth + Style.spacing.md * 2
                  height: badgeRow.implicitHeight + 8
                  radius: Math.max(4, root.cornerRadius * 0.4)
                  antialiasing: true
                  color: root.mix(root.background, root.accent, 0.12)
                  border.width: 1
                  border.color: root.border

                  Row {
                    id: badgeRow
                    anchors.centerIn: parent
                    spacing: Style.spacing.md
                    Text {
                      text: "HIGH SCORE " + root.bestScore()
                      color: root.accent
                      font.family: root.fontFamily
                      font.pixelSize: Math.max(10, Style.font.body - 2)
                      font.bold: true
                    }
                    Text {
                      text: "BEST ROUND " + root.bestRound()
                      color: root.foreground
                      font.family: root.fontFamily
                      font.pixelSize: Math.max(10, Style.font.body - 2)
                      font.bold: true
                    }
                  }
                }

                // Primary PLAY + RESUME CTAs
                Row {
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: Style.spacing.sm

                  Button {
                    id: resumeButton
                    objectName: "resumeButton"
                    visible: root.hasSavedRun
                    text: "RESUME (R)"
                    bordered: true
                    fontFamily: root.fontFamily
                    onClicked: {
                      root.logMouseOnce()
                      root.resumeSavedRun()
                    }
                  }

                  Button {
                    id: playButton
                    objectName: "playButton"
                    text: "PLAY (Space)"
                    bordered: true
                    fontFamily: root.fontFamily
                    onClicked: {
                      root.logMouseOnce()
                      root.startFromTitle()
                    }
                  }
                }

                // Settings toggle pills: SFX / Music / Reduce Effects
                Row {
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: Style.spacing.sm

                  Rectangle {
                    objectName: "sfxToggle"
                    width: sfxLabel.implicitWidth + 16
                    height: 24
                    radius: 12
                    antialiasing: true
                    color: root.mix(root.background, root.accent, root.sfxEnabled ? 0.25 : 0.05)
                    border.width: 1
                    border.color: root.sfxEnabled ? root.accent : root.border
                    Text {
                      id: sfxLabel
                      anchors.centerIn: parent
                      text: "SFX: " + (root.sfxEnabled ? "ON" : "OFF")
                      color: root.foreground
                      font.family: root.fontFamily
                      font.pixelSize: 11
                    }
                    MouseArea {
                      anchors.fill: parent
                      onClicked: {
                        root.logMouseOnce()
                        root.toggleSetting("sfx")
                      }
                    }
                  }

                  Rectangle {
                    objectName: "musicToggle"
                    width: musicLabel.implicitWidth + 16
                    height: 24
                    radius: 12
                    antialiasing: true
                    color: root.mix(root.background, root.accent, root.musicEnabled ? 0.25 : 0.05)
                    border.width: 1
                    border.color: root.musicEnabled ? root.accent : root.border
                    Text {
                      id: musicLabel
                      anchors.centerIn: parent
                      text: "Music: " + (root.musicEnabled ? "ON" : "OFF")
                      color: root.foreground
                      font.family: root.fontFamily
                      font.pixelSize: 11
                    }
                    MouseArea {
                      anchors.fill: parent
                      onClicked: {
                        root.logMouseOnce()
                        root.toggleSetting("music")
                      }
                    }
                  }

                  Rectangle {
                    objectName: "reduceEffectsToggle"
                    width: fxLabel.implicitWidth + 16
                    height: 24
                    radius: 12
                    antialiasing: true
                    color: root.mix(root.background, root.accent, root.reduceEffects ? 0.25 : 0.05)
                    border.width: 1
                    border.color: root.reduceEffects ? root.accent : root.border
                    Text {
                      id: fxLabel
                      anchors.centerIn: parent
                      text: "Reduce FX: " + (root.reduceEffects ? "ON" : "OFF")
                      color: root.foreground
                      font.family: root.fontFamily
                      font.pixelSize: 11
                    }
                    MouseArea {
                      anchors.fill: parent
                      onClicked: {
                        root.logMouseOnce()
                        root.toggleSetting("reduceEffects")
                      }
                    }
                  }
                }

                // Controls strip
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  wrapMode: Text.WordWrap
                  text: "Mouse or Left/Right/A/D move · Space launch · P/Esc pause · F2 new"
                  color: root.foreground
                  opacity: 0.78
                  font.family: root.fontFamily
                  font.pixelSize: Math.max(10, Style.font.body - 3)
                }

                // Brick Legend (4 BrickFace entries)
                Row {
                  id: titleLegend
                  objectName: "legend"
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: Style.spacing.sm

                  Repeater {
                    model: [
                      { type: 1, hp: 1, label: "Normal 50" },
                      { type: 2, hp: 2, label: "Tough 2x 100" },
                      { type: 3, hp: 3, label: "Armored 3x 200" },
                      { type: 9, hp: 9, label: "Steel —" }
                    ]
                    Column {
                      spacing: 3
                      BrickFace {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 30
                        height: 12
                        unitScale: 0.85
                        brickType: modelData.type
                        brickHp: modelData.hp
                        brickMaxHp: modelData.hp
                        brickIndex: index
                      }
                      Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.label
                        color: root.foreground
                        opacity: 0.85
                        font.family: root.fontFamily
                        font.pixelSize: 10
                      }
                    }
                  }
                }
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "Special: Fuse (3×3 blast) · Prism (bumper) · Slider (patrol)"
                  color: root.foreground
                  opacity: 0.72
                  font.family: root.fontFamily
                  font.pixelSize: 10
                }
              }
            }

            // PAUSED overlay
            Rectangle {
              z: 200
              visible: !root.showTitle && root.paused
              anchors.centerIn: parent
              width: Math.min(parent.width - Style.space(32), Style.space(340))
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
                  text: "P, Space or click to resume"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }
                Row {
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: Style.spacing.sm
                  Repeater {
                    model: [
                      { type: 1, hp: 1, label: "Normal" },
                      { type: 2, hp: 2, label: "2x" },
                      { type: 3, hp: 3, label: "3x" },
                      { type: 9, hp: 9, label: "Steel" }
                    ]
                    Row {
                      spacing: 4
                      BrickFace {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 9
                        unitScale: 0.65
                        brickType: modelData.type
                        brickHp: modelData.hp
                        brickMaxHp: modelData.hp
                        brickIndex: index
                      }
                      Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        color: root.foreground
                        opacity: 0.8
                        font.family: root.fontFamily
                        font.pixelSize: 10
                      }
                    }
                  }
                }
              }
            }

            // GAME OVER overlay
            Rectangle {
              z: 200
              visible: !root.showTitle && root.mode === "over"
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
              text: root.lastInputSource + " | " + root.mode + (root.paused ? " (paused)" : "")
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
