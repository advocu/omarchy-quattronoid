import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, "..");

let passed = 0;
let total = 0;

function check(name, fn) {
  total++;
  try {
    fn();
    passed++;
  } catch (err) {
    console.error(`FAIL: ${name} -> ${err.message}`);
  }
}

function assert(cond, msg) {
  if (!cond) throw new Error(msg || "assertion failed");
}

function readText(rel) {
  return fs.readFileSync(path.join(rootDir, rel), "utf8");
}

function listFiles(dir, prefix = "") {
  const out = [];
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    if (ent.name === ".git" || ent.name === "node_modules") continue;
    const rel = prefix ? `${prefix}/${ent.name}` : ent.name;
    const full = path.join(dir, ent.name);
    if (ent.isDirectory()) out.push(...listFiles(full, rel));
    else out.push(rel);
  }
  return out;
}

function loadEngine() {
  const roundsSrc = readText("Rounds.js").replace(/^\s*\.pragma\s+library\s*\n/m, "");
  const roundsCtx = vm.createContext({ Math });
  vm.runInContext(roundsSrc, roundsCtx, { filename: "Rounds.js" });

  const noidSrc = readText("Noid.js")
    .replace(/^\s*\.pragma\s+library\s*\n/m, "")
    .replace(/^\s*\.import\s+"Rounds\.js"\s+as\s+Rounds\s*\n/m, "");
  const noidCtx = vm.createContext({ Math, Rounds: roundsCtx, Number, String, Array, isFinite });
  vm.runInContext(noidSrc, noidCtx, { filename: "Noid.js" });

  return { Rounds: roundsCtx, Noid: noidCtx };
}

// 1. Manifest & BarWidget
check("manifest & BarWidget", () => {
  const m = JSON.parse(readText("manifest.json"));
  assert(m.id === "io.github.advocu.quattronoid", "bad manifest id");
  assert(m.name === "QuattroNoid", "bad manifest name");
  assert(Array.isArray(m.kinds) && m.kinds.includes("panel") && m.kinds.includes("bar-widget"), "bad kinds");
  assert(m.keepLoaded === true, "keepLoaded must be true");
  assert(fs.existsSync(path.join(rootDir, m.entryPoints.panel)), "missing panel entry");
  assert(fs.existsSync(path.join(rootDir, m.entryPoints.barWidget)), "missing barWidget entry");

  const bw = readText("BarWidget.qml");
  assert(bw.includes("●"), "BarWidget missing ●");
  assert(bw.includes("io.github.advocu.quattronoid"), "BarWidget missing id");
});

// 2. Forbidden names, offline patterns, QML proof logs & PlainText
check("forbidden names, offline patterns, Panel.qml checks", () => {
  const forbidden = [
    "Ark" + "anoid",
    "Va" + "us",
    "D" + "oh",
    "Ta" + "ito"
  ];
  const offline = [
    "Pro" + "cess",
    "exec" + "Detached",
    "cu" + "rl",
    "wg" + "et",
    "xdg-" + "open",
    "su" + "do",
    "openUrl" + "Externally",
    "ht" + "tp"
  ];

  const files = listFiles(rootDir);
  for (const rel of files) {
    const txt = readText(rel);
    const low = txt.toLowerCase();
    for (const w of forbidden) {
      assert(!low.includes(w.toLowerCase()), `forbidden word ${w} in ${rel}`);
    }
    if (/\.(qml|js|mjs)$/.test(rel)) {
      for (const p of offline) {
        assert(!txt.includes(p), `offline pattern ${p} in ${rel}`);
      }
      assert(!new RegExp("\\b" + "j" + "q\\b").test(txt), `forbidden ${"j" + "q"} in ${rel}`);
      assert(!txt.includes("shell" + ".json"), `forbidden shell config ref in ${rel}`);
    }
  }

  const panel = readText("Panel.qml");
  assert(!panel.includes("Frame" + "Animation"), "Panel.qml must not use FrameAnimation");
  assert(!panel.includes("shadow" + "Blur"), "Panel.qml must not use shadowBlur");
  assert(!/\bGradient\s*\{/.test(panel) && !/\bGradientStop\s*\{/.test(panel) && !/\bMultiEffect\s*\{/.test(panel),
    "Panel.qml must not use QML Gradient, GradientStop, or MultiEffect");
  const gcStart = panel.indexOf("id: gameCanvas");
  const gcEnd = panel.indexOf("id: playMouse", gcStart);
  assert(gcStart !== -1 && gcEnd > gcStart, "Panel.qml missing gameCanvas block");
  const gcBlock = panel.slice(gcStart, gcEnd);
  assert(!gcBlock.includes("createLinearGradient") && !gcBlock.includes("createRadialGradient"),
    "gameCanvas must not use createLinearGradient or createRadialGradient");
  assert(panel.includes("backdropCanvas") && panel.includes("gameCanvas"), "Panel.qml missing two-layer Canvas");
  assert(/running:\s*root\.opened\s*&&\s*root\.showTitle/.test(panel), "attractLoop must be gated on root.opened && root.showTitle");
  for (const objName of ["sfxToggle", "musicToggle", "reduceEffectsToggle", "titleOverlay", "playButton", "resumeButton"]) {
    assert(panel.includes(`"${objName}"`), `Panel.qml missing ${objName}`);
  }
  assert(panel.includes("RESUME"), "Panel.qml missing RESUME");
  const pmStart = panel.indexOf("id: playMouse");
  const pmEnd = panel.indexOf("id: paddleItem", pmStart);
  assert(pmStart !== -1 && pmEnd > pmStart, "Panel.qml missing playMouse block");
  assert(!panel.slice(pmStart, pmEnd).includes("pauseGame("), "playMouse must never call pauseGame()");
  assert(fs.existsSync(path.join(rootDir, "preview.png")), "missing root preview.png");
  const readme = readText("README.md");
  assert(readme.includes("omarchy plugin add ht" + "tps://github.com/advocu/omarchy-quattronoid --enable"), "README missing install cmd");
  assert(readme.includes("omarchy plugin remove io.github.advocu.quattronoid"), "README missing remove cmd");
  assert(readme.toLowerCase().includes("leaves"), "README must note remove leaves scores.json behind");
  const proofLogs = [
    "quattronoid: build 0.2.0-c16",
    "quattronoid: input key ok",
    "quattronoid: input mouse ok",
    "quattronoid: launch",
    "quattronoid: life lost",
    "quattronoid: pause",
    "quattronoid: resume"
  ];
  for (const s of proofLogs) {
    assert(panel.includes(s), `Panel.qml missing proof log: ${s}`);
  }
  const plainMatches = panel.match(/textFormat:\s*Text\.PlainText/g) || [];
  assert(plainMatches.length >= 2, "Panel.qml needs >= 2 Text.PlainText");
});

const { Rounds, Noid } = loadEngine();

// 3. Rounds + Forge ramp/BFS/non-trap checks
check("rounds validation & Forge ramp/BFS/non-trap checks", () => {
  assert(Rounds.count() === 12, `expected 12 rounds, got ${Rounds.count()}`);
  const seen = new Set();
  const breakableCounts = [];
  let firstTough = -1;
  let firstArmored = -1;
  let firstSteel = -1;

  for (let i = 0; i < 12; i++) {
    const r = Rounds.getRound(i);
    assert(typeof r.name === "string" && r.name.length > 0, `round ${i} missing name`);
    assert(Array.isArray(r.rows) && r.rows.length > 0 && r.rows.length <= 8, `round ${i} bad row count`);
    let breakable = 0;
    for (const row of r.rows) {
      assert(row.length === 12, `round ${i} row length !== 12`);
      assert(/^[.1239FPV]{12}$/.test(row), `round ${i} invalid chars in row: ${row}`);
      for (const ch of row) {
        if (ch === "1" || ch === "2" || ch === "3" || ch === "F" || ch === "V") breakable++;
        if (ch === "2" && firstTough === -1) firstTough = i + 1;
        if (ch === "3" && firstArmored === -1) firstArmored = i + 1;
        if (ch === "9" && firstSteel === -1) firstSteel = i + 1;
      }
    }
    assert(breakable >= 1, `round ${i} has no breakable bricks`);
    if (i === 0) {
      for (const row of r.rows) {
        assert(/^[.1F]{12}$/.test(row), `round 1 must contain only Normal ('1'), Fuse ('F'), or empty ('.')`);
      }
    }
    breakableCounts.push(breakable);
    const sig = r.rows.join("|");
    assert(!seen.has(sig), `round ${i} duplicate layout`);
    seen.add(sig);

    // Flood-fill clearability from open bottom row (Steel '9' & Prism 'P' impassable)
    const rows = r.rows.length;
    const cols = 12;
    const visited = Array.from({ length: rows + 1 }, () => new Array(cols).fill(false));
    const q = [];
    for (let c = 0; c < cols; c++) {
      visited[rows][c] = true;
      q.push([rows, c]);
    }
    const dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]];
    while (q.length > 0) {
      const [rr, cc] = q.shift();
      for (const [dr, dc] of dirs) {
        const nr = rr + dr;
        const nc = cc + dc;
        if (nr < 0 || nr > rows || nc < 0 || nc >= cols) continue;
        if (visited[nr][nc]) continue;
        if (nr < rows && (r.rows[nr][nc] === "9" || r.rows[nr][nc] === "P")) continue;
        visited[nr][nc] = true;
        q.push([nr, nc]);
      }
    }
    for (let rr = 0; rr < rows; rr++) {
      for (let cc = 0; cc < cols; cc++) {
        const ch = r.rows[rr][cc];
        if (ch === "1" || ch === "2" || ch === "3" || ch === "F" || ch === "V") {
          assert(visited[rr][cc], `round ${i + 1} breakable brick at (${rr},${cc}) unreachable from bottom`);
          // Steel non-trap check: no breakable brick has >= 3 adjacent Steel/wall sides
          let blocked = 0;
          if (rr === 0 || r.rows[rr - 1][cc] === "9") blocked++;
          if (cc === 0 || r.rows[rr][cc - 1] === "9") blocked++;
          if (cc === cols - 1 || r.rows[rr][cc + 1] === "9") blocked++;
          if (rr < rows - 1 && r.rows[rr + 1][cc] === "9") blocked++;
          assert(blocked < 3, `round ${i + 1} breakable brick at (${rr},${cc}) has ${blocked} adjacent Steel/wall sides`);
        }
      }
    }
  }

  for (let i = 1; i < 12; i++) {
    assert(breakableCounts[i] >= breakableCounts[i - 1] - 4, `round ${i + 1} breakable count dropped too much: ${breakableCounts[i - 1]} -> ${breakableCounts[i]}`);
  }

  assert(firstTough === 2, `expected first Tough at round 2, got ${firstTough}`);
  assert(firstArmored === 5, `expected first Armored at round 5, got ${firstArmored}`);
  assert(firstSteel === 7, `expected first Steel at round 7, got ${firstSteel}`);
});

// 4a. 60 s with no input
check("sim (a) 60s no input", () => {
  const g = Noid.newGame(1);
  const startLives = g.lives;
  for (let i = 0; i < 60 * 60; i++) {
    Noid.step(g, 1 / 60, { left: false, right: false, targetX: null });
  }
  assert(g.lives === startLives, "lives changed with no input");
  assert(Noid.isHeld(g), "ball should remain held");
  assert(g.ballX === g.paddleX, "held ballX !== paddleX");
});

// 4b. Launch gating
check("sim (b) launch gating", () => {
  const g = Noid.newGame(2);
  const bx0 = g.ballX;
  const by0 = g.ballY;
  Noid.step(g, 1 / 60, { left: false, right: false, targetX: null });
  assert(g.ballX === bx0 && g.ballY === by0, "ball moved before launch");
  assert(Noid.launch(g) === true, "launch failed");
  Noid.step(g, 1 / 60, { left: false, right: false, targetX: null });
  assert(g.ballX !== bx0 || g.ballY !== by0, "ball did not move after launch");
});

// 4c. Tracking paddle for 240s across rounds
check("sim (c) tracking paddle 240s", () => {
  const g = Noid.newGame(3);
  Noid.launch(g);
  let bricksBroken = 0;
  let cleared = 0;
  let lost = 0;
  for (let i = 0; i < 240 * 60; i++) {
    if (Noid.isHeld(g)) Noid.launch(g);
    const ev = Noid.step(g, 1 / 60, { left: false, right: false, targetX: g.ballX });
    if (ev.brickHit) bricksBroken++;
    if (ev.roundCleared) cleared++;
    if (ev.lifeLost) lost++;
  }
  assert(lost === 0 && g.lives >= 3 && g.lives <= Noid.MAX_LIVES, `expected 0 lives lost and >=3 lives, got lost=${lost} lives=${g.lives}`);
  assert(bricksBroken > 0, "expected bricksBroken > 0");
  assert(cleared >= 1, `expected >= 1 round cleared, got ${cleared}`);
});

// 4d. Extreme/invalid dt guard
check("sim (d) dt guard", () => {
  const g = Noid.newGame(4);
  Noid.launch(g);
  for (const dt of [1e9, NaN, -1, Infinity]) {
    Noid.step(g, dt, { left: false, right: false, targetX: null });
    assert(isFinite(g.ballX) && isFinite(g.ballY) && isFinite(g.paddleX), "non-finite state");
    assert(g.ballX >= 0 && g.ballX <= Noid.FIELD_W, "ballX outside field");
    assert(g.ballY >= 0 && g.ballY <= Noid.FIELD_H, "ballY outside field");
  }
});

// 4e. Still paddle after launch -> 3 misses -> game over
check("sim (e) still paddle life loss & game over", () => {
  const g = Noid.newGame(5);
  Noid.setPaddleTarget(g, Noid.PADDLE_W / 2);
  let losses = 0;
  for (let life = 0; life < 3; life++) {
    Noid.launch(g);
    let lostThisRound = 0;
    for (let i = 0; i < 60 * 60; i++) {
      // Keep paddle pinned at far left so ball misses at bottom
      const ev = Noid.step(g, 1 / 60, { left: true, right: false, targetX: null });
      if (ev.lifeLost) {
        losses++;
        lostThisRound++;
        break;
      }
    }
    assert(lostThisRound === 1, `expected 1 life lost, got ${lostThisRound}`);
    if (life < 2) {
      assert(Noid.isHeld(g), "ball should be held after loss");
      for (let j = 0; j < 3 * 60; j++) {
        const ev2 = Noid.step(g, 1 / 60, { left: false, right: false, targetX: null });
        assert(!ev2.lifeLost, "extra life lost while held");
      }
      assert(Noid.isHeld(g), "ball should remain held after 3s");
    }
  }
  assert(losses === 3, `expected 3 total losses, got ${losses}`);
  assert(g.lives === 0, "expected 0 lives");
  assert(g.mode === "over", `expected mode over, got ${g.mode}`);
});

// 4f. High score helpers
check("sim (f) high score helpers", () => {
  assert(Noid.cleanInitials(" a!b2c ") === "AB2", "cleanInitials failed");
  assert(Noid.cleanInitials("") === "AAA", "cleanInitials empty fallback failed");

  let scores = [];
  for (let i = 1; i <= 12; i++) {
    scores = Noid.insertScore(scores, "p" + i, i * 100, i);
  }
  assert(scores.length === 10, "expected top 10");
  assert(scores[0].score === 1200 && scores[9].score === 300, "bad score sort order");
  assert(Noid.qualifies(scores, 350) === true, "350 should qualify");
  assert(Noid.qualifies(scores, 200) === false, "200 should not qualify");

  const cleaned = Noid.cleanScores([
    null,
    { initials: "ab!", score: 500, round: 2 },
    { initials: "bad", score: -10, round: 1 },
    { initials: "xyz9", score: "notnum", round: 1 }
  ]);
  assert(cleaned.length === 1 && cleaned[0].initials === "AB" && cleaned[0].score === 500, "cleanScores failed");
});

// 4g. Mouse-only play for 60s
check("sim (g) mouse-only play 60s", () => {
  const g = Noid.newGame(6);
  const startLives = g.lives;
  for (let i = 0; i < 60 * 60; i++) {
    if (Noid.isHeld(g)) Noid.launch(g);
    const ev = Noid.step(g, 1 / 60, { left: false, right: false, targetX: g.ballX });
    assert(!ev.lifeLost, "life lost during mouse-only tracking");
  }
  assert(g.lives === startLives, `expected ${startLives} lives, got ${g.lives}`);
});

// 4h. Brick roles (hits, points, steel exclusion)
check("sim (h) brick roles & scoring", () => {
  const g = Noid.newGame(7);
  g.mode = "play";
  g.bricks = [
    { x: 100, y: 100, w: 36, h: 14, row: 0, col: 0, type: 1, hp: 1, maxHp: 1, points: 50, alive: true },
    { x: 140, y: 100, w: 36, h: 14, row: 0, col: 1, type: 2, hp: 2, maxHp: 2, points: 100, alive: true },
    { x: 180, y: 100, w: 36, h: 14, row: 0, col: 2, type: 3, hp: 3, maxHp: 3, points: 200, alive: true },
    { x: 220, y: 100, w: 36, h: 14, row: 0, col: 3, type: 9, hp: 999999, maxHp: 999999, points: 0, alive: true }
  ];

  function hitBrick(bx, by) {
    Noid.resetCombo(g);
    g.ballX = bx;
    g.ballY = by + 14 + Noid.BALL_R - 1;
    g.vx = 20;
    g.vy = -300;
    return Noid.step(g, 1 / 240, { left: false, right: false, targetX: null });
  }

  // Steel hit: 0 pts, never breaks
  hitBrick(238, 100);
  assert(g.bricks[3].alive && g.score === 0, "steel should not break or score");

  // Armored (3 hits): 10 + 10 + 200
  hitBrick(198, 100);
  assert(g.bricks[2].alive && g.bricks[2].hp === 2 && g.score === 10, "armored hit 1");
  hitBrick(198, 100);
  assert(g.bricks[2].alive && g.bricks[2].hp === 1 && g.score === 20, "armored hit 2");
  hitBrick(198, 100);
  assert(!g.bricks[2].alive && g.score === 220, "armored hit 3");

  // Tough (2 hits): 10 + 100
  hitBrick(158, 100);
  assert(g.bricks[1].alive && g.bricks[1].hp === 1 && g.score === 230, "tough hit 1");
  hitBrick(158, 100);
  assert(!g.bricks[1].alive && g.score === 330, "tough hit 2");

  // Normal (1 hit): +50 -> clears round even though steel is alive
  const ev = hitBrick(118, 100);
  assert(ev.roundCleared && g.round === 2 && g.score === 380, "normal hit should clear round despite steel");
});

// 4i. Stress test (>= 100,000 contacts, seeded mulberry32)
check("sim (i) physics stress >= 100k contacts", () => {
  function mulberry32(a) {
    return function() {
      let t = (a += 0x6d2b79f5);
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  const rng = mulberry32(0x20261207);
  const tStart = Date.now();
  const minVySin = Math.sin((Noid.MIN_VY_DEG * Math.PI) / 180);

  let paddleContacts = 0;
  let brickContacts = 0;
  let wallContacts = 0;
  let totalContacts = 0;
  let lastPaddleHitTime = -1;
  let simTime = 0;
  let trial = 0;

  while (totalContacts < 100000) {
    trial++;
    const g = Noid.newGame(trial);
    g.round = 1 + (trial % 12);
    const layout = Noid.buildBricks(g.round);
    g.bricks = layout.bricks;
    g.speed = Noid.BASE_SPEED + rng() * (Noid.MAX_SPEED - Noid.BASE_SPEED);
    g.mode = "play";

    // Aim right at interesting targets: paddle caps/middle, brick corners/edges, side walls, top wall
    const scenario = trial % 4;
    if (scenario === 0) {
      // Paddle cap or middle
      const offset = (rng() * 2 - 1) * (Noid.PADDLE_W / 2 + 2);
      g.paddleX = Noid.clamp(120 + rng() * 240, Noid.PADDLE_W / 2, Noid.FIELD_W - Noid.PADDLE_W / 2);
      g.ballX = Noid.clamp(g.paddleX + offset, Noid.BALL_R + 1, Noid.FIELD_W - Noid.BALL_R - 1);
      g.ballY = Noid.PADDLE_Y - 10;
      const ang = (rng() * 1.4 - 0.7);
      g.vx = g.speed * Math.sin(ang);
      g.vy = Math.abs(g.speed * Math.cos(ang));
    } else if (scenario === 1 && g.bricks.length > 0) {
      // Aim at a brick corner/edge from right outside that brick
      const b = g.bricks[Math.floor(rng() * g.bricks.length)];
      const fromAbove = rng() < 0.3;
      const tx = b.x + (rng() < 0.5 ? 0 : b.w);
      const ty = fromAbove ? b.y : (b.y + b.h);
      g.ballX = Noid.clamp(tx + (rng() * 8 - 4), Noid.BALL_R + 2, Noid.FIELD_W - Noid.BALL_R - 2);
      g.ballY = fromAbove ? (b.y - Noid.BALL_R - 3) : (b.y + b.h + Noid.BALL_R + 3);
      // Ensure spawn doesn't start inside another brick
      let clear = true;
      for (let bi = 0; bi < g.bricks.length; bi++) {
        const ob = g.bricks[bi];
        if (!ob.alive) continue;
        const cx = Noid.clamp(g.ballX, ob.x, ob.x + ob.w);
        const cy = Noid.clamp(g.ballY, ob.y, ob.y + ob.h);
        if ((g.ballX - cx) ** 2 + (g.ballY - cy) ** 2 < (Noid.BALL_R + 0.5) ** 2) {
          clear = false;
          break;
        }
      }
      if (!clear) {
        g.ballY = fromAbove ? (Noid.BRICK_TOP - Noid.BALL_R - 3) : (Noid.BRICK_TOP + 8 * 18 + Noid.BALL_R + 3);
      }
      const dx = tx - g.ballX;
      const dy = ty - g.ballY;
      const len = Math.sqrt(dx * dx + dy * dy) || 1;
      g.vx = (dx / len) * g.speed;
      g.vy = (dy / len) * g.speed;
    } else if (scenario === 2) {
      // Side wall near-horizontal / near-vertical
      const leftWall = rng() < 0.5;
      g.ballX = leftWall ? (Noid.BALL_R + 3) : (Noid.FIELD_W - Noid.BALL_R - 3);
      g.ballY = rng() < 0.5 ? (18 + rng() * 30) : (260 + rng() * 200);
      const deg = rng() < 0.5 ? (1 + rng() * 6) : (82 + rng() * 7);
      const rad = (deg * Math.PI) / 180;
      g.vx = (leftWall ? -1 : 1) * g.speed * Math.cos(rad);
      g.vy = (rng() < 0.5 ? 1 : -1) * g.speed * Math.sin(rad);
    } else {
      // Top wall
      g.ballX = Noid.BALL_R + 10 + rng() * (Noid.FIELD_W - 2 * Noid.BALL_R - 20);
      g.ballY = Noid.BALL_R + 3;
      const deg = rng() < 0.5 ? (1 + rng() * 6) : (20 + rng() * 60);
      const rad = (deg * Math.PI) / 180;
      g.vx = (rng() < 0.5 ? 1 : -1) * g.speed * Math.sin(rad);
      g.vy = -g.speed * Math.cos(rad);
    }
    Noid.enforceVelocity(g);
    lastPaddleHitTime = -1;
    const lastBrickDmgTime = {};

    const dt = 1 / 240;
    assert(g.speed * dt <= Noid.BALL_R * 0.5, "single substep invariant violated");
    let postContactSteps = 0;
    let sawContact = false;
    for (let stepIdx = 0; stepIdx < 24 && totalContacts < 100000; stepIdx++) {
      if (g.mode !== "play") break;
      const prevX = g.ballX;
      const prevY = g.ballY;
      const ev = Noid.step(g, dt, { left: false, right: false, targetX: null });
      simTime += dt;

      assert(isFinite(g.ballX) && isFinite(g.ballY) && isFinite(g.vx) && isFinite(g.vy), "non-finite state");
      if (g.mode === "play") {
        assert(g.ballX >= Noid.BALL_R - 0.01 && g.ballX <= Noid.FIELD_W - Noid.BALL_R + 0.01, `ballX out of bounds: ${g.ballX}`);
        assert(g.ballY >= Noid.BALL_R - 0.01, `ballY above top: ${g.ballY}`);
        assert(g.ballX !== prevX || g.ballY !== prevY, "ball stuck at same position");
      }

      const spd = Math.sqrt(g.vx * g.vx + g.vy * g.vy);
      assert(spd <= Noid.MAX_SPEED * 1.0001, `speed exceeded MAX_SPEED: ${spd}`);
      assert(spd <= g.speed * 1.0001, `speed exceeded g.speed: ${spd} > ${g.speed}`);

      if (ev.paddleContacts > 0) {
        assert(g.vy < 0, "vy must be < 0 after paddle contact");
        assert(g.ballY <= Noid.PADDLE_Y + Noid.PADDLE_H / 2, `paddle contact left ball below paddle centre: ${g.ballY}`);
        if (lastPaddleHitTime >= 0) {
          assert(simTime - lastPaddleHitTime >= Noid.PADDLE_COOLDOWN - 0.005, "double paddle contact within cooldown");
        }
        lastPaddleHitTime = simTime;
      }

      if (ev.brickContacts > 0 && ev.lastBrick) {
        const lb = ev.lastBrick;
        assert(g.vx * lb.nx + g.vy * lb.ny >= -1e-9, "velocity points into brick after contact");
        const hb = g.bricks[lb.idx];
        if (hb && hb.type !== 9) {
          if (lastBrickDmgTime[lb.idx] !== undefined) {
            assert(simTime - lastBrickDmgTime[lb.idx] >= 0.03 - 1e-9, `brick ${lb.idx} damaged twice within 0.03s`);
          }
          lastBrickDmgTime[lb.idx] = simTime;
        }
      }

      const stepContacts = ev.paddleContacts + ev.brickContacts + ev.wallContacts;
      if (stepContacts > 0 && g.mode === "play") {
        assert(Math.abs(g.vy) >= g.speed * minVySin - 1e-6, `|vy| too small after bounce: ${g.vy}`);
        sawContact = true;
        postContactSteps = 0;
      } else if (sawContact) {
        postContactSteps++;
      }

      for (let bi = 0; bi < g.bricks.length; bi++) {
        const br = g.bricks[bi];
        if (!br.alive) continue;
        const cx = Noid.clamp(g.ballX, br.x, br.x + br.w);
        const cy = Noid.clamp(g.ballY, br.y, br.y + br.h);
        const dx = g.ballX - cx;
        const dy = g.ballY - cy;
        const dist = Math.sqrt(dx * dx + dy * dy);
        assert(dist >= Noid.BALL_R - 0.5, `ball overlaps brick deeper than 0.5: dist=${dist}`);
      }

      paddleContacts += ev.paddleContacts;
      brickContacts += ev.brickContacts;
      wallContacts += ev.wallContacts;
      totalContacts = paddleContacts + brickContacts + wallContacts;
      if (sawContact && postContactSteps >= 2) break;
    }
  }
  const elapsedMs = Date.now() - tStart;
  assert(elapsedMs < 90000, `stress test too slow: ${elapsedMs}ms`);
  console.log(`STRESS: paddle=${paddleContacts} brick=${brickContacts} wall=${wallContacts} total=${totalContacts} elapsed=${elapsedMs}ms`);
});

// 4j. Blueprint pause test (pause from ready after life lost & pause during play)
check("sim (j) Blueprint pause/resume from ready & play", () => {
  const g = Noid.newGame(8);
  assert(Noid.pause(g) === false, "START screen should not be pausable");

  // Launch and lose 1 life -> ready with hasLaunched
  Noid.setPaddleTarget(g, Noid.PADDLE_W / 2);
  Noid.launch(g);
  for (let i = 0; i < 60 * 60; i++) {
    const ev = Noid.step(g, 1 / 60, { left: true, right: false, targetX: null });
    if (ev.lifeLost) break;
  }
  assert(g.mode === "ready" && g.hasLaunched && g.lives === 2, "expected ready after 1 life lost");

  // Pause from ready
  assert(Noid.pause(g) === true && Noid.isPaused(g), "pause from ready failed");
  assert(Noid.launch(g) === false, "launch must return false while paused");
  const snapPx = g.paddleX;
  const snapBx = g.ballX;
  const snapBy = g.ballY;
  const snapLives = g.lives;
  for (let i = 0; i < 5 * 60; i++) {
    const ev = Noid.step(g, 1 / 60, { left: false, right: false, targetX: 100 + (i % 200) });
    assert(!ev.paddleHit && !ev.brickHit && !ev.wallHit && !ev.lifeLost, "no events while paused");
  }
  assert(g.paddleX === snapPx && g.ballX === snapBx && g.ballY === snapBy && g.lives === snapLives, "state mutated while paused");

  assert(Noid.resume(g) === true && !Noid.isPaused(g), "resume from ready failed");
  assert(g.mode === "ready" && g.ballY === Noid.BALL_HELD_Y && g.vx === 0 && g.vy === 0 && g.lives === snapLives, "resume from ready did not restore held state");

  // Pause during play
  assert(Noid.launch(g) === true && g.mode === "play", "re-launch failed");
  Noid.step(g, 1 / 60, { left: false, right: false, targetX: null });
  const vx0 = g.vx;
  const vy0 = g.vy;
  const pxPlay = g.paddleX;
  const bxPlay = g.ballX;
  const byPlay = g.ballY;
  assert(Noid.pause(g) === true, "pause during play failed");
  for (let i = 0; i < 60; i++) {
    Noid.step(g, 1 / 60, { left: true, right: false, targetX: 300 });
  }
  assert(g.paddleX === pxPlay && g.ballX === bxPlay && g.ballY === byPlay && g.vx === vx0 && g.vy === vy0, "play state mutated while paused");
  assert(Noid.resume(g) === true && g.mode === "play" && g.vx === vx0 && g.vy === vy0, "resume during play did not restore vx/vy");
});

// 4k. Speed monotonic non-decreasing 1..40, strictly increasing until cap
check("sim (k) roundSpeed monotonic & cap", () => {
  let hitCap = false;
  let prev = Noid.roundSpeed(1);
  for (let r = 2; r <= 40; r++) {
    const cur = Noid.roundSpeed(r);
    assert(cur >= prev, `speed decreased at round ${r}: ${prev} -> ${cur}`);
    assert(cur <= Noid.MAX_SPEED, `speed exceeded MAX_SPEED at round ${r}: ${cur}`);
    if (!hitCap) {
      if (cur >= Noid.MAX_SPEED - 1e-9) hitCap = true;
      else assert(cur > prev, `speed not strictly increasing before cap at round ${r}`);
    }
    prev = cur;
  }
  assert(hitCap, "speed never reached MAX_SPEED by round 40");
});

// 4l. c6 Lower-capsule swept fix, balls[]/events schema, English, sweet-spot, aimAngle & stall watchdog
check("sim (l) c6 lower-capsule, balls[], events, English & watchdog", () => {
  const capR = Noid.PADDLE_H / 2;
  const pCy = Noid.PADDLE_Y + capR;
  const hitR = Noid.BALL_R + capR;

  // 1) Low glancing hit at pCy + 2 bounces cleanly upward with ballY <= pCy - hitR
  const g1 = Noid.newGame(10);
  g1.mode = "play";
  g1.paddleX = 240;
  g1.ballX = 240 + Noid.PADDLE_W / 2 - 1;
  g1.ballY = pCy + 2;
  g1.vx = -60;
  g1.vy = 290;
  Noid.enforceVelocity(g1);
  const ev1 = Noid.step(g1, 1 / 240, { left: false, right: false, targetX: null });
  assert(ev1.paddleHit && g1.vy < 0, "low glancing hit at pCy+2 must bounce upward");
  assert(g1.ballY <= pCy - hitR, `ballY must resolve <= pCy - hitR, got ${g1.ballY}`);

  // 1b) Side-cap sweep at pCy + capR + 2 with dist < hitR bounces cleanly upward
  const g1b = Noid.newGame(14);
  g1b.mode = "play";
  g1b.paddleX = 240;
  g1b.ballX = 240 + (Noid.PADDLE_W / 2 - capR) + 4;
  g1b.ballY = pCy + capR + 2;
  g1b.vx = -40;
  g1b.vy = 290;
  Noid.enforceVelocity(g1b);
  const ev1b = Noid.step(g1b, 1 / 240, { left: false, right: false, targetX: null });
  assert(ev1b.paddleHit && g1b.vy < 0, "side-cap sweep at pCy+capR+2 must bounce upward");
  assert(g1b.ballY <= pCy - hitR, `side-cap ballY must resolve <= pCy - hitR, got ${g1b.ballY}`);

  // 2) Already-missed ball strictly below capsule (prevY = pCy + hitR + 2) passes without snapping upward
  const g2 = Noid.newGame(11);
  g2.mode = "play";
  g2.paddleX = 240;
  g2.ballX = 240;
  g2.ballY = pCy + hitR + 2;
  g2.vx = 20;
  g2.vy = 295;
  Noid.enforceVelocity(g2);
  const ev2 = Noid.step(g2, 1 / 240, { left: false, right: false, targetX: null });
  assert(!ev2.paddleHit && g2.vy > 0, "already-missed ball must not snap upward");

  // 3) balls[] & events schema + sync
  assert(Array.isArray(g1.balls) && g1.balls.length === 1, "g.balls must have length 1");
  assert(g1.balls[0].x === g1.ballX && g1.balls[0].y === g1.ballY, "g.balls[0] out of sync");
  assert(Array.isArray(g1.events) && g1.events.some(e => e.type === "paddle_hit"), "g.events missing paddle_hit");

  // 4) Sweet spot tag at 0.35 <= |hit| <= 0.55 & English bounded
  const g3 = Noid.newGame(12);
  g3.mode = "play";
  g3.paddleX = 240;
  g3.ballX = 240 + 0.45 * (Noid.PADDLE_W / 2);
  g3.ballY = pCy - hitR + 1;
  g3.vx = 0;
  g3.vy = 300;
  Noid.enforceVelocity(g3);
  const ev3 = Noid.step(g3, 1 / 240, { left: false, right: true, targetX: null });
  assert(ev3.paddleHit, "sweet-spot hit expected");
  const ph = g3.events.find(e => e.type === "paddle_hit");
  assert(ph && ph.sweetSpot === true, "sweetSpot tag expected on 0.45 hit");

  // 5) Launch aim direction changes in ready & stall watchdog nudges after 12s
  const g4 = Noid.newGame(13);
  const aim0 = g4.aimAngle;
  Noid.step(g4, 0.05, { left: false, right: false, targetX: null });
  assert(g4.aimAngle !== aim0, "aimAngle should oscillate in ready");
  Noid.launch(g4);
  g4.stallTime = 12.1;
  g4.ballX = Noid.BALL_R + 1;
  g4.ballY = 300;
  g4.vx = -200;
  g4.vy = 200;
  Noid.enforceVelocity(g4);
  Noid.step(g4, 1 / 60, { left: false, right: false, targetX: null });
  assert(g4.stallTime < 1.0, "stall watchdog should reset stallTime after nudge");
});

// 4m. 3-ball multiball stress test (>= 100k contacts)
check("sim (m) 3-ball multiball stress >= 100k contacts", () => {
  let seed = 0x77771221;
  function rand() {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), seed | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }
  let totalContacts = 0;
  let trial = 0;
  const t0 = Date.now();
  while (totalContacts < 100000) {
    trial++;
    const g = Noid.newGame(trial);
    g.round = 1 + (trial % 12);
    g.bricks = Noid.buildBricks(g.round).bricks;
    g.mode = "play";
    g.hasLaunched = true;
    Noid.applyPowerup(g, "M");
    assert(g.balls.length === 3, "Split should create 3 balls");
    for (let bi = 0; bi < g.balls.length; bi++) {
      if (trial % 2 === 0) {
        g.balls[bi].x = 240 + (rand() * 50 - 25);
        g.balls[bi].y = Noid.PADDLE_Y - 10;
        const ang = (rand() * 1.0 - 0.5);
        g.balls[bi].vx = g.speed * Math.sin(ang);
        g.balls[bi].vy = g.speed * Math.cos(ang);
      } else {
        g.balls[bi].x = 60 + rand() * (Noid.FIELD_W - 120);
        g.balls[bi].y = Noid.BRICK_TOP + 6 * 18 + Noid.BALL_R + 6;
        const ang = (rand() * 1.2 - 0.6);
        g.balls[bi].vx = g.speed * Math.sin(ang);
        g.balls[bi].vy = -g.speed * Math.cos(ang);
      }
      Noid.enforceBallVelocity(g, g.balls[bi]);
    }
    Noid.syncBallsToTop(g);

    for (let s = 0; s < 3 && totalContacts < 100000; s++) {
      if (g.mode !== "play") break;
      const ev = Noid.step(g, 0.05, { left: false, right: false, targetX: null });
      for (let bi = 0; bi < g.balls.length; bi++) {
        const b = g.balls[bi];
        assert(isFinite(b.x) && isFinite(b.y) && isFinite(b.vx) && isFinite(b.vy), "multiball NaN");
        if (g.mode === "play") {
          assert(b.x >= Noid.BALL_R - 0.01 && b.x <= Noid.FIELD_W - Noid.BALL_R + 0.01, "multiball OOB X");
          assert(b.y >= Noid.BALL_R - 0.01, "multiball OOB Y");
        }
        const spd = Math.hypot(b.vx, b.vy);
        assert(spd <= Noid.MAX_SPEED * 1.0001, "multiball speed exceeded");
      }
      totalContacts += ev.paddleContacts + ev.brickContacts + ev.wallContacts;
    }
  }
  console.log(`MULTIBALL STRESS: contacts=${totalContacts} elapsed=${Date.now() - t0}ms`);
});

// 4n. Fuse chain-reaction, Slider non-overlap, Loop 2+ upgrade, 7 powerups & comboStep
check("sim (n) Fuse, Slider, Loop 2+, 7 power-ups & combo", () => {
  // Fuse chain-reaction
  const gf = Noid.newGame(20);
  gf.mode = "play";
  gf.bricks = [
    { x: 100, y: 100, w: 36, h: 14, row: 0, col: 0, type: 4, hp: 1, maxHp: 1, points: 75, minX: 100, maxX: 100, vx: 0, alive: true },
    { x: 140, y: 100, w: 36, h: 14, row: 0, col: 1, type: 4, hp: 1, maxHp: 1, points: 75, minX: 140, maxX: 140, vx: 0, alive: true },
    { x: 180, y: 100, w: 36, h: 14, row: 0, col: 2, type: 2, hp: 2, maxHp: 2, points: 100, minX: 180, maxX: 180, vx: 0, alive: true },
    { x: 140, y: 118, w: 36, h: 14, row: 1, col: 1, type: 9, hp: 999999, maxHp: 999999, points: 0, minX: 140, maxX: 140, vx: 0, alive: true },
    { x: 300, y: 200, w: 36, h: 14, row: 5, col: 5, type: 1, hp: 1, maxHp: 1, points: 50, minX: 300, maxX: 300, vx: 0, alive: true }
  ];
  Noid.damageBrick(gf, gf.bricks[0]);
  assert(!gf.bricks[0].alive && !gf.bricks[1].alive, "adjacent Fuse must chain-detonate");
  assert(gf.bricks[2].alive && gf.bricks[2].hp === 1, "Tough brick in 3x3 must take 1 HP damage");
  assert(gf.bricks[3].alive, "Steel must remain intact");

  // Slider non-overlap over 10s
  const gs = Noid.newGame(21);
  gs.bricks = Noid.buildBricks(5).bricks;
  gs.mode = "play";
  const sliders0 = gs.bricks.filter(b => b.type === 6).map(b => b.x);
  assert(sliders0.length >= 2, "R5 should have Sliders");
  for (let i = 0; i < 10 * 60; i++) {
    gs.balls[0].x = 240;
    gs.balls[0].y = 400;
    gs.balls[0].vx = 0;
    gs.balls[0].vy = -10;
    Noid.step(gs, 1 / 60, { left: false, right: false, targetX: 240 });
    for (let a = 0; a < gs.bricks.length; a++) {
      const ba = gs.bricks[a];
      if (!ba.alive || ba.type !== 6) continue;
      assert(ba.x >= 0 && ba.x + ba.w <= Noid.FIELD_W, "Slider OOB");
      for (let b = 0; b < gs.bricks.length; b++) {
        if (a === b || !gs.bricks[b].alive) continue;
        const bb = gs.bricks[b];
        const overlap = ba.x < bb.x + bb.w && ba.x + ba.w > bb.x && ba.y < bb.y + bb.h && ba.y + ba.h > bb.y;
        assert(!overlap, "Slider overlapped another brick");
      }
    }
  }
  const sliders1 = gs.bricks.filter(b => b.type === 6).map(b => b.x);
  assert(sliders1.some((x, idx) => Math.abs(x - sliders0[idx]) > 1), "Sliders should move");

  // Loop 2+ upgrade check
  const r1 = Noid.buildBricks(1).bricks;
  const r13 = Noid.buildBricks(13).bricks;
  assert(r13.filter(b => b.type === 2).length > r1.filter(b => b.type === 2).length, "Loop 2+ should upgrade Normal to Tough");

  // All 7 powerups + comboStep 1..8
  const gp = Noid.newGame(22);
  gp.mode = "play";
  Noid.applyPowerup(gp, "W"); assert(gp.paddleW > Noid.PADDLE_W, "Wide failed");
  Noid.applyPowerup(gp, "L"); assert(Noid.fireLaser(gp) && gp.bolts.length === 2, "Laser failed");
  Noid.applyPowerup(gp, "C"); assert(gp.timers.catch > 0, "Catch failed");
  Noid.applyPowerup(gp, "S"); assert(gp.speed < Noid.roundSpeed(1), "Slow failed");
  Noid.applyPowerup(gp, "F"); assert(gp.shieldActive === true, "Shield failed");
  Noid.applyPowerup(gp, "+"); assert(gp.lives === 4, "Extra life failed");
  Noid.applyPowerup(gp, "M"); assert(gp.balls.length === 3, "Multiball failed");

  for (let c = 1; c <= 10; c++) {
    const stepVal = Noid.bumpCombo(gp);
    assert(stepVal >= 1 && stepVal <= 8, "comboStep out of 1..8");
  }
  assert(gp.comboMult === 4, "comboMult should reach x4 at 10 hits");
});

// 4o. serializeState / deserializeState round-trip & corrupt input guard
check("sim (o) serializeState/deserializeState round-trip", () => {
  const g = Noid.newGame(99);
  Noid.launch(g);
  Noid.applyPowerup(g, "W");
  Noid.applyPowerup(g, "M");
  Noid.applyPowerup(g, "L");
  Noid.bumpCombo(g);
  Noid.bumpCombo(g);
  Noid.bumpCombo(g);
  g.bricks[0].hp = Math.max(0, g.bricks[0].hp - 1);
  if (g.bricks[0].hp === 0) g.bricks[0].alive = false;
  Noid.step(g, 1 / 60, { left: false, right: false, targetX: 250 });

  const snap = Noid.serializeState(g);
  const raw = JSON.stringify(snap);
  const g2 = Noid.deserializeState(JSON.parse(raw));
  assert(g2 !== null, "deserializeState returned null on valid snapshot");

  for (let i = 0; i < 60; i++) {
    Noid.step(g, 1 / 60, { left: false, right: false, targetX: g.balls[0].x });
    Noid.step(g2, 1 / 60, { left: false, right: false, targetX: g2.balls[0].x });
  }
  assert(g.score === g2.score && g.round === g2.round && g.lives === g2.lives, "deserialized score/round/lives diverged");
  assert(Math.abs(g.ballX - g2.ballX) < 1e-6 && Math.abs(g.ballY - g2.ballY) < 1e-6, "deserialized ball position diverged");
  assert(g.rngState === g2.rngState && g.combo === g2.combo, "deserialized RNG/combo diverged");

  assert(Noid.deserializeState(null) === null, "null should return null");
  assert(Noid.deserializeState({ version: 99 }) === null, "bad version should return null");
  assert(Noid.deserializeState({ version: 1, mode: "play", balls: "bad" }) === null, "corrupt state should return null");
});

// 5. Audio assets & Panel.qml QtMultimedia wiring
check("audio assets & wiring", () => {
  const musicTracks = [
    "audio/music/title.ogg",
    "audio/music/play_calm.ogg",
    "audio/music/play_drive.ogg",
    "audio/music/game_over.ogg"
  ];
  const sfxFiles = [
    "audio/sfx/paddle_hit.wav",
    "audio/sfx/wall_tick.wav",
    "audio/sfx/brick_hit_01.wav",
    "audio/sfx/brick_hit_02.wav",
    "audio/sfx/brick_hit_03.wav",
    "audio/sfx/brick_hit_04.wav",
    "audio/sfx/brick_hit_05.wav",
    "audio/sfx/brick_hit_06.wav",
    "audio/sfx/brick_hit_07.wav",
    "audio/sfx/brick_hit_08.wav",
    "audio/sfx/brick_tough.wav",
    "audio/sfx/brick_armored.wav",
    "audio/sfx/brick_steel.wav",
    "audio/sfx/brick_explode.wav",
    "audio/sfx/powerup_drop.wav",
    "audio/sfx/powerup_catch.wav",
    "audio/sfx/powerup_activate.wav",
    "audio/sfx/laser_pulse.wav",
    "audio/sfx/shield_bounce.wav",
    "audio/sfx/life_lost.wav",
    "audio/sfx/round_clear.wav",
    "audio/sfx/game_over_sfx.wav",
    "audio/sfx/ui_click.wav"
  ];

  const creditsPath = path.join(rootDir, "audio/CREDITS.md");
  assert(fs.existsSync(creditsPath) && fs.statSync(creditsPath).size > 0, "missing or empty audio/CREDITS.md");

  const panel = readText("Panel.qml");
  for (const rel of [...musicTracks, ...sfxFiles]) {
    const full = path.join(rootDir, rel);
    assert(fs.existsSync(full) && fs.statSync(full).size > 0, `missing or empty ${rel}`);
    assert(panel.includes(`Qt.resolvedUrl("${rel}")`), `Panel.qml missing Qt.resolvedUrl("${rel}")`);
  }
});


// 6. c13 playtest regression checks (mouse sweep English, caught-ball edge/mouse sync, laser/fuse/slider events, UI flush/trails)
check("c13 playtest regressions", () => {
  // Mouse sweep English & swept collision when setPaddleTarget precedes step()
  const gm = Noid.newGame(1301);
  Noid.launch(gm);
  gm.paddleX = 150; gm.paddleVx = 0;
  Noid.setPaddleTarget(gm, 260);
  Noid.step(gm, 1 / 60, { left: false, right: false, targetX: 260 });
  assert(gm.paddleVx > 100, "mouse sweep paddleVx must be > 100, got " + gm.paddleVx);

  // Caught ball syncs immediately on setPaddleTarget & clamps when Wide expires
  const gc = Noid.newGame(1302);
  Noid.launch(gc);
  Noid.applyPowerup(gc, "W");
  Noid.applyPowerup(gc, "C");
  gc.balls[0].caught = true; gc.balls[0].catchOffset = 48; gc.balls[0].catchTimer = 3.0;
  gc.timers.wide = 0.05;
  Noid.setPaddleTarget(gc, 180);
  assert(Math.abs(gc.ballX - (180 + 48)) < 1, "caught ball must move with setPaddleTarget");
  for (let i = 0; i < 6; i++) Noid.step(gc, 1 / 60, { left: false, right: false, targetX: 180 });
  assert(Math.abs(gc.balls[0].x - gc.paddleX) <= Noid.PADDLE_W / 2, "caught ball must clamp when Wide expires");

  // Extra life (+) at MAX_LIVES awards +500 bonus
  const gl = Noid.newGame(1303);
  gl.lives = Noid.MAX_LIVES;
  Noid.applyPowerup(gl, "+");
  assert(gl.lives === Noid.MAX_LIVES && gl.score === 500, "max-lives + capsule should award +500");

  // deserializeState enforces shieldActive/wide timer consistency
  const snap = Noid.serializeState(gm);
  snap.shieldActive = true; snap.timers.shield = 0;
  const restored = Noid.deserializeState(snap);
  assert(restored && restored.shieldActive === false, "shieldActive must be false when shield timer is 0");

  // Panel.qml flushes launch events (laser SFX) & clears ghost trails
  const panelSrc = readText("Panel.qml");
  assert(panelSrc.includes("function flushGameEvents()"), "Panel.qml missing flushGameEvents()");
  assert(panelSrc.includes("function clearTrails()"), "Panel.qml missing clearTrails()");
  const pmIdx = panelSrc.indexOf("id: playMouse");
  const pmBlock = panelSrc.slice(pmIdx, pmIdx + 1600);
  assert(pmBlock.includes("root.flushGameEvents()"), "playMouse must call root.flushGameEvents()");
});

// 7. c14 audio output regression: follow the live system default output via MediaDevices
check("c14 audio follows default output (MediaDevices)", () => {
  const src = readText("Panel.qml");
  assert(/\bMediaDevices\s*\{\s*id\s*:\s*mediaDevices\s*\}/.test(src), "Panel.qml must declare MediaDevices { id: mediaDevices }");
  function blocks(type) {
    const out = [];
    const re = new RegExp("\\b" + type + "\\s*\\{", "g");
    let m;
    while ((m = re.exec(src)) !== null) {
      let depth = 0, i = m.index + m[0].length - 1;
      for (; i < src.length; i++) {
        if (src[i] === "{") depth++;
        else if (src[i] === "}") { depth--; if (depth === 0) break; }
      }
      out.push(src.slice(m.index, i + 1));
    }
    return out;
  }
  const outs = blocks("AudioOutput");
  assert(outs.length === 2, "expected 2 AudioOutput items, got " + outs.length);
  for (const b of outs) {
    const id = (b.match(/id\s*:\s*(\w+)/) || [])[1] || "?";
    assert(/(^|[\s;{])device\s*:\s*mediaDevices\.defaultAudioOutput\b/.test(b), "AudioOutput " + id + " must bind device: mediaDevices.defaultAudioOutput");
  }
  const sfxs = blocks("SoundEffect");
  assert(sfxs.length === 23, "expected 23 SoundEffect items, got " + sfxs.length);
  for (const b of sfxs) {
    const id = (b.match(/id\s*:\s*(\w+)/) || [])[1] || "?";
    assert(/\baudioDevice\s*:\s*mediaDevices\.defaultAudioOutput\b/.test(b), "SoundEffect " + id + " must bind audioDevice: mediaDevices.defaultAudioOutput");
  }
});


// 8. c15 cracked-arcade tuning invariants (speed, keyboard paddle, drops/pity/combo, multiball cap, laser, synergy, save of 6 balls)
check("c15 cracked tuning invariants", () => {
  assert(Noid.BASE_SPEED >= 350 * 1.18 && Noid.BASE_SPEED <= 350 * 1.22, "BASE_SPEED should be ~+18-22% over c14 (350), got " + Noid.BASE_SPEED);
  assert(Noid.MAX_SPEED >= Noid.BASE_SPEED * 1.4, "MAX_SPEED must leave headroom for the round ramp");
  assert(Noid.roundSpeed(12) > Noid.roundSpeed(1) && Noid.roundSpeed(12) <= Noid.MAX_SPEED, "round ramp invalid");
  assert(Noid.KEY_PADDLE_SPEED >= Noid.PADDLE_SPEED * 1.2 && Noid.KEY_PADDLE_SPEED <= Noid.PADDLE_SPEED * 1.25 + 1e-9, "keyboard paddle should be ~+20-25%");
  assert(Noid.DROP_CHANCE >= 0.30 && Noid.DROP_CHANCE <= 0.35, "drop chance should be ~30-35%");
  assert(Noid.PITY_LIMIT <= 6 && Noid.PITY_LIMIT >= 4, "pity limit should be ~5-6 breaks");
  assert(Noid.MAX_CAPSULES <= 3, "active capsules must stay capped for readability");
  assert(Noid.MAX_BALLS === 6, "multiball cap should be 6");
  assert(Noid.LASER_COOLDOWN <= 0.3 && Noid.LASER_SPEED > 640, "laser should be snappier and faster");
  assert(Noid.CAPSULE_SPEED > 140, "capsules should fall faster");

  // Keyboard paddle travel over 0.5 s beats the old 520 px/s
  const gk = Noid.newGame(1501);
  Noid.launch(gk);
  gk.paddleX = 40;
  const kx0 = gk.paddleX;
  for (let i = 0; i < 30; i++) Noid.step(gk, 1 / 60, { right: true, left: false, targetX: null });
  assert(gk.paddleX - kx0 > 520 * 0.5 * 0.9, "keyboard paddle too slow: moved " + (gk.paddleX - kx0).toFixed(1));

  // Mouse stays 1:1
  const gm = Noid.newGame(1502);
  Noid.launch(gm);
  Noid.step(gm, 1 / 60, { targetX: 333 });
  assert(Math.abs(gm.paddleX - 333) < 1e-6, "mouse target must stay 1:1");

  // Multiball: 1 -> 3 -> 6, never above 6, fan-out angles distinct
  const gb = Noid.newGame(1503);
  Noid.launch(gb);
  Noid.applyPowerup(gb, "M");
  assert(gb.balls.length === 3, "first M should make 3 balls, got " + gb.balls.length);
  Noid.applyPowerup(gb, "M");
  assert(gb.balls.length === 6, "second M should stack to 6 balls, got " + gb.balls.length);
  Noid.applyPowerup(gb, "M");
  assert(gb.balls.length === 6, "M must cap at 6 balls, got " + gb.balls.length);
  const angs = gb.balls.map(b => Math.atan2(b.vx, -b.vy).toFixed(3));
  assert(new Set(angs).size >= 5, "multiball fan-out angles should be distinct: " + angs.join(","));
  for (const b of gb.balls) {
    const spd = Math.hypot(b.vx, b.vy);
    assert(Math.abs(spd - Noid.effectiveSpeed(gb)) < 0.5, "multiball speed drift " + spd);
  }

  // Saved 6-ball run restores
  const snap6 = Noid.serializeState(gb);
  const back6 = Noid.deserializeState(snap6);
  assert(back6 && back6.balls.length === 6, "deserialize must accept a 6-ball save");
  const snap7 = Noid.serializeState(gb);
  snap7.balls.push(Object.assign({}, snap7.balls[0]));
  assert(Noid.deserializeState(snap7) === null, "deserialize must reject more than 6 balls");

  // Laser: duration and cooldown
  const gl = Noid.newGame(1504);
  Noid.launch(gl);
  Noid.applyPowerup(gl, "L");
  assert(gl.timers.laser >= 14, "laser duration should be >= 14s");
  assert(Noid.fireLaser(gl) && gl.bolts.length === 2, "laser should fire twin bolts");
  assert(Math.abs(gl.laserCooldown - Noid.LASER_COOLDOWN) < 1e-9, "laser cooldown not applied");
  assert(Math.abs(gl.bolts[0].vy + Noid.LASER_SPEED) < 1e-9, "bolt speed mismatch");

  // Synergy: W + L + F + C coexist
  const gs = Noid.newGame(1505);
  Noid.launch(gs);
  Noid.applyPowerup(gs, "W");
  Noid.applyPowerup(gs, "L");
  Noid.applyPowerup(gs, "F");
  Noid.applyPowerup(gs, "C");
  Noid.applyPowerup(gs, "M");
  assert(gs.timers.wide > 0 && gs.paddleW > Noid.PADDLE_W, "Wide lost after complementary catches");
  assert(gs.timers.laser > 0, "Laser lost after complementary catches");
  assert(gs.timers.shield > 0 && gs.shieldActive, "Shield lost after complementary catches");
  assert(gs.timers.catch > 0, "Catch lost after complementary catches");
  assert(gs.balls.length === 3, "M after synergy should still split to 3");

  // Pity: with drops cleared every break, no gap exceeds PITY_LIMIT breaks
  const gp = Noid.newGame(1506);
  gp.mode = "play";
  let gap = 0, maxGap = 0, drops = 0;
  for (let i = 0; i < 600; i++) {
    gp.capsules = [];
    gp.comboMult = 1;
    const before = gp.pityCount;
    Noid.maybeDropCapsule(gp, 100, 100);
    if (gp.capsules.length > 0) { drops++; gap = 0; }
    else { gap++; maxGap = Math.max(maxGap, gap); }
    void before;
  }
  assert(maxGap < Noid.PITY_LIMIT, "pity failed: " + maxGap + " breaks without a drop");
  assert(drops / 600 > 0.3, "drop rate too low: " + (drops / 600).toFixed(3));

  // Combo payoff: x3/x4 combo raises drop rate
  function dropRate(mult) {
    const g = Noid.newGame(1507 + mult);
    g.mode = "play";
    let d = 0;
    for (let i = 0; i < 3000; i++) {
      g.capsules = [];
      g.comboMult = mult;
      Noid.maybeDropCapsule(g, 100, 100);
      if (g.capsules.length) d++;
    }
    return d / 3000;
  }
  const r1 = dropRate(1), r3 = dropRate(3), r4 = dropRate(4);
  assert(r3 > r1 + 0.03, "combo x3 should raise drop rate: " + r1.toFixed(3) + " -> " + r3.toFixed(3));
  assert(r4 > r3, "combo x4 should raise drop rate beyond x3");

  // Capsule screen cap
  const gc = Noid.newGame(1508);
  gc.mode = "play";
  for (let i = 0; i < 50; i++) { gc.pityCount = 99; Noid.maybeDropCapsule(gc, 100, 100); }
  assert(gc.capsules.length <= Noid.MAX_CAPSULES, "capsule cap exceeded");

  // Endgame momentum starts at <= 4 breakable bricks
  const gt = Noid.newGame(1509);
  gt.mode = "play";
  const breakable = gt.bricks.filter(b => b.alive && b.type !== 9 && b.type !== 5);
  for (let i = 4; i < breakable.length; i++) breakable[i].alive = false;
  assert(Noid.remainingBreakableCount(gt.bricks) === 4, "setup");
  assert(Noid.effectiveSpeed(gt) > Noid.roundSpeed(gt.round) * 1.05, "endgame boost missing at 4 bricks");
  breakable[4].alive = true;
  assert(Noid.remainingBreakableCount(gt.bricks) === 5, "setup 5");
  assert(Math.abs(Noid.effectiveSpeed(gt) - Noid.roundSpeed(gt.round)) < 1e-6, "endgame boost should not apply at 5 bricks");

  // Trails cover all 6 balls
  const panel = readText("Panel.qml");
  assert(panel.includes("root.trailSlots * 6"), "trail buffers must cover 6 balls");
  assert(panel.includes('buildTag: "0.2.0-c16"'), "build tag not c15");
});


// 9. c16 arena edges and mouse-play close guard
check("c16 clean arena edges and mouse-play close guard", () => {
  const panel = readText("Panel.qml");
  assert(panel.includes('buildTag: "0.2.0-c16"'), "build tag not c16");
  assert(panel.includes("id: arenaClip"), "arenaClip missing");
  assert(/id: arenaClip[\s\S]{0,180}clip: true/.test(panel), "arenaClip must clip paddle and ball");
  assert(!panel.includes("ox + 1 * k, railY"), "combo rail still drawn inside the left wall");
  assert(!panel.includes("ox + fw - 7 * k, railY"), "combo rail still drawn inside the right wall");
  assert(panel.includes("leftGx"), "combo gauges must sit in the side gutters");
  assert(!panel.includes("lineWidth = 4"), "stacked 4px arena frame still present");
  assert(/border\.width: 0/.test(panel), "fieldItem still draws its own border");
  assert(panel.includes('if (!root.showTitle && root.mode !== "over") return'), 'outside click must not close during a run');
  assert(panel.includes("mouse.button !== Qt.LeftButton"), "non-left outside clicks must not close");
});


// 10. c16 beta: wall-gap visuals stay aligned, HUD does not overlap
check("c16 beta wall-gap alignment and HUD clutter", () => {
  const panel = readText("Panel.qml");
  assert(panel.includes("readonly property real wallShift: x - rawX"), "paddle wallShift missing");
  assert(panel.includes("paddleItem.wallShift * boltFade"), "laser bolts must follow the drawn barrels near the paddle");
  assert(panel.includes("eb.caught ? paddleItem.wallShift : 0"), "caught extra balls must follow the drawn paddle");
  assert(panel.includes("aimCaught ? paddleItem.wallShift : 0"), "caught-ball aim line must follow the drawn ball");
  assert(panel.includes('objectName: "powerupStrip"'), "power-up pills must sit in the field strip");
  assert(panel.includes("readonly property bool compact: width < 560"), "narrow HUD must drop labels before items overlap");
});

console.log(`${passed}/${total} checks passed`);
if (passed !== total) {
  process.exit(1);
}
