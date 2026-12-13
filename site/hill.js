// The living hill: the Reaper OS wallpaper, drawn the same way the desktop
// draws it (quickshell/Scene.qml), from the same art (art/graveyard.py).
// One 12 fps clock, whole art pixels, no smoothing. The pointer and the
// page's scroll move the layers in parallax, and the reaper leaves the hill
// to follow you down and across the page.
"use strict";

const FPS = 12;
const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
const $ = (s) => document.querySelector(s);

function load(src) {
  return new Promise((ok, no) => {
    const i = new Image();
    i.onload = () => ok(i);
    i.onerror = no;
    i.src = src;
  });
}

// Which hill fits the visitor's clock, like the desktop's own Mode.qml.
function phaseNow(d = new Date()) {
  const m = d.getHours() * 60 + d.getMinutes();
  const near = (a, b) => Math.min(Math.abs(a - b), 1440 - Math.abs(a - b)) < 45;
  if (near(m, 360)) return "dawn";
  if (near(m, 1080)) return "dusk";
  return m >= 360 && m < 1080 ? "day" : "night";
}
const DIRS = { night: "scene", day: "scene-day", dusk: "scene-dusk", dawn: "scene-dawn" };
// The hill keeps the desktop's seasons: by the month, as on Reaper OS.
const season = (() => { const m = new Date().getMonth(); return m < 2 || m === 11 ? "winter" : m < 5 ? "spring" : m < 8 ? "summer" : "autumn"; })();
const winter = season === "winter";
// The weather on the hill: on Reaper OS it comes from outside; here you pick it.
let weather = "";   // "" | rain | storm | fog | snow
const wet = () => weather === "rain" || weather === "storm";
// At rest he feels the weather: hunched in the rain, breath showing in the snow.
const outside = () => wet() ? "rain" : (weather ? weather === "snow" : winter) ? "snow" : "idle";

const scenes = {};
async function loadScene(phase) {
  if (scenes[phase]) return scenes[phase];
  const dir = "assets/" + DIRS[phase] + "/";
  const meta = await (await fetch(dir + "scene.json")).json();
  // Another season swaps in its own tree, grass and falling leaves.
  const sp = meta.seasons && meta.seasons[season];
  const file = {};
  if (sp) {
    meta.layers = meta.layers.map((l) => (sp.layers[l.name] ? Object.assign({}, l, sp.layers[l.name]) : l));
    meta.leaves = sp.leaves;
    if (sp.leaf) file.leaf = sp.leaf;
  }
  meta.layers.forEach((l) => { file[l.name] = l.file || l.name; });
  const names = new Set(meta.layers.map((l) => l.name));
  ["sparkle", "bird", "leaf", "lantern", "keepsake-flower", "fire-candle", "fire-candles", "fire-window", "bolts"].forEach((n) => names.add(n));
  if (meta.veil) ["light", "heavy", "flash"].forEach((v) => { names.add("veil-" + v); file["veil-" + v] = meta.veil[v]; });
  const img = {};
  await Promise.all([...names].map(async (n) => { try { img[n] = await load(dir + (file[n] || n) + ".png"); } catch (e) {} }));
  scenes[phase] = { meta, img };
  return scenes[phase];
}

// The reaper's sprite sheets, with his two eye pixels found in every frame so
// they can look your way.
const reaper = { sheets: {}, eyes: {}, cell: [72, 60], moods: {} };
async function loadReaper() {
  const info = await (await fetch("assets/reaper/reaper.json")).json();
  reaper.cell = info.cell;
  reaper.moods = info.moods;
  await Promise.all(Object.keys(info.moods).map(async (m) => {
    const im = await load("assets/reaper/reaper-" + m + ".png");
    const c = document.createElement("canvas");
    c.width = im.width; c.height = im.height;
    const g = c.getContext("2d");
    g.drawImage(im, 0, 0);
    const data = g.getImageData(0, 0, c.width, c.height);
    const [cw, ch] = info.cell;
    const eyes = [];
    for (let f = 0; f < info.moods[m].frames; f++) {
      const found = [];
      for (let y = 0; y < ch; y++) for (let x = 0; x < cw; x++) {
        const i = (y * c.width + f * cw + x) * 4;
        const [r, gg, b, a] = data.data.slice(i, i + 4);
        if (a > 0 && r === 232 && gg === 128 && b === 63) found.push([x, y]);
      }
      // Each eye is a 2x2 ember: three rust pixels and a bright one at the
      // lower right. Only a frame with exactly two of them side by side gets
      // moving eyes; the hood between them is the colour that fills the gap.
      if (found.length === 2 && found[0][1] === found[1][1]) {
        const px = (x, y) => { const i = (y * c.width + f * cw + x) * 4; return [data.data[i], data.data[i + 1], data.data[i + 2], data.data[i + 3]]; };
        const [a, b] = found;
        const hood = px((a[0] + b[0]) >> 1, a[1]);
        const both = [a, b].map(([hx, hy]) => {
          const cells = [];
          for (let dy = -1; dy <= 0; dy++) for (let dx = -1; dx <= 0; dx++) {
            const p = px(hx + dx, hy + dy);
            if (p[0] > 150 && p[3] > 0) cells.push([dx, dy, `rgb(${p[0]},${p[1]},${p[2]})`]);
          }
          return { x: hx, y: hy, cells };
        });
        g.fillStyle = `rgba(${hood[0]},${hood[1]},${hood[2]},${hood[3] / 255})`;
        for (const e of both) for (const [dx, dy] of e.cells) g.fillRect(f * cw + e.x + dx, e.y + dy, 1, 1);
        eyes.push(both);
      } else eyes.push(null);
    }
    reaper.sheets[m] = c;
    reaper.eyes[m] = eyes;
  }));
}

function drawReaper(g, mood, seconds, x, y, look) {
  const sheet = reaper.sheets[mood] || reaper.sheets.idle;
  const anim = reaper.moods[mood] || reaper.moods.idle;
  const [cw, ch] = reaper.cell;
  const f = Math.floor(seconds * anim.fps) % anim.frames;
  g.drawImage(sheet, f * cw, 0, cw, ch, x, y, cw, ch);
  const eyes = (reaper.eyes[mood] || [])[f];
  if (eyes) for (const e of eyes) for (const [dx, dy, col] of e.cells) {
    g.fillStyle = col;
    g.fillRect(x + e.x + dx + look[0], y + e.y + dy + look[1], 1, 1);
  }
}

// The pixel font from the lock screen: 4x6 cells, a row for each tone.
const FONT = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:'-?!/";
let fontImg = null;
// Pixel text at the largest whole scale that fits its box, so a phone gets
// smaller letters instead of squashed ones.
function fitPixels() {
  document.querySelectorAll("canvas[data-pixel]").forEach((c) => {
    const text = c.dataset.pixel, k0 = Number(c.dataset.k || 6), row = Number(c.dataset.row || 0);
    // How wide the box lets it be: measured on one line, at full size.
    if (c.dataset.lines !== "1") pixelText(c, [text], row, k0), (c.dataset.lines = "1");
    c.style.width = "";
    const room = c.getBoundingClientRect().width;
    if (!room) return;
    const fit = (cols) => Math.min(k0, Math.max(1, Math.floor(room / (cols * 4) + 0.001)));
    let lines = [text];
    // A long heading on a narrow screen breaks onto two lines rather than shrink to a whisper.
    if (fit(text.length) < Math.min(k0, 4) && text.includes(" ")) {
      const words = text.split(" ");
      let best = null;
      for (let i = 1; i < words.length; i++) {
        const two = [words.slice(0, i).join(" "), words.slice(i).join(" ")];
        const w = Math.max(two[0].length, two[1].length);
        if (!best || w < best.w) best = { two, w };
      }
      if (fit(best.w) > fit(text.length)) lines = best.two;
    }
    if (lines.length > 1) pixelText(c, lines, row, k0), (c.dataset.lines = "2");
    const cols = Math.max(...lines.map((l) => l.length));
    c.style.width = `${fit(cols) * cols * 4}px`;
  });
}

function pixelText(canvas, text, row, k) {
  const lines = (Array.isArray(text) ? text : [text]).map((l) => l.toUpperCase());
  const cols = Math.max(...lines.map((l) => l.length));
  canvas.width = cols * 4 * k;
  canvas.height = (lines.length * 6 + (lines.length - 1) * 2) * k;
  const g = canvas.getContext("2d");
  g.imageSmoothingEnabled = false;
  lines.forEach((s, y) => [...s].forEach((ch, i) => {
    const at = Math.max(0, FONT.indexOf(ch));
    g.drawImage(fontImg, at * 4, row * 6, 4, 6, i * 4 * k, y * 8 * k, 4 * k, 6 * k);
  }));
}

// ---- the hill ----
const view = $("#hill");
const vg = view.getContext("2d");
const art = document.createElement("canvas");
const ag = art.getContext("2d");
let scene = null;
let phase = phaseNow();
let tick = 0;
let parallax = 0, aim = 0;          // -1..1, eased toward the pointer
let pointer = [innerWidth / 2, innerHeight / 3];
let k = 1, ox = 0, oy = 0;
// Keepsakes on the hill: a few to start, and a candle for every click on it.
const gifts = { flowers: 4, candles: 2 };

function layout() {
  const m = scene ? scene.meta : { width: 512, height: 270, visible: 480 };
  const dpr = Math.min(devicePixelRatio || 1, 2);
  // The canvas's own box, not the window: on a phone the window grows and
  // shrinks with the address bar, and the hill shouldn't jump when it does.
  const w = Math.round((view.clientWidth || innerWidth) * dpr), h = Math.round((view.clientHeight || innerHeight) * dpr);
  if (scene && w === view.width && h === view.height && art.width === m.width) return;
  view.width = w;
  view.height = h;
  k = Math.max(1, Math.ceil(Math.max(view.width / m.visible, view.height / m.height)));
  ox = Math.round((view.width - m.width * k) / 2);
  oy = Math.round((view.height - m.height * k) / 2);
  art.width = m.width; art.height = m.height;
}

function drawHill(inScene) {
  const m = scene.meta, im = scene.img;
  const sec = tick / FPS;
  const shift = (d) => -Math.round(parallax * d / 2);
  const zOf = (name) => m.layers.findIndex((l) => l.name === name);
  ag.clearRect(0, 0, m.width, m.height);
  // Things drawn just above a given layer.
  const above = {};
  const put = (after, fn) => { const z = zOf(after); (above[z] = above[z] || []).push(fn); };

  // Weather: an overcast in dither behind the ruins (pale for a frame when
  // lightning strikes, with a forked bolt), the moon and stars hidden, crows in the trees.
  const flash = weather === "storm" && !reduced && (tick % 137 === 0 || tick % 137 === 3);
  const cover = !weather ? "" : flash ? "flash" : "heavy";
  const clouded = !!cover;
  const hidden = clouded ? new Set(["moon", "sun", "stars"]) : new Set();
  if (cover && m.veil && im["veil-" + cover]) put(m.layers[zOf(m.veil.under) - 1].name, () => {
    ag.fillStyle = ag.createPattern(im["veil-" + cover], "repeat");
    ag.fillRect(0, 0, m.width, m.height);
  });
  // And the bolt itself, behind the ruins, one of three in turn.
  const strike = tick % 137, which = Math.floor(tick / 137) % ((m.bolts && m.bolts.n) || 1);
  if (weather === "storm" && !reduced && m.bolts && im.bolts && strike <= 3 && strike !== 2)
    put(m.layers[zOf(m.bolts.under) - 1].name, () => {
      const B = m.bolts, d = m.layers[zOf(B.under)].depth;
      ag.drawImage(im.bolts, which * B.w, 0, B.w, B.h, B.x[which] + shift(d), 0, B.w, B.h);
    });
  if (weather === "fog" && im["fog-mid"]) put("ground", () => {
    const L = m.layers[zOf("fog-mid")], d = ((Math.floor(sec * 5) % L.w) + L.w) % L.w;
    ag.drawImage(im["fog-mid"], -d + shift(26), L.y + 36);
    ag.drawImage(im["fog-mid"], L.w - d + shift(26), L.y + 36);
  });
  const drop = (r) => () => {
    const t = ((sec / (m.loop / FPS)) * r.cycles + r.phase) % 1;
    const fall = Math.min(1, r.lands ? t / 0.88 : t), fy = -12 + (r.land + 12) * fall;
    const x = Math.round(r.x0 + m.rain_wind * (fy + 12)) + shift(r.depth), y = Math.round(fy);
    if (r.lands && t >= 0.88) {
      const late = t >= 0.94;
      ag.fillStyle = m.rain_colors[2];
      ag.fillRect(x - (late ? 2 : 1), y - (late ? 1 : 2), 1, 1);
      ag.fillRect(x + (late ? 2 : 1), y - (late ? 1 : 2), 1, 1);
      return;
    }
    ag.fillStyle = m.rain_colors[r.col];
    ag.fillRect(x - 1, y - r.len, 1, Math.ceil(r.len / 2));
    ag.fillRect(x, y - Math.floor(r.len / 2), 1, Math.floor(r.len / 2));
  };

  if (!clouded) for (const s of m.sparkles || []) put(m.layers[1].name, () => {
    const step = Math.floor((sec / 8 + s.phase) * 10) % 10;
    if (im.sparkle) ag.drawImage(im.sparkle, (step < 5 ? step : 0) * 7, 0, 7, 7, s.x - 3 + shift(1), s.y - 3, 7, 7);
  });
  if (inScene && m.reaper) put(m.reaper_after, () => drawReaper(ag, hero.mood, sec, m.reaper.x + shift(m.reaper.depth), m.reaper.y, hero.look));
  if (!wet()) for (const b of m.birds || []) put(m.bird.after, () => {
    const sp = m.bird, loop = m.loop / FPS;
    const t = (sec / loop + b.phase) % 1;
    const ax = b.x0 + b.dx * t, px = b.left ? m.width - ax : ax;
    if (px <= -sp.w || px >= m.width || !im.bird) return;
    const gliding = ((sec / 2 + b.phase) % 1) < b.glide;
    const beat = gliding ? 1 : Math.floor(sec * b.flap) % sp.frames;
    const y = Math.round(b.y0 + b.dy * t + b.bob * Math.sin(2 * Math.PI * t * 5));
    ag.save();
    if (b.left) { ag.translate(Math.round(px) + shift(sp.depth) + sp.w, y); ag.scale(-1, 1); }
    else ag.translate(Math.round(px) + shift(sp.depth), y);
    ag.drawImage(im.bird, beat * sp.w, 0, sp.w, sp.h, 0, 0, sp.w, sp.h);
    ag.restore();
  });
  // His lantern by his feet after dark, and the keepsakes you've left.
  const lamp = m.lantern;
  if (lamp && inScene && (phase === "night" || phase === "dusk") && im.lantern) put(lamp.after, () => {
    const look = lamp.seq[tick % lamp.seq.length];
    ag.drawImage(im.lantern, look * lamp.w, 0, lamp.w, lamp.h, lamp.x + shift(lamp.depth), lamp.y, lamp.w, lamp.h);
  });
  const keeps = m.keepsakes;
  if (keeps) put(keeps.after, () => {
    keeps.flowers.slice(0, gifts.flowers).forEach((f, i) => {
      if (im["keepsake-flower"]) ag.drawImage(im["keepsake-flower"], (i % keeps.flower.kinds) * keeps.flower.w, 0, keeps.flower.w, keeps.flower.h, f.x + shift(keeps.depth), f.y, keeps.flower.w, keeps.flower.h);
    });
    const kind = m.fire.candle;
    keeps.candles.slice(0, gifts.candles).forEach((c, i) => {
      const look = kind.seq[(tick + i * 5) % kind.seq.length];
      if (im["fire-candle"]) ag.drawImage(im["fire-candle"], look * kind.w, 0, kind.w, kind.h, c.x + shift(keeps.depth), c.y, kind.w, kind.h);
    });
  });
  for (const fl of m.flames || []) put(fl.after, () => {
    const kind = m.fire[fl.kind], src = im["fire-" + fl.kind];
    if (!src) return;
    const look = kind.seq[(tick + fl.phase) % kind.seq.length];
    ag.drawImage(src, look * kind.w, 0, kind.w, kind.h, fl.x + shift(fl.depth), fl.y, kind.w, kind.h);
  });
  for (const e of m.embers || []) put(e.after, () => {
    const t = ((sec / (m.loop / FPS)) * e.cycles + e.phase) % 1, u = t / 0.7;
    if (t >= 0.7) return;
    ag.fillStyle = m.ember_colors[u < 0.35 ? 0 : u < 0.7 ? 1 : 2];
    ag.fillRect(Math.round(e.x0 + e.sway * Math.sin(2 * Math.PI * (u * 1.5 + e.phase))) + shift(e.depth), Math.round(e.y0 - e.rise * u), 1, 1);
  });
  const flake = (f) => () => {
    const t = ((sec / (m.loop / FPS)) * f.cycles + f.phase) % 1;
    ag.fillStyle = m.snow_colors[f.col];
    ag.fillRect(Math.round(f.x0 + f.drift * t + f.sway * Math.sin(2 * Math.PI * (t * 4 + f.phase))) + shift(f.depth),
                Math.round(-4 + (m.height + 8) * t), f.size, f.size);
  };
  const front = [];
  if ((weather ? weather === "snow" : winter) && m.snow) for (const f of m.snow) f.after === "front" ? front.push(flake(f)) : put(f.after, flake(f));
  if (wet() && m.rain) for (const r of m.rain) r.after === "front" ? front.push(drop(r)) : put(r.after, drop(r));

  m.layers.forEach((L, i) => {
    const src = hidden.has(L.name) ? null : im[L.name];
    if (src) {
      const frames = L.frames || 1;
      if (frames > 1) {
        const f = Math.floor(sec * L.fps) % frames;
        ag.drawImage(src, f * L.w, 0, L.w, L.h, shift(L.depth), L.y, L.w, L.h);
      } else if (L.scroll) {
        const d = ((Math.floor(sec * L.scroll) % L.w) + L.w) % L.w;
        ag.drawImage(src, -d + shift(L.depth), L.y);
        ag.drawImage(src, L.w - d + shift(L.depth), L.y);
      } else ag.drawImage(src, shift(L.depth), L.y);
    }
    (above[i] || []).forEach((fn) => fn());
  });
  front.forEach((fn) => fn());
  for (const l of m.leaves || []) {
    const t = ((sec / (m.loop / FPS)) * l.cycles + l.phase) % 1;
    if (t >= 0.97 || !im.leaf) continue;
    const turn = Math.floor(t * l.spin * 16) % 4;
    ag.drawImage(im.leaf, turn * 4, 0, 4, 3,
      Math.round(l.x0 + l.drift * t + l.sway * Math.sin(2 * Math.PI * t * 3)) + shift(m.leaves_depth),
      Math.round(l.y0 + l.fall * t + 4 * Math.sin(2 * Math.PI * t * 2)), 4, 3);
  }
  vg.imageSmoothingEnabled = false;
  vg.clearRect(0, 0, view.width, view.height);
  vg.drawImage(art, ox, oy, m.width * k, m.height * k);
}

// ---- the reaper who follows you ----
// At the top he stands on the hill. Scroll and he lifts off it and floats
// beside whatever you're reading, down the page and, in the graveyard walk,
// across it. Each part of the page has his mood for it (data-mood).
const fly = $("#reaper");
const fg = fly.getContext("2d");
const hero = { mood: "idle", look: [0, 0], x: 0, y: 0, s: 1, vx: 0, vy: 0, vs: 0, poked: 0, sec: null };

function sectionMood() {
  const mid = innerHeight * 0.5;
  let best = null, bestD = Infinity, curD = Infinity;
  // The graves only lend the walk their mood; he follows the walk itself.
  for (const el of document.querySelectorAll("[data-mood]:not(.grave)")) {
    const r = el.getBoundingClientRect();
    if (r.bottom < 0 || r.top > innerHeight) continue;
    const d = Math.abs((r.top + r.bottom) / 2 - mid);
    if (el === hero.sec) curD = d;
    if (d < bestD) { bestD = d; best = el; }
  }
  // He stays with the part he's beside until another is clearly nearer,
  // so he doesn't flit back and forth between two halfway through.
  if (curD < Infinity && best !== hero.sec && curD - bestD < innerHeight * 0.12) best = hero.sec;
  hero.sec = best;
  return best;
}

function stepReaper(dt) {
  const m = scene.meta;
  const [cw, ch] = reaper.cell;
  const dpr = view.width / innerWidth;
  // Where he stands on the hill, in page pixels.
  const hillX = (ox + (m.reaper.x - Math.round(parallax * m.reaper.depth / 2)) * k) / dpr;
  const hillY = (oy + m.reaper.y * k) / dpr;
  const hillS = k / dpr;
  const p = Math.min(1, scrollY / (innerHeight * 0.7));
  const ease = p * p * (3 - 2 * p);
  // Where he floats once you've scrolled: beside the part you're reading.
  const sec = sectionMood();
  const narrow = innerWidth < 720;
  const s = narrow ? 1 : Math.max(2, Math.min(4, Math.round(innerWidth / 360)));
  let tx = innerWidth - cw * s - 12, ty = innerHeight * 0.5 - ch * s / 2;
  let mood = "idle";
  if (sec) {
    mood = sec.dataset.mood;
    const r = sec.getBoundingClientRect();
    const side = sec.dataset.side === "left" ? "left" : "right";
    ty = Math.max(8, Math.min(innerHeight - ch * s - 8, r.top + 24));
    if (sec.dataset.follow === "x") {
      // The graveyard walk: he drifts along with the grave in the middle.
      const g = sec.querySelector(".grave.near");
      // He walks beside the grave nearest the middle, standing on its ground line.
      const st = g && g.querySelector(".stone");
      if (st) { const gr = st.getBoundingClientRect(); tx = gr.right + 6; ty = gr.bottom - ch * s; }
    } else tx = side === "left" ? 12 : innerWidth - cw * s - 12;
    if (narrow) {
      // On a phone the text runs edge to edge, so he keeps to the gaps:
      // standing on top of the part you're reading, or just under it, and
      // otherwise only his hood peeks up from the bottom corner.
      if (sec.dataset.follow === "x") {
        // Beside the stone in the middle, on its ground line.
        const st = sec.querySelector(".grave.near .stone");
        const gr = st && st.getBoundingClientRect();
        tx = Math.min(innerWidth - cw * s - 4, gr ? gr.right - 8 : tx);
        ty = gr ? gr.bottom - ch * s : innerHeight * 0.86 - ch * s;
      } else {
        tx = innerWidth - cw * s - 12;
        if (r.top - ch * s > 8) ty = r.top - ch * s + 6;
        else if (r.bottom + 8 + ch * s < innerHeight) ty = r.bottom + 8;
        else ty = innerHeight - Math.round(ch * s * 0.42);
      }
    }
  }
  if (Date.now() < hero.poked) mood = "excited";
  hero.mood = ease < 0.02 ? (Date.now() < hero.poked ? "excited" : outside()) : mood;
  // He glides: a spring with no bounce, so he eases off, travels and settles
  // instead of jumping, and crossing the page he lifts into a low arc.
  // It runs every screen frame; only his drawing keeps the art's 12 a second.
  const bob = reduced ? 0 : Math.sin(clock * 2) * 3 * ease;
  const goalX = hillX + (tx - hillX) * ease;
  const arc = reduced ? 0 : Math.min(innerHeight * 0.12, Math.abs(goalX - hero.x) * 0.18) * ease;
  const goalY = hillY + (ty - hillY) * ease + bob - arc;
  const goalS = hillS + (s - hillS) * ease;
  if (reduced || hero.x < -9000 || ease < 0.02) {
    // Standing on the hill (or no motion wanted): he is exactly where he stands.
    hero.x = goalX; hero.y = goalY; hero.s = goalS; hero.vx = hero.vy = hero.vs = 0;
  } else {
    const w = 9, n = Math.max(1, Math.ceil(dt / 0.008)), h = dt / n;
    for (let i = 0; i < n; i++) {
      hero.vx += (w * w * (goalX - hero.x) - 2 * w * hero.vx) * h; hero.x += hero.vx * h;
      hero.vy += (w * w * (goalY - hero.y) - 2 * w * hero.vy) * h; hero.y += hero.vy * h;
      hero.vs += (w * w * (goalS - hero.s) - 2 * w * hero.vs) * h; hero.s += hero.vs * h;
    }
  }
  // His eyes find your pointer: a pixel left, right, up or down.
  const ex = hero.x + 35 * hero.s, ey = hero.y + 19 * hero.s;
  const dx = pointer[0] - ex, dy = pointer[1] - ey;
  hero.look = [Math.abs(dx) > 30 ? Math.sign(dx) : 0, Math.abs(dy) > 60 ? Math.sign(dy) : 0];
  return ease;
}

// Where he is moves every screen frame (a transform, nothing redrawn); his
// picture is drawn at its own size 12 times a second and scaled up whole by
// the browser, pixelated.
function placeFlying(ease) {
  const on = ease >= 0.02;
  fly.style.display = on ? "block" : "none";
  if (!on) return false;
  fly.style.transform = `translate3d(${hero.x.toFixed(1)}px, ${hero.y.toFixed(1)}px, 0) scale(${hero.s.toFixed(3)})`;
  return true;
}

function drawFlying() {
  const [cw, ch] = reaper.cell;
  if (fly.width !== cw || fly.height !== ch) { fly.width = cw; fly.height = ch; }
  fg.imageSmoothingEnabled = false;
  fg.clearRect(0, 0, cw, ch);
  drawReaper(fg, hero.mood, tick / FPS, 0, 0, hero.look);
}

// ---- the graveyard walk: scrolling down carries you sideways ----
function stepWalk() {
  const walk = $("#walk");
  if (!walk) return;
  const track = walk.querySelector(".track");
  const r = walk.getBoundingClientRect();
  const span = walk.offsetHeight - innerHeight;
  const p = Math.max(0, Math.min(1, -r.top / Math.max(1, span)));
  const move = Math.max(0, track.scrollWidth - innerWidth);
  track.style.transform = `translateX(${-Math.round(p * move)}px)`;
  const mid = innerWidth / 2;
  let near = null, nd = Infinity;
  for (const g of track.querySelectorAll(".grave")) {
    const gr = g.getBoundingClientRect();
    const d = Math.abs(gr.left + gr.width / 2 - mid);
    if (d < nd) { nd = d; near = g; }
  }
  track.querySelectorAll(".grave").forEach((g) => g.classList.toggle("near", g === near));
  walk.dataset.mood = near ? near.dataset.mood || "curious" : "curious";
}

// ---- the clock ----
// Smooth scrolling (Lenis) and everything that follows the scroll run every
// screen frame; the art itself still ticks 12 times a second.
let last = 0, prev = 0, clock = 0;
let lenis = null;
function frame(now) {
  requestAnimationFrame(frame);
  if (lenis) lenis.raf(now);
  const dt = prev ? Math.min(0.05, (now - prev) / 1000) : 0;
  prev = now;
  if (!scene || document.hidden) return;
  if (!reduced) clock += dt;
  stepWalk();
  const ease = stepReaper(dt);
  const flying = placeFlying(ease);
  $("#shade").style.opacity = (Math.min(1, scrollY / innerHeight) * 0.72).toFixed(3);
  if (now - last < 1000 / FPS - 2) return;
  last = now;
  if (!reduced) tick = (tick + 1) % (FPS * 3600);
  const scrollPull = Math.max(-1, Math.min(1, (scrollY / innerHeight) * 0.6));
  aim = Math.max(-1, Math.min(1, (pointer[0] / innerWidth) * 2 - 1)) * 0.6 + scrollPull * 0.4;
  parallax += (aim - parallax) * (reduced ? 1 : 0.15);
  drawHill(!flying);
  if (flying) drawFlying();
}

async function setPhase(p) {
  phase = p;
  scene = await loadScene(p);
  layout();
  document.documentElement.dataset.phase = p;
  document.querySelectorAll("[data-phase-pick]").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.phasePick === p)));
}

async function start() {
  fontImg = await load("assets/font.png");
  document.querySelectorAll("[data-pixel]").forEach((c) => {
    const k2 = Number(c.dataset.k || 6);
    pixelText(c, c.dataset.pixel, Number(c.dataset.row || 0), k2);
    c.setAttribute("role", "img");
    c.setAttribute("aria-label", c.dataset.pixel);
  });
  await Promise.all([loadReaper(), setPhase(phase)]);
  hero.x = -9999;
  fitPixels();
  let settle = 0;
  addEventListener("resize", () => { layout(); clearTimeout(settle); settle = setTimeout(fitPixels, 120); });
  addEventListener("pointermove", (e) => { pointer = [e.clientX, e.clientY]; }, { passive: true });
  fly.addEventListener("click", () => { hero.poked = Date.now() + 1500; });
  view.addEventListener("click", (e) => {
    const [cw, ch] = reaper.cell;
    if (e.clientX > hero.x && e.clientX < hero.x + cw * hero.s && e.clientY > hero.y && e.clientY < hero.y + ch * hero.s)
      hero.poked = Date.now() + 1500;
    else if (scrollY < innerHeight * 0.5) {
      gifts.candles = Math.min(16, gifts.candles + 1);
      if (gifts.candles % 3 === 0) gifts.flowers = Math.min(15, gifts.flowers + 1);
      hero.poked = Date.now() + 900;
    }
  });
  document.querySelectorAll("[data-phase-pick]").forEach((b) => b.addEventListener("click", () => setPhase(b.dataset.phasePick)));
  document.querySelectorAll("[data-weather-pick]").forEach((b) => b.addEventListener("click", () => {
    weather = b.dataset.weatherPick;
    document.querySelectorAll("[data-weather-pick]").forEach((o) => o.setAttribute("aria-pressed", String(o === b)));
  }));
  // Smooth scrolling with the wheel; phones keep their own touch scrolling,
  // and nothing is smoothed for people who asked for less motion.
  if (!reduced && window.Lenis) {
    lenis = new Lenis({ autoRaf: false, anchors: true, lerp: 0.09, wheelMultiplier: 0.9 });
  }
  document.body.classList.add("ready");
  requestAnimationFrame(frame);
  // The other hills, quietly, so switching is instant.
  setTimeout(() => Object.keys(DIRS).forEach((p) => loadScene(p)), 1500);
}
start();
