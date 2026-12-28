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

  readonly property string buildTag: "0.2.0-c16"
  property bool opened: false
  readonly property string selfId: "io.github.advocu.quattronoid"

  property var shell: null
  onShellChanged: {
    if (!root.opened && root.shell && typeof root.shell.isPluginOpen === "function"
        && root.shell.isPluginOpen(root.selfId) === true)
      root.open("{}")
  }

  Component.onCompleted: {
    // quattronoid: build 0.2.0-c16
    console.log("quattronoid: build " + root.buildTag)
    root.buildNeonTables()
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

  // Fixed vivid cyber-neon arena palette (0.2.0-c11 multi-color modern spectrum)
  readonly property var neon: ({
    voidTop: "#08061A",
    voidBg: "#08061A",
    voidMid: "#120933",
    voidHorizon: "#260D48",
    voidBottom: "#0B0720",
    voidFloor: "#0B0720",
    text: "#F6FAFF",
    green: "#00FFA3",
    purple: "#B54CFF",
    glass: "#D90A0A1C",
    hudStrip: "#E60B0A1F",
    scrim: "#8C050412",
    cyan: "#00E5FF",
    cyanHi: "#B8FAFF",
    violet: "#B54CFF",
    violetHi: "#E4C4FF",
    magenta: "#FF2E97",
    magentaHi: "#FFB8DC",
    coral: "#FF7A1A",
    amber: "#FF9E00",
    amberHi: "#FFE066",
    lime: "#39FF14",
    emerald: "#00FFA3",
    gold: "#FFD600",
    chrome: "#9FB4D8",
    gunmetal: "#7E90B0",
    steelCore: "#2B364D",
    shield: "#00FFC8",
    shieldCore: "#D6FFF2",
    white: "#F6FAFF",
    muted: "#95A4CC",
    off: "#3B446B"
  })

  function brickRimHex(t) {
    if (t === 2) return "#C77DFF"
    if (t === 3) return "#FF1E6E"
    if (t === 4) return root.neon.amber
    if (t === 5) return root.neon.lime
    if (t === 6) return root.neon.gold
    if (t === 9) return root.neon.gunmetal
    return root.neon.magenta
  }

  function brickCoreHex(t) {
    if (t === 2) return "#5C2A8E"
    if (t === 3) return "#7A123C"
    if (t === 4) return "#7A4905"
    if (t === 5) return "#145A10"
    if (t === 6) return "#665805"
    if (t === 9) return root.neon.steelCore
    return "#7A184C"
  }

  function pillHueHex(label) {
    var ch = label && label.length > 0 ? label.charAt(0) : "W"
    if (ch === "M") return root.neon.magenta
    if (ch === "L") return root.neon.violet
    if (ch === "C") return root.neon.emerald
    if (ch === "S") return root.neon.amber
    if (ch === "F") return "#00C8FF"
    if (ch === "+") return root.neon.gold
    return root.neon.cyan
  }

  component BrickFace: Rectangle {
    id: bf
    property int brickType: 1
    property int brickHp: 1
    property int brickMaxHp: 1
    property int brickIndex: 0
    property real unitScale: 1

    readonly property int lostHp: (brickType === 9 || brickType === 5) ? 0 : Math.max(0, brickMaxHp - brickHp)
    readonly property string rimHex: root.brickRimHex(brickType)

    radius: Math.max(3, 4 * unitScale)
    antialiasing: true
    color: root.brickCoreHex(brickType)
    border.width: Math.max(1, Math.round(1.5 * unitScale))
    border.color: rimHex

    // Glossy top glass highlight band
    Rectangle {
      visible: bf.brickType !== 9
      anchors.top: parent.top
      anchors.topMargin: Math.max(1, 1.5 * bf.unitScale)
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: Math.max(2, 2.5 * bf.unitScale)
      anchors.rightMargin: Math.max(2, 2.5 * bf.unitScale)
      height: Math.max(2, bf.height * 0.30)
      radius: Math.max(1, parent.radius - 1)
      color: "#FFFFFF"
      opacity: 0.34
    }

    // Tough (2): inner ultraviolet bezel
    Rectangle {
      visible: bf.brickType === 2
      anchors.fill: parent
      anchors.margins: Math.max(2, 3 * bf.unitScale)
      radius: Math.max(1, parent.radius - 2)
      antialiasing: true
      color: "transparent"
      border.width: 1
      border.color: "#E8C8FF"
      opacity: 0.90
    }

    // Armored (3): 4 corner studs + 3 diagonal armor bars
    Repeater {
      model: bf.brickType === 3 ? 4 : 0
      Rectangle {
        readonly property real dotSize: Math.max(2, 2.6 * bf.unitScale)
        width: dotSize
        height: dotSize
        radius: dotSize / 2
        antialiasing: true
        color: "#FF8AB8"
        opacity: 0.95
        x: (index % 2 === 0) ? Math.max(2, 3 * bf.unitScale) : bf.width - width - Math.max(2, 3 * bf.unitScale)
        y: (index < 2) ? Math.max(2, 2.5 * bf.unitScale) : bf.height - height - Math.max(2, 2.5 * bf.unitScale)
      }
    }
    Repeater {
      model: bf.brickType === 3 ? 3 : 0
      Rectangle {
        width: Math.max(1.5, 1.8 * bf.unitScale)
        height: Math.max(6, bf.height * 0.72)
        radius: 1
        antialiasing: true
        color: "#FFB3D1"
        opacity: 0.85
        anchors.verticalCenter: parent.verticalCenter
        x: bf.width * (0.28 + index * 0.22) - width / 2
        rotation: 28
      }
    }

    // Steel (9): riveted X
    Repeater {
      model: bf.brickType === 9 ? 2 : 0
      Rectangle {
        anchors.centerIn: parent
        width: Math.max(1.5, 2 * bf.unitScale)
        height: Math.max(8, bf.height * 0.90)
        radius: 1
        antialiasing: true
        color: root.neon.chrome
        opacity: 0.88
        rotation: index === 0 ? 45 : -45
      }
    }

    // Glowing white damage cracks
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
        opacity: 0.95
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
  property bool wideActive: false
  property bool catchActive: false
  property bool ballCaught: false
  property bool slowActive: false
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

  // --------------------------------------------------------------- pooled juice + neon tables
  readonly property int maxParticles: 192
  readonly property int maxPopups: 24
  readonly property int maxRings: 8
  readonly property int trailSlots: 8
  readonly property int neonTypes: 10
  property var neonCore: []
  property var neonMid: []
  property var neonHalo: []
  property var neonGlass: []
  property var neonSpec: []
  property var neonRail: []
  property var neonTrail: []
  property var neonShock: []
  property var capColors: ({})
  property var neonMisc: ({})

  property var px: []
  property var py: []
  property var pvx: []
  property var pvy: []
  property var plife: []
  property var pmax: []
  property var pcolIdx: []
  property var psize: []
  property var pshape: []
  property int pCursor: 0
  property var neonNormRim: []
  property var neonNormFill: []
  property var neonNormHalo: []
  property var neonNormSpec: []
  property var pColors: ["#FF2E97", "#FF7A1A", "#FFD600", "#00FFA3", "#00E5FF", "#B54CFF", "#FFFFFF", "#FF1E6E", "#FF9E00", "#39FF14"]

  property var popX: []
  property var popY: []
  property var popText: []
  property var popLife: []
  property var popMax: []
  property var popColIdx: []
  property int popCursor: 0

  property var ringX: []
  property var ringY: []
  property var ringLife: []
  property var ringMax: []
  property var ringR0: []
  property var ringR1: []
  property var ringKind: []
  property int ringCursor: 0

  property var trailX: []
  property var trailY: []
  property var trailA: []
  property int trailHead: 0
  property int lastBallCount: 1

  property real hitstopTimer: 0
  property real shakeX: 0
  property real shakeY: 0
  property real shakeTime: 0
  property real shakeMag: 0
  property real paddleRecoil: 0
  property real paddleGlowPulse: 0
  property real tensionPhase: 0

  function neonRgba(hex, a) {
    var r = parseInt(hex.substr(1, 2), 16)
    var g = parseInt(hex.substr(3, 2), 16)
    var b = parseInt(hex.substr(5, 2), 16)
    return "rgba(" + r + "," + g + "," + b + "," + a + ")"
  }

  function neonRoundRectPath(ctx, x, y, w, h, r) {
    r = Math.min(r, w / 2, h / 2)
    ctx.beginPath()
    ctx.moveTo(x + r, y)
    ctx.lineTo(x + w - r, y)
    ctx.quadraticCurveTo(x + w, y, x + w, y + r)
    ctx.lineTo(x + w, y + h - r)
    ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h)
    ctx.lineTo(x + r, y + h)
    ctx.quadraticCurveTo(x, y + h, x, y + h - r)
    ctx.lineTo(x, y + r)
    ctx.quadraticCurveTo(x, y, x + r, y)
    ctx.closePath()
  }

  function buildNeonTables() {
    // 6-band rainbow neon spectrum for Normal bricks (by row % 6)
    var normRim = ["#FF2E97", "#FF7A1A", "#FFD600", "#00FFA3", "#00E5FF", "#B54CFF"]
    var normFillA = [0.34, 0.34, 0.32, 0.30, 0.32, 0.34]
    var normSpec = ["#FF82C4", "#FFB366", "#FFF080", "#82FFD2", "#8CF4FF", "#D699FF"]
    root.neonNormRim = []; root.neonNormFill = []; root.neonNormHalo = []; root.neonNormSpec = []
    for (var nr = 0; nr < 6; nr++) {
      root.neonNormRim.push(normRim[nr])
      root.neonNormFill.push(neonRgba(normRim[nr], normFillA[nr]))
      root.neonNormHalo.push(neonRgba(normRim[nr], 0.17))
      root.neonNormSpec.push(neonRgba(normSpec[nr], 0.56))
    }

    // Special brick tables indexed directly by brick.type (0..9)
    var rim = ["#00E5FF", "#FF2E97", "#C77DFF", "#FF1E6E", "#FF9E00", "#39FF14", "#FFE600", "#00E5FF", "#00E5FF", "#7E90B0"]
    var fill = [
      "rgba(0,229,255,0.32)",
      "rgba(255,46,151,0.34)",
      "rgba(157,78,221,0.36)",
      "rgba(255,30,110,0.38)",
      "rgba(255,158,0,0.38)",
      "rgba(57,255,20,0.32)",
      "rgba(255,230,0,0.34)",
      "rgba(0,229,255,0.32)",
      "rgba(0,229,255,0.32)",
      "#2B364D"
    ]
    var spec = ["#8CF4FF", "#FF82C4", "#E6C6FF", "#FF8AB8", "#FFE066", "#A3FF8A", "#FFF7A8", "#8CF4FF", "#8CF4FF", "#B8CBE6"]
    root.neonCore = []; root.neonMid = []; root.neonHalo = []; root.neonGlass = []; root.neonSpec = []
    for (var t = 0; t < root.neonTypes; t++) {
      root.neonCore.push(rim[t])
      root.neonMid.push(neonRgba(rim[t], 0.45))
      root.neonHalo.push(t === 9 ? "rgba(0,0,0,0)" : neonRgba(rim[t], 0.18))
      root.neonGlass.push(fill[t])
      root.neonSpec.push(neonRgba(spec[t], 0.62))
    }

    // Combo rails: 0=x1 cyan, 1=x2 violet, 2=x3 hot magenta, 3=x4 blazing gold-magenta, 4=last-life
    var railHue = ["#00E5FF", "#B54CFF", "#FF2E97", "#FFD600", "#FF2E97"]
    root.neonRail = []
    for (var r = 0; r < 5; r++) {
      root.neonRail.push([neonRgba(railHue[r], 0.22), neonRgba(railHue[r], 0.92)])
    }

    // Prismatic comet trail: 8 segments white -> cyan -> electric violet -> hot magenta
    var trailHex = ["#FFFFFF", "#00E5FF", "#00C8FF", "#5B7CFA", "#9D4EDD", "#D938B8", "#FF2E97", "#FF2E97"]
    root.neonTrail = []
    for (var s = 0; s < 8; s++) {
      var hx = trailHex[s]
      var fade = 1.0 - (s / 8.0)
      root.neonTrail.push([neonRgba(hx, (0.30 * fade).toFixed(3)), neonRgba(hx, (0.85 * fade).toFixed(3))])
    }

    // Shockwave ring colors: 0=amber(fuse), 1=cyan(powerup/shield), 2=magenta(armored)
    root.neonShock = ["#FF9E00", "#00E5FF", "#FF2E97"]

    root.capColors = {
      W: { rim: "#00E5FF", core: "rgba(0,229,255,0.34)", halo: "rgba(0,229,255,0.24)" },
      M: { rim: "#FF2E97", core: "rgba(255,46,151,0.36)", halo: "rgba(255,46,151,0.24)" },
      L: { rim: "#B54CFF", core: "rgba(181,76,255,0.36)", halo: "rgba(181,76,255,0.24)" },
      C: { rim: "#00FFA3", core: "rgba(0,255,163,0.34)", halo: "rgba(0,255,163,0.24)" },
      S: { rim: "#FF9E00", core: "rgba(255,158,0,0.36)", halo: "rgba(255,158,0,0.24)" },
      F: { rim: "#00C8FF", core: "rgba(0,200,255,0.34)", halo: "rgba(0,200,255,0.24)" },
      "+": { rim: "#FFD600", core: "rgba(255,214,0,0.36)", halo: "rgba(255,214,0,0.24)" }
    }

    root.neonMisc = {
      white95: "rgba(255,255,255,0.95)",
      white85: "rgba(255,255,255,0.85)",
      white34: "rgba(255,255,255,0.34)",
      darkGlass: "rgba(10,10,28,0.86)",
      crackGlow: "rgba(255,255,255,0.96)",
      ballOuter: "rgba(255,46,151,0.26)",
      ballMid: "rgba(0,229,255,0.68)",
      ballInner: "#FFFFFF",
      shieldHalo: "rgba(0,255,200,0.24)",
      shieldMid: "rgba(0,255,200,0.58)",
      shieldCore: "#E0FFF5",
      boltHalo: "rgba(255,46,151,0.28)",
      boltMid: "rgba(255,46,151,0.90)",
      aimCyan: "rgba(0,229,255,0.90)",
      aimHalo: "rgba(255,46,151,0.30)",
      fusePulse: "#FFE066",
      fuseDia: "#FFF5B8",
      steelX: "rgba(205,224,250,0.88)",
      popupStroke: "rgba(8,6,26,0.90)"
    }
  }

  function updatePoolColors() {
    root.pColors = ["#FF2E97", "#FF7A1A", "#FFD600", "#00FFA3", "#00E5FF", "#B54CFF", "#FFFFFF", "#FF1E6E", "#FF9E00", "#39FF14"]
  }

  function initPools() {
    var n = root.maxParticles
    root.px = new Array(n); root.py = new Array(n)
    root.pvx = new Array(n); root.pvy = new Array(n)
    root.plife = new Array(n); root.pmax = new Array(n)
    root.pcolIdx = new Array(n); root.psize = new Array(n); root.pshape = new Array(n)
    for (var i = 0; i < n; i++) {
      root.px[i] = 0; root.py[i] = 0; root.pvx[i] = 0; root.pvy[i] = 0
      root.plife[i] = 0; root.pmax[i] = 1; root.pcolIdx[i] = 0; root.psize[i] = 2; root.pshape[i] = 0
    }
    var m = root.maxPopups
    root.popX = new Array(m); root.popY = new Array(m); root.popText = new Array(m)
    root.popLife = new Array(m); root.popMax = new Array(m); root.popColIdx = new Array(m)
    for (var j = 0; j < m; j++) {
      root.popX[j] = 0; root.popY[j] = 0; root.popText[j] = ""
      root.popLife[j] = 0; root.popMax[j] = 1; root.popColIdx[j] = 0
    }
    var mr = root.maxRings
    root.ringX = new Array(mr); root.ringY = new Array(mr)
    root.ringLife = new Array(mr); root.ringMax = new Array(mr)
    root.ringR0 = new Array(mr); root.ringR1 = new Array(mr); root.ringKind = new Array(mr)
    for (var ri = 0; ri < mr; ri++) {
      root.ringX[ri] = 0; root.ringY[ri] = 0; root.ringLife[ri] = 0
      root.ringMax[ri] = 1; root.ringR0[ri] = 4; root.ringR1[ri] = 24; root.ringKind[ri] = 1
    }
    var ts = root.trailSlots * 6
    root.trailX = new Array(ts); root.trailY = new Array(ts); root.trailA = new Array(ts)
    for (var k = 0; k < ts; k++) {
      root.trailX[k] = 0; root.trailY[k] = 0; root.trailA[k] = 0
    }
    root.updatePoolColors()
  }

  function clearTrails() {
    for (var ti = 0; ti < root.trailA.length; ti++) root.trailA[ti] = 0
    root.trailHead = 0
  }

  function flushGameEvents() {
    if (root.game && root.game.events && root.game.events.length > 0) {
      root.processJuiceEvents(root.game.events)
      root.game.events = []
    }
  }

  function clearJuice() {
    for (var i = 0; i < root.px.length; i++) root.plife[i] = 0
    for (var j = 0; j < root.popLife.length; j++) root.popLife[j] = 0
    for (var ri = 0; ri < root.ringLife.length; ri++) root.ringLife[ri] = 0
    for (var k = 0; k < root.trailA.length; k++) root.trailA[k] = 0
    root.hitstopTimer = 0
    root.shakeX = 0; root.shakeY = 0; root.shakeTime = 0; root.shakeMag = 0
    root.paddleRecoil = 0; root.paddleGlowPulse = 0
  }

  function spawnRing(gx, gy, kind, r0, r1, life) {
    if (root.reduceEffects || root.ringX.length === 0) return
    var i = root.ringCursor
    root.ringCursor = (i + 1) % root.maxRings
    root.ringX[i] = gx; root.ringY[i] = gy; root.ringKind[i] = kind
    root.ringR0[i] = r0; root.ringR1[i] = r1; root.ringMax[i] = life; root.ringLife[i] = life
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
      root.pshape[idx] = (i % 3 === 0) ? 1 : 0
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
    for (var ri = 0; ri < root.ringLife.length; ri++) {
      if (root.ringLife[ri] > 0) {
        root.ringLife[ri] = Math.max(0, root.ringLife[ri] - dt)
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
      var gballs = root.game.balls || []
      if (gballs.length < root.lastBallCount) {
        root.clearTrails()
      }
      root.lastBallCount = gballs.length
      var head = root.trailHead
      for (var bi = 0; bi < 6; bi++) {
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
    } else if (root.trailA.length > 0) {
      root.clearTrails()
      root.lastBallCount = 1
    }
  }

  function brickRowColorIdx(yCenter) {
    var row = Math.round((yCenter - Noid.BRICK_H * 0.5 - Noid.BRICK_TOP) / (Noid.BRICK_H + Noid.BRICK_GAP))
    if (row < 0) row = 0
    return row % 6
  }

  function tierToColorIdx(tier, yCenter) {
    if (tier === 1 && yCenter !== undefined) return root.brickRowColorIdx(yCenter)
    if (tier === 3) return 7
    if (tier === 2) return 5
    if (tier === 4) return 8
    if (tier === 5) return 9
    if (tier === 6) return 2
    return 4
  }

  function processJuiceEvents(evList) {
    if (!evList) return
    var kindLabels = { W: "WIDE!", M: "SPLIT!", L: "PULSE!", C: "CATCH!", S: "SLOW!", F: "SHIELD!", "+": "1UP!" }
    var kindCols = { W: 4, M: 0, L: 5, C: 3, S: 8, F: 4, "+": 2 }
    for (var i = 0; i < evList.length; i++) {
      var e = evList[i]
      if (e.type === "brick_hit") {
        root.spawnBurst(e.x, e.y, e.fromFuse ? 5 : 7, root.tierToColorIdx(e.tier, e.y), 0.85)
        if (!e.fromFuse) {
          if (e.tier === 9 || e.tier === 5) root.playSfx(sfxSteel)
          else if (e.tier === 3) root.playSfx(sfxArmored)
          else if (e.tier === 2 || e.tier === 6) root.playSfx(sfxTough)
          else root.playComboSfx(e.comboStep || 1)
        }
      } else if (e.type === "brick_break") {
        var cIdx = root.tierToColorIdx(e.tier, e.y)
        root.spawnBurst(e.x, e.y, e.fromFuse ? 9 : 14, cIdx, 1.15)
        var pts = (e.tier === 3 ? 200 : (e.tier === 2 ? 100 : (e.tier === 6 ? 150 : 50))) * (root.comboMult || 1)
        root.spawnPopup(e.x, e.y, "+" + pts, 6)
        if (!e.fromFuse && root.comboMult >= 2) root.spawnPopup(e.x, e.y - 12, "×" + root.comboMult + "!", 2)
        if (!e.fromFuse) {
          if (e.tier === 9 || e.tier === 5) root.playSfx(sfxSteel)
          else root.playComboSfx(e.comboStep || 1)
        }
        if (e.tier === 3) {
          root.spawnRing(e.x, e.y, 2, 4, 24, 0.24)
          if (!root.reduceEffects) root.hitstopTimer = 0.025
          root.triggerShake(2.5)
        }
      } else if (e.type === "prism_hit") {
        root.spawnBurst(e.x, e.y, 7, 9, 0.9)
        root.playSfx(sfxSteel)
      } else if (e.type === "fuse_explode") {
        root.spawnBurst(e.x, e.y, 26, 8, 1.55)
        root.spawnRing(e.x, e.y, 0, 6, 48, 0.38)
        root.spawnPopup(e.x, e.y, "BLAST!", 2)
        root.playSfx(sfxExplode)
        if (!root.reduceEffects) root.hitstopTimer = 0.025
        root.triggerShake(3.5)
      } else if (e.type === "powerup_drop") {
        root.playSfx(sfxPowDrop)
      } else if (e.type === "powerup_catch") {
        var kc = kindCols[e.kind] !== undefined ? kindCols[e.kind] : 4
        root.spawnBurst(e.x, e.y, 16, kc, 1.25)
        root.spawnRing(e.x, e.y, 1, 8, 32, 0.30)
        root.spawnPopup(e.x, e.y - 14, kindLabels[e.kind] || "POWER!", kc)
        root.playSfx(sfxPowCatch)
      } else if (e.type === "extra_life") {
        if (e.bonus) root.spawnPopup(e.x, e.y - 26, "+500!", 6)
        root.playSfx(sfxPowAct)
      } else if (e.type === "laser_fire") {
        root.playSfx(sfxLaser)
      } else if (e.type === "shield_bounce") {
        root.spawnBurst(e.x, e.y, 14, 3, 1.1)
        root.spawnRing(e.x, e.y, 1, 5, 28, 0.28)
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
    root.ballCaught = !!(root.game.balls && root.game.balls.length > 0 && root.game.balls[0].caught)
    root.paddleW = root.game.paddleW || Noid.PADDLE_W
    root.aimAngle = root.game.aimAngle
    root.combo = root.game.combo || 0
    root.comboMult = root.game.comboMult || 1
    root.comboTimer = root.game.comboTimer || 0
    root.shieldActive = !!root.game.shieldActive
    var t = root.game.timers || {}
    root.laserActive = (t.laser || 0) > 0
    root.wideActive = (t.wide || 0) > 0
    root.catchActive = (t.catch || 0) > 0
    root.slowActive = (t.slow || 0) > 0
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
      root.flushGameEvents()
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
    if (ev.lifeLost || ev.roundCleared || ev.gameOver) {
      root.clearTrails()
    }
    root.syncFromGame()
    root.flushGameEvents()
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
  // Follow the live system default output (e.g. Bluetooth connected after shell start)
  MediaDevices { id: mediaDevices }
  AudioOutput { id: musicOutA; volume: 0; device: mediaDevices.defaultAudioOutput }
  AudioOutput { id: musicOutB; volume: 0; device: mediaDevices.defaultAudioOutput }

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

  SoundEffect { id: sfxPaddle; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/paddle_hit.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxWall; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/wall_tick.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxHit1; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_01.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxHit2; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_02.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxHit3; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_03.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxHit4; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_04.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxHit5; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_05.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxHit6; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_06.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxHit7; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_07.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxHit8; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_hit_08.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxTough; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_tough.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxArmored; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_armored.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxSteel; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_steel.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxExplode; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/brick_explode.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxPowDrop; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/powerup_drop.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxPowCatch; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/powerup_catch.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxPowAct; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/powerup_activate.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxLaser; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/laser_pulse.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxShield; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/shield_bounce.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxLifeLost; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/life_lost.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxRoundClear; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/round_clear.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxGameOver; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/game_over_sfx.wav"); audioDevice: mediaDevices.defaultAudioOutput }
  SoundEffect { id: sfxUiClick; volume: 0.75; source: Qt.resolvedUrl("audio/sfx/ui_click.wav"); audioDevice: mediaDevices.defaultAudioOutput }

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
      acceptedButtons: Qt.AllButtons
      onClicked: function(mouse) {
        // A left click outside the card closes only from the title or game over.
        // During a run, mouse play can sweep past the card edge; a launch or
        // laser click there must not dismiss the game.
        if (mouse.button !== Qt.LeftButton) return
        if (!root.showTitle && root.mode !== "over") return
        root.close()
      }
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

      MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: {} }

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
            } else if (root.showTitle || root.mode === "over" || (root.mode === "ready" && !root.hasLaunched)) {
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
              if (Noid.launch(root.game)) {
                root.syncFromGame()
                root.flushGameEvents()
                gameCanvas.requestPaint()
              }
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
          Rectangle {
            id: hudRow
            width: parent.width
            height: 36
            radius: 10
            antialiasing: true
            color: root.neon.hudStrip
            border.width: 1
            border.color: "#40B54CFF"
            clip: true
            readonly property bool compact: width < 560

            // Hairline cyan -> violet -> magenta bottom neon accent divider
            Row {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: 2
              Rectangle { width: parent.width * 0.34; height: 2; color: "#00E5FF" }
              Rectangle { width: parent.width * 0.32; height: 2; color: "#A855F7" }
              Rectangle { width: parent.width * 0.34; height: 2; color: "#FF2E97" }
            }

            Row {
              id: leftHud
              anchors.left: parent.left
              anchors.leftMargin: hudRow.compact ? 6 : 10
              anchors.verticalCenter: parent.verticalCenter
              spacing: hudRow.compact ? 6 : 10

              Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Text {
                  visible: !hudRow.compact
                  text: "SCORE"
                  color: root.neon.muted
                  font.family: root.fontFamily
                  font.pixelSize: 10
                  font.bold: true
                  font.letterSpacing: 0.8
                }
                Text {
                  text: root.score
                  color: root.neon.cyan
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }
              }

              Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: roundHudTxt.implicitWidth + 12
                height: 22
                radius: 11
                color: "#291848"
                border.width: 1
                border.color: "#66B54CFF"
                Text {
                  id: roundHudTxt
                  anchors.centerIn: parent
                  text: "ROUND " + root.round + " · " + root.roundName
                  color: "#E8DCFF"
                  font.family: root.fontFamily
                  font.pixelSize: Math.max(10, Style.font.body - 1)
                  font.bold: true
                }
              }

              // Combo badge + glowing gradient decay bar
              Rectangle {
                visible: root.combo >= 2
                anchors.verticalCenter: parent.verticalCenter
                width: comboText.implicitWidth + 14
                height: 22
                radius: 11
                color: "#3D1034"
                border.width: 1
                border.color: root.comboMult >= 4 ? root.neon.gold : root.neon.magenta
                clip: true

                Text {
                  id: comboText
                  anchors.centerIn: parent
                  text: "×" + root.comboMult
                  color: root.comboMult >= 4 ? root.neon.gold : "#FFE0F2"
                  font.family: root.fontFamily
                  font.pixelSize: Math.max(10, Style.font.body - 2)
                  font.bold: true
                }
                Rectangle {
                  anchors.left: parent.left
                  anchors.bottom: parent.bottom
                  height: 2.5
                  width: parent.width * Math.max(0, Math.min(1, root.comboTimer / Noid.COMBO_WINDOW))
                  color: root.comboMult >= 4 ? "#FFD600" : "#FF2E97"
                }
              }

            }

            Row {
              id: rightHud
              anchors.right: parent.right
              anchors.rightMargin: hudRow.compact ? 6 : 10
              anchors.verticalCenter: parent.verticalCenter
              spacing: hudRow.compact ? 6 : 10

              Row {
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter
                Text {
                  visible: !hudRow.compact
                  text: "LIVES"
                  color: root.neon.muted
                  font.family: root.fontFamily
                  font.pixelSize: 10
                  font.bold: true
                  font.letterSpacing: 0.8
                }
                Repeater {
                  model: root.lives
                  Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12
                    height: 6
                    radius: 3
                    antialiasing: true
                    color: index % 2 === 0 ? "#00E5FF" : "#FF2E97"
                    border.width: 1
                    border.color: "#B8FAFF"
                  }
                }
              }

              Rectangle {
                id: pauseButton
                objectName: "pauseButton"
                readonly property bool canToggle: !root.showTitle && (root.paused || root.mode === "play" || (root.mode === "ready" && root.hasLaunched))
                width: pauseBtnRow.implicitWidth + 14
                height: 24
                radius: 12
                antialiasing: true
                color: canToggle ? "#1C1640" : "#110E28"
                border.width: 1
                border.color: canToggle ? "#9900E5FF" : "#2D2E54"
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
                      Rectangle { width: 2; height: 9; radius: 1; antialiasing: true; color: root.neon.text }
                      Rectangle { width: 2; height: 9; radius: 1; antialiasing: true; color: root.neon.text }
                    }
                    Text {
                      visible: root.paused
                      anchors.centerIn: parent
                      text: "▶"
                      color: root.neon.cyan
                      font.pixelSize: 9
                    }
                  }

                  Text {
                    text: root.paused ? "Resume" : "Pause"
                    color: root.neon.text
                    font.family: root.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  enabled: pauseButton.canToggle
                  onClicked: {
                    root.logMouseOnce()
                    if (root.paused) root.resumeGame()
                    else root.pauseGame()
                  }
                }
              }

              Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Text {
                  visible: !hudRow.compact
                  text: "BEST"
                  color: root.neon.muted
                  font.family: root.fontFamily
                  font.pixelSize: 10
                  font.bold: true
                  font.letterSpacing: 0.8
                }
                Text {
                  text: root.bestScore()
                  color: root.neon.gold
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }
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
              color: root.neon.voidBg
              border.width: 0
              // Inner edge of the arena frame. Dynamic entities are clipped here.
              readonly property real arenaInset: Math.max(2, 2.0 * k)
              clip: true
              transform: Translate { x: root.shakeX; y: root.shakeY }

              readonly property real k: Math.min(width / Noid.FIELD_W, height / Noid.FIELD_H)
              readonly property real ox: (width - Noid.FIELD_W * k) / 2
              readonly property real oy: (height - Noid.FIELD_H * k) / 2

              // Static vivid cyber-aurora synthwave backdrop Canvas (repainted ONLY on resize/theme/reduceEffects)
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

                  var k = fieldItem.k
                  var ox = fieldItem.ox
                  var oy = fieldItem.oy
                  var fw = Noid.FIELD_W * k
                  var fh = Noid.FIELD_H * k
                  var yH = oy + fh * 0.58

                  // Rich multi-stop cyber-aurora sky & floor gradient
                  var bgGrad = ctx.createLinearGradient(0, 0, 0, h)
                  bgGrad.addColorStop(0.00, "#08061A")
                  bgGrad.addColorStop(0.32, "#120933")
                  bgGrad.addColorStop(0.58, "#260D48")
                  bgGrad.addColorStop(0.76, "#160A36")
                  bgGrad.addColorStop(1.00, "#0B0720")
                  ctx.fillStyle = bgGrad
                  ctx.fillRect(0, 0, w, h)

                  // Layered static radial aurora glows (pre-painted once)
                  if (!root.reduceEffects) {
                    // Left-mid hot magenta-pink aurora
                    var magGlow = ctx.createRadialGradient(ox + fw * 0.16, oy + fh * 0.40, 6, ox + fw * 0.16, oy + fh * 0.40, fw * 0.62)
                    magGlow.addColorStop(0.0, "rgba(255, 46, 151, 0.24)")
                    magGlow.addColorStop(0.5, "rgba(181, 76, 255, 0.10)")
                    magGlow.addColorStop(1.0, "rgba(8, 6, 26, 0)")
                    ctx.fillStyle = magGlow
                    ctx.fillRect(0, 0, w, h)

                    // Right-upper electric cyan aurora
                    var cyanGlow = ctx.createRadialGradient(ox + fw * 0.84, oy + fh * 0.22, 6, ox + fw * 0.84, oy + fh * 0.22, fw * 0.58)
                    cyanGlow.addColorStop(0.0, "rgba(0, 229, 255, 0.20)")
                    cyanGlow.addColorStop(0.5, "rgba(0, 180, 255, 0.08)")
                    cyanGlow.addColorStop(1.0, "rgba(8, 6, 26, 0)")
                    ctx.fillStyle = cyanGlow
                    ctx.fillRect(0, 0, w, h)

                    // Centered synthwave violet-coral horizon sun halo
                    var sunGlow = ctx.createRadialGradient(ox + fw * 0.5, yH, 4, ox + fw * 0.5, yH, fw * 0.48)
                    sunGlow.addColorStop(0.0, "rgba(255, 107, 43, 0.18)")
                    sunGlow.addColorStop(0.35, "rgba(255, 46, 151, 0.22)")
                    sunGlow.addColorStop(0.7, "rgba(181, 76, 255, 0.14)")
                    sunGlow.addColorStop(1.0, "rgba(11, 7, 32, 0)")
                    ctx.fillStyle = sunGlow
                    ctx.fillRect(0, 0, w, h)

                    // Deterministic ambient bokeh star-dust micro-dots in upper sky
                    var starCols = ["rgba(0,229,255,0.42)", "rgba(255,46,151,0.38)", "rgba(255,214,0,0.36)", "rgba(255,255,255,0.40)"]
                    var seed = 1337
                    for (var si = 0; si < 36; si++) {
                      seed = (seed * 1664525 + 1013904223) % 4294967296
                      var sx = ox + ((seed % 1000) / 1000.0) * fw
                      seed = (seed * 1664525 + 1013904223) % 4294967296
                      var sy = oy + ((seed % 1000) / 1000.0) * (fh * 0.54)
                      var sr = (si % 5 === 0) ? 1.8 : 1.1
                      ctx.fillStyle = starCols[si % starCols.length]
                      ctx.beginPath()
                      ctx.arc(sx, sy, sr, 0, Math.PI * 2)
                      ctx.fill()
                    }
                  }

                  // Glowing magenta/violet synthwave horizon band
                  var vx = ox + fw * 0.5
                  var vy = oy + fh * 0.10
                  ctx.fillStyle = "rgba(255, 46, 151, 0.14)"
                  ctx.fillRect(ox, yH - 10, fw, 20)
                  ctx.fillStyle = "rgba(181, 76, 255, 0.18)"
                  ctx.fillRect(ox, yH - 3, fw, 6)
                  ctx.strokeStyle = "rgba(255, 130, 210, 0.65)"
                  ctx.lineWidth = 1.25
                  ctx.beginPath()
                  ctx.moveTo(ox, yH)
                  ctx.lineTo(ox + fw, yH)
                  ctx.stroke()

                  // Dual-tone perspective synthwave floor grid below horizon
                  var cols = root.reduceEffects ? 6 : 12
                  ctx.strokeStyle = root.reduceEffects ? "rgba(0, 229, 255, 0.10)" : "rgba(0, 229, 255, 0.22)"
                  ctx.lineWidth = 1
                  ctx.beginPath()
                  for (var c = 0; c <= cols; c++) {
                    var xBot = ox + (c / cols) * fw
                    var tH = (yH - vy) / (oy + fh - vy)
                    var xTop = vx + (xBot - vx) * tH
                    ctx.moveTo(xTop, yH)
                    ctx.lineTo(xBot, oy + fh)
                  }
                  ctx.stroke()

                  var rows = root.reduceEffects ? 4 : 8
                  for (var r = 1; r <= rows; r++) {
                    var gy = yH + Math.pow(r / rows, 1.5) * (oy + fh - yH)
                    ctx.strokeStyle = (r % 2 === 0) ? "rgba(255, 46, 151, 0.24)" : "rgba(181, 76, 255, 0.22)"
                    ctx.beginPath()
                    ctx.moveTo(ox, gy)
                    ctx.lineTo(ox + fw, gy)
                    ctx.stroke()
                  }

                  // One arena frame, drawn just inside the playable rect. Top and
                  // bottom of the field sit on the fieldItem edge, so an outside
                  // stroke would be clipped. Entities are clipped to the inner edge.
                  var frameW = Math.max(1.6, 1.8 * k)
                  var fx0 = ox + frameW / 2
                  var fy0 = oy + frameW / 2
                  var fx1 = ox + fw - frameW / 2
                  var fy1 = oy + fh - frameW / 2
                  var tension = !root.showTitle && root.mode !== "over" && root.lives === 1
                  ctx.lineWidth = frameW
                  ctx.strokeStyle = tension
                    ? root.mix(root.neon.cyan, root.neon.magenta, root.reduceEffects ? 0.65 : (0.5 + 0.5 * Math.sin(root.tensionPhase)))
                    : "rgba(0, 229, 255, 0.78)"
                  ctx.strokeRect(fx0, fy0, fx1 - fx0, fy1 - fy0)

                  // Corner brackets sit on that same stroke (cyan TL/BR, magenta TR/BL)
                  var bl = Math.max(12, Math.round(16 * k))
                  ctx.lineWidth = frameW
                  ctx.strokeStyle = "#00E5FF"
                  ctx.beginPath()
                  ctx.moveTo(fx0, fy0 + bl); ctx.lineTo(fx0, fy0); ctx.lineTo(fx0 + bl, fy0)
                  ctx.moveTo(fx1 - bl, fy1); ctx.lineTo(fx1, fy1); ctx.lineTo(fx1, fy1 - bl)
                  ctx.stroke()
                  ctx.strokeStyle = "#FF2E97"
                  ctx.beginPath()
                  ctx.moveTo(fx1 - bl, fy0); ctx.lineTo(fx1, fy0); ctx.lineTo(fx1, fy0 + bl)
                  ctx.moveTo(fx0, fy1 - bl); ctx.lineTo(fx0, fy1); ctx.lineTo(fx0 + bl, fy1)
                  ctx.stroke()
                }
              }

              // Dynamic 60fps Canvas: rainbow jewel-glass bricks, shockwaves, prismatic trail, capsules, sparks (ZERO per-frame canvas blur or gradients)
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

                  var fw = Noid.FIELD_W * k
                  var fh = Noid.FIELD_H * k

                  // Combo gauges live in the side gutters, outside the arena frame,
                  // so they never cross the paddle lane. If there is no gutter,
                  // two short meters sit in the free band above the bricks.
                  if (!root.showTitle && root.neonRail.length >= 5) {
                    var railIdx = root.lives === 1 ? 4
                                : (root.comboMult >= 4 ? 3
                                : (root.comboMult >= 3 ? 2
                                : (root.comboMult >= 2 ? 1 : 0)))
                    var railFrac = root.combo >= 2 ? Math.max(0.24, Math.min(1.0, root.comboTimer / Noid.COMBO_WINDOW)) : 0.22
                    var railH = fh * railFrac
                    var railY = oy + fh - railH
                    var railPair = root.neonRail[railIdx]
                    var gaugeW = 3
                    var gaugeGap = 2
                    var framePad = Math.max(1.6, 1.8 * k)
                    if (ox >= framePad + gaugeGap + gaugeW + 1) {
                      var leftGx = ox - framePad - gaugeGap - gaugeW
                      var rightGx = ox + fw + framePad + gaugeGap
                      ctx.fillStyle = "rgba(180, 200, 255, 0.10)"
                      ctx.fillRect(leftGx, oy, gaugeW, fh)
                      ctx.fillRect(rightGx, oy, gaugeW, fh)
                      ctx.fillStyle = railPair[1]
                      ctx.fillRect(leftGx, railY, gaugeW, railH)
                      ctx.fillRect(rightGx, railY, gaugeW, railH)
                    } else {
                      var meterW = fw * 0.22
                      var meterH = Math.max(2.5, 3 * k)
                      var meterY = oy + 8 * k
                      var fillW = meterW * railFrac
                      ctx.fillStyle = "rgba(180, 200, 255, 0.10)"
                      ctx.fillRect(ox + 10 * k, meterY, meterW, meterH)
                      ctx.fillRect(ox + fw - 10 * k - meterW, meterY, meterW, meterH)
                      ctx.fillStyle = railPair[1]
                      ctx.fillRect(ox + 10 * k, meterY, fillW, meterH)
                      ctx.fillRect(ox + fw - 10 * k - fillW, meterY, fillW, meterH)
                    }
                  }

                  ctx.save()
                  ctx.beginPath()
                  ctx.rect(ox + fieldItem.arenaInset, oy + fieldItem.arenaInset,
                           fw - 2 * fieldItem.arenaInset, fh - 2 * fieldItem.arenaInset)
                  ctx.clip()

                  var bricks = root.showTitle
                    ? (root.attractGame ? root.attractGame.bricks : [])
                    : (root.game ? root.game.bricks : root.brickView)

                  // 3-Pass Luminous Jewel-Glass Neon Bricks (6-band rainbow for Normal bricks)
                  for (var i = 0; i < bricks.length; i++) {
                    var b = bricks[i]
                    if (!b || !b.alive) continue
                    var bx = ox + b.x * k
                    var by = oy + b.y * k
                    var bw = b.w * k
                    var bh = b.h * k
                    var bt = b.type || 1
                    var unbreakable = (bt === 9 || bt === 5)
                    var lost = unbreakable ? 0 : Math.max(0, b.maxHp - b.hp)
                    var alpha = unbreakable ? 1.0 : (lost === 0 ? 1.0 : (lost === 1 ? 0.86 : 0.72))
                    var br = Math.min(4 * k, bh * 0.34)

                    var haloCol, fillCol, rimCol, specCol
                    if (bt === 1) {
                      var rowBand = Math.max(0, Math.round((b.y - Noid.BRICK_TOP) / (Noid.BRICK_H + Noid.BRICK_GAP))) % 6
                      haloCol = root.neonNormHalo[rowBand]
                      fillCol = root.neonNormFill[rowBand]
                      rimCol = root.neonNormRim[rowBand]
                      specCol = root.neonNormSpec[rowBand]
                    } else {
                      haloCol = root.neonHalo[bt]
                      fillCol = root.neonGlass[bt]
                      rimCol = root.neonCore[bt]
                      specCol = root.neonSpec[bt]
                    }

                    ctx.save()
                    ctx.globalAlpha = alpha

                    // Pass 1: soft outer neon bloom halo (skip on Steel & reduceEffects)
                    if (!root.reduceEffects && bt !== 9) {
                      root.neonRoundRectPath(ctx, bx - 2 * k, by - 2 * k, bw + 4 * k, bh + 4 * k, br + 1.5 * k)
                      ctx.fillStyle = haloCol
                      ctx.fill()
                    }

                    // Pass 2: saturated jewel-glass interior + crisp glowing rim
                    root.neonRoundRectPath(ctx, bx + 0.5, by + 0.5, bw - 1, bh - 1, br)
                    ctx.fillStyle = fillCol
                    ctx.fill()
                    ctx.strokeStyle = rimCol
                    ctx.lineWidth = Math.max(1.3, 1.5 * k)
                    ctx.stroke()

                    // Pass 3: glossy top glass highlight band (top 30%) + specular glint
                    if (bt !== 9) {
                      root.neonRoundRectPath(ctx, bx + 2 * k, by + 1.5 * k, Math.max(2, bw - 4 * k), Math.max(2.5, bh * 0.30), Math.max(1, br * 0.6))
                      ctx.fillStyle = root.neonMisc.white34
                      ctx.fill()
                      ctx.fillStyle = specCol
                      ctx.fillRect(bx + 3.5 * k, by + 1.5 * k, Math.max(2, bw - 7 * k), Math.max(1, 1.2 * k))
                    }

                    // Distinct colorblind-safe internal geometry for Special bricks
                    if (bt === 2) {
                      // Tough (2-hit): ultraviolet double-bezel frame
                      ctx.strokeStyle = root.neonSpec[2]
                      ctx.lineWidth = 1.1
                      ctx.strokeRect(bx + 3 * k, by + 3 * k, Math.max(1, bw - 6 * k), Math.max(1, bh - 6 * k))
                    } else if (bt === 3) {
                      // Armored (3-hit): 4 corner rivets + 3 diagonal armor bars
                      var dot = Math.max(2, 2.4 * k)
                      ctx.fillStyle = root.neonSpec[3]
                      ctx.fillRect(bx + 2.5 * k, by + 2.5 * k, dot, dot)
                      ctx.fillRect(bx + bw - 2.5 * k - dot, by + 2.5 * k, dot, dot)
                      ctx.fillRect(bx + 2.5 * k, by + bh - 2.5 * k - dot, dot, dot)
                      ctx.fillRect(bx + bw - 2.5 * k - dot, by + bh - 2.5 * k - dot, dot, dot)
                      ctx.strokeStyle = root.neonSpec[3]
                      ctx.lineWidth = Math.max(1.1, 1.4 * k)
                      ctx.beginPath()
                      ctx.moveTo(bx + bw * 0.26, by + bh - 2.5 * k); ctx.lineTo(bx + bw * 0.36, by + 2.5 * k)
                      ctx.moveTo(bx + bw * 0.46, by + bh - 2.5 * k); ctx.lineTo(bx + bw * 0.56, by + 2.5 * k)
                      ctx.moveTo(bx + bw * 0.66, by + bh - 2.5 * k); ctx.lineTo(bx + bw * 0.76, by + 2.5 * k)
                      ctx.stroke()
                    } else if (bt === 4) {
                      // Fuse (explosive): pulsing hazard diamond + bright core dot
                      ctx.strokeStyle = root.neonMisc.fuseDia
                      ctx.lineWidth = Math.max(1.2, 1.5 * k)
                      ctx.beginPath()
                      ctx.moveTo(bx + bw * 0.5, by + 2 * k)
                      ctx.lineTo(bx + bw - 6 * k, by + bh * 0.5)
                      ctx.lineTo(bx + bw * 0.5, by + bh - 2 * k)
                      ctx.lineTo(bx + 6 * k, by + bh * 0.5)
                      ctx.closePath()
                      ctx.stroke()
                      ctx.fillStyle = root.neonMisc.white95
                      ctx.beginPath()
                      ctx.arc(bx + bw * 0.5, by + bh * 0.5, Math.max(1.5, 2 * k), 0, Math.PI * 2)
                      ctx.fill()
                    } else if (bt === 5) {
                      // Prism (bumper): faceted neon-lime holographic diamond
                      ctx.strokeStyle = root.neonSpec[5]
                      ctx.lineWidth = Math.max(1.2, 1.4 * k)
                      ctx.beginPath()
                      ctx.moveTo(bx + bw * 0.5, by + 2.2 * k)
                      ctx.lineTo(bx + bw - 4.5 * k, by + bh * 0.5)
                      ctx.lineTo(bx + bw * 0.5, by + bh - 2.2 * k)
                      ctx.lineTo(bx + 4.5 * k, by + bh * 0.5)
                      ctx.closePath()
                      ctx.stroke()
                    } else if (bt === 6) {
                      // Slider (patrol): electric gold opposing chevron arrows + rail bar
                      ctx.strokeStyle = root.neonSpec[6]
                      ctx.lineWidth = Math.max(1.1, 1.4 * k)
                      ctx.beginPath()
                      ctx.moveTo(bx + 5 * k, by + bh * 0.5)
                      ctx.lineTo(bx + bw - 5 * k, by + bh * 0.5)
                      ctx.moveTo(bx + 8.5 * k, by + 3 * k)
                      ctx.lineTo(bx + 4.5 * k, by + bh * 0.5)
                      ctx.lineTo(bx + 8.5 * k, by + bh - 3 * k)
                      ctx.moveTo(bx + bw - 8.5 * k, by + 3 * k)
                      ctx.lineTo(bx + bw - 4.5 * k, by + bh * 0.5)
                      ctx.lineTo(bx + bw - 8.5 * k, by + bh - 3 * k)
                      ctx.stroke()
                    } else if (bt === 9) {
                      // Steel (unbreakable): brushed cyber-titanium riveted X
                      ctx.strokeStyle = root.neonMisc.steelX
                      ctx.lineWidth = Math.max(1.2, 1.5 * k)
                      ctx.beginPath()
                      ctx.moveTo(bx + 4 * k, by + 3 * k)
                      ctx.lineTo(bx + bw - 4 * k, by + bh - 3 * k)
                      ctx.moveTo(bx + bw - 4 * k, by + 3 * k)
                      ctx.lineTo(bx + 4 * k, by + bh - 3 * k)
                      ctx.stroke()
                    }

                    // Glowing white fracture cracks on damaged Tough/Armored bricks
                    if (lost > 0) {
                      ctx.strokeStyle = root.neonMisc.crackGlow
                      ctx.lineWidth = Math.max(1.2, 1.6 * k)
                      ctx.beginPath()
                      for (var cr = 0; cr < lost; cr++) {
                        var cx0 = bx + bw * (0.34 + cr * 0.30)
                        ctx.moveTo(cx0 - 3 * k, by + 1.5 * k)
                        ctx.lineTo(cx0 + 1 * k, by + bh * 0.5)
                        ctx.lineTo(cx0 + 3.5 * k, by + bh - 1.5 * k)
                      }
                      ctx.stroke()
                    }

                    ctx.restore()
                  }

                  if (!root.showTitle && root.game) {
                    // 3-Pass Glowing Floor Shield line
                    if (root.shieldActive) {
                      var sy = oy + Noid.SHIELD_Y * k
                      ctx.strokeStyle = root.neonMisc.shieldHalo
                      ctx.lineWidth = 7 * k
                      ctx.beginPath()
                      ctx.moveTo(ox, sy)
                      ctx.lineTo(ox + fw, sy)
                      ctx.stroke()
                      ctx.strokeStyle = root.neonMisc.shieldMid
                      ctx.lineWidth = 3 * k
                      ctx.beginPath()
                      ctx.moveTo(ox, sy)
                      ctx.lineTo(ox + fw, sy)
                      ctx.stroke()
                      ctx.strokeStyle = root.neonMisc.shieldCore
                      ctx.lineWidth = 1.4 * k
                      ctx.beginPath()
                      ctx.moveTo(ox, sy)
                      ctx.lineTo(ox + fw, sy)
                      ctx.stroke()
                    }

                    // Falling vivid neon pill capsules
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
                      var cc = root.capColors[cap.kind] || root.capColors.W
                      if (!root.reduceEffects) {
                        root.neonRoundRectPath(ctx, cx - 2 * k, cy - 2 * k, cw + 4 * k, ch + 4 * k, ch * 0.6)
                        ctx.fillStyle = cc.halo
                        ctx.fill()
                      }
                      root.neonRoundRectPath(ctx, cx, cy, cw, ch, ch * 0.48)
                      ctx.fillStyle = cc.core
                      ctx.fill()
                      ctx.strokeStyle = cc.rim
                      ctx.lineWidth = 1.6
                      ctx.stroke()
                      ctx.fillStyle = root.neonMisc.white34
                      ctx.fillRect(cx + ch * 0.35, cy + 1.5, Math.max(2, cw - ch * 0.7), Math.max(1.5, 2 * k))
                      ctx.fillStyle = root.neonMisc.white95
                      ctx.fillText(cap.kind, cx + cw / 2, cy + ch / 2 + 0.5)
                    }

                    // 3-Pass Laser bolts
                    var bolts = root.game.bolts || []
                    for (var li = 0; li < bolts.length; li++) {
                      var bolt = bolts[li]
                      // Near the paddle, follow the visual wall gap so bolts leave the drawn barrels.
                      var boltFade = Math.max(0, Math.min(1, (bolt.y - 470) / 86))
                      var blx = ox + (bolt.x - Noid.BOLT_W / 2) * k + paddleItem.wallShift * boltFade
                      var bly = oy + bolt.y * k
                      var blw = Noid.BOLT_W * k
                      var blh = Noid.BOLT_H * k
                      ctx.fillStyle = root.neonMisc.boltHalo
                      ctx.fillRect(blx - 2.5 * k, bly - 1.5 * k, blw + 5 * k, blh + 3 * k)
                      ctx.fillStyle = root.neonMisc.boltMid
                      ctx.fillRect(blx, bly, blw, blh)
                      ctx.fillStyle = root.neonMisc.white95
                      ctx.fillRect(blx + blw * 0.28, bly, Math.max(1, blw * 0.44), blh)
                    }

                    // 8-Slot Expanding Neon Shockwave Rings
                    for (var ri = 0; ri < root.ringLife.length; ri++) {
                      if (root.ringLife[ri] > 0) {
                        var rt = root.ringLife[ri] / root.ringMax[ri]
                        var rRad = Math.max(2, (root.ringR0[ri] + (1 - rt) * (root.ringR1[ri] - root.ringR0[ri])) * k)
                        var rCol = root.neonShock[root.ringKind[ri]] || "#00E5FF"
                        ctx.save()
                        ctx.globalAlpha = rt * 0.85
                        ctx.strokeStyle = rCol
                        ctx.lineWidth = Math.max(1.4, (1.6 + rt * 2.8) * k)
                        ctx.beginPath()
                        ctx.arc(ox + root.ringX[ri] * k, oy + root.ringY[ri] * k, rRad, 0, Math.PI * 2)
                        ctx.stroke()
                        ctx.restore()
                      }
                    }

                    // Prismatic Comet Trail (white -> cyan -> violet -> hot magenta, 0 per-frame allocs)
                    var gballs = root.game.balls || []
                    var trailMax = root.reduceEffects ? 3 : root.trailSlots
                    for (var ti = 0; ti < trailMax; ti++) {
                      var tIdx = (root.trailHead - 1 - ti + root.trailSlots) % root.trailSlots
                      var frac = 1.0 - (ti / trailMax)
                      var tCols = root.neonTrail[ti < 8 ? ti : 7]
                      for (var bi = 0; bi < 6; bi++) {
                        var slot = bi * root.trailSlots + tIdx
                        if (root.trailA[slot] > 0) {
                          var tx = ox + root.trailX[slot] * k
                          var ty = oy + root.trailY[slot] * k
                          var tr = Math.max(1.5, Noid.BALL_R * k * (0.28 + 0.68 * frac))
                          if (!root.reduceEffects) {
                            ctx.fillStyle = tCols[0]
                            ctx.beginPath()
                            ctx.arc(tx, ty, tr * 1.65, 0, Math.PI * 2)
                            ctx.fill()
                          }
                          ctx.fillStyle = tCols[1]
                          ctx.beginPath()
                          ctx.arc(tx, ty, tr, 0, Math.PI * 2)
                          ctx.fill()
                        }
                      }
                    }

                    // Extra balls (multiball index 1+) — Prismatic magenta/cyan/white plasma orbs
                    for (var ebi = 1; ebi < gballs.length; ebi++) {
                      var eb = gballs[ebi]
                      var ebx = ox + eb.x * k + (eb.caught ? paddleItem.wallShift : 0)
                      var eby = oy + eb.y * k
                      var ebr = Math.max(5, Noid.BALL_R * k)
                      if (!root.reduceEffects) {
                        ctx.fillStyle = root.neonMisc.ballOuter
                        ctx.beginPath()
                        ctx.arc(ebx, eby, ebr * 2.1, 0, Math.PI * 2)
                        ctx.fill()
                      }
                      ctx.fillStyle = root.neonMisc.ballMid
                      ctx.beginPath()
                      ctx.arc(ebx, eby, ebr * 1.35, 0, Math.PI * 2)
                      ctx.fill()
                      ctx.fillStyle = root.neonMisc.ballInner
                      ctx.beginPath()
                      ctx.arc(ebx, eby, ebr * 0.80, 0, Math.PI * 2)
                      ctx.fill()
                    }

                    // 192-slot row-matched neon diamond & velocity-streak sparks
                    for (var pi = 0; pi < root.plife.length; pi++) {
                      if (root.plife[pi] > 0) {
                        var pf = root.plife[pi] / root.pmax[pi]
                        var ppx = ox + root.px[pi] * k
                        var ppy = oy + root.py[pi] * k
                        var ps = Math.max(2, root.psize[pi] * k * (0.45 + 0.55 * pf))
                        var pCol = root.pColors[root.pcolIdx[pi]] || "#00E5FF"
                        ctx.save()
                        ctx.globalAlpha = Math.min(1.0, pf * 1.2)
                        if (root.pshape[pi] === 1) {
                          ctx.strokeStyle = pCol
                          ctx.lineWidth = Math.max(1.4, 2.0 * k)
                          ctx.beginPath()
                          ctx.moveTo(ppx, ppy)
                          ctx.lineTo(ppx - root.pvx[pi] * 0.024 * k, ppy - root.pvy[pi] * 0.024 * k)
                          ctx.stroke()
                        } else if (root.pshape[pi] === 2) {
                          ctx.fillStyle = pCol
                          ctx.beginPath()
                          ctx.moveTo(ppx, ppy - ps * 0.85)
                          ctx.lineTo(ppx + ps * 0.85, ppy)
                          ctx.lineTo(ppx, ppy + ps * 0.85)
                          ctx.lineTo(ppx - ps * 0.85, ppy)
                          ctx.closePath()
                          ctx.fill()
                        } else {
                          ctx.fillStyle = pCol
                          ctx.fillRect(ppx - ps / 2, ppy - ps / 2, ps, ps)
                        }
                        ctx.restore()
                      }
                    }

                    // 24-slot stroked floating score & combo popups
                    ctx.textAlign = "center"
                    ctx.textBaseline = "middle"
                    ctx.font = "bold " + Math.max(10, Math.round(11.5 * k)) + "px " + (root.fontFamily || "sans-serif")
                    ctx.lineWidth = 3
                    for (var ppi = 0; ppi < root.popLife.length; ppi++) {
                      if (root.popLife[ppi] > 0) {
                        ctx.save()
                        ctx.globalAlpha = root.popLife[ppi] / root.popMax[ppi]
                        var popSx = ox + root.popX[ppi] * k
                        var popSy = oy + root.popY[ppi] * k
                        ctx.strokeStyle = root.neonMisc.popupStroke
                        ctx.strokeText(root.popText[ppi], popSx, popSy)
                        ctx.fillStyle = root.pColors[root.popColIdx[ppi]] || "#FFFFFF"
                        ctx.fillText(root.popText[ppi], popSx, popSy)
                        ctx.restore()
                      }
                    }
                  }

                  // Dotted holographic launch aim line in ready mode or when ball caught
                  var anyCaught = false
                  if (root.game && root.game.balls) {
                    for (var bi2 = 0; bi2 < root.game.balls.length; bi2++) {
                      if (root.game.balls[bi2].caught) { anyCaught = true; break }
                    }
                  }
                  if (!root.showTitle && (root.mode === "ready" || anyCaught)) {
                    var aimX = root.ballX
                    var aimY = root.ballY
                    var aimCaught = root.mode === "ready" || root.ballCaught
                    if (root.mode !== "ready" && root.game && root.game.balls) {
                      for (var bi3 = 0; bi3 < root.game.balls.length; bi3++) {
                        if (root.game.balls[bi3].caught) {
                          aimX = root.game.balls[bi3].x
                          aimY = root.game.balls[bi3].y
                          aimCaught = true
                          break
                        }
                      }
                    }
                    var ax = ox + aimX * k + (aimCaught ? paddleItem.wallShift : 0)
                    var ay = oy + aimY * k
                    var dx = Math.sin(root.aimAngle)
                    var dy = -Math.cos(root.aimAngle)
                    for (var d = 1; d <= 10; d++) {
                      var dist = d * 10 * k
                      var px = ax + dx * dist
                      var py = ay + dy * dist
                      var rad = Math.max(1.5, (2.6 - d * 0.14) * k)
                      ctx.fillStyle = root.neonMisc.aimHalo
                      ctx.beginPath()
                      ctx.arc(px, py, rad * 2.0, 0, Math.PI * 2)
                      ctx.fill()
                      ctx.fillStyle = (d % 2 === 0) ? "#FF2E97" : root.neonMisc.aimCyan
                      ctx.beginPath()
                      ctx.arc(px, py, rad, 0, Math.PI * 2)
                      ctx.fill()
                    }
                  }

                  // Attract-mode holographic demo paddle & prismatic ball behind title screen
                  if (root.showTitle && root.attractGame) {
                    var ag = root.attractGame
                    var apw = Noid.PADDLE_W * k
                    var aph = Noid.PADDLE_H * k
                    var apx = ox + ag.paddleX * k - apw / 2
                    var apy = oy + Noid.PADDLE_Y * k
                    ctx.fillStyle = "rgba(181,76,255,0.24)"
                    root.neonRoundRectPath(ctx, apx - 4 * k, apy - 3 * k, apw + 8 * k, aph + 6 * k, aph * 0.5)
                    ctx.fill()
                    ctx.fillStyle = "#1D1446"
                    root.neonRoundRectPath(ctx, apx, apy, apw, aph, aph * 0.48)
                    ctx.fill()
                    ctx.strokeStyle = "#00E5FF"
                    ctx.lineWidth = 1.6
                    ctx.stroke()
                    ctx.fillStyle = "#FF2E97"
                    ctx.fillRect(apx + 2 * k, apy + 2 * k, 5 * k, aph - 4 * k)
                    ctx.fillRect(apx + apw - 7 * k, apy + 2 * k, 5 * k, aph - 4 * k)
                    ctx.fillStyle = "rgba(255,255,255,0.75)"
                    ctx.fillRect(apx + 8 * k, apy + 2 * k, Math.max(4, apw - 16 * k), Math.max(1.5, 2 * k))

                    var abx = ox + ag.ballX * k
                    var aby = oy + ag.ballY * k
                    var abr = Math.max(5, Noid.BALL_R * k)
                    ctx.fillStyle = root.neonMisc.ballOuter
                    ctx.beginPath()
                    ctx.arc(abx, aby, abr * 2.0, 0, Math.PI * 2)
                    ctx.fill()
                    ctx.fillStyle = root.neonMisc.ballMid
                    ctx.beginPath()
                    ctx.arc(abx, aby, abr * 1.25, 0, Math.PI * 2)
                    ctx.fill()
                    ctx.fillStyle = root.neonMisc.ballInner
                    ctx.beginPath()
                    ctx.arc(abx, aby, abr * 0.78, 0, Math.PI * 2)
                    ctx.fill()
                  }
                  ctx.restore()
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
                  if (root.mode === "ready" || (root.game.balls && root.game.balls.length > 0 && root.game.balls[0].caught)) {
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
                    if (Noid.launch(root.game)) {
                      root.syncFromGame()
                      root.flushGameEvents()
                      gameCanvas.requestPaint()
                    }
                  }
                  keyCatcher.forceActiveFocus()
                }
              }

              // Active power-up timers, centered in the gap above the bricks.
              Row {
                id: powerupStrip
                objectName: "powerupStrip"
                z: 30
                visible: !root.showTitle && root.mode !== "over" && root.activePowerupList.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                y: fieldItem.oy + 8 * fieldItem.k
                spacing: 6
                Repeater {
                  model: root.activePowerupList
                  Rectangle {
                    readonly property string code: modelData.charAt(0)
                    readonly property string pillAccent: code === "L" ? root.neon.violet
                      : (code === "C" ? root.neon.emerald
                      : (code === "S" ? root.neon.amber
                      : (code === "F" ? "#00C8FF"
                      : (code === "M" ? root.neon.magenta : root.neon.cyan))))
                    width: stripTxt.implicitWidth + 12
                    height: 20
                    radius: 10
                    color: "#E01B153B"
                    border.width: 1
                    border.color: pillAccent
                    Text {
                      id: stripTxt
                      anchors.centerIn: parent
                      text: modelData
                      color: root.neon.text
                      font.family: root.fontFamily
                      font.pixelSize: 10
                      font.bold: true
                    }
                  }
                }
              }

              // Clip paddle, bloom, and ball to the inner arena so they never
              // cover the frame or spill into the letterbox.
              Item {
                id: arenaClip
                objectName: "arenaClip"
                z: 20
                clip: true
                x: fieldItem.ox + fieldItem.arenaInset
                y: fieldItem.oy + fieldItem.arenaInset
                width: Math.max(0, Noid.FIELD_W * fieldItem.k - 2 * fieldItem.arenaInset)
                height: Math.max(0, Noid.FIELD_H * fieldItem.k - 2 * fieldItem.arenaInset)

              // Holographic Multi-Color Plasma Paddle (z: 20)
              Item {
                id: paddleItem
                objectName: "paddle"
                z: 20
                visible: !root.showTitle && root.mode !== "over"
                width: root.paddleW * fieldItem.k
                height: Noid.PADDLE_H * fieldItem.k
                // Visual only: stop the capsule a few px inside each arena wall so
                // arenaClip never slices the rounded end-cap flat. Physics is unchanged.
                readonly property real paddleWallGap: Math.max(4, 5 * fieldItem.k)
                readonly property real rawX: root.paddleX * fieldItem.k - width / 2 - fieldItem.arenaInset
                // How far the drawn paddle sits from its physics x, in px. Zero away from the walls.
                readonly property real wallShift: x - rawX
                x: Math.max(paddleWallGap, Math.min(arenaClip.width - width - paddleWallGap, rawX))
                y: (Noid.PADDLE_Y + root.paddleRecoil) * fieldItem.k - fieldItem.arenaInset

                readonly property string hullAccent: root.laserActive ? "#FF1E6E"
                  : (root.catchActive ? root.neon.emerald
                  : (root.slowActive ? root.neon.amber
                  : (root.wideActive ? root.neon.gold : root.neon.cyan)))

                // Outer holographic bloom aura
                Rectangle {
                  visible: !root.reduceEffects
                  anchors.centerIn: parent
                  width: parent.width + 18 * fieldItem.k
                  height: parent.height + 14 * fieldItem.k
                  radius: height / 2
                  antialiasing: true
                  color: root.laserActive ? "#FF1E6E" : (root.catchActive ? "#00FFA3" : "#B54CFF")
                  opacity: 0.22 + root.paddleGlowPulse * 0.25
                }
                // Inner tight glow ring
                Rectangle {
                  anchors.centerIn: parent
                  width: parent.width + 7 * fieldItem.k
                  height: parent.height + 6 * fieldItem.k
                  radius: height / 2
                  antialiasing: true
                  color: paddleItem.hullAccent
                  opacity: 0.34 + root.paddleGlowPulse * 0.35
                }
                // Sleek dark obsidian outer capsule shell
                Rectangle {
                  anchors.fill: parent
                  radius: height / 2
                  antialiasing: true
                  color: "#110E2A"
                  border.width: 1.5
                  border.color: paddleItem.hullAccent
                }
                // Holographic multi-color energy rail (#00E5FF / #7C3AED / #FF2E97)
                Rectangle {
                  anchors.fill: parent
                  anchors.margins: 2
                  radius: height / 2
                  antialiasing: true
                  color: "#7C3AED"
                  clip: true
                  Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * 0.36
                    radius: height / 2
                    color: "#00E5FF"
                  }
                  Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * 0.36
                    radius: height / 2
                    color: "#FF2E97"
                  }
                  Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.44
                    height: parent.height
                    radius: height / 2
                    color: "#9D4EDD"
                    opacity: 0.85
                  }
                }
                // Glossy white top glass edge highlight
                Rectangle {
                  anchors.top: parent.top
                  anchors.topMargin: 2
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: Math.max(8, parent.width - 14 * fieldItem.k)
                  height: Math.max(2, parent.height * 0.28)
                  radius: height / 2
                  antialiasing: true
                  color: "#FFFFFF"
                  opacity: 0.82
                }
                // Glowing hot-magenta thruster end-caps
                Rectangle {
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  width: Math.max(5, 7 * fieldItem.k)
                  height: parent.height
                  radius: height / 2
                  antialiasing: true
                  color: "#FF2E97"
                  border.width: 1
                  border.color: "#FFB8DC"
                }
                Rectangle {
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  width: Math.max(5, 7 * fieldItem.k)
                  height: parent.height
                  radius: height / 2
                  antialiasing: true
                  color: "#FF2E97"
                  border.width: 1
                  border.color: "#FFB8DC"
                }
                // Sweet-spot tick indicators (gold/white)
                Rectangle {
                  width: parent.width * 0.09
                  height: Math.max(2, parent.height * 0.42)
                  radius: 1
                  antialiasing: true
                  color: "#FFF5B8"
                  opacity: 0.92
                  anchors.verticalCenter: parent.verticalCenter
                  x: parent.width * 0.23
                }
                Rectangle {
                  width: parent.width * 0.09
                  height: Math.max(2, parent.height * 0.42)
                  radius: 1
                  antialiasing: true
                  color: "#FFF5B8"
                  opacity: 0.92
                  anchors.verticalCenter: parent.verticalCenter
                  x: parent.width * 0.68
                }
                // Emerald magnetic arc when Catch active
                Rectangle {
                  visible: root.catchActive
                  anchors.bottom: parent.top
                  anchors.bottomMargin: 1
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: parent.width * 0.72
                  height: 2.5
                  radius: 1.5
                  color: "#00FFA3"
                }
                // Twin hot-pink pulse laser barrels when Laser active
                Rectangle {
                  visible: root.laserActive
                  width: Math.max(3, 4.5 * fieldItem.k)
                  height: Math.max(4, 6.5 * fieldItem.k)
                  radius: 1.5
                  color: "#FF1E6E"
                  border.width: 1
                  border.color: "#FFFFFF"
                  anchors.bottom: parent.top
                  x: 4 * fieldItem.k
                }
                Rectangle {
                  visible: root.laserActive
                  width: Math.max(3, 4.5 * fieldItem.k)
                  height: Math.max(4, 6.5 * fieldItem.k)
                  radius: 1.5
                  color: "#FF1E6E"
                  border.width: 1
                  border.color: "#FFFFFF"
                  anchors.bottom: parent.top
                  x: parent.width - width - 4 * fieldItem.k
                }
              }

              // Prismatic Comet Ball (z: 100, held binding directly on paddleItem)
              Item {
                id: ballItem
                objectName: "ball"
                z: 100
                visible: !root.showTitle && root.mode !== "over"
                width: Math.max(10, 12 * fieldItem.k)
                height: width
                x: root.mode === "ready"
                   ? paddleItem.x + paddleItem.width / 2 - width / 2
                   : root.ballX * fieldItem.k - width / 2 - fieldItem.arenaInset
                     + (root.ballCaught ? paddleItem.x - paddleItem.rawX : 0)
                y: root.mode === "ready"
                   ? paddleItem.y - height
                   : root.ballY * fieldItem.k - height / 2 - fieldItem.arenaInset

                // Hot-magenta outer aura
                Rectangle {
                  visible: !root.reduceEffects
                  anchors.centerIn: parent
                  width: parent.width * 2.2
                  height: width
                  radius: width / 2
                  antialiasing: true
                  color: "#FF2E97"
                  opacity: 0.24
                }
                // Electric-cyan inner ring
                Rectangle {
                  anchors.centerIn: parent
                  width: parent.width * 1.45
                  height: width
                  radius: width / 2
                  antialiasing: true
                  color: "#00E5FF"
                  opacity: 0.62
                }
                // Crisp cyan rim
                Rectangle {
                  anchors.fill: parent
                  radius: width / 2
                  antialiasing: true
                  color: "#00E5FF"
                }
                // Pure white plasma core
                Rectangle {
                  anchors.centerIn: parent
                  width: parent.width * 0.76
                  height: width
                  radius: width / 2
                  antialiasing: true
                  color: "#FFFFFF"
                }
              }
              }
            }

            // Round Intro banner + launch prompt (mode === "ready" && !paused && !showTitle)
            Rectangle {
              id: roundBanner
              z: 200
              visible: !root.showTitle && root.mode === "ready" && !root.paused
              anchors.horizontalCenter: parent.horizontalCenter
              y: arenaClip.y + paddleItem.y - Style.space(76)
              width: Math.max(roundBannerCol.implicitWidth + 32, 230)
              height: roundBannerCol.implicitHeight + 16
              radius: 14
              antialiasing: true
              color: "#E00A0A1C"
              border.width: 1.5
              border.color: "#B54CFF"
              clip: true

              Row {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 2
                Rectangle { width: parent.width * 0.34; height: 2; color: "#00E5FF" }
                Rectangle { width: parent.width * 0.32; height: 2; color: "#A855F7" }
                Rectangle { width: parent.width * 0.34; height: 2; color: "#FF2E97" }
              }

              Column {
                id: roundBannerCol
                anchors.centerIn: parent
                spacing: 3

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "ROUND " + root.round + " — " + root.roundName.toUpperCase()
                  color: root.neon.cyan
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body + 2
                  font.bold: true
                  font.letterSpacing: 1.4
                }
                Text {
                  id: launchPromptText
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "click or Space to launch"
                  color: root.neon.text
                  opacity: 0.92
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body

                  SequentialAnimation on opacity {
                    running: root.opened && roundBanner.visible && !root.reduceEffects
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.45; duration: 750; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.95; duration: 750; easing.type: Easing.InOutSine }
                  }
                }
              }
            }

            // TITLE / OPENING overlay — Sleek Modern 2026 Frosted Cyber-Glass Card
            Rectangle {
              id: titleOverlay
              objectName: "titleOverlay"
              z: 200
              visible: root.showTitle
              anchors.centerIn: parent
              width: Math.min(parent.width - Style.space(26), Style.space(436))
              height: titleCol.implicitHeight + Style.space(38)
              radius: 18
              antialiasing: true
              color: "#DB0A0A1C"
              border.width: 2
              border.color: "#B54CFF"

              // Soft outer multi-color neon halo
              Rectangle {
                anchors.fill: parent
                anchors.margins: -4
                radius: 22
                color: "transparent"
                border.width: 2
                border.color: "#33B54CFF"
                visible: !root.reduceEffects
              }

              // Frosted obsidian-glass interior sheen + tri-color neon edge highlights
              Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: 16
                antialiasing: true
                color: "transparent"
                clip: true

                Row {
                  anchors.top: parent.top
                  anchors.left: parent.left
                  anchors.right: parent.right
                  height: 2.5
                  Rectangle { width: parent.width * 0.34; height: 2.5; color: "#00E5FF" }
                  Rectangle { width: parent.width * 0.32; height: 2.5; color: "#A855F7" }
                  Rectangle { width: parent.width * 0.34; height: 2.5; color: "#FF2E97" }
                }
                Row {
                  anchors.bottom: parent.bottom
                  anchors.left: parent.left
                  anchors.right: parent.right
                  height: 2
                  Rectangle { width: parent.width * 0.34; height: 2; color: "#FF2E97" }
                  Rectangle { width: parent.width * 0.32; height: 2; color: "#A855F7" }
                  Rectangle { width: parent.width * 0.34; height: 2; color: "#00E5FF" }
                }
                Rectangle {
                  anchors.top: parent.top
                  anchors.topMargin: 3
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: parent.width * 0.70
                  height: 1
                  radius: 1
                  color: "#FFFFFF"
                  opacity: 0.28
                }
              }

              MouseArea {
                anchors.fill: parent
                onClicked: keyCatcher.forceActiveFocus()
              }

              Column {
                id: titleCol
                anchors.centerIn: parent
                width: parent.width - Style.space(30)
                spacing: Style.spacing.sm

                // Prismatic modern QUATTRONOID wordmark + cyan->violet->magenta laser underline
                Canvas {
                  id: titleLogoCanvas
                  width: parent.width
                  height: 54
                  onWidthChanged: requestPaint()
                  onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    ctx.textAlign = "center"
                    ctx.textBaseline = "middle"
                    ctx.font = "900 30px " + (root.fontFamily || "sans-serif")
                    var cx = width / 2
                    var cy = height / 2 - 4

                    // Prismatic cyan + violet + hot-magenta chromatic aura layers
                    ctx.lineWidth = 7
                    ctx.strokeStyle = "rgba(0, 229, 255, 0.30)"
                    ctx.strokeText("QUATTRONOID", cx - 2.5, cy)
                    ctx.strokeStyle = "rgba(255, 46, 151, 0.32)"
                    ctx.strokeText("QUATTRONOID", cx + 2.5, cy)
                    ctx.lineWidth = 3
                    ctx.strokeStyle = "rgba(181, 76, 255, 0.55)"
                    ctx.strokeText("QUATTRONOID", cx, cy + 1)

                    var tGrad = ctx.createLinearGradient(0, 6, width, height - 10)
                    tGrad.addColorStop(0.0, "#B8FAFF")
                    tGrad.addColorStop(0.35, "#FFFFFF")
                    tGrad.addColorStop(0.68, "#E8C8FF")
                    tGrad.addColorStop(1.0, "#FF82C4")
                    ctx.fillStyle = tGrad
                    ctx.fillText("QUATTRONOID", cx, cy)

                    // Sleek cyan -> violet -> magenta gradient laser underline
                    var uw = Math.min(width * 0.78, 280)
                    var ux = cx - uw / 2
                    var uy = height - 6
                    var uGrad = ctx.createLinearGradient(ux, uy, ux + uw, uy)
                    uGrad.addColorStop(0.0, "rgba(0,229,255,0)")
                    uGrad.addColorStop(0.2, "#00E5FF")
                    uGrad.addColorStop(0.5, "#A855F7")
                    uGrad.addColorStop(0.8, "#FF2E97")
                    uGrad.addColorStop(1.0, "rgba(255,46,151,0)")
                    ctx.fillStyle = uGrad
                    ctx.fillRect(ux, uy, uw, 2.5)
                  }
                }

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "SYNTHWAVE BRICK BREAKER"
                  color: "#C4B5FD"
                  font.family: root.fontFamily
                  font.pixelSize: 10
                  font.bold: true
                  font.letterSpacing: 3.0
                }

                // Colorful Modern Stat Chips (Laser Gold + Electric Cyan)
                Row {
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: Style.spacing.sm

                  Rectangle {
                    width: hsRow.implicitWidth + 20
                    height: 26
                    radius: 13
                    antialiasing: true
                    color: "#221A10"
                    border.width: 1
                    border.color: "#AAFFD600"
                    Row {
                      id: hsRow
                      anchors.centerIn: parent
                      spacing: 6
                      Text {
                        text: "HIGH SCORE"
                        color: "#D4C6A0"
                        font.family: root.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 0.6
                      }
                      Text {
                        text: root.bestScore()
                        color: root.neon.gold
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                      }
                    }
                  }

                  Rectangle {
                    width: brRow.implicitWidth + 20
                    height: 26
                    radius: 13
                    antialiasing: true
                    color: "#0E1D33"
                    border.width: 1
                    border.color: "#AA00E5FF"
                    Row {
                      id: brRow
                      anchors.centerIn: parent
                      spacing: 6
                      Text {
                        text: "BEST ROUND"
                        color: "#A5C8E8"
                        font.family: root.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 0.6
                      }
                      Text {
                        text: root.bestRound()
                        color: root.neon.cyan
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                      }
                    }
                  }
                }

                // Modern Pill CTAs: Luminous Spectrum PLAY (Space) + Glowing Magenta RESUME (R)
                Row {
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: Style.spacing.sm

                  Rectangle {
                    id: resumeButton
                    objectName: "resumeButton"
                    visible: root.hasSavedRun
                    width: resumeBtnLabel.implicitWidth + 26
                    height: 34
                    radius: 14
                    antialiasing: true
                    color: "#360E30"
                    border.width: 1.5
                    border.color: root.neon.magenta
                    Text {
                      id: resumeBtnLabel
                      anchors.centerIn: parent
                      text: "RESUME (R)"
                      color: "#FFE5F4"
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      font.bold: true
                    }
                    MouseArea {
                      anchors.fill: parent
                      onClicked: {
                        root.logMouseOnce()
                        root.resumeSavedRun()
                      }
                    }
                  }

                  Rectangle {
                    id: playButton
                    objectName: "playButton"
                    width: playBtnLabel.implicitWidth + 34
                    height: 34
                    radius: 14
                    antialiasing: true
                    color: "#7C3AED"
                    border.width: 1.5
                    border.color: "#00E5FF"
                    Rectangle {
                      anchors.fill: parent
                      anchors.margins: 1.5
                      radius: 12.5
                      color: "transparent"
                      clip: true
                      Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: parent.width * 0.34; color: "#00E5FF"; opacity: 0.55 }
                      Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: parent.width * 0.34; color: "#FF2E97"; opacity: 0.65 }
                      Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: parent.height * 0.42; color: "#FFFFFF"; opacity: 0.16 }
                    }

                    // Soft outer neon CTA halo
                    Rectangle {
                      visible: !root.reduceEffects
                      anchors.fill: parent
                      anchors.margins: -3
                      radius: 17
                      color: "transparent"
                      border.width: 2
                      border.color: "#44B54CFF"
                    }

                    Text {
                      id: playBtnLabel
                      anchors.centerIn: parent
                      text: "PLAY (Space)"
                      color: "#FFFFFF"
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      font.bold: true
                    }
                    MouseArea {
                      anchors.fill: parent
                      onClicked: {
                        root.logMouseOnce()
                        root.startFromTitle()
                      }
                    }
                  }
                }

                // Vivid dot-status toggle pills: SFX (cyan) / Music (emerald-mint) / Reduce FX (violet)
                Row {
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: Style.spacing.sm

                  Rectangle {
                    objectName: "sfxToggle"
                    width: sfxRow.implicitWidth + 18
                    height: 25
                    radius: 12.5
                    antialiasing: true
                    color: root.sfxEnabled ? "#0F243B" : "#111026"
                    border.width: 1
                    border.color: root.sfxEnabled ? root.neon.cyan : "#33385E"
                    Row {
                      id: sfxRow
                      anchors.centerIn: parent
                      spacing: 6
                      Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 7; height: 7; radius: 3.5
                        color: root.sfxEnabled ? root.neon.cyan : "#4B5878"
                      }
                      Text {
                        text: "SFX: " + (root.sfxEnabled ? "ON" : "OFF")
                        color: root.sfxEnabled ? root.neon.text : root.neon.muted
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        font.bold: root.sfxEnabled
                      }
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
                    width: musicRow.implicitWidth + 18
                    height: 25
                    radius: 12.5
                    antialiasing: true
                    color: root.musicEnabled ? "#0E2D24" : "#111026"
                    border.width: 1
                    border.color: root.musicEnabled ? root.neon.emerald : "#33385E"
                    Row {
                      id: musicRow
                      anchors.centerIn: parent
                      spacing: 6
                      Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 7; height: 7; radius: 3.5
                        color: root.musicEnabled ? root.neon.emerald : "#4B5878"
                      }
                      Text {
                        text: "Music: " + (root.musicEnabled ? "ON" : "OFF")
                        color: root.musicEnabled ? root.neon.text : root.neon.muted
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        font.bold: root.musicEnabled
                      }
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
                    width: fxRow.implicitWidth + 18
                    height: 25
                    radius: 12.5
                    antialiasing: true
                    color: root.reduceEffects ? "#24143B" : "#111026"
                    border.width: 1
                    border.color: root.reduceEffects ? root.neon.violet : "#33385E"
                    Row {
                      id: fxRow
                      anchors.centerIn: parent
                      spacing: 6
                      Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 7; height: 7; radius: 3.5
                        color: root.reduceEffects ? root.neon.violet : "#4B5878"
                      }
                      Text {
                        text: "Reduce FX: " + (root.reduceEffects ? "ON" : "OFF")
                        color: root.reduceEffects ? root.neon.text : root.neon.muted
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        font.bold: root.reduceEffects
                      }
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
                  color: root.neon.muted
                  font.family: root.fontFamily
                  font.pixelSize: Math.max(10, Style.font.body - 3)
                }

                // Colorful 4-item Jewel-Glass Brick Legend (exact 4 visible children for harness)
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
                        width: 32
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
                        color: root.neon.text
                        opacity: 0.90
                        font.family: root.fontFamily
                        font.pixelSize: 10
                      }
                    }
                  }
                }
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "Special: Fuse (3×3 blast) · Prism (bumper) · Slider (patrol)"
                  color: root.neon.muted
                  font.family: root.fontFamily
                  font.pixelSize: 10
                }
              }
            }

            // PAUSED overlay — Modern Cyber-Glass Card with Spectrum Border
            Rectangle {
              z: 200
              visible: !root.showTitle && root.paused
              anchors.centerIn: parent
              width: Math.min(parent.width - Style.space(32), Style.space(356))
              height: pauseCol.implicitHeight + Style.space(34)
              radius: 18
              antialiasing: true
              color: "#E30A0A1C"
              border.width: 2
              border.color: "#00E5FF"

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
                  color: root.neon.cyan
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body + 6
                  font.bold: true
                  font.letterSpacing: 2.4
                }
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "P, Space or click to resume"
                  color: root.neon.text
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "F2 new game · Esc resume"
                  color: root.neon.muted
                  font.family: root.fontFamily
                  font.pixelSize: Math.max(10, Style.font.body - 2)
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
                        color: root.neon.text
                        opacity: 0.88
                        font.family: root.fontFamily
                        font.pixelSize: 10
                      }
                    }
                  }
                }
              }
            }

            // GAME OVER overlay — Modern Cyber-Glass Card with Spectrum Border
            Rectangle {
              z: 200
              visible: !root.showTitle && root.mode === "over"
              anchors.centerIn: parent
              width: Math.min(parent.width - Style.space(24), Style.space(376))
              height: overCol.implicitHeight + Style.space(34)
              radius: 18
              antialiasing: true
              color: "#E80A081C"
              border.width: 2
              border.color: "#FF2E97"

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
                  color: root.neon.magenta
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body + 6
                  font.bold: true
                  font.letterSpacing: 1.6
                }

                // Initials prompt when score qualifies
                Row {
                  visible: root.enteringInitials
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: Style.spacing.sm

                  Text {
                    text: "Initials:"
                    color: root.neon.text
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    anchors.verticalCenter: parent.verticalCenter
                  }

                  Rectangle {
                    width: Style.space(62)
                    height: 28
                    radius: 8
                    antialiasing: true
                    color: "#12102C"
                    border.width: 1.5
                    border.color: initialsInput.activeFocus ? root.neon.cyan : "#4B5878"
                    anchors.verticalCenter: parent.verticalCenter

                    TextInput {
                      id: initialsInput
                      anchors.fill: parent
                      anchors.leftMargin: Style.spacing.sm
                      anchors.rightMargin: Style.spacing.sm
                      verticalAlignment: TextInput.AlignVCenter
                      color: root.neon.text
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      font.bold: true
                      maximumLength: 3
                      onAccepted: root.submitInitials()
                      Keys.onEscapePressed: {
                        root.cancelInitials()
                      }
                    }
                  }

                  Rectangle {
                    width: saveTxt.implicitWidth + 18
                    height: 28
                    radius: 10
                    color: "#7C3AED"
                    border.width: 1
                    border.color: "#00E5FF"
                    Text {
                      id: saveTxt
                      anchors.centerIn: parent
                      text: "Save"
                      color: "#FFFFFF"
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body - 1
                      font.bold: true
                    }
                    MouseArea {
                      anchors.fill: parent
                      onClicked: root.submitInitials()
                    }
                  }

                  Rectangle {
                    width: skipTxt.implicitWidth + 18
                    height: 28
                    radius: 10
                    color: "#181538"
                    border.width: 1
                    border.color: "#4B5878"
                    Text {
                      id: skipTxt
                      anchors.centerIn: parent
                      text: "Skip"
                      color: root.neon.text
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body - 1
                    }
                    MouseArea {
                      anchors.fill: parent
                      onClicked: root.cancelInitials()
                    }
                  }
                }

                // Top 5 high scores table
                Column {
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: 3
                  visible: root.highScores.length > 0

                  Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "HIGH SCORES"
                    color: root.neon.gold
                    font.family: root.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1.4
                  }

                  Repeater {
                    model: Math.min(5, root.highScores.length)
                    Row {
                      spacing: Style.spacing.sm
                      anchors.horizontalCenter: parent.horizontalCenter
                      readonly property var entry: root.highScores[index]
                      Text {
                        width: Style.space(22)
                        text: "#" + (index + 1)
                        color: index === 0 ? root.neon.gold : root.neon.muted
                        font.family: root.fontFamily
                        font.pixelSize: Math.max(10, Style.font.body - 2)
                        font.bold: index === 0
                      }
                      Text {
                        width: Style.space(52)
                        text: entry ? entry.initials : "---"
                        textFormat: Text.PlainText
                        color: root.neon.cyan
                        font.family: root.fontFamily
                        font.pixelSize: Math.max(10, Style.font.body - 2)
                        font.bold: true
                      }
                      Text {
                        width: Style.space(80)
                        text: entry ? String(entry.score) : "0"
                        color: index === 0 ? root.neon.gold : root.neon.text
                        font.family: root.fontFamily
                        font.pixelSize: Math.max(10, Style.font.body - 2)
                        font.bold: index === 0
                      }
                      Text {
                        text: entry ? ("R" + entry.round) : ""
                        color: root.neon.muted
                        font.family: root.fontFamily
                        font.pixelSize: Math.max(10, Style.font.body - 2)
                      }
                    }
                  }
                }

                Rectangle {
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: newGameTxt.implicitWidth + 32
                  height: 34
                  radius: 14
                  color: "#7C3AED"
                  border.width: 1.5
                  border.color: "#00E5FF"
                  Text {
                    id: newGameTxt
                    anchors.centerIn: parent
                    text: "New Game (F2)"
                    color: "#FFFFFF"
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    font.bold: true
                  }
                  MouseArea {
                    anchors.fill: parent
                    onClicked: root.newGame()
                  }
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
