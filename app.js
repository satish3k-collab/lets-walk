"use strict";
{
const LEG = 180, LEGS = 10, TOTAL = LEG * LEGS, GOAL = 4;
const $ = id => document.getElementById(id);
const body = document.body, track = $("track");
/* localStorage, or plain memory when the browser refuses to save */
const mem = {};
const store = {
  get(k, d) {
    if (k in mem) return mem[k] ?? d;
    try { return JSON.parse(localStorage.getItem("walk." + k)) ?? d; } catch { return d; }
  },
  set(k, v) { try { localStorage.setItem("walk." + k, JSON.stringify(v)); delete mem[k]; } catch { mem[k] = v; } }
};
const isPace = v => v === "slow" || v === "fast";
const savedFirst = () => { const v = store.get("first", null); return isPace(v) ? v : "slow"; };
const savedMode = () => store.get("mode", null) === "music" ? "music" : "pocket";
const savedLog = () => { const l = store.get("log", null); return Array.isArray(l) ? l.filter(e => e && e.at) : []; };
const savedWalk = () => { const n = store.get("now", null); return n && n.t > 0 && n.at > 0 ? n : null; };
const clock = s => { s = Math.max(0, Math.ceil(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); };
const other = pace => pace === "slow" ? "fast" : "slow";
let first = savedFirst();   // pace of the first 3 minutes of the current walk
const paceOf = leg => leg % 2 ? other(first) : first;
const COPY = {
  slow: ["Slow", "Easy stroll. Let your breathing settle."],
  fast: ["Fast", "Long steps, arms swinging. Short sentences only."]
};

/* ---------- sound ----------
   Phones freeze page timers when the screen locks, but keep playing audio.
   So the whole walk is one audio track (silence plus cues) and its position is the clock. */
const NOTES = {
  slow: [[0, 784], [.28, 523]],
  fast: [[0, 523], [.17, 659], [.34, 1047]],
  tick: [[0, 880, .09]],
  done: [[0, 523], [.2, 659], [.4, 784], [.6, 1047]]
};
function render(kind, rate) {
  const out = new Float32Array(rate * 2);
  for (const [at, hz, len = .9] of NOTES[kind]) {
    const from = Math.floor(at * rate), n = Math.floor(len * rate);
    for (let i = 0; i < n; i++) {
      const t = i / rate, env = Math.min(1, t / .006) * Math.exp(-5 * t / len) * Math.min(1, (n - i) / (rate * .01));
      out[from + i] += env * .42 * (Math.sin(2 * Math.PI * hz * t) + .3 * Math.sin(4 * Math.PI * hz * t));
    }
  }
  return out;
}
const RATE = 8000;
function pcm(seconds, cues) {
  const out = new Int16Array(seconds * RATE);
  for (const [at, kind] of cues) render(kind, RATE).forEach((v, i) => {
    const j = at * RATE + i;
    if (j < out.length) out[j] = Math.max(-1, Math.min(1, v)) * 32767;
  });
  return out;
}
const ticks = end => [3, 2, 1].map(n => [end - n, "tick"]);
let trackFirst = null;
function buildTrack() {
  if (trackFirst === first) return;
  trackFirst = first;
  if (track.src) URL.revokeObjectURL(track.src);
  const round = pcm(LEG * 2, [[0, first], ...ticks(LEG), [LEG, other(first)], ...ticks(LEG * 2)]);
  const tail = pcm(4, [[0, "done"]]);
  const size = round.byteLength * LEGS / 2 + tail.byteLength;
  const h = new DataView(new ArrayBuffer(44));
  const str = (o, s) => [...s].forEach((c, i) => h.setUint8(o + i, c.charCodeAt(0)));
  str(0, "RIFF"); h.setUint32(4, 36 + size, true); str(8, "WAVEfmt ");
  h.setUint32(16, 16, true); h.setUint16(20, 1, true); h.setUint16(22, 1, true);
  h.setUint32(24, RATE, true); h.setUint32(28, RATE * 2, true); h.setUint16(32, 2, true); h.setUint16(34, 16, true);
  str(36, "data"); h.setUint32(40, size, true);
  track.src = URL.createObjectURL(new Blob([h, ...Array(LEGS / 2).fill(round), tail], { type: "audio/wav" }));
}
let ctx;
function wakeCtx() {
  try { ctx ??= new (window.AudioContext || window.webkitAudioContext)(); ctx.resume(); } catch {}
}
function playCue(kind) {
  if (!ctx) return;
  const data = render(kind, ctx.sampleRate), buf = ctx.createBuffer(1, data.length, ctx.sampleRate);
  buf.getChannelData(0).set(data);
  const src = ctx.createBufferSource(); src.buffer = buf; src.connect(ctx.destination); src.start();
}
const session = type => { try { navigator.audioSession.type = type; } catch {} };

/* ---------- screen wake lock (only for "with my own music") ---------- */
let lock = null;
async function holdScreen() {
  if (lock || !active || !running || mode !== "music" || document.hidden) return;
  try {
    const l = await navigator.wakeLock.request("screen");
    if (!active || !running || lock) return l.release();
    lock = l; l.addEventListener("release", () => { if (lock === l) lock = null; });
  } catch {}
}
function freeScreen() { const l = lock; lock = null; l?.release().catch(() => {}); }

/* ---------- the walk ---------- */
let active = false, running = false, mode = savedMode();
let base = 0, since = 0, shownLeg = -1, lastCue = 0, savedAt = 0;
let startAt = 0, tapped = 0, seenT = 0, seenAt = 0, stalled = 0, early = 0, blocked = false;
const trackTime = () => track.readyState < 1 ? startAt : track.currentTime;   // nothing loaded yet: still at the start point
const elapsed = () => mode === "pocket" ? trackTime() : base + (running ? Math.max(0, Date.now() - since) / 1000 : 0);

function begin(from) {
  const left = savedWalk();
  if (!from && left?.t >= 60) logWalk(left.t, false, left.at);   // starting over keeps the minutes already walked
  active = true; shownLeg = -1; savedAt = from; base = from; lastCue = from ? from : -1;
  mode = savedMode();
  useOrder(from);
  blocked = false; early = 0; startAt = from;
  if (mode === "pocket") { session("playback"); track.currentTime = from; }
  play(); show("walk"); draw();
}
/* a resumed walk keeps the order it began with; a new one follows the setting */
function useOrder(resuming) {
  const was = resuming ? savedWalk()?.first : null;
  first = isPace(was) ? was : savedFirst();
  body.dataset.first = first;
  buildTrack();
}
function play() {
  wakeCtx();   // must happen inside the tap, so the backup cues are allowed to sound
  if (mode === "pocket") {
    startAt = seenT = trackTime(); tapped = seenAt = Date.now(); stalled = 0;
    setRunning(true);
    track.play().catch(() => { if (active && running && mode === "pocket") useBackupClock(); });
  } else {
    if (!blocked) session("ambient");
    since = Date.now(); setRunning(true);
  }
}
/* Some browsers and in-app previews refuse, stall or instantly pause the track.
   Never let that freeze the walk: carry on from the same second with the ordinary clock. */
function useBackupClock() {
  base = Math.max(startAt, trackTime()) + stalled / 1000;
  lastCue = base === 0 ? -1 : startAt === 0 && base < 3 ? -1 : base;
  mode = "music"; blocked = true;
  track.pause();
  since = Date.now(); setRunning(true); draw();
}
function checkTrack() {
  if (!active || !running || mode !== "pocket" || document.hidden) return;
  // Count stalled time in small steps, so a device waking from sleep is not mistaken for a blocked track.
  const t = trackTime(), now = Date.now(), step = Math.max(0, Math.min(500, now - seenAt));
  seenAt = now;
  if (t !== seenT) { seenT = t; stalled = 0; } else stalled += step;
  if (stalled > 2000) useBackupClock();
}
function pause() {
  if (mode === "pocket") { setRunning(false); track.pause(); }
  else { base = elapsed(); setRunning(false); }
}
function setRunning(on) {
  running = on;
  body.classList.toggle("paused", active && !on);
  $("pause").textContent = on ? "Pause" : "Resume";
  if (on) holdScreen(); else freeScreen();
  if ("mediaSession" in navigator) navigator.mediaSession.playbackState = on ? "playing" : "paused";
  if (active) keep(true);
}
function keep(force) {
  const t = elapsed();
  if (force || Math.abs(t - savedAt) >= 5) { savedAt = t; store.set("now", { t, first, at: Date.now() }); }
}

function draw() {
  if (!active) return;
  const t = elapsed();
  if (t >= TOTAL) return finish(TOTAL, true);
  if (mode === "music" && running) cueUpTo(t);
  const leg = Math.floor(t / LEG), into = t - leg * LEG, pace = paceOf(leg);
  if (leg !== shownLeg) {
    if (shownLeg >= 0) try { navigator.vibrate?.(pace === "fast" ? [180, 90, 180, 90, 180] : [600]); } catch {}
    shownLeg = leg; body.dataset.pace = pace;
    $("pace").textContent = COPY[pace][0]; $("tip").textContent = COPY[pace][1];
    lockScreen(pace, leg);
  }
  $("big").textContent = clock(LEG - into);
  $("small").textContent = `Round ${Math.floor(leg / 2) + 1} of ${LEGS / 2}`;
  $("arc").setAttribute("stroke-dasharray", `${into / LEG * 100} 100`);
  bars.forEach((b, i) => b.style.setProperty("--f", Math.max(0, Math.min(1, t / LEG - i)) * 100 + "%"));
  $("left").textContent = `${clock(TOTAL - t)} left in your walk` + (blocked ? ". Keep the screen on." : "");
  keep();
}
function cueUpTo(t) {
  const hit = [];
  for (let l = 0; l <= LEGS; l++) {
    const at = l * LEG;
    if (l) hit.push(...ticks(at));
    if (l < LEGS) hit.push([at, paceOf(l)]);
  }
  for (const [at, kind] of hit) if (at > lastCue && at <= t && t - at < 2.6 && (kind !== "tick" || t - at < 1.2)) playCue(kind);
  lastCue = t;
}
function lockScreen(pace, leg) {
  if (!("mediaSession" in navigator) || mode !== "pocket") return;
  try {
    navigator.mediaSession.metadata = new MediaMetadata({
      title: `${COPY[pace][0]} walk`, artist: `Round ${Math.floor(leg / 2) + 1} of ${LEGS / 2}`, album: "Let's Walk",
      artwork: [{ src: new URL("icons/icon-512.png", document.baseURI).href, sizes: "512x512", type: "image/png" }]
    });
  } catch {}
}
function logWalk(seconds, full, at = Date.now()) { store.set("log", [...savedLog(), { at, s: Math.round(seconds), full }]); }
function finish(seconds, full) {
  if (!active) return;
  document.querySelectorAll("dialog[open]").forEach(d => d.close(""));
  const wasMusic = mode === "music";
  active = false; setRunning(false); store.set("now", null);
  if (full) { if (wasMusic) playCue("done"); }   // the track carries its own ending chime
  else track.pause();
  const mins = Math.floor(seconds / 60);
  if (mins > 0) logWalk(seconds, full);
  const n = weekStats().full;
  body.dataset.pace = "fast";
  $("big").textContent = clock(Math.floor(seconds));
  $("small").textContent = "walked";
  $("donehead").textContent = full ? "Walk complete" : "Walk ended";
  $("donetext").textContent = full
    ? (n >= GOAL ? `That is ${n} days this week. Goal reached.` : `That is ${n} of ${GOAL} days this week.`)
    : mins > 0 ? "Your minutes are saved. Go for the full 30 next time." : "Under a minute, so nothing was saved.";
  show("done");
}

/* ---------- week ---------- */
function weekStats() {
  const now = new Date(), today = (now.getDay() + 6) % 7;
  const day = i => new Date(now.getFullYear(), now.getMonth(), now.getDate() - today + i).getTime();
  const log = savedLog();
  const days = Array.from({ length: 7 }, (_, i) => {
    const l = log.filter(e => e.at >= day(i) && e.at < day(i + 1));
    return l.some(e => e.full) ? "full" : l.length ? "part" : "";
  });
  return { days, today, full: days.filter(d => d === "full").length };
}
function drawHome() {
  const w = weekStats(), names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
  $("week").replaceChildren(...names.map((n, i) => {
    const li = document.createElement("li");
    li.className = w.days[i] + (i === w.today ? " today" : ""); li.textContent = n;
    li.setAttribute("aria-label", n + (w.days[i] === "full" ? ", full walk" : w.days[i] ? ", part walk" : ""));
    return li;
  }));
  $("weekline").textContent = w.full >= GOAL ? `${w.full} days walked this week` : w.full ? `${w.full} of ${GOAL} days this week` : `Aim for ${GOAL} days this week`;
  const r = resumable();
  useOrder(r);
  $("start").textContent = r ? "Resume walk" : "Start walk";
  $("over").hidden = !r;
  $("big").textContent = clock(r ? TOTAL - r : TOTAL);
  $("small").textContent = r ? "left in your walk" : `5 rounds, ${first} first`;
  body.dataset.pace = "fast";
}
function resumable() {
  const n = savedWalk();
  return n && n.t > 5 && n.t < TOTAL && Date.now() - n.at < 2 * 3600e3 ? n.t : 0;
}

/* ---------- views ---------- */
const VIEWS = ["welcome", "home", "walk", "done"];
let changedAt = -1e9;   // a second tap must not hit whatever button just appeared under the finger
const settle = () => { changedAt = performance.now(); };
document.addEventListener("click", e => {
  if (performance.now() - changedAt < 400) { e.preventDefault(); e.stopImmediatePropagation(); }
}, true);
function open(id) { if (!$(id).open) { $(id).showModal(); settle(); } }
document.querySelectorAll("dialog").forEach(d => d.addEventListener("close", settle));
function show(v) {
  settle();
  body.dataset.view = v;
  VIEWS.forEach(x => $(x).inert = x !== v);
  if (v !== "welcome") lift(1);
  if (v === "home") {
    drawHome();
    if (!isPace(store.get("first", null))) open("ask");
  }
}
const lift = p => document.documentElement.style.setProperty("--p", p);

/* swipe up: the logo follows the finger */
{
  const w = $("welcome"); let y0 = null, t0 = 0, p = 0;
  w.addEventListener("pointerdown", e => { y0 = e.clientY; t0 = e.timeStamp; p = 0; });
  addEventListener("pointermove", e => {
    if (y0 === null) return;
    p = Math.max(0, Math.min(1, (y0 - e.clientY) / (innerHeight * .45)));
    body.classList.add("drag"); lift(p);
  });
  const up = e => {
    if (y0 === null) return;
    const fast = (y0 - e.clientY) / Math.max(1, e.timeStamp - t0) > .4 && p > .04;
    y0 = null; body.classList.remove("drag");
    if (p > .28 || fast) show("home"); else lift(0);
  };
  addEventListener("pointerup", up);
  addEventListener("pointercancel", up);
  w.addEventListener("wheel", e => { if (e.deltaY > 20) show("home"); }, { passive: true });
  $("swipe").addEventListener("click", () => show("home"));
  addEventListener("keydown", e => { if (body.dataset.view === "welcome" && e.key === "ArrowUp") show("home"); });
}

/* ---------- wiring ---------- */
document.querySelectorAll("[data-strip]").forEach(s => s.append(...Array.from({ length: LEGS }, () => document.createElement("i"))));
const bars = [...document.querySelectorAll("#walk .strip i")];
$("start").addEventListener("click", () => begin(resumable()));
$("over").addEventListener("click", () => begin(0));
$("pause").addEventListener("click", () => { running ? pause() : play(); draw(); });
$("end").addEventListener("click", () => { $("quit").returnValue = "stay"; open("quit"); });
$("quit").addEventListener("close", () => { if ($("quit").returnValue === "end") finish(elapsed(), false); });
$("back").addEventListener("click", () => show("home"));
document.querySelectorAll("[data-open]").forEach(b => b.addEventListener("click", () => open(b.dataset.open)));
document.querySelectorAll("[data-cue]").forEach(b => b.addEventListener("click", () => { session("playback"); wakeCtx(); playCue(b.dataset.cue); }));
document.querySelectorAll("[name=mode]").forEach(r => {
  r.checked = r.value === mode;
  r.addEventListener("change", () => store.set("mode", r.value));
});

$("ask").addEventListener("close", () => { if (isPace($("ask").returnValue)) setFirst($("ask").returnValue); });
document.querySelectorAll("[name=first]").forEach(r => r.addEventListener("change", () => setFirst(r.value)));
function setFirst(pace) { store.set("first", pace); $("f-" + pace).checked = true; drawHome(); }
$("f-" + first).checked = true;

/* calls, headphones and the lock screen can pause the track: follow it */
track.addEventListener("pause", () => {
  if (!active || mode !== "pocket" || !running) return;
  // Paused almost before it played, or soon after the tap twice in a row: the browser did it, not the walker.
  early = Date.now() - tapped < 2000 ? early + 1 : 0;
  if (trackTime() - startAt < .4 || early > 1) useBackupClock();
  else setRunning(false);
});
track.addEventListener("loadedmetadata", () => { if (active && mode === "pocket" && Math.abs(track.currentTime - startAt) > 2) track.currentTime = startAt; });
track.addEventListener("play", () => { if (active && mode === "pocket" && !running) { seenAt = Date.now(); stalled = 0; setRunning(true); } });
track.addEventListener("timeupdate", draw);
if ("mediaSession" in navigator) {
  const on = (a, f) => { try { navigator.mediaSession.setActionHandler(a, f); } catch {} };
  on("play", () => { if (active && !running) play(); });
  on("pause", () => { if (active && running) pause(); });
}
setInterval(() => { checkTrack(); draw(); }, 250);
document.addEventListener("visibilitychange", () => {
  if (document.hidden) return;
  seenAt = Date.now(); stalled = 0;
  if (active && running && mode === "music") wakeCtx();
  holdScreen(); draw();
  if (body.dataset.view === "home") drawHome();
});

drawHome();
if (window === window.top && "serviceWorker" in navigator && location.protocol.startsWith("http"))
  navigator.serviceWorker.register("sw.js").catch(() => {});
}
