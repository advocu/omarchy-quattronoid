.pragma library
.import "Rounds.js" as Rounds

var FIELD_W = 480;
var FIELD_H = 600;
var PADDLE_W = 72;
var PADDLE_H = 12;
var PADDLE_Y = 560;
var PADDLE_SPEED = 520;
var BALL_R = 6;
var BALL_HELD_Y = PADDLE_Y - BALL_R;
var BASE_SPEED = 300;
var MAX_SPEED = 520;
var SUB_DT = 1 / 240;
var MAX_DT = 0.05;
var MIN_VY_DEG = 18;
var MIN_VX_DEG = 3;
var PADDLE_COOLDOWN = 0.06;
var MAX_ENGLISH_DEG = 12;
var STALL_WATCHDOG_S = 12;
var MAX_LIVES = 5;
var EXTRA_LIFE_STEP = 10000;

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

function roundSpeed(roundNum) {
  return Math.min(MAX_SPEED, BASE_SPEED * Math.pow(1.04, Math.max(0, roundNum - 1)));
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
      paddleCooldown: g.paddleCooldown || 0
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

function enforceVelocity(g) {
  var spd = clamp(g.speed || BASE_SPEED, BASE_SPEED, MAX_SPEED);
  g.speed = spd;
  var len = Math.sqrt(g.vx * g.vx + g.vy * g.vy);
  if (!isFinite(len) || len < 1e-9) {
    var rad = (20 * Math.PI) / 180;
    g.vx = spd * Math.sin(rad);
    g.vy = -spd * Math.cos(rad);
  } else {
    g.vx = (g.vx / len) * spd;
    g.vy = (g.vy / len) * spd;
  }

  var minVy = spd * Math.sin((MIN_VY_DEG * Math.PI) / 180);
  var minVx = spd * Math.sin((MIN_VX_DEG * Math.PI) / 180);
  var sx = g.vx < 0 ? -1 : 1;
  var sy = g.vy < 0 ? -1 : 1;

  if (Math.abs(g.vy) < minVy) {
    g.vy = sy * minVy;
    g.vx = sx * Math.sqrt(Math.max(0, spd * spd - g.vy * g.vy));
  } else if (Math.abs(g.vx) < minVx) {
    g.vx = sx * minVx;
    g.vy = sy * Math.sqrt(Math.max(0, spd * spd - g.vx * g.vx));
  }
  if (g.balls && g.balls.length > 0) {
    g.balls[0].vx = g.vx;
    g.balls[0].vy = g.vy;
  }
}

function applyStallNudge(g) {
  if (!g || g.stallTime < STALL_WATCHDOG_S) return;
  g.stallTime = 0;
  var sx = g.vx < 0 ? -1 : 1;
  var sy = g.vy < 0 ? -1 : 1;
  var ang = Math.atan2(Math.abs(g.vy), Math.abs(g.vx));
  var nudge = (14 * Math.PI) / 180;
  var minRad = (MIN_VY_DEG * Math.PI) / 180;
  var maxRad = ((90 - MIN_VX_DEG) * Math.PI) / 180;
  ang = clamp(ang < (Math.PI / 4) ? (ang + nudge) : (ang - nudge), minRad, maxRad);
  g.vx = sx * g.speed * Math.cos(ang);
  g.vy = sy * g.speed * Math.sin(ang);
  enforceVelocity(g);
}

function buildBricks(roundNum) {
  var r = Rounds.getRound(roundNum - 1);
  var bricks = [];
  for (var row = 0; row < r.rows.length; row++) {
    var line = r.rows[row];
    for (var col = 0; col < line.length && col < BRICK_COLS; col++) {
      var ch = line.charAt(col);
      if (ch === "1" || ch === "2" || ch === "3" || ch === "9") {
        var type = ch === "9" ? 9 : (ch === "3" ? 3 : (ch === "2" ? 2 : 1));
        var pts = type === 9 ? 0 : (type === 3 ? 200 : (type === 2 ? 100 : 50));
        var hp = type === 9 ? 999999 : type;
        bricks.push({
          x: BRICK_LEFT + col * (BRICK_W + BRICK_GAP),
          y: BRICK_TOP + row * (BRICK_H + BRICK_GAP),
          w: BRICK_W,
          h: BRICK_H,
          row: row,
          col: col,
          type: type,
          hp: hp,
          maxHp: hp,
          points: pts,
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

function newGame(seed) {
  var layout = buildBricks(1);
  var paddleX = FIELD_W / 2;
  var spd = roundSpeed(1);
  var balls = [{
    x: paddleX,
    y: BALL_HELD_Y,
    vx: 0,
    vy: 0,
    paddleCooldown: 0
  }];
  return {
    seed: (seed === undefined || seed === null) ? 1 : seed,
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
    paddleVx: 0,
    keyHoldTime: 0,
    targetX: null,
    paddleCooldown: 0,
    paddleHits: 0,
    aimAngle: 0.25,
    aimDir: 1,
    stallTime: 0,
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
  var minX = PADDLE_W / 2;
  var maxX = FIELD_W - PADDLE_W / 2;
  var clamped = clamp(x, minX, maxX);
  g.targetX = clamped;
  g.paddleX = clamped;
  if (g.mode === "ready") {
    g.ballX = g.paddleX;
    g.ballY = BALL_HELD_Y;
    syncTopToBalls(g);
  }
}

function launch(g) {
  if (!g || g.paused || g.mode !== "ready") return false;
  g.speed = roundSpeed(g.round);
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

function remainingBreakable(bricks) {
  for (var i = 0; i < bricks.length; i++) {
    if (bricks[i].alive && bricks[i].type !== 9) return true;
  }
  return false;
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
  var minX = PADDLE_W / 2;
  var maxX = FIELD_W - PADDLE_W / 2;
  var prevPaddleX = g.paddleX;
  var b0 = g.balls[0];

  if (b0.paddleCooldown > 0) {
    b0.paddleCooldown = Math.max(0, b0.paddleCooldown - subDt);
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
      g.paddleX = clamp(g.paddleX + move * PADDLE_SPEED * ramp * subDt, minX, maxX);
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
    b0.x = g.paddleX;
    b0.y = BALL_HELD_Y;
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

  var prevX = b0.x;
  var prevY = b0.y;
  b0.x += b0.vx * subDt;
  b0.y += b0.vy * subDt;
  syncBallsToTop(g);

  // Walls: clamp position and set velocity sign explicitly
  if (b0.x - BALL_R <= 0) {
    b0.x = BALL_R;
    g.vx = Math.abs(b0.vx);
    g.vy = b0.vy;
    enforceVelocity(g);
    applyStallNudge(g);
    events.wallHit = true;
    events.wallContacts += 1;
    g.events.push({ type: "wall_hit", x: b0.x, y: b0.y, tier: 0, combo: 0 });
  } else if (b0.x + BALL_R >= FIELD_W) {
    b0.x = FIELD_W - BALL_R;
    g.vx = -Math.abs(b0.vx);
    g.vy = b0.vy;
    enforceVelocity(g);
    applyStallNudge(g);
    events.wallHit = true;
    events.wallContacts += 1;
    g.events.push({ type: "wall_hit", x: b0.x, y: b0.y, tier: 0, combo: 0 });
  }

  if (b0.y - BALL_R <= 0) {
    b0.y = BALL_R;
    g.vx = b0.vx;
    g.vy = Math.abs(b0.vy);
    enforceVelocity(g);
    applyStallNudge(g);
    events.wallHit = true;
    events.wallContacts += 1;
    g.events.push({ type: "wall_hit", x: b0.x, y: b0.y, tier: 0, combo: 0 });
  }
  syncBallsToTop(g);

  // Paddle = swept full-capsule collision (fixes lower-capsule pass-through)
  var capR = PADDLE_H / 2;
  var halfSeg = PADDLE_W / 2 - capR;
  var pCy = PADDLE_Y + capR;
  var hitR = BALL_R + capR;
  if (b0.paddleCooldown <= 0 && b0.vy > 0 && prevY <= pCy + hitR) {
    var distSq = Math.min(
      relCapsuleDistSq(
        prevX - prevPaddleX, prevY,
        b0.x - g.paddleX, b0.y,
        halfSeg, pCy
      ),
      relCapsuleDistSq(
        prevX - g.paddleX, prevY,
        b0.x - g.paddleX, b0.y,
        halfSeg, pCy
      )
    );
    if (distSq < hitR * hitR) {
      b0.x = clamp(b0.x, BALL_R, FIELD_W - BALL_R);
      b0.y = Math.max(BALL_R, Math.min(b0.y, pCy - hitR - 0.01));

      var hit = clamp((b0.x - g.paddleX) / (PADDLE_W / 2), -1, 1);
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

      // Transfer subtle paddle English (±12° max)
      var englishRad = clamp((g.paddleVx || 0) / PADDLE_SPEED, -1, 1) * ((MAX_ENGLISH_DEG * Math.PI) / 180);
      angle += englishRad;

      g.speed = roundSpeed(g.round);
      g.vx = g.speed * Math.sin(angle);
      g.vy = -Math.abs(g.speed * Math.cos(angle));
      enforceVelocity(g);
      applyStallNudge(g);
      b0.paddleCooldown = PADDLE_COOLDOWN;
      syncBallsToTop(g);
      events.paddleHit = true;
      events.paddleContacts += 1;
      g.events.push({ type: "paddle_hit", x: b0.x, y: b0.y, tier: 0, combo: 0, sweetSpot: sweetSpot });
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

    var vDotN = b0.vx * bnx + b0.vy * bny;
    if (vDotN < 0) {
      g.vx = b0.vx - 2 * vDotN * bnx;
      g.vy = b0.vy - 2 * vDotN * bny;
      enforceVelocity(g);

      if (hitB.type !== 9) {
        g.stallTime = 0;
        hitB.hp -= 1;
        if (hitB.hp <= 0) {
          hitB.alive = false;
          g.score += hitB.points;
          g.events.push({ type: "brick_break", x: hitB.x + hitB.w / 2, y: hitB.y + hitB.h / 2, tier: hitB.type, combo: 0 });
        } else {
          g.score += 10;
          g.events.push({ type: "brick_hit", x: hitB.x + hitB.w / 2, y: hitB.y + hitB.h / 2, tier: hitB.type, combo: 0 });
        }
        checkExtraLife(g);
      } else {
        g.events.push({ type: "brick_hit", x: hitB.x + hitB.w / 2, y: hitB.y + hitB.h / 2, tier: 9, combo: 0 });
      }
      events.brickHit = true;
      events.brickContacts += 1;
      events.lastBrick = { idx: bestIdx, nx: bnx, ny: bny };
    }

    // Separation-only pass so pushing out of one brick never wedges into an adjacent brick
    for (var pass = 0; pass < 2; pass++) {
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

  // Re-clamp walls after brick/paddle push-out
  if (b0.x < BALL_R) b0.x = BALL_R;
  else if (b0.x > FIELD_W - BALL_R) b0.x = FIELD_W - BALL_R;
  if (b0.y < BALL_R) b0.y = BALL_R;
  syncBallsToTop(g);

  // Round clear (steel bricks excluded)
  if (!remainingBreakable(g.bricks)) {
    g.round += 1;
    var nextLayout = buildBricks(g.round);
    g.roundName = nextLayout.name;
    g.bricks = nextLayout.bricks;
    g.speed = roundSpeed(g.round);
    g.stallTime = 0;
    g.mode = "ready";
    b0.paddleCooldown = 0;
    b0.vx = 0;
    b0.vy = 0;
    b0.x = g.paddleX;
    b0.y = BALL_HELD_Y;
    syncBallsToTop(g);
    events.roundCleared = true;
    g.events.push({ type: "round_clear", x: b0.x, y: b0.y, tier: g.round, combo: 0 });
    return;
  }

  // Bottom miss
  if (b0.y - BALL_R > FIELD_H) {
    g.lives -= 1;
    g.stallTime = 0;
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
      b0.x = g.paddleX;
      b0.y = BALL_HELD_Y;
      syncBallsToTop(g);
    }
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

  if (!isFinite(dt) || dt < 0) {
    dt = 0;
  } else if (dt > MAX_DT) {
    dt = MAX_DT;
  }

  if (dt === 0) {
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
  for (var s = 0; s < nSteps; s++) {
    substep(g, subDt, input, events);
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
