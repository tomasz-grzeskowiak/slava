// Fetches the game while the visitor reads the page, then starts it.
"use strict";

const WORDS = {
  en: {
    play: "Play", waiting: "The game starts in a moment…", ready: "Ready. Nothing is installed on your computer.",
    loading: "Loading: {0}% of {1} MB", starting: "Unpacking the village…",
    phone: "SLAVA needs a mouse and a keyboard, so please open this page on a computer.", anyway: "Try it here anyway ({1} MB)",
    size: "The game is a download of about {1} MB.",
    old: "This browser lacks something the game needs: ", failed: "The game could not be loaded. Please try again. ", again: "Try again",
    lost: "The browser took the graphics card away from the game, so it stopped. Start it again: the game saves itself once a minute.",
  },
  pl: {
    play: "Graj", waiting: "Gra zaraz się zacznie…", ready: "Gotowe. Nic nie instaluje się na Twoim komputerze.",
    loading: "Wczytywanie: {0}% z {1} MB", starting: "Rozpakowuję wioskę…",
    phone: "SLAVA potrzebuje myszy i klawiatury, więc otwórz tę stronę na komputerze.", anyway: "Mimo to spróbuj tutaj ({1} MB)",
    size: "Gra pobiera około {1} MB.",
    old: "Tej przeglądarce brakuje czegoś, czego gra potrzebuje: ", failed: "Nie udało się wczytać gry. Spróbuj jeszcze raz. ", again: "Spróbuj ponownie",
    lost: "Przeglądarka odebrała grze kartę graficzną i gra stanęła. Uruchom ją ponownie: gra zapisuje się sama co minutę.",
  },
};
// What an address may ask of the game, e.g. ?chapter=marsh or ?map=map_04&rivals=easy,normal (see scripts/main.gd).
const ASKED = ["chapter", "rivals", "bandits", "fog", "seed", "me", "advance", "zoom", "camera", "hour", "menu", "page"];

const $ = (id) => document.getElementById(id);
const address = new URLSearchParams(location.search);
const megabytes = Math.round(FACTS.download / 1e6);
let tongue = address.get("lang") || remembered() || ((navigator.language || "").startsWith("pl") ? "pl" : "en");
if (!WORDS[tongue]) tongue = "en";
let state = "new"; // new, loading, ready, playing, broken
let wanted = false; // "Play" was pressed
let begun = 0; // when the game was started, in milliseconds of the page
const second = took("slava-again"); // the page starts the game again by itself, see watchCard
let trouble = "";
let engine = null;
const got = { parts: FACTS.parts.map(() => 0), engine: 0 };

function remembered() {
  try { return localStorage.getItem("slava-lang"); } catch { return null; }
}

/** A word left by the page before it was loaded again; it counts once. */
function took(name) {
  try { const word = sessionStorage.getItem(name); sessionStorage.removeItem(name); return word !== null; } catch { return false; }
}

const say = (key) => WORDS[tongue][key].replace("{0}", Math.floor(share() * 100)).replace("{1}", megabytes);

/** How much is here already, 0 to 1. The engine travels packed, so it counts for less than its size. */
function share() {
  const packed = FACTS.download - FACTS.parts.reduce((sum, part) => sum + part.size, 0);
  const here = got.parts.reduce((sum, bytes) => sum + bytes, 0) + packed * Math.min(1, got.engine / FACTS.engine);
  return Math.min(1, here / FACTS.download);
}

function show() {
  document.documentElement.lang = tongue;
  for (const node of document.querySelectorAll("[data-en]")) node.textContent = node.dataset[tongue];
  for (const button of document.querySelectorAll(".tongue")) button.setAttribute("aria-pressed", button.dataset.tongue === tongue);
  $("version").textContent = FACTS.version;
  const phone = matchMedia("(pointer: coarse)").matches && !matchMedia("(any-pointer: fine)").matches;
  $("play").textContent = state === "broken" ? say("again") : phone && state === "new" ? say("anyway") : say("play");
  $("play").disabled = wanted && state !== "broken";
  $("bar").hidden = state !== "loading";
  $("bar").firstElementChild.style.width = share() * 100 + "%";
  $("bar").setAttribute("aria-valuenow", Math.floor(share() * 100));
  const note = { new: phone ? "phone" : "size", loading: "loading", ready: wanted ? "starting" : "ready", playing: "starting" }[state];
  $("note").textContent = state === "broken" ? trouble : say(note);
  $("note").className = state === "broken" ? "bad" : "";
}

/** A whole file, with a word after every piece of it. */
async function file(name, size, heard) {
  const answer = await fetch(`${name}?v=${FACTS.version}-${size}`);
  if (!answer.ok) throw new Error(`${name}: ${answer.status}`);
  const out = new Uint8Array(size);
  const reader = answer.body.getReader();
  let at = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    out.set(value, at);
    at += value.length;
    heard(at);
  }
  if (at !== size) throw new Error(`${name}: ${at} / ${size}`);
  return out;
}

const part = (i) => file(FACTS.parts[i].name, FACTS.parts[i].size, (bytes) => { got.parts[i] = bytes; show(); });

/** The other animals. The menu is open by now; a game waits until all of them are here (scripts/main.gd). */
async function herd() {
  for (const { name, size } of FACTS.herd) {
    for (let wait = 1000; ; wait = Math.min(wait * 2, 15000)) {
      try {
        engine.copyToFS(`/herd/${name}`, (await file(`herd/${name}`, size, () => {})).buffer);
        break;
      } catch (error) {
        console.warn(error);
        await new Promise((next) => setTimeout(next, wait));
      }
    }
  }
}

async function load() {
  const missing = Engine.getMissingFeatures({ threads: false });
  if (typeof DecompressionStream === "undefined") missing.push("DecompressionStream");
  if (missing.length) throw new Error(say("old") + missing.join(", "));
  unpackEngine();
  rememberScissor(WebGL2RenderingContext.prototype);
  skipSolidScenes(WebGL2RenderingContext.prototype);
  watchSharpness();
  watchCard();
  state = "loading";
  show();
  engine = new Engine({
    canvas: $("canvas"), executable: "engine", canvasResizePolicy: 2, focusCanvas: true, unloadAfterInit: true,
    fileSizes: { "engine.wasm": FACTS.engine },
    onProgress: (bytes) => { got.engine = Math.max(got.engine, bytes); if (state === "loading") show(); },
  });
  const [parts] = await Promise.all([Promise.all(FACTS.parts.map((_, i) => part(i))), engine.init("engine")]);
  const pack = new Uint8Array(parts.reduce((sum, bytes) => sum + bytes.length, 0));
  let at = 0;
  for (const bytes of parts) { pack.set(bytes, at); at += bytes.length; }
  await engine.preloadFile(pack.buffer, "slava.pck");
  state = "ready";
  show();
  if (wanted) await start();
}

async function start() {
  begun = performance.now();
  // Two frames, so that the last words are on the screen before the game takes the browser's time.
  await new Promise((next) => requestAnimationFrame(() => requestAnimationFrame(next)));
  const options = [`--locale=${tongue}`];
  if (/^\w+$/.test(address.get("map") || "")) options.push(`--map=res://data/maps/${address.get("map")}.json`);
  for (const key of ASKED) if (address.has(key)) options.push(`--${key}=${address.get(key)}`);
  await engine.start({ args: ["--main-pack", "slava.pck", "--", ...options] });
  if (state === "broken") return;
  state = "playing";
  $("page").classList.add("gone");
  setTimeout(() => { $("page").hidden = state === "playing"; }, 700);
  $("canvas").focus();
  herd();
}

// --- help for the engine ---------------------------------------------------------------------
// Smaller, quicker, smoother: what a general engine leaves to the page. Each was measured in Chrome
// on a small graphics card (Intel UHD); docs/DECISIONS.md has the numbers.

/** The engine asks for engine.wasm; the server has it packed. */
function unpackEngine() {
  const get = window.fetch.bind(window);
  window.fetch = async (what, how) => {
    if (what !== "engine.wasm") return get(what, how);
    const answer = await get(`engine.wasm.gz?v=${FACTS.version}-${FACTS.engine}`, how);
    if (!answer.ok) return answer;
    return new Response(answer.body.pipeThrough(new DecompressionStream("gzip")), { headers: { "Content-Type": "application/wasm" } });
  };
}

/** Once in every frame the engine asks the graphics card whether the scissor test is on, and that
 * question waits until the card has drawn everything before it. The answer only depends on what the
 * engine itself has switched, so the page remembers it. */
function rememberScissor(gl) {
  const { enable, disable, getParameter } = gl;
  const on = new WeakMap();
  gl.enable = function (what) { if (what === this.SCISSOR_TEST) on.set(this, true); enable.call(this, what); };
  gl.disable = function (what) { if (what === this.SCISSOR_TEST) on.set(this, false); disable.call(this, what); };
  gl.getParameter = function (what) { return what === this.SCISSOR_TEST ? on.get(this) || false : getParameter.call(this, what); };
}

/** At the start the engine builds its programs for three-dimensional scenes. This game is flat and
 * never draws with them, so they become empty programs that are ready at once. */
function skipSolidScenes(gl) {
  const { shaderSource, getShaderParameter } = gl;
  gl.shaderSource = function (shader, source) {
    if (source.includes("#define DISABLE_REFLECTION_PROBE")) {
      const isVertex = getShaderParameter.call(this, shader, this.SHADER_TYPE) === this.VERTEX_SHADER;
      source = "#version 300 es\nprecision mediump float;\n" + (isVertex ? "void main() { gl_Position = vec4(0.0); }" : "out vec4 colour;\nvoid main() { colour = vec4(0.0); }");
    }
    shaderSource.call(this, shader, source);
  };
}

/** Screens of new laptops have four points where others have one, too many for a small graphics
 * card. When frames come late although the game itself has done its work quickly, the picture is
 * drawn with fewer points, step by step, and the browser stretches it. Letters suffer first, so an
 * ordinary screen keeps all its points unless the game would hardly move. If a step does not help,
 * something else is slow (a browser that saves energy, say): it is taken back, and that is all. */
function watchSharpness() {
  const screen = Object.getOwnPropertyDescriptor(window, "devicePixelRatio");
  if (!screen || !screen.get) return;
  let share = 1;
  Object.defineProperty(window, "devicePixelRatio", { configurable: true, get: () => screen.get.call(window) * share });
  const seconds = 2, least = 0.75; // least: points of the picture for one of the page
  let bad = 0; // measurements in a row that were too slow; a single one may be the loading of something
  let before = 0; // the gap between frames before the last step, 0 = no step to judge
  let settled = false;
  const ask = window.requestAnimationFrame.bind(window);
  let since = 0, frames = 0, work = 0;
  window.requestAnimationFrame = (next) => ask((now) => {
    if (state === "broken") return; // no picture to draw on, see watchCard
    const from = performance.now();
    next(now);
    work += performance.now() - from;
    frames += 1;
    if (settled || state !== "playing" || document.hidden || now - since > seconds * 2000) { since = now; frames = work = 0; return; }
    if (now - since < seconds * 1000) return;
    const gap = (now - since) / frames;
    const points = window.devicePixelRatio;
    bad = gap > 1000 / (points > 1.01 ? 40 : 22) && work / frames < gap * 0.6 ? bad + 1 : 0;
    if (before > 0 && gap > before * 0.92) { share /= 0.8; settled = true; }
    before = 0;
    if (!settled && bad >= 3 && points * 0.8 >= least) { before = gap; share *= 0.8; bad = 0; }
    since = now;
    frames = work = 0;
  });
}

/** A browser may take the graphics card away, for example when a laptop wakes up. The engine would
 * only show a bare alert. If it happens while the game starts, the page tries once more by itself;
 * later it comes back, says what happened and offers a new start. */
function watchCard() {
  let sound = null;
  const Sound = window.AudioContext;
  if (Sound) window.AudioContext = class extends Sound { constructor(...how) { super(...how); sound = this; } };
  $("canvas").addEventListener("webglcontextlost", (event) => {
    event.stopImmediatePropagation();
    if (!second && performance.now() - begun < 20000) {
      try { sessionStorage.setItem("slava-again", "1"); location.reload(); return; } catch { /* then the visitor does it */ }
    }
    state = "broken";
    wanted = false;
    trouble = say("lost");
    if (sound) sound.suspend();
    $("page").hidden = false;
    $("page").classList.remove("gone");
    show();
    $("play").focus();
  }, true);
}

function fail(error) {
  console.error(error);
  state = "broken";
  wanted = false;
  trouble = say("failed") + (error && error.message ? error.message : error);
  show();
}

$("play").addEventListener("click", () => {
  if (state === "broken") { location.reload(); return; }
  wanted = true;
  show();
  if (state === "new") load().catch(fail);
  else if (state === "ready") start().catch(fail);
});
for (const button of document.querySelectorAll(".tongue")) button.addEventListener("click", () => {
  tongue = button.dataset.tongue;
  try { localStorage.setItem("slava-lang", tongue); } catch { /* the page works without it */ }
  show();
});

show();
// With a mouse and no wish to save data the download starts at once; "Play" waits for the rest of it.
const saving = navigator.connection && navigator.connection.saveData;
if (second) { wanted = true; show(); }
if (second || (matchMedia("(any-pointer: fine)").matches && !saving)) load().catch(fail);
