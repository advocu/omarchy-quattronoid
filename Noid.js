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
var MIN_PADDLE_DEG = 25;
var MAX_LIVES = 5;
var EXTRA_LIFE_STEP = 10000;

var BRICK_COLS = 12;
var BRICK_W = 36;
var BRICK_H = 14;
var BRICK_GAP = 4;
var BRICK_TOP = 70;
var BRICK_LEFT = (FIELD_W - (BRICK_COLS * BRICK_W + (BRICK_COLS - 1) * BRICK_GAP)) / 2;

function clamp(v, lo, hi) {
  if (v < lo) return lo;
  if (v > hi) return hi;
  return v;
}

function roundSpeed(roundNum) {
  return Math.min(MAX_SPEED, BASE_SPEED * Math.pow(1.04, Math.max(0, roundNum - 1)));
}

function buildBricks(roundNum) {
  var r = Rounds.getRound(roundNum - 1);
  var bricks = [];
  for (var row = 0; row < r.rows.length; row++) {
    var line = r.rows[row];
    for (var col = 0; col < line.length && col < BRICK_COLS; col++) {
      var ch = line.charAt(col);
      if (ch === "1" || ch === "2" || ch === "9") {
        var type = ch === "9" ? 9 : (ch === "2" ? 2 : 1);
        bricks.push({
          x: BRICK_LEFT + col * (BRICK_W + BRICK_GAP),
          y: BRICK_TOP + row * (BRICK_H + BRICK_GAP),
          w: BRICK_W,
          h: BRICK_H,
          row: row,
          col: col,
          type: type,
          hp: type === 9 ? 999999 : type,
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
    hasLaunched: false,
    score: 0,
    lives: 3,
    nextExtraLifeScore: EXTRA_LIFE_STEP,
    round: 1,
    roundName: layout.name,
    bricks: layout.bricks,
    paddleX: paddleX,
    targetX: null,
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

function setPaddleTarget(g, x) {
  if (!g || !isFinite(x)) return;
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
  if (!g || g.mode !== "ready") return false;
  var angleDeg = 20;
  var dir = ((Math.floor(Math.abs(g.seed || 0) * 997) + g.round + g.lives) % 2 === 0) ? 1 : -1;
  var rad = (angleDeg * Math.PI) / 180;
  g.speed = roundSpeed(g.round);
  g.vx = dir * g.speed * Math.sin(rad);
  g.vy = -g.speed * Math.cos(rad);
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

  // Walls
  if (g.ballX - BALL_R <= 0) {
    g.ballX = BALL_R;
    g.vx = Math.abs(g.vx);
    events.wallHit = true;
  } else if (g.ballX + BALL_R >= FIELD_W) {
    g.ballX = FIELD_W - BALL_R;
    g.vx = -Math.abs(g.vx);
    events.wallHit = true;
  }

  if (g.ballY - BALL_R <= 0) {
    g.ballY = BALL_R;
    g.vy = Math.abs(g.vy);
    events.wallHit = true;
  }

  // Paddle collision
  if (g.vy > 0) {
    var pLeft = g.paddleX - PADDLE_W / 2;
    var pRight = g.paddleX + PADDLE_W / 2;
    var pTop = PADDLE_Y;
    var pBottom = PADDLE_Y + PADDLE_H;
    var cx = clamp(g.ballX, pLeft, pRight);
    var cy = clamp(g.ballY, pTop, pBottom);
    var dx = g.ballX - cx;
    var dy = g.ballY - cy;
    if (dx * dx + dy * dy <= BALL_R * BALL_R) {
      var hit = clamp((g.ballX - g.paddleX) / (PADDLE_W / 2), -1, 1);
      var maxFromVertRad = ((90 - MIN_PADDLE_DEG) * Math.PI) / 180;
      var angle = hit * maxFromVertRad;
      if (Math.abs(hit) < 0.03) {
        g.paddleHits = (g.paddleHits || 0) + 1;
        var deg = 14 + ((g.paddleHits * 7) % 23);
        angle = (g.vx >= 0 ? 1 : -1) * (deg * Math.PI) / 180;
      }
      g.speed = roundSpeed(g.round);
      g.vx = g.speed * Math.sin(angle);
      g.vy = -g.speed * Math.cos(angle);
      g.ballY = PADDLE_Y - BALL_R - 0.01;
      events.paddleHit = true;
    }
  }

  // Brick collisions (max one brick per substep)
  for (var i = 0; i < g.bricks.length; i++) {
    var b = g.bricks[i];
    if (!b.alive) continue;
    var bx = clamp(g.ballX, b.x, b.x + b.w);
    var by = clamp(g.ballY, b.y, b.y + b.h);
    var bdx = g.ballX - bx;
    var bdy = g.ballY - by;
    if (bdx * bdx + bdy * bdy <= BALL_R * BALL_R) {
      var bcx = b.x + b.w / 2;
      var bcy = b.y + b.h / 2;
      var penX = (b.w / 2 + BALL_R) - Math.abs(g.ballX - bcx);
      var penY = (b.h / 2 + BALL_R) - Math.abs(g.ballY - bcy);
      if (penX < penY) {
        g.vx = (g.ballX < bcx) ? -Math.abs(g.vx) : Math.abs(g.vx);
        g.ballX += (g.ballX < bcx) ? -penX : penX;
      } else {
        g.vy = (g.ballY < bcy) ? -Math.abs(g.vy) : Math.abs(g.vy);
        g.ballY += (g.ballY < bcy) ? -penY : penY;
      }

      if (b.type !== 9) {
        b.hp -= 1;
        if (b.hp <= 0) {
          b.alive = false;
          g.score += (b.type === 2 ? 100 : 50);
          checkExtraLife(g);
        }
      }
      events.brickHit = true;
      break;
    }
  }

  // Round clear
  if (!remainingBreakable(g.bricks)) {
    g.round += 1;
    var nextLayout = buildBricks(g.round);
    g.roundName = nextLayout.name;
    g.bricks = nextLayout.bricks;
    g.speed = roundSpeed(g.round);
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
    gameOver: false
  };
  if (!g) return events;

  if (!isFinite(dt) || dt < 0) {
    dt = 0;
  } else if (dt > MAX_DT) {
    dt = MAX_DT;
  }

  if (dt === 0) {
    substep(g, 0, input, events);
    return events;
  }

  var remaining = dt;
  while (remaining > 1e-9) {
    var chunk = remaining > SUB_DT ? SUB_DT : remaining;
    substep(g, chunk, input, events);
    remaining -= chunk;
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
