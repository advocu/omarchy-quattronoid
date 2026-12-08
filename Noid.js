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
  PADDLE_COOLDOWN: PADDLE_COOLDOWN
};

function clamp(v, lo, hi) {
  if (v < lo) return lo;
  if (v > hi) return hi;
  return v;
}

function roundSpeed(roundNum) {
  return Math.min(MAX_SPEED, BASE_SPEED * Math.pow(1.04, Math.max(0, roundNum - 1)));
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
    targetX: null,
    paddleCooldown: 0,
    paddleHits: 0,
    ballX: paddleX,
    ballY: BALL_HELD_Y,
    vx: 0,
    vy: 0,
    speed: roundSpeed(1)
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
  }
}

function launch(g) {
  if (!g || g.paused || g.mode !== "ready") return false;
  var angleDeg = 20;
  var dir = ((Math.floor(Math.abs(g.seed || 0) * 997) + g.round + g.lives) % 2 === 0) ? 1 : -1;
  var rad = (angleDeg * Math.PI) / 180;
  g.speed = roundSpeed(g.round);
  g.vx = dir * g.speed * Math.sin(rad);
  g.vy = -g.speed * Math.cos(rad);
  enforceVelocity(g);
  g.paddleCooldown = 0;
  g.ballX = g.paddleX;
  g.ballY = BALL_HELD_Y;
  g.mode = "play";
  g.hasLaunched = true;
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

function substep(g, subDt, input, events) {
  var minX = PADDLE_W / 2;
  var maxX = FIELD_W - PADDLE_W / 2;

  if (g.paddleCooldown > 0) {
    g.paddleCooldown = Math.max(0, g.paddleCooldown - subDt);
  }

  if (input && input.targetX !== null && input.targetX !== undefined && isFinite(input.targetX)) {
    g.paddleX = clamp(input.targetX, minX, maxX);
    g.targetX = g.paddleX;
  } else if (g.targetX !== null && g.targetX !== undefined && isFinite(g.targetX)) {
    g.paddleX = clamp(g.targetX, minX, maxX);
  }

  if (input) {
    var move = (input.right ? 1 : 0) - (input.left ? 1 : 0);
    if (move !== 0) {
      g.targetX = null;
      g.paddleX = clamp(g.paddleX + move * PADDLE_SPEED * subDt, minX, maxX);
    }
  }

  if (g.mode === "ready") {
    g.ballX = g.paddleX;
    g.ballY = BALL_HELD_Y;
    return;
  }

  if (g.mode !== "play") return;

  g.ballX += g.vx * subDt;
  g.ballY += g.vy * subDt;

  // Walls: clamp position and set velocity sign explicitly
  if (g.ballX - BALL_R <= 0) {
    g.ballX = BALL_R;
    g.vx = Math.abs(g.vx);
    enforceVelocity(g);
    events.wallHit = true;
    events.wallContacts += 1;
  } else if (g.ballX + BALL_R >= FIELD_W) {
    g.ballX = FIELD_W - BALL_R;
    g.vx = -Math.abs(g.vx);
    enforceVelocity(g);
    events.wallHit = true;
    events.wallContacts += 1;
  }

  if (g.ballY - BALL_R <= 0) {
    g.ballY = BALL_R;
    g.vy = Math.abs(g.vy);
    enforceVelocity(g);
    events.wallHit = true;
    events.wallContacts += 1;
  }

  // Paddle = capsule collision
  var capR = PADDLE_H / 2;
  var segLeft = g.paddleX - PADDLE_W / 2 + capR;
  var segRight = g.paddleX + PADDLE_W / 2 - capR;
  var pCy = PADDLE_Y + capR;
  if (g.paddleCooldown <= 0 && g.vy > 0 && g.ballY < pCy) {
    var cx = clamp(g.ballX, segLeft, segRight);
    var dx = g.ballX - cx;
    var dy = g.ballY - pCy;
    var distSq = dx * dx + dy * dy;
    var hitR = BALL_R + capR;
    if (distSq < hitR * hitR) {
      var dist = Math.sqrt(distSq);
      var nx = dist > 1e-9 ? dx / dist : 0;
      var ny = dist > 1e-9 ? dy / dist : -1;
      g.ballX = clamp(cx + nx * (hitR + 0.01), BALL_R, FIELD_W - BALL_R);
      g.ballY = Math.max(BALL_R, pCy + ny * (hitR + 0.01));

      var hit = clamp((g.ballX - g.paddleX) / (PADDLE_W / 2), -1, 1);
      var maxFromVertRad = ((90 - MIN_VY_DEG) * Math.PI) / 180;
      var angle = hit * maxFromVertRad;
      if (Math.abs(hit) < 0.03) {
        g.paddleHits = (g.paddleHits || 0) + 1;
        var deg = 14 + ((g.paddleHits * 7) % 23);
        angle = (g.vx >= 0 ? 1 : -1) * (deg * Math.PI) / 180;
      }
      g.speed = roundSpeed(g.round);
      g.vx = g.speed * Math.sin(angle);
      g.vy = -Math.abs(g.speed * Math.cos(angle));
      enforceVelocity(g);
      g.paddleCooldown = PADDLE_COOLDOWN;
      events.paddleHit = true;
      events.paddleContacts += 1;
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
    var bx = clamp(g.ballX, b.x, b.x + b.w);
    var by = clamp(g.ballY, b.y, b.y + b.h);
    var bdx = g.ballX - bx;
    var bdy = g.ballY - by;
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
    var hdx = g.ballX - bestCx;
    var hdy = g.ballY - bestCy;
    var bnx = 0;
    var bny = 0;
    if (bestDistSq > 1e-12) {
      var bDist = Math.sqrt(bestDistSq);
      bnx = hdx / bDist;
      bny = hdy / bDist;
    } else {
      var penLeft = g.ballX - hitB.x;
      var penRight = hitB.x + hitB.w - g.ballX;
      var penTop = g.ballY - hitB.y;
      var penBot = hitB.y + hitB.h - g.ballY;
      var minPen = Math.min(penLeft, penRight, penTop, penBot);
      if (minPen === penLeft) bnx = -1;
      else if (minPen === penRight) bnx = 1;
      else if (minPen === penTop) bny = -1;
      else bny = 1;
    }

    g.ballX = clamp(bestCx + bnx * (BALL_R + 0.01), BALL_R, FIELD_W - BALL_R);
    g.ballY = Math.max(BALL_R, bestCy + bny * (BALL_R + 0.01));

    var vDotN = g.vx * bnx + g.vy * bny;
    if (vDotN < 0) {
      g.vx = g.vx - 2 * vDotN * bnx;
      g.vy = g.vy - 2 * vDotN * bny;
      enforceVelocity(g);

      if (hitB.type !== 9) {
        hitB.hp -= 1;
        if (hitB.hp <= 0) {
          hitB.alive = false;
          g.score += hitB.points;
        } else {
          g.score += 10;
        }
        checkExtraLife(g);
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
        var ocx = clamp(g.ballX, ob.x, ob.x + ob.w);
        var ocy = clamp(g.ballY, ob.y, ob.y + ob.h);
        var odx = g.ballX - ocx;
        var ody = g.ballY - ocy;
        var od2 = odx * odx + ody * ody;
        if (od2 < (BALL_R - 0.02) * (BALL_R - 0.02)) {
          if (pass === 0 && od2 > 1e-12) {
            var od = Math.sqrt(od2);
            g.ballX = clamp(ocx + (odx / od) * (BALL_R + 0.01), BALL_R, FIELD_W - BALL_R);
            g.ballY = Math.max(BALL_R, ocy + (ody / od) * (BALL_R + 0.01));
          } else {
            var pTop = g.ballY - ob.y;
            var pBot = ob.y + ob.h - g.ballY;
            g.ballY = pTop < pBot ? Math.max(BALL_R, ob.y - BALL_R - 0.01) : ob.y + ob.h + BALL_R + 0.01;
          }
          movedSep = true;
        }
      }
      if (!movedSep) break;
    }
  }

  // Re-clamp walls after brick/paddle push-out
  if (g.ballX < BALL_R) g.ballX = BALL_R;
  else if (g.ballX > FIELD_W - BALL_R) g.ballX = FIELD_W - BALL_R;
  if (g.ballY < BALL_R) g.ballY = BALL_R;

  // Round clear (steel bricks excluded)
  if (!remainingBreakable(g.bricks)) {
    g.round += 1;
    var nextLayout = buildBricks(g.round);
    g.roundName = nextLayout.name;
    g.bricks = nextLayout.bricks;
    g.speed = roundSpeed(g.round);
    g.paddleCooldown = 0;
    g.mode = "ready";
    g.vx = 0;
    g.vy = 0;
    g.ballX = g.paddleX;
    g.ballY = BALL_HELD_Y;
    events.roundCleared = true;
    return;
  }

  // Bottom miss
  if (g.ballY - BALL_R > FIELD_H) {
    g.lives -= 1;
    events.lifeLost = true;
    if (g.lives <= 0) {
      g.lives = 0;
      g.mode = "over";
      g.vx = 0;
      g.vy = 0;
      events.gameOver = true;
    } else {
      g.mode = "ready";
      g.vx = 0;
      g.vy = 0;
      g.paddleCooldown = 0;
      g.ballX = g.paddleX;
      g.ballY = BALL_HELD_Y;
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
