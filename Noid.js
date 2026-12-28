.pragma library
.import "Rounds.js" as Rounds

var FIELD_W = 480;
var FIELD_H = 600;
var PADDLE_W = 72;
var PADDLE_H = 12;
var PADDLE_Y = 560;
var PADDLE_SPEED = 520;
var KEY_PADDLE_SPEED = 640;
var BALL_R = 6;
var BALL_HELD_Y = PADDLE_Y - BALL_R;
var BASE_SPEED = 420;
var MAX_SPEED = 630;
var SUB_DT = 1 / 240;
var MAX_DT = 0.05;
var MIN_VY_DEG = 18;
var MIN_VX_DEG = 3;
var PADDLE_COOLDOWN = 0.06;
var MAX_ENGLISH_DEG = 12;
var STALL_WATCHDOG_S = 12;
var MAX_LIVES = 5;
var EXTRA_LIFE_STEP = 10000;

var CAPSULE_SPEED = 180;
var CAPSULE_W = 24;
var CAPSULE_H = 12;
var MAX_CAPSULES = 3;
var LASER_SPEED = 860;
var LASER_COOLDOWN = 0.28;
var MAX_BOLTS = 6;
var BOLT_W = 3;
var BOLT_H = 12;
var SHIELD_Y = FIELD_H - 8;
var COMBO_WINDOW = 2.5;
var SLIDER_SPEED = 65;
var MAX_BALLS = 6;
var DROP_CHANCE = 0.32;
var PITY_LIMIT = 6;
var TAIL_BRICKS = 4;
var LASER_DURATION = 14;

var BRICK_COLS = 12;
var BRICK_W = 36;
var BRICK_H = 14;
var BRICK_GAP = 4;
var BRICK_TOP = 70;
var BRICK_LEFT = (FIELD_W - (BRICK_COLS * BRICK_W + (BRICK_COLS - 1) * BRICK_GAP)) / 2;

var CONSTS = {
  FIELD_W: FIELD_W,
  FIELD_H: FIELD_H,
  PADDLE_W: PADDLE_W,
  PADDLE_H: PADDLE_H,
  PADDLE_Y: PADDLE_Y,
  PADDLE_SPEED: PADDLE_SPEED,
  BALL_R: BALL_R,
  BALL_HELD_Y: BALL_HELD_Y,
  BASE_SPEED: BASE_SPEED,
  MAX_SPEED: MAX_SPEED,
  MIN_VY_DEG: MIN_VY_DEG,
  MIN_VX_DEG: MIN_VX_DEG,
  PADDLE_COOLDOWN: PADDLE_COOLDOWN,
  MAX_ENGLISH_DEG: MAX_ENGLISH_DEG,
  STALL_WATCHDOG_S: STALL_WATCHDOG_S
};

function clamp(v, lo, hi) {
  if (v < lo) return lo;
  if (v > hi) return hi;
  return v;
}

function nextRand(g) {
  var t = (g.rngState = (g.rngState + 0x6d2b79f5) | 0);
  t = Math.imul(t ^ (t >>> 15), t | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}

function roundSpeed(roundNum) {
  return Math.min(MAX_SPEED, BASE_SPEED * Math.pow(1.035, Math.max(0, roundNum - 1)));
}

function remainingBreakableCount(bricks) {
  var c = 0;
  for (var i = 0; i < bricks.length; i++) {
    if (bricks[i].alive && bricks[i].type !== 9 && bricks[i].type !== 5) c++;
  }
  return c;
}

function effectiveSpeed(g) {
  var spd = roundSpeed(g.round);
  if (remainingBreakableCount(g.bricks) <= TAIL_BRICKS) {
    spd = Math.min(MAX_SPEED, spd * 1.1);
  }
  if (g.timers && g.timers.slow > 0) {
    spd = Math.max(0.75 * BASE_SPEED, spd * 0.75);
  }
  return clamp(spd, 0.75 * BASE_SPEED, MAX_SPEED);
}

function syncBallsToTop(g) {
  if (!g || !g.balls || g.balls.length === 0) return;
  var b = g.balls[0];
  g.ballX = b.x;
  g.ballY = b.y;
  g.vx = b.vx;
  g.vy = b.vy;
  g.paddleCooldown = b.paddleCooldown;
}

function syncTopToBalls(g) {
  if (!g) return;
  if (!g.balls || g.balls.length === 0) {
    g.balls = [{
      x: g.ballX,
      y: g.ballY,
      vx: g.vx,
      vy: g.vy,
      paddleCooldown: g.paddleCooldown || 0,
      caught: false,
      catchOffset: 0,
      catchTimer: 0
    }];
  } else {
    var b = g.balls[0];
    b.x = g.ballX;
    b.y = g.ballY;
    b.vx = g.vx;
    b.vy = g.vy;
    b.paddleCooldown = g.paddleCooldown || 0;
  }
}

function enforceBallVelocity(g, b) {
  var spd = effectiveSpeed(g);
  g.speed = spd;
  if (b.caught) {
    b.vx = 0;
    b.vy = 0;
    return;
  }
  var len = Math.sqrt(b.vx * b.vx + b.vy * b.vy);
  if (!isFinite(len) || len < 1e-9) {
    var rad = (20 * Math.PI) / 180;
    b.vx = spd * Math.sin(rad);
    b.vy = -spd * Math.cos(rad);
  } else {
    b.vx = (b.vx / len) * spd;
    b.vy = (b.vy / len) * spd;
  }

  var minVy = spd * Math.sin((MIN_VY_DEG * Math.PI) / 180);
  var minVx = spd * Math.sin((MIN_VX_DEG * Math.PI) / 180);
  var sx = b.vx < 0 ? -1 : 1;
  var sy = b.vy < 0 ? -1 : 1;

  if (Math.abs(b.vy) < minVy) {
    b.vy = sy * minVy;
    b.vx = sx * Math.sqrt(Math.max(0, spd * spd - b.vy * b.vy));
  } else if (Math.abs(b.vx) < minVx) {
    b.vx = sx * minVx;
    b.vy = sy * Math.sqrt(Math.max(0, spd * spd - b.vx * b.vx));
  }
}

function enforceVelocity(g) {
  if (!g || !g.balls || g.balls.length === 0) return;
  g.balls[0].vx = g.vx;
  g.balls[0].vy = g.vy;
  enforceBallVelocity(g, g.balls[0]);
  g.vx = g.balls[0].vx;
  g.vy = g.balls[0].vy;
}

function applyStallNudge(g, b) {
  if (!g || g.stallTime < STALL_WATCHDOG_S) return;
  g.stallTime = 0;
  var sx = b.vx < 0 ? -1 : 1;
  var sy = b.vy < 0 ? -1 : 1;
  var ang = Math.atan2(Math.abs(b.vy), Math.abs(b.vx));
  var nudge = (14 * Math.PI) / 180;
  var minRad = (MIN_VY_DEG * Math.PI) / 180;
  var maxRad = ((90 - MIN_VX_DEG) * Math.PI) / 180;
  ang = clamp(ang < (Math.PI / 4) ? (ang + nudge) : (ang - nudge), minRad, maxRad);
  b.vx = sx * g.speed * Math.cos(ang);
  b.vy = sy * g.speed * Math.sin(ang);
  enforceBallVelocity(g, b);
}

function applyTailAssist(g, b) {
  if (remainingBreakableCount(g.bricks) > TAIL_BRICKS) return;
  var best = null;
  var bestD2 = Infinity;
  for (var i = 0; i < g.bricks.length; i++) {
    var br = g.bricks[i];
    if (!br.alive || br.type === 9 || br.type === 5) continue;
    var dx = (br.x + br.w / 2) - b.x;
    var dy = (br.y + br.h / 2) - b.y;
    var d2 = dx * dx + dy * dy;
    if (d2 < bestD2) {
      bestD2 = d2;
      best = br;
    }
  }
  if (!best) return;
  var tx = best.x + best.w / 2 - b.x;
  var ty = best.y + best.h / 2 - b.y;
  // Only gently steer when ball is already heading in the same vertical half
  if ((b.vy < 0 && ty < 0) || (b.vy > 0 && ty > 0)) {
    var curAng = Math.atan2(b.vx, b.vy);
    var desAng = Math.atan2(tx, ty);
    var diff = desAng - curAng;
    while (diff > Math.PI) diff -= 2 * Math.PI;
    while (diff < -Math.PI) diff += 2 * Math.PI;
    var maxNudge = (12 * Math.PI) / 180;
    var newAng = curAng + clamp(diff * 0.35, -maxNudge, maxNudge);
    b.vx = g.speed * Math.sin(newAng);
    b.vy = g.speed * Math.cos(newAng);
    enforceBallVelocity(g, b);
  }
}

function buildBricks(roundNum) {
  var r = Rounds.getRound(roundNum - 1);
  var loopCycle = Math.floor((roundNum - 1) / Rounds.count());
  var bricks = [];
  for (var row = 0; row < r.rows.length; row++) {
    var line = r.rows[row];
    for (var col = 0; col < line.length && col < BRICK_COLS; col++) {
      var ch = line.charAt(col);
      if (ch === "1" || ch === "2" || ch === "3" || ch === "9" || ch === "F" || ch === "P" || ch === "V") {
        var type = 1;
        if (ch === "9") type = 9;
        else if (ch === "5" || ch === "P") type = 5;
        else if (ch === "V") type = 6;
        else if (ch === "F") type = 4;
        else if (ch === "3") type = 3;
        else if (ch === "2") type = 2;
        else if (loopCycle > 0 && ((row + col + loopCycle) % 3 === 0)) type = 2;

        var pts = 50;
        var hp = 1;
        if (type === 9) { pts = 0; hp = 999999; }
        else if (type === 5) { pts = 25; hp = 999999; }
        else if (type === 6) { pts = 150; hp = 2; }
        else if (type === 4) { pts = 75; hp = 1; }
        else if (type === 3) { pts = 200; hp = 3; }
        else if (type === 2) { pts = 100; hp = 2; }

        var x0 = BRICK_LEFT + col * (BRICK_W + BRICK_GAP);
        var y0 = BRICK_TOP + row * (BRICK_H + BRICK_GAP);
        var minX = x0;
        var maxX = x0;
        var bvx = 0;
        if (type === 6) {
          var lCol = col;
          while (lCol > 0 && line.charAt(lCol - 1) === ".") lCol--;
          var rCol = col;
          while (rCol < line.length - 1 && rCol < BRICK_COLS - 1 && line.charAt(rCol + 1) === ".") rCol++;
          // Prevent two Sliders on the same row from overlapping each other
          if (lCol > 0 && line.charAt(lCol - 1) === "V") {
            lCol = Math.floor((lCol - 1 + col + 1) / 2);
          }
          if (rCol < line.length - 1 && line.charAt(rCol + 1) === "V") {
            rCol = Math.floor((col + rCol + 1 - 1) / 2);
          }
          minX = BRICK_LEFT + lCol * (BRICK_W + BRICK_GAP);
          maxX = BRICK_LEFT + rCol * (BRICK_W + BRICK_GAP);
          bvx = ((col % 2 === 0) ? 1 : -1) * SLIDER_SPEED;
        }

        bricks.push({
          x: x0,
          y: y0,
          w: BRICK_W,
          h: BRICK_H,
          row: row,
          col: col,
          type: type,
          hp: hp,
          maxHp: hp,
          points: pts,
          minX: minX,
          maxX: maxX,
          vx: bvx,
          alive: true
        });
      }
    }
  }
  return {
    name: r.name,
    bricks: bricks
  };
}

function emptyTimers() {
  return { wide: 0, laser: 0, catch: 0, slow: 0, shield: 0 };
}

function clearPowerupsForReset(g) {
  g.timers = emptyTimers();
  g.paddleW = PADDLE_W;
  g.paddleX = clamp(g.paddleX, g.paddleW / 2, FIELD_W - g.paddleW / 2);
  g.shieldActive = false;
  g.capsules = [];
  g.bolts = [];
  g.laserCooldown = 0;
  g.combo = 0;
  g.comboMult = 1;
  g.comboTimer = 0;
  g.speed = effectiveSpeed(g);
}

function newGame(seed) {
  var s = (seed === undefined || seed === null) ? 1 : seed;
  var layout = buildBricks(1);
  var paddleX = FIELD_W / 2;
  var spd = roundSpeed(1);
  var balls = [{
    x: paddleX,
    y: BALL_HELD_Y,
    vx: 0,
    vy: 0,
    paddleCooldown: 0,
    caught: false,
    catchOffset: 0,
    catchTimer: 0
  }];
  return {
    seed: s,
    rngState: (Math.floor(Math.abs(s) * 997) + 1) | 0,
    pityCount: 0,
    mode: "ready",
    paused: false,
    hasLaunched: false,
    score: 0,
    lives: 3,
    nextExtraLifeScore: EXTRA_LIFE_STEP,
    round: 1,
    roundName: layout.name,
    bricks: layout.bricks,
    paddleX: paddleX,
    pendingSweepFromX: null,
    paddleW: PADDLE_W,
    paddleVx: 0,
    keyHoldTime: 0,
    targetX: null,
    paddleCooldown: 0,
    paddleHits: 0,
    aimAngle: 0.25,
    aimDir: 1,
    stallTime: 0,
    combo: 0,
    comboMult: 1,
    comboTimer: 0,
    timers: emptyTimers(),
    shieldActive: false,
    capsules: [],
    bolts: [],
    laserCooldown: 0,
    balls: balls,
    events: [],
    ballX: paddleX,
    ballY: BALL_HELD_Y,
    vx: 0,
    vy: 0,
    speed: spd
  };
}

function isHeld(g) {
  return !!(g && g.mode === "ready");
}

function isPaused(g) {
  return !!(g && g.paused);
}

function pause(g) {
  if (!g || g.paused || g.mode === "over") return false;
  if (g.mode === "ready" && !g.hasLaunched) return false;
  g.paused = true;
  return true;
}

function resume(g) {
  if (!g || !g.paused) return false;
  g.paused = false;
  return true;
}

function setPaddleTarget(g, x) {
  if (!g || g.paused || !isFinite(x)) return;
  var halfW = (g.paddleW || PADDLE_W) / 2;
  var clamped = clamp(x, halfW, FIELD_W - halfW);
  if (g.mode === "play" && (g.pendingSweepFromX === null || g.pendingSweepFromX === undefined)) {
    g.pendingSweepFromX = g.paddleX;
  }
  g.targetX = clamped;
  g.paddleX = clamped;
  if (g.mode === "ready") {
    g.ballX = g.paddleX;
    g.ballY = BALL_HELD_Y;
    syncTopToBalls(g);
  } else if (g.mode === "play" && g.balls) {
    var maxOff = Math.max(0, halfW - 2);
    var movedCaught = false;
    for (var i = 0; i < g.balls.length; i++) {
      var cb = g.balls[i];
      if (cb.caught) {
        cb.catchOffset = clamp(cb.catchOffset || 0, -maxOff, maxOff);
        cb.x = clamp(g.paddleX + cb.catchOffset, BALL_R, FIELD_W - BALL_R);
        cb.y = BALL_HELD_Y;
        movedCaught = true;
      }
    }
    if (movedCaught) syncBallsToTop(g);
  }
}

function releaseCaughtBalls(g) {
  if (!g || !g.balls) return false;
  var caughtIndices = [];
  for (var c = 0; c < g.balls.length; c++) {
    if (g.balls[c].caught) caughtIndices.push(c);
  }
  if (caughtIndices.length === 0) return false;
  var baseAng = isFinite(g.aimAngle) ? clamp(g.aimAngle, -0.7, 0.7) : 0.25;
  for (var k = 0; k < caughtIndices.length; k++) {
    var b = g.balls[caughtIndices[k]];
    var spread = caughtIndices.length > 1 ? (k - (caughtIndices.length - 1) / 2) * 0.22 : 0;
    var ang = clamp(baseAng + spread, -0.7, 0.7);
    b.caught = false;
    b.catchTimer = 0;
    b.vx = g.speed * Math.sin(ang);
    b.vy = -g.speed * Math.cos(ang);
    b.paddleCooldown = PADDLE_COOLDOWN;
    enforceBallVelocity(g, b);
  }
  syncBallsToTop(g);
  return true;
}

function fireLaser(g) {
  if (!g || g.paused || g.mode !== "play") return false;
  if (!g.timers || g.timers.laser <= 0) return false;
  if (g.laserCooldown > 0 || g.bolts.length + 2 > MAX_BOLTS) return false;
  var halfW = (g.paddleW || PADDLE_W) / 2;
  var lx = clamp(g.paddleX - halfW + 6, 4, FIELD_W - 4);
  var rx = clamp(g.paddleX + halfW - 6, 4, FIELD_W - 4);
  g.bolts.push({ x: lx, y: PADDLE_Y - 4, vy: -LASER_SPEED });
  g.bolts.push({ x: rx, y: PADDLE_Y - 4, vy: -LASER_SPEED });
  g.laserCooldown = LASER_COOLDOWN;
  if (!g.events) g.events = [];
  g.events.push({ type: "laser_fire", x: g.paddleX, y: PADDLE_Y, tier: 0, combo: g.combo });
  return true;
}

function launch(g) {
  if (!g || g.paused) return false;
  if (g.mode === "play") {
    var didRelease = releaseCaughtBalls(g);
    var didFire = fireLaser(g);
    return didRelease || didFire;
  }
  if (g.mode !== "ready") return false;
  g.speed = effectiveSpeed(g);
  var ang = isFinite(g.aimAngle) ? clamp(g.aimAngle, -0.7, 0.7) : 0.25;
  g.vx = g.speed * Math.sin(ang);
  g.vy = -g.speed * Math.cos(ang);
  enforceVelocity(g);
  g.paddleCooldown = 0;
  g.ballX = g.paddleX;
  g.ballY = BALL_HELD_Y;
  g.stallTime = 0;
  g.mode = "play";
  g.hasLaunched = true;
  syncTopToBalls(g);
  if (!g.events) g.events = [];
  g.events.push({ type: "launch", x: g.ballX, y: g.ballY, tier: 0, combo: 0 });
  return true;
}

function checkExtraLife(g) {
  while (g.score >= g.nextExtraLifeScore) {
    if (g.lives < MAX_LIVES) {
      g.lives += 1;
    }
    g.nextExtraLifeScore += EXTRA_LIFE_STEP;
  }
}

function bumpCombo(g) {
  g.combo = (g.combo || 0) + 1;
  g.comboTimer = COMBO_WINDOW;
  if (g.combo >= 10) g.comboMult = 4;
  else if (g.combo >= 6) g.comboMult = 3;
  else if (g.combo >= 3) g.comboMult = 2;
  else g.comboMult = 1;
  return clamp(g.combo, 1, 8);
}

function resetCombo(g) {
  g.combo = 0;
  g.comboMult = 1;
  g.comboTimer = 0;
}

function pickCapsuleKind(g) {
  var r = nextRand(g) * 100;
  if (r < 20) return "W";
  if (r < 42) return "M";
  if (r < 62) return "L";
  if (r < 77) return "F";
  if (r < 87) return "C";
  if (r < 96) return "S";
  return "+";
}

function maybeDropCapsule(g, bx, by) {
  if (!g.capsules || g.capsules.length >= MAX_CAPSULES) return;
  g.pityCount = (g.pityCount || 0) + 1;
  var chance = DROP_CHANCE;
  if ((g.comboMult || 1) >= 4) chance += 0.12;
  else if ((g.comboMult || 1) >= 3) chance += 0.08;
  if (g.pityCount >= PITY_LIMIT || nextRand(g) < chance) {
    g.pityCount = 0;
    var kind = pickCapsuleKind(g);
    g.capsules.push({ x: bx, y: by, vy: CAPSULE_SPEED, kind: kind });
    g.events.push({ type: "powerup_drop", x: bx, y: by, tier: 0, combo: g.combo, kind: kind });
  }
}

function makeSplitBall(g, src, ang) {
  var nb = {
    x: src.x,
    y: src.y,
    vx: g.speed * Math.sin(ang),
    vy: -g.speed * Math.cos(ang),
    paddleCooldown: src.paddleCooldown,
    caught: false,
    catchOffset: 0,
    catchTimer: 0
  };
  enforceBallVelocity(g, nb);
  return nb;
}

function applyPowerup(g, kind) {
  g.events.push({ type: "powerup_catch", x: g.paddleX, y: PADDLE_Y, tier: 0, combo: g.combo, kind: kind });
  if (kind === "W") {
    g.timers.wide = 14;
    g.paddleW = PADDLE_W * 1.45;
    g.paddleX = clamp(g.paddleX, g.paddleW / 2, FIELD_W - g.paddleW / 2);
  } else if (kind === "M") {
    var cur = g.balls.slice();
    for (var i = 0; i < cur.length; i++) {
      var src0 = cur[i];
      if (src0.caught) {
        src0.caught = false;
        src0.catchTimer = 0;
        src0.vx = 0;
        src0.vy = -g.speed;
        enforceBallVelocity(g, src0);
      }
    }
    if (g.balls.length < 3) {
      // First catch: split up to 3 balls with the classic +/-0.38 rad fan.
      for (var j = 0; j < cur.length && g.balls.length < 3; j++) {
        var srcA = cur[j];
        var baseA = Math.atan2(srcA.vx, -srcA.vy);
        var offsets = [-0.38, 0.38];
        for (var k = 0; k < offsets.length && g.balls.length < 3; k++) {
          g.balls.push(makeSplitBall(g, srcA, baseA + offsets[k]));
        }
      }
    } else if (g.balls.length < MAX_BALLS) {
      // Later catches: add up to 3 balls, each aimed into the widest heading gap
      // between existing balls travelling the same vertical way, so paths never overlap.
      var want = Math.min(MAX_BALLS, g.balls.length + 3);
      var guard = 0;
      while (g.balls.length < want && guard < 12) {
        guard++;
        var srcB = cur[guard % cur.length];
        var up = srcB.vy < 0;
        var heads = [];
        for (var e = 0; e < g.balls.length; e++) {
          if ((g.balls[e].vy < 0) === up) heads.push(Math.atan2(g.balls[e].vx, Math.abs(g.balls[e].vy)));
        }
        heads.sort(function (a, b) { return a - b; });
        var maxTilt = (Math.PI / 2) - (MIN_VY_DEG * Math.PI) / 180;
        var bestAng = Math.atan2(srcB.vx, -srcB.vy);
        var bestGap = -1;
        var steps = 48;
        for (var q = 0; q <= steps; q++) {
          var cand = -maxTilt + (2 * maxTilt * q) / steps;
          var gap = Infinity;
          for (var h = 0; h < heads.length; h++) gap = Math.min(gap, Math.abs(cand - heads[h]));
          // Prefer headings near the source ball when gaps tie
          if (gap > bestGap + 1e-6) {
            bestGap = gap;
            bestAng = cand;
          }
        }
        var nb = makeSplitBall(g, srcB, bestAng);
        if (!up) {
          nb.vy = -nb.vy;
        }
        g.balls.push(nb);
      }
    }
  } else if (kind === "L") {
    g.timers.laser = LASER_DURATION;
  } else if (kind === "C") {
    g.timers.catch = 12;
  } else if (kind === "S") {
    g.timers.slow = 10;
    g.speed = effectiveSpeed(g);
    for (var si = 0; si < g.balls.length; si++) {
      enforceBallVelocity(g, g.balls[si]);
    }
  } else if (kind === "F") {
    g.timers.shield = 18;
    g.shieldActive = true;
  } else if (kind === "+") {
    if (g.lives < MAX_LIVES) {
      g.lives += 1;
      g.events.push({ type: "extra_life", x: g.paddleX, y: PADDLE_Y, tier: g.lives, combo: g.combo, bonus: false });
    } else {
      g.score += 500;
      checkExtraLife(g);
      g.events.push({ type: "extra_life", x: g.paddleX, y: PADDLE_Y, tier: g.lives, combo: g.combo, bonus: true });
    }
  }
  syncBallsToTop(g);
}

function detonateFuse(g, startBrick, comboStep) {
  var queue = [startBrick];
  var visited = {};
  visited[startBrick.row + "," + startBrick.col] = true;

  while (queue.length > 0) {
    var cur = queue.shift();
    if (!cur.alive) continue;
    cur.alive = false;
    cur.hp = 0;
    g.score += cur.points * g.comboMult;
    g.events.push({
      type: "fuse_explode",
      x: cur.x + cur.w / 2,
      y: cur.y + cur.h / 2,
      tier: 4,
      combo: g.combo,
      comboStep: comboStep
    });

    for (var i = 0; i < g.bricks.length; i++) {
      var nb = g.bricks[i];
      if (!nb.alive || nb.type === 9 || nb.type === 5) continue;
      if (Math.abs(nb.row - cur.row) <= 1 && Math.abs(nb.col - cur.col) <= 1) {
        if (nb.type === 4) {
          var key = nb.row + "," + nb.col;
          if (!visited[key]) {
            visited[key] = true;
            queue.push(nb);
          }
        } else {
          nb.hp -= 1;
          if (nb.hp <= 0) {
            nb.alive = false;
            g.score += nb.points * g.comboMult;
            g.events.push({
              type: "brick_break",
              x: nb.x + nb.w / 2,
              y: nb.y + nb.h / 2,
              tier: nb.type,
              combo: g.combo,
              comboStep: comboStep,
              fromFuse: true
            });
            maybeDropCapsule(g, nb.x + nb.w / 2, nb.y + nb.h / 2);
          } else {
            g.score += 10 * g.comboMult;
            g.events.push({
              type: "brick_hit",
              x: nb.x + nb.w / 2,
              y: nb.y + nb.h / 2,
              tier: nb.type,
              combo: g.combo,
              comboStep: comboStep,
              fromFuse: true
            });
          }
        }
      }
    }
  }
  checkExtraLife(g);
}

function damageBrick(g, hitB) {
  var comboStep = bumpCombo(g);
  g.stallTime = 0;
  if (hitB.type === 4) {
    detonateFuse(g, hitB, comboStep);
  } else {
    hitB.hp -= 1;
    if (hitB.hp <= 0) {
      hitB.alive = false;
      g.score += hitB.points * g.comboMult;
      g.events.push({
        type: "brick_break",
        x: hitB.x + hitB.w / 2,
        y: hitB.y + hitB.h / 2,
        tier: hitB.type,
        combo: g.combo,
        comboStep: comboStep
      });
      maybeDropCapsule(g, hitB.x + hitB.w / 2, hitB.y + hitB.h / 2);
    } else {
      g.score += 10 * g.comboMult;
      g.events.push({
        type: "brick_hit",
        x: hitB.x + hitB.w / 2,
        y: hitB.y + hitB.h / 2,
        tier: hitB.type,
        combo: g.combo,
        comboStep: comboStep
      });
    }
    checkExtraLife(g);
  }
}

function relCapsuleDistSq(rx0, ry0, rx1, ry1, halfSeg, pCy) {
  var candidates = [0, 0.25, 0.5, 0.75, 1];
  var dy = ry1 - ry0;
  if (Math.abs(dy) > 1e-9) {
    var tc = (pCy - ry0) / dy;
    if (tc > 0 && tc < 1) candidates.push(tc);
  }
  var dx = rx1 - rx0;
  if (Math.abs(dx) > 1e-9) {
    var tL = (-halfSeg - rx0) / dx;
    var tR = (halfSeg - rx0) / dx;
    if (tL > 0 && tL < 1) candidates.push(tL);
    if (tR > 0 && tR < 1) candidates.push(tR);
  }
  var best = Infinity;
  for (var i = 0; i < candidates.length; i++) {
    var t = candidates[i];
    var px = rx0 + dx * t;
    var py = ry0 + dy * t;
    var cx = clamp(px, -halfSeg, halfSeg);
    var ddx = px - cx;
    var ddy = py - pCy;
    var d2 = ddx * ddx + ddy * ddy;
    if (d2 < best) best = d2;
  }
  return best;
}

function substep(g, subDt, input, events) {
  var pw = g.paddleW || PADDLE_W;
  var minX = pw / 2;
  var maxX = FIELD_W - pw / 2;
  var prevPaddleX = g.paddleX;

  if (g.laserCooldown > 0) {
    g.laserCooldown = Math.max(0, g.laserCooldown - subDt);
  }

  // Update power-up & combo timers during play
  if (g.mode === "play") {
    if (g.timers.wide > 0) {
      g.timers.wide = Math.max(0, g.timers.wide - subDt);
      if (g.timers.wide === 0) {
        g.paddleW = PADDLE_W;
        pw = PADDLE_W;
        minX = pw / 2;
        maxX = FIELD_W - pw / 2;
        var shrunkOff = Math.max(0, pw / 2 - 2);
        for (var cwi = 0; cwi < g.balls.length; cwi++) {
          if (g.balls[cwi].caught) {
            g.balls[cwi].catchOffset = clamp(g.balls[cwi].catchOffset, -shrunkOff, shrunkOff);
          }
        }
      }
    }
    if (g.timers.laser > 0) g.timers.laser = Math.max(0, g.timers.laser - subDt);
    if (g.timers.catch > 0) g.timers.catch = Math.max(0, g.timers.catch - subDt);
    if (g.timers.slow > 0) {
      g.timers.slow = Math.max(0, g.timers.slow - subDt);
      if (g.timers.slow === 0) {
        g.speed = effectiveSpeed(g);
        for (var si = 0; si < g.balls.length; si++) enforceBallVelocity(g, g.balls[si]);
      }
    }
    if (g.timers.shield > 0) {
      g.timers.shield = Math.max(0, g.timers.shield - subDt);
      if (g.timers.shield === 0) g.shieldActive = false;
    }
    if (g.combo > 0) {
      g.comboTimer -= subDt;
      if (g.comboTimer <= 0) resetCombo(g);
    }
  }

  if (input && input.targetX !== null && input.targetX !== undefined && isFinite(input.targetX)) {
    g.paddleX = clamp(input.targetX, minX, maxX);
    g.targetX = g.paddleX;
    g.keyHoldTime = 0;
  } else if (g.targetX !== null && g.targetX !== undefined && isFinite(g.targetX)) {
    g.paddleX = clamp(g.targetX, minX, maxX);
  }

  if (input) {
    var move = (input.right ? 1 : 0) - (input.left ? 1 : 0);
    if (move !== 0) {
      g.targetX = null;
      g.keyHoldTime = (g.keyHoldTime || 0) + subDt;
      var ramp = 0.55 + 0.45 * clamp(g.keyHoldTime / 0.08, 0, 1);
      g.paddleX = clamp(g.paddleX + move * KEY_PADDLE_SPEED * ramp * subDt, minX, maxX);
    } else {
      g.keyHoldTime = 0;
    }
  }

  if (subDt > 1e-9) {
    var instVx = (g.paddleX - prevPaddleX) / subDt;
    if (Math.abs(instVx) > 1) {
      g.paddleVx = clamp(instVx, -PADDLE_SPEED * 1.5, PADDLE_SPEED * 1.5);
    } else {
      g.paddleVx = (g.paddleVx || 0) * Math.max(0, 1 - 18 * subDt);
    }
  }

  if (g.mode === "ready") {
    var bHeld = g.balls[0];
    bHeld.x = g.paddleX;
    bHeld.y = BALL_HELD_Y;
    g.aimAngle += (g.aimDir || 1) * 0.9 * subDt;
    if (g.aimAngle >= 0.52) {
      g.aimAngle = 0.52;
      g.aimDir = -1;
    } else if (g.aimAngle <= -0.52) {
      g.aimAngle = -0.52;
      g.aimDir = 1;
    }
    syncBallsToTop(g);
    return;
  }

  if (g.mode !== "play") return;

  g.stallTime = (g.stallTime || 0) + subDt;
  var nextSpd = effectiveSpeed(g);
  if (Math.abs(nextSpd - g.speed) > 1e-6) {
    g.speed = nextSpd;
    for (var sbi = 0; sbi < g.balls.length; sbi++) {
      enforceBallVelocity(g, g.balls[sbi]);
    }
  }

  // Move Slider bricks along their clear tracks
  for (var sli = 0; sli < g.bricks.length; sli++) {
    var sb = g.bricks[sli];
    if (sb.alive && sb.type === 6 && sb.maxX > sb.minX) {
      sb.x += sb.vx * subDt;
      if (sb.x <= sb.minX) {
        sb.x = sb.minX;
        sb.vx = Math.abs(sb.vx);
      } else if (sb.x >= sb.maxX) {
        sb.x = sb.maxX;
        sb.vx = -Math.abs(sb.vx);
      }
    }
  }

  // Update falling capsules
  for (var ci = g.capsules.length - 1; ci >= 0; ci--) {
    var cap = g.capsules[ci];
    cap.y += cap.vy * subDt;
    var pLeft = g.paddleX - pw / 2;
    var pRight = g.paddleX + pw / 2;
    if (
      cap.x + CAPSULE_W / 2 >= pLeft &&
      cap.x - CAPSULE_W / 2 <= pRight &&
      cap.y + CAPSULE_H / 2 >= PADDLE_Y &&
      cap.y - CAPSULE_H / 2 <= PADDLE_Y + PADDLE_H
    ) {
      applyPowerup(g, cap.kind);
      g.capsules.splice(ci, 1);
    } else if (cap.y - CAPSULE_H / 2 > FIELD_H) {
      g.capsules.splice(ci, 1);
    }
  }

  // Update laser bolts
  for (var li = g.bolts.length - 1; li >= 0; li--) {
    var bolt = g.bolts[li];
    bolt.y += bolt.vy * subDt;
    if (bolt.y + BOLT_H < 0) {
      g.bolts.splice(li, 1);
      continue;
    }
    var boltHit = false;
    for (var bi2 = 0; bi2 < g.bricks.length; bi2++) {
      var br2 = g.bricks[bi2];
      if (!br2.alive) continue;
      if (
        bolt.x + BOLT_W / 2 >= br2.x &&
        bolt.x - BOLT_W / 2 <= br2.x + br2.w &&
        bolt.y <= br2.y + br2.h &&
        bolt.y + BOLT_H >= br2.y
      ) {
        if (br2.type !== 9 && br2.type !== 5) {
          damageBrick(g, br2);
          events.brickHit = true;
        } else if (br2.type === 9) {
          g.events.push({ type: "brick_hit", x: bolt.x, y: br2.y + br2.h, tier: 9, combo: g.combo, comboStep: 1 });
        } else if (br2.type === 5) {
          g.events.push({ type: "prism_hit", x: bolt.x, y: br2.y + br2.h, tier: 5, combo: g.combo });
        }
        boltHit = true;
        break;
      }
    }
    if (boltHit) g.bolts.splice(li, 1);
  }

  // Step all active balls (use current g.paddleW in case a Wide capsule was just caught)
  var curPw = g.paddleW || PADDLE_W;
  var capR = PADDLE_H / 2;
  var halfSeg = curPw / 2 - capR;
  var pCy = PADDLE_Y + capR;
  var hitR = BALL_R + capR;

  var anyCaught = false;
  for (var aci = 0; aci < g.balls.length; aci++) {
    if (g.balls[aci].caught) { anyCaught = true; break; }
  }
  if (anyCaught) {
    g.aimAngle += (g.aimDir || 1) * 0.9 * subDt;
    if (g.aimAngle >= 0.52) { g.aimAngle = 0.52; g.aimDir = -1; }
    else if (g.aimAngle <= -0.52) { g.aimAngle = -0.52; g.aimDir = 1; }
  }
  var maxCatchOff = Math.max(0, curPw / 2 - 2);

  for (var bi = g.balls.length - 1; bi >= 0; bi--) {
    var b0 = g.balls[bi];
    if (b0.paddleCooldown > 0) {
      b0.paddleCooldown = Math.max(0, b0.paddleCooldown - subDt);
    }

    if (b0.caught) {
      b0.catchOffset = clamp(b0.catchOffset, -maxCatchOff, maxCatchOff);
      b0.x = clamp(g.paddleX + b0.catchOffset, BALL_R, FIELD_W - BALL_R);
      b0.y = BALL_HELD_Y;
      b0.catchTimer -= subDt;
      if (b0.catchTimer <= 0) {
        b0.caught = false;
        b0.vx = g.speed * Math.sin(g.aimAngle);
        b0.vy = -g.speed * Math.cos(g.aimAngle);
        b0.paddleCooldown = PADDLE_COOLDOWN;
        enforceBallVelocity(g, b0);
      }
      continue;
    }

    var prevX = b0.x;
    var prevY = b0.y;
    b0.x += b0.vx * subDt;
    b0.y += b0.vy * subDt;

    // Walls
    if (b0.x - BALL_R <= 0) {
      b0.x = BALL_R;
      b0.vx = Math.abs(b0.vx);
      enforceBallVelocity(g, b0);
      applyStallNudge(g, b0);
      applyTailAssist(g, b0);
      events.wallHit = true;
      events.wallContacts += 1;
      g.events.push({ type: "wall_hit", x: b0.x, y: b0.y, tier: 0, combo: g.combo });
    } else if (b0.x + BALL_R >= FIELD_W) {
      b0.x = FIELD_W - BALL_R;
      b0.vx = -Math.abs(b0.vx);
      enforceBallVelocity(g, b0);
      applyStallNudge(g, b0);
      applyTailAssist(g, b0);
      events.wallHit = true;
      events.wallContacts += 1;
      g.events.push({ type: "wall_hit", x: b0.x, y: b0.y, tier: 0, combo: g.combo });
    }

    if (b0.y - BALL_R <= 0) {
      b0.y = BALL_R;
      b0.vy = Math.abs(b0.vy);
      enforceBallVelocity(g, b0);
      applyStallNudge(g, b0);
      applyTailAssist(g, b0);
      events.wallHit = true;
      events.wallContacts += 1;
      g.events.push({ type: "wall_hit", x: b0.x, y: b0.y, tier: 0, combo: g.combo });
    }

    // Floor Shield bounce
    if (g.shieldActive && b0.vy > 0 && b0.y + BALL_R >= SHIELD_Y) {
      b0.y = SHIELD_Y - BALL_R - 0.01;
      b0.vy = -Math.abs(b0.vy);
      enforceBallVelocity(g, b0);
      g.shieldActive = false;
      g.timers.shield = 0;
      g.events.push({ type: "shield_bounce", x: b0.x, y: SHIELD_Y, tier: 0, combo: g.combo });
    }

    // Paddle = swept full-capsule collision
    if (b0.paddleCooldown <= 0 && b0.vy > 0 && prevY <= pCy + hitR) {
      var distSq = Math.min(
        relCapsuleDistSq(prevX - prevPaddleX, prevY, b0.x - g.paddleX, b0.y, halfSeg, pCy),
        relCapsuleDistSq(prevX - g.paddleX, prevY, b0.x - g.paddleX, b0.y, halfSeg, pCy)
      );
      if (distSq < hitR * hitR) {
        b0.x = clamp(b0.x, BALL_R, FIELD_W - BALL_R);
        b0.y = Math.max(BALL_R, Math.min(b0.y, pCy - hitR - 0.01));
        resetCombo(g);

        if (g.timers.catch > 0) {
          b0.caught = true;
          b0.catchOffset = b0.x - g.paddleX;
          b0.catchTimer = 3.0;
          b0.vx = 0;
          b0.vy = 0;
          b0.paddleCooldown = PADDLE_COOLDOWN;
        } else {
          var hit = clamp((b0.x - g.paddleX) / (curPw / 2), -1, 1);
          var absHit = Math.abs(hit);
          var sweetSpot = absHit >= 0.35 && absHit <= 0.55;
          var maxFromVertRad = ((90 - MIN_VY_DEG) * Math.PI) / 180;
          var angle;
          if (sweetSpot) {
            var sweetDeg = 38 + ((absHit - 0.35) / 0.20) * 14;
            angle = (hit < 0 ? -1 : 1) * ((sweetDeg * Math.PI) / 180);
          } else {
            angle = hit * maxFromVertRad;
          }
          var englishRad = clamp((g.paddleVx || 0) / PADDLE_SPEED, -1, 1) * ((MAX_ENGLISH_DEG * Math.PI) / 180);
          angle += englishRad;

          b0.vx = g.speed * Math.sin(angle);
          b0.vy = -Math.abs(g.speed * Math.cos(angle));
          enforceBallVelocity(g, b0);
          applyStallNudge(g, b0);
          applyTailAssist(g, b0);
          b0.paddleCooldown = PADDLE_COOLDOWN;
        }
        events.paddleHit = true;
        events.paddleContacts += 1;
        g.events.push({ type: "paddle_hit", x: b0.x, y: b0.y, tier: 0, combo: g.combo, sweetSpot: !!sweetSpot });
      }
    }

    // Brick collisions: circle vs AABB closest point, max one brick response per substep
    var bestIdx = -1;
    var bestDistSq = BALL_R * BALL_R;
    var bestCx = 0;
    var bestCy = 0;
    for (var i = 0; i < g.bricks.length; i++) {
      var b = g.bricks[i];
      if (!b.alive) continue;
      var bx = clamp(b0.x, b.x, b.x + b.w);
      var by = clamp(b0.y, b.y, b.y + b.h);
      var bdx = b0.x - bx;
      var bdy = b0.y - by;
      var bDistSq = bdx * bdx + bdy * bdy;
      if (bDistSq < bestDistSq) {
        bestDistSq = bDistSq;
        bestIdx = i;
        bestCx = bx;
        bestCy = by;
      }
    }

    if (bestIdx >= 0) {
      var hitB = g.bricks[bestIdx];
      var hdx = b0.x - bestCx;
      var hdy = b0.y - bestCy;
      var bnx = 0;
      var bny = 0;
      if (bestDistSq > 1e-12) {
        var bDist = Math.sqrt(bestDistSq);
        bnx = hdx / bDist;
        bny = hdy / bDist;
      } else {
        var penLeft = b0.x - hitB.x;
        var penRight = hitB.x + hitB.w - b0.x;
        var penTop = b0.y - hitB.y;
        var penBot = hitB.y + hitB.h - b0.y;
        var minPen = Math.min(penLeft, penRight, penTop, penBot);
        if (minPen === penLeft) bnx = -1;
        else if (minPen === penRight) bnx = 1;
        else if (minPen === penTop) bny = -1;
        else bny = 1;
      }

      b0.x = clamp(bestCx + bnx * (BALL_R + 0.01), BALL_R, FIELD_W - BALL_R);
      b0.y = Math.max(BALL_R, bestCy + bny * (BALL_R + 0.01));

      var worldDot = b0.vx * bnx + b0.vy * bny;
      var relDot = (b0.vx - (hitB.vx || 0)) * bnx + b0.vy * bny;
      var vDotN = worldDot < 0 ? worldDot : relDot;
      if (vDotN < 0) {
        b0.vx = b0.vx - 2 * vDotN * bnx;
        b0.vy = b0.vy - 2 * vDotN * bny;
        enforceBallVelocity(g, b0);

        if (hitB.type === 5) {
          g.score += 25 * g.comboMult;
          checkExtraLife(g);
          g.events.push({ type: "prism_hit", x: hitB.x + hitB.w / 2, y: hitB.y + hitB.h / 2, tier: 5, combo: g.combo });
        } else if (hitB.type === 9) {
          g.events.push({ type: "brick_hit", x: hitB.x + hitB.w / 2, y: hitB.y + hitB.h / 2, tier: 9, combo: g.combo, comboStep: 1 });
        } else {
          damageBrick(g, hitB);
        }
        events.brickHit = true;
        events.brickContacts += 1;
        events.lastBrick = { idx: bestIdx, nx: bnx, ny: bny };
      }

      // Separation-only pass
      for (var pass = 0; pass < 3; pass++) {
        var movedSep = false;
        for (var j = 0; j < g.bricks.length; j++) {
          var ob = g.bricks[j];
          if (!ob.alive) continue;
          var ocx = clamp(b0.x, ob.x, ob.x + ob.w);
          var ocy = clamp(b0.y, ob.y, ob.y + ob.h);
          var odx = b0.x - ocx;
          var ody = b0.y - ocy;
          var od2 = odx * odx + ody * ody;
          if (od2 < (BALL_R - 0.02) * (BALL_R - 0.02)) {
            if (pass === 0 && od2 > 1e-12) {
              var od = Math.sqrt(od2);
              b0.x = clamp(ocx + (odx / od) * (BALL_R + 0.01), BALL_R, FIELD_W - BALL_R);
              b0.y = Math.max(BALL_R, ocy + (ody / od) * (BALL_R + 0.01));
            } else {
              var pTop = b0.y - ob.y;
              var pBot = ob.y + ob.h - b0.y;
              b0.y = pTop < pBot ? Math.max(BALL_R, ob.y - BALL_R - 0.01) : ob.y + ob.h + BALL_R + 0.01;
            }
            movedSep = true;
          }
        }
        if (!movedSep) break;
      }
    }

    if (b0.x < BALL_R) b0.x = BALL_R;
    else if (b0.x > FIELD_W - BALL_R) b0.x = FIELD_W - BALL_R;
    if (b0.y < BALL_R) b0.y = BALL_R;

    // Bottom miss check
    if (b0.y - BALL_R > FIELD_H) {
      if (g.balls.length > 1) {
        g.balls.splice(bi, 1);
      } else {
        g.lives -= 1;
        g.stallTime = 0;
        clearPowerupsForReset(g);
        events.lifeLost = true;
        g.events.push({ type: "life_lost", x: b0.x, y: FIELD_H, tier: 0, combo: 0 });
        if (g.lives <= 0) {
          g.lives = 0;
          g.mode = "over";
          b0.vx = 0;
          b0.vy = 0;
          syncBallsToTop(g);
          events.gameOver = true;
          g.events.push({ type: "game_over", x: b0.x, y: FIELD_H, tier: g.round, combo: 0 });
        } else {
          g.mode = "ready";
          b0.vx = 0;
          b0.vy = 0;
          b0.paddleCooldown = 0;
          b0.caught = false;
          b0.x = g.paddleX;
          b0.y = BALL_HELD_Y;
          syncBallsToTop(g);
        }
        return;
      }
    }
  }

  syncBallsToTop(g);
  var endSpd = effectiveSpeed(g);
  g.speed = endSpd;
  for (var ebi = 0; ebi < g.balls.length; ebi++) {
    var eb = g.balls[ebi];
    if (!eb.caught && Math.abs(Math.sqrt(eb.vx * eb.vx + eb.vy * eb.vy) - endSpd) > 0.05) {
      enforceBallVelocity(g, eb);
    }
  }
  syncBallsToTop(g);

  // Round clear (Steel & Prism excluded)
  if (remainingBreakableCount(g.bricks) === 0) {
    g.round += 1;
    var nextLayout = buildBricks(g.round);
    g.roundName = nextLayout.name;
    g.bricks = nextLayout.bricks;
    g.stallTime = 0;
    clearPowerupsForReset(g);
    g.mode = "ready";
    g.balls = [{
      x: g.paddleX,
      y: BALL_HELD_Y,
      vx: 0,
      vy: 0,
      paddleCooldown: 0,
      caught: false,
      catchOffset: 0,
      catchTimer: 0
    }];
    syncBallsToTop(g);
    events.roundCleared = true;
    g.events.push({ type: "round_clear", x: g.paddleX, y: BALL_HELD_Y, tier: g.round, combo: 0 });
  }
}

function step(g, dt, input) {
  var events = {
    paddleHit: false,
    brickHit: false,
    wallHit: false,
    lifeLost: false,
    roundCleared: false,
    gameOver: false,
    paddleContacts: 0,
    brickContacts: 0,
    wallContacts: 0,
    lastBrick: null
  };
  if (!g || g.paused) return events;

  g.events = [];
  syncTopToBalls(g);

  if (input && input.fire) {
    if (g.mode === "play") {
      releaseCaughtBalls(g);
      fireLaser(g);
    }
  }

  if (!isFinite(dt) || dt < 0) {
    dt = 0;
  } else if (dt > MAX_DT) {
    dt = MAX_DT;
  }

  if (dt === 0) {
    g.pendingSweepFromX = null;
    substep(g, 0, input, events);
    return events;
  }

  var spd = Math.max(g.speed || BASE_SPEED, BASE_SPEED);
  var maxStepTravel = BALL_R * 0.5;
  var nSteps = Math.max(
    1,
    Math.min(200, Math.max(Math.ceil((spd * dt) / maxStepTravel), Math.ceil(dt / SUB_DT)))
  );
  var subDt = dt / nSteps;

  var hasMouseTarget = !!(input && input.targetX !== null && input.targetX !== undefined && isFinite(input.targetX));
  var doSweep = hasMouseTarget && g.mode === "play" && g.pendingSweepFromX !== null && g.pendingSweepFromX !== undefined && isFinite(g.pendingSweepFromX);
  var startPx = doSweep ? g.pendingSweepFromX : g.paddleX;
  var endPx = hasMouseTarget ? input.targetX : g.paddleX;
  g.pendingSweepFromX = null;
  if (doSweep) {
    var pw0 = g.paddleW || PADDLE_W;
    startPx = clamp(startPx, pw0 / 2, FIELD_W - pw0 / 2);
    endPx = clamp(endPx, pw0 / 2, FIELD_W - pw0 / 2);
    g.paddleX = startPx;
  }

  var subInput = input;
  for (var s = 0; s < nSteps; s++) {
    if (doSweep) {
      var interpX = startPx + ((endPx - startPx) * (s + 1)) / nSteps;
      subInput = { left: input.left, right: input.right, targetX: interpX, fire: false };
    }
    substep(g, subDt, subInput, events);
    if (events.lifeLost || events.roundCleared || events.gameOver) {
      break;
    }
  }
  return events;
}

function cleanInitials(str) {
  var s = String(str === undefined || str === null ? "" : str)
    .toUpperCase()
    .replace(/[^A-Z0-9]/g, "")
    .slice(0, 3);
  return s.length > 0 ? s : "AAA";
}

function qualifies(scores, s) {
  if (!isFinite(s) || s <= 0) return false;
  var list = Array.isArray(scores) ? scores : [];
  if (list.length < 10) return true;
  return s > list[list.length - 1].score;
}

function insertScore(scores, initials, score, round) {
  var list = cleanScores(scores);
  var entry = {
    initials: cleanInitials(initials),
    score: Math.max(0, Math.floor(isFinite(score) ? score : 0)),
    round: Math.max(1, Math.floor(isFinite(round) ? round : 1))
  };
  list.push(entry);
  list.sort(function(a, b) {
    if (b.score !== a.score) return b.score - a.score;
    return b.round - a.round;
  });
  return list.slice(0, 10);
}

function cleanScores(raw) {
  var arr = Array.isArray(raw) ? raw : (raw && Array.isArray(raw.scores) ? raw.scores : []);
  var out = [];
  for (var i = 0; i < arr.length; i++) {
    var item = arr[i];
    if (!item || typeof item !== "object") continue;
    var sc = Number(item.score);
    var rd = Number(item.round);
    if (!isFinite(sc) || sc < 0) continue;
    if (!isFinite(rd) || rd < 1) rd = 1;
    out.push({
      initials: cleanInitials(item.initials),
      score: Math.floor(sc),
      round: Math.floor(rd)
    });
  }
  out.sort(function(a, b) {
    if (b.score !== a.score) return b.score - a.score;
    return b.round - a.round;
  });
  return out.slice(0, 10);
}

function serializeState(g) {
  if (!g || typeof g !== "object") return null;
  var ballsOut = [];
  if (Array.isArray(g.balls)) {
    for (var i = 0; i < g.balls.length; i++) {
      var b = g.balls[i];
      ballsOut.push({
        x: b.x, y: b.y, vx: b.vx, vy: b.vy,
        paddleCooldown: b.paddleCooldown || 0,
        caught: !!b.caught,
        catchOffset: b.catchOffset || 0,
        catchTimer: b.catchTimer || 0
      });
    }
  }
  var bricksOut = [];
  if (Array.isArray(g.bricks)) {
    for (var j = 0; j < g.bricks.length; j++) {
      var br = g.bricks[j];
      bricksOut.push({
        x: br.x, y: br.y, w: br.w, h: br.h,
        row: br.row, col: br.col, type: br.type,
        hp: br.hp, maxHp: br.maxHp, points: br.points,
        minX: br.minX, maxX: br.maxX, vx: br.vx, alive: !!br.alive
      });
    }
  }
  var capsOut = [];
  if (Array.isArray(g.capsules)) {
    for (var k = 0; k < g.capsules.length; k++) {
      var c = g.capsules[k];
      capsOut.push({ x: c.x, y: c.y, vy: c.vy, kind: c.kind });
    }
  }
  var boltsOut = [];
  if (Array.isArray(g.bolts)) {
    for (var l = 0; l < g.bolts.length; l++) {
      var bo = g.bolts[l];
      boltsOut.push({ x: bo.x, y: bo.y, vy: bo.vy });
    }
  }
  var t = g.timers || emptyTimers();
  return {
    version: 1,
    seed: g.seed,
    round: g.round,
    roundName: g.roundName,
    mode: g.mode,
    hasLaunched: !!g.hasLaunched,
    score: g.score,
    lives: g.lives,
    nextExtraLifeScore: g.nextExtraLifeScore,
    paddleX: g.paddleX,
    paddleW: g.paddleW || PADDLE_W,
    paddleVx: g.paddleVx || 0,
    aimAngle: g.aimAngle || 0.25,
    aimDir: g.aimDir || 1,
    stallTime: g.stallTime || 0,
    combo: g.combo || 0,
    comboMult: g.comboMult || 1,
    comboTimer: g.comboTimer || 0,
    pityCount: g.pityCount || 0,
    rngState: g.rngState | 0,
    timers: {
      wide: t.wide || 0,
      laser: t.laser || 0,
      catch: t.catch || 0,
      slow: t.slow || 0,
      shield: t.shield || 0
    },
    shieldActive: !!g.shieldActive,
    laserCooldown: g.laserCooldown || 0,
    balls: ballsOut,
    bricks: bricksOut,
    capsules: capsOut,
    bolts: boltsOut
  };
}

function deserializeState(data) {
  try {
    if (!data || typeof data !== "object" || data.version !== 1) return null;
    if (data.mode !== "ready" && data.mode !== "play") return null;
    if (!isFinite(data.score) || data.score < 0) return null;
    if (!isFinite(data.lives) || data.lives < 1 || data.lives > MAX_LIVES) return null;
    if (!isFinite(data.round) || data.round < 1) return null;
    if (!isFinite(data.paddleX) || !isFinite(data.paddleW) || data.paddleW <= 0) return null;
    if (!Array.isArray(data.balls) || data.balls.length === 0 || data.balls.length > MAX_BALLS) return null;
    if (!Array.isArray(data.bricks) || data.bricks.length === 0) return null;

    var ballsIn = [];
    for (var i = 0; i < data.balls.length; i++) {
      var b = data.balls[i];
      if (!b || !isFinite(b.x) || !isFinite(b.y) || !isFinite(b.vx) || !isFinite(b.vy)) return null;
      ballsIn.push({
        x: clamp(Number(b.x), BALL_R, FIELD_W - BALL_R),
        y: clamp(Number(b.y), BALL_R, FIELD_H),
        vx: Number(b.vx),
        vy: Number(b.vy),
        paddleCooldown: isFinite(b.paddleCooldown) ? Math.max(0, Number(b.paddleCooldown)) : 0,
        caught: !!b.caught,
        catchOffset: isFinite(b.catchOffset) ? Number(b.catchOffset) : 0,
        catchTimer: isFinite(b.catchTimer) ? Math.max(0, Number(b.catchTimer)) : 0
      });
    }

    var bricksIn = [];
    for (var j = 0; j < data.bricks.length; j++) {
      var br = data.bricks[j];
      if (!br || !isFinite(br.x) || !isFinite(br.y) || !isFinite(br.w) || !isFinite(br.h) || !isFinite(br.type) || !isFinite(br.hp)) return null;
      bricksIn.push({
        x: Number(br.x), y: Number(br.y), w: Number(br.w), h: Number(br.h),
        row: Number(br.row || 0), col: Number(br.col || 0), type: Number(br.type),
        hp: Number(br.hp), maxHp: Number(br.maxHp || br.hp), points: Number(br.points || 0),
        minX: isFinite(br.minX) ? Number(br.minX) : Number(br.x),
        maxX: isFinite(br.maxX) ? Number(br.maxX) : Number(br.x),
        vx: isFinite(br.vx) ? Number(br.vx) : 0,
        alive: !!br.alive
      });
    }

    var capsIn = [];
    if (Array.isArray(data.capsules)) {
      for (var k = 0; k < data.capsules.length; k++) {
        var c = data.capsules[k];
        if (!c || !isFinite(c.x) || !isFinite(c.y) || !isFinite(c.vy) || typeof c.kind !== "string") return null;
        capsIn.push({ x: Number(c.x), y: Number(c.y), vy: Number(c.vy), kind: c.kind });
      }
    }

    var boltsIn = [];
    if (Array.isArray(data.bolts)) {
      for (var l = 0; l < data.bolts.length; l++) {
        var bo = data.bolts[l];
        if (!bo || !isFinite(bo.x) || !isFinite(bo.y) || !isFinite(bo.vy)) return null;
        boltsIn.push({ x: Number(bo.x), y: Number(bo.y), vy: Number(bo.vy) });
      }
    }

    var dt = data.timers && typeof data.timers === "object" ? data.timers : {};
    var wideT = isFinite(dt.wide) ? Math.max(0, Number(dt.wide)) : 0;
    var shieldT = isFinite(dt.shield) ? Math.max(0, Number(dt.shield)) : 0;
    var pw = wideT > 0 ? clamp(Number(data.paddleW), PADDLE_W, PADDLE_W * 1.45) : PADDLE_W;
    var g = {
      seed: isFinite(data.seed) ? Number(data.seed) : 1,
      rngState: isFinite(data.rngState) ? (Number(data.rngState) | 0) : 1,
      pityCount: isFinite(data.pityCount) ? Math.max(0, Math.floor(Number(data.pityCount))) : 0,
      mode: data.mode,
      paused: false,
      hasLaunched: !!data.hasLaunched,
      score: Math.floor(Number(data.score)),
      lives: Math.floor(Number(data.lives)),
      nextExtraLifeScore: isFinite(data.nextExtraLifeScore) ? Number(data.nextExtraLifeScore) : EXTRA_LIFE_STEP,
      round: Math.floor(Number(data.round)),
      roundName: typeof data.roundName === "string" ? data.roundName : Rounds.getRound(Math.floor(Number(data.round)) - 1).name,
      bricks: bricksIn,
      paddleX: clamp(Number(data.paddleX), pw / 2, FIELD_W - pw / 2),
      pendingSweepFromX: null,
      paddleW: pw,
      paddleVx: isFinite(data.paddleVx) ? Number(data.paddleVx) : 0,
      keyHoldTime: 0,
      targetX: null,
      paddleCooldown: ballsIn[0].paddleCooldown,
      paddleHits: 0,
      aimAngle: isFinite(data.aimAngle) ? clamp(Number(data.aimAngle), -0.7, 0.7) : 0.25,
      aimDir: data.aimDir === -1 ? -1 : 1,
      stallTime: isFinite(data.stallTime) ? Math.max(0, Number(data.stallTime)) : 0,
      combo: isFinite(data.combo) ? Math.max(0, Math.floor(Number(data.combo))) : 0,
      comboMult: isFinite(data.comboMult) ? clamp(Math.floor(Number(data.comboMult)), 1, 4) : 1,
      comboTimer: isFinite(data.comboTimer) ? Math.max(0, Number(data.comboTimer)) : 0,
      timers: {
        wide: isFinite(dt.wide) ? Math.max(0, Number(dt.wide)) : 0,
        laser: isFinite(dt.laser) ? Math.max(0, Number(dt.laser)) : 0,
        catch: isFinite(dt.catch) ? Math.max(0, Number(dt.catch)) : 0,
        slow: isFinite(dt.slow) ? Math.max(0, Number(dt.slow)) : 0,
        shield: isFinite(dt.shield) ? Math.max(0, Number(dt.shield)) : 0
      },
      shieldActive: !!data.shieldActive && shieldT > 0,
      laserCooldown: isFinite(data.laserCooldown) ? Math.max(0, Number(data.laserCooldown)) : 0,
      capsules: capsIn,
      bolts: boltsIn,
      balls: ballsIn,
      events: [],
      ballX: ballsIn[0].x,
      ballY: ballsIn[0].y,
      vx: ballsIn[0].vx,
      vy: ballsIn[0].vy,
      speed: BASE_SPEED
    };
    g.speed = effectiveSpeed(g);
    return g;
  } catch (e) {
    return null;
  }
}
