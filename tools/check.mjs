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
  const proofLogs = [
    "quattronoid: build 0.2.0-c3",
    "quattronoid: input key ok",
    "quattronoid: input mouse ok",
    "quattronoid: launch",
    "quattronoid: life lost"
  ];
  for (const s of proofLogs) {
    assert(panel.includes(s), `Panel.qml missing proof log: ${s}`);
  }
  const plainMatches = panel.match(/textFormat:\s*Text\.PlainText/g) || [];
  assert(plainMatches.length >= 2, "Panel.qml needs >= 2 Text.PlainText");
});

const { Rounds, Noid } = loadEngine();

// 3. Rounds
check("rounds validation", () => {
  assert(Rounds.count() === 12, `expected 12 rounds, got ${Rounds.count()}`);
  const seen = new Set();
  for (let i = 0; i < 12; i++) {
    const r = Rounds.getRound(i);
    assert(typeof r.name === "string" && r.name.length > 0, `round ${i} missing name`);
    assert(Array.isArray(r.rows) && r.rows.length > 0 && r.rows.length <= 8, `round ${i} bad row count`);
    let breakable = 0;
    for (const row of r.rows) {
      assert(row.length === 12, `round ${i} row length !== 12`);
      assert(/^[.129]{12}$/.test(row), `round ${i} invalid chars in row: ${row}`);
      for (const ch of row) {
        if (ch === "1" || ch === "2") breakable++;
      }
    }
    assert(breakable >= 1, `round ${i} has no breakable bricks`);
    const sig = r.rows.join("|");
    assert(!seen.has(sig), `round ${i} duplicate layout`);
    seen.add(sig);
  }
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

// 4c. Tracking paddle for 120s across rounds
check("sim (c) tracking paddle 120s", () => {
  const g = Noid.newGame(3);
  Noid.launch(g);
  let bricksBroken = 0;
  let cleared = 0;
  for (let i = 0; i < 120 * 60; i++) {
    if (Noid.isHeld(g)) Noid.launch(g);
    const ev = Noid.step(g, 1 / 60, { left: false, right: false, targetX: g.ballX });
    if (ev.brickHit) bricksBroken++;
    if (ev.roundCleared) cleared++;
  }
  assert(g.lives === 3, `expected 3 lives, got ${g.lives}`);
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

console.log(`${passed}/${total} checks passed`);
if (passed !== total) {
  process.exit(1);
}
