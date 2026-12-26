'use strict';
// Poses with weapons that the motion library does not have, computed with its own code:
//
//   axes        an axe in each hand (axeman)
//   blade       a sword without a shield (warrior)
//   greatsword  a long sword held with both hands (swordsman)
//   javelin     a javelin carried like a spear, thrown or thrust (javelineer)
//   herbs       a sickle in one hand and a bunch of herbs in the other (herbalists)
//   bucket      a wooden bucket of honey (beekeeper)
//   gesle       the musicians' instrument, drawn by tools/gesle.py: held, played, danced with
//
// The library's poses are three-dimensional, so another weapon can be put into the hands
// properly: a cut with the left hand is a mirror image of the cut with the right one, and the
// second hand on a long hilt is found by the library's own limb solver.
//
// tools/import_motion.py runs this script and packs the result with the other poses.
//
//   node tools/extra_gear.cjs "<path>/SLAVA-Ruch/src" out.json
//   node tools/extra_gear.cjs "<path>/SLAVA-Ruch/src" out.json --plain   (the library's own
//        single axe, to check that the records come out exactly as in its motions.bin)

const fs = require('node:fs'), path = require('node:path');
const [src, out, mode] = process.argv.slice(2);
const lib = require(path.resolve(src, 'motion.js'))();
const parts = JSON.parse(fs.readFileSync(path.join(src, 'parts.json'), 'utf8'));
const renderer = require(path.resolve(src, 'render.js'))(lib, parts);
const {plus, minus, mul, len, unit, fwd, ang, dot, clamp, off, spin} = lib.math;
const {sin, cos, sqrt, hypot, atan2, PI} = Math;

// The library's axe is 72 long and 28 wide; the axeman's two are a little bigger. Its sword is
// 99 long and 25 wide; the great one is half as long again, which leaves room for two hands.
const AXE = {part: 'axe', length: 82, width: 32, grip: .69, xGrip: .76, tip: 57};
const GREATSWORD = {part: 'sword', length: 146, width: 34, grip: .915, xGrip: .503, tip: 132, hands: 17};

const SICKLE = {part: 'sickle', length: 54, width: 31, grip: .74, xGrip: .605, tip: 39};
const HERBS = {part: 'herb', length: 32, width: 22, grip: .16, xGrip: .5, tip: 20};
const BUCKET = {part: 'cup', length: 25, width: 19, grip: -.12, xGrip: .5, tip: 20};
// The instrument lies across the belly, its pegs towards the left hand. SIZE in tools/gesle.py.
const GESLE = {part: 'gesle', length: 68, height: 36, middle: [17, -2, -31], along: unit([.1, -1, .3])};
const layers = [...renderer.keylist, GESLE.part];

const CARRIED = ['Idle', 'Idle_Look', 'Idle_Relax', 'Walk', 'Run', 'Hit'];
const carried = how => Object.fromEntries(CARRIED.map(clip => [clip, [clip, how]]));

// Weapon -> new name -> clip of the library, and what to do with it.
const GEARS = {
  axes: {
    ...carried('carry'), Combat_Idle: ['Combat_Idle', 'guard'], Victory: ['Victory', 'both'],
    Axes_Right: ['Attack_Slash', 'cut'], Axes_Left: ['Attack_Slash', 'mirrored cut'],
    Axes_Both: ['Attack_Overhead', 'both'],
  },
  blade: {...carried('one hand'), Combat_Idle: ['Combat_Idle', 'one hand'], Victory: ['Victory', 'one hand'],
    Blade_Slash: ['Attack_Slash', 'one hand'], Blade_Cut: ['Attack_Diagonal', 'one hand']},
  greatsword: {...carried('shoulder'), Combat_Idle: ['Combat_Idle', 'two hands'], Victory: ['Victory', 'shoulder'],
    Sword_Sweep: ['Attack_Slash', 'two hands'], Sword_Chop: ['Attack_Heavy', 'two hands']},
  javelin: {...carried('javelin'), Combat_Idle: ['Combat_Idle', 'javelin'], Victory: ['Victory', 'javelin'],
    Javelin_Thrust: ['Attack_Thrust', 'javelin']},
  herbs: {...carried('carry'), Combat_Idle: ['Combat_Idle', 'carry'], Victory: ['Victory', 'carry'], Sickle_Cut: ['Attack_Slash', 'carry']},
  bucket: {...carried('carry'), Combat_Idle: ['Combat_Idle', 'carry'], Victory: ['Victory', 'carry']},
  gesle: {...carried('hold'), Combat_Idle: ['Combat_Idle', 'hold'], Victory: ['Victory', 'hold'],
    Play: ['Idle_Relax', 'play'], Play_Dance: ['Ritual', 'dance']},
};

const flip = a => [a[0], -a[1], a[2]];

function ik(a, b, l, r, pole) {  // the library's own limb solver
  const v = minus(b, a), d = Math.max(.001, len(v)), dir = unit(v), axis = minus(pole, mul(dir, dot(pole, dir)));
  const u = clamp((l * l - r * r + d * d) / (2 * d), 0, d), h = sqrt(Math.max(0, l * l - u * u));
  return plus(fwd(a, dir, u), mul(unit(axis), h));
}

function arm(p, hand, k) {  // k: 1 = right, -1 = left
  const side = spin([0, 1, 0], p.twist * PI / 180);
  let base = fwd(p.shoulder, side, 17 * k);
  const reach = minus(hand, base), d = len(reach);
  if (d > 69) base = fwd(base, unit(reach), Math.min(14, d - 69));
  const elbow = ik(base, hand, 33, 37, [-1, .61 * k, -1]);
  return {base, elbow, wrist: fwd(hand, unit(minus(elbow, hand)), 6), hand};
}
const leftArm = (p, hand) => arm(p, hand, -1);

function mirror(p) {
  const limb = o => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, Array.isArray(v) ? flip(v) : v]));
  return {...p, hip: flip(p.hip), shoulder: flip(p.shoulder), neck: flip(p.neck), headtop: flip(p.headtop),
    legs: [limb(p.legs[1]), limb(p.legs[0])], arms: [limb(p.arms[1]), limb(p.arms[0])],
    twist: -p.twist, look: -p.look, roll: -p.roll};
}

/// The body and the direction of the axe in the right and in the left hand.
function twoAxes(clip, how, frame) {
  let p = lib.pose(clip, frame, 'axe');
  const right = p.dir;
  let left = right;
  if (how === 'both') {  // the left arm copies the right one
    const hand = plus(p.shoulder, flip(minus(p.arms[0].hand, p.shoulder)));
    p.arms[1] = leftArm(p, hand);
    left = flip(right);
  } else if (how === 'carry' && lib.byId[clip].distance) {  // arms swing in turn
    left = ang(200 - atan2(right[0], right[2]) * 180 / PI);
  } else if (how.endsWith('cut')) {  // the other axe goes back while this one cuts
    const v = (23 - (p.arms[1].hand[0] - p.shoulder[0])) / 36;
    left = ang(32 + 62 * v, -8);
  }
  if (how === 'mirrored cut') return [mirror(p), flip(left), flip(right)];
  return [p, right, left];
}

/// Draws a body whose hands hold things of our own: one entry of `held` per thing.
function draw(p, held, di) {
  const yaw = di * PI / 4, dy = sin(yaw), dx = cos(yaw), facing = dx < -.00001 ? -1 : 1;
  const depth = a => a[0] * dy + a[1] * dx, project = a => [a[0] * dx - a[1] * dy, depth(a) * .445 - a[2] * .895];
  const frame = renderer.build({...p, weapon: null}, di), tips = [];
  const layerOf = hand => { const e = depth(hand) - depth(p.shoulder); return e > -5 ? 20 + e * .29 : -30 + .21 * e; };
  for (const {tool, hand, dir, hands} of held) {
    const layer = Math.min(...hands.map(layerOf)) - .6;
    const A = project(hand), B = project(fwd(hand, dir, tool.length)), v = [B[0] - A[0], B[1] - A[1]];
    const h = Math.max(tool.length * .19, hypot(...v)), w = tool.width * -facing, rot = atan2(v[1], v[0]) + PI / 2;
    const x = (.5 - tool.xGrip) * w, y = (.5 - tool.grip) * h;
    frame.cmds.push([renderer.keylist.indexOf(tool.part), A[0] + x * cos(rot) - y * sin(rot), A[1] + x * sin(rot) + y * cos(rot), w, h, rot, 1, 0, layer]);
    tips.push(fwd(hand, dir, tool.tip));
  }
  frame.cmds.sort((a, b) => a[8] - b[8]);
  const edge = off(tips[0], held[0].dir[2] * 15, 0, -held[0].dir[0] * 15);
  Object.assign(frame.sockets, {weapon: project(tips[0]), edge: project(edge)});
  return frame;
}

/// The instrument against the belly. The left hand holds the side with the pegs, the right one
/// runs over the strings: `strums` times during the clip, or not at all.
function musician(clip, frame, di, strums) {
  const p = lib.pose(clip, frame, 'empty'), turn = p.twist * PI / 180;
  if (clip === 'Ritual') {  // a dance: the feet of the ritual with higher steps
    const beat = sin(4 * PI * p.u);
    p.legs.forEach((leg, i) => {
      const up = Math.max(0, i ? -beat : beat);
      leg.ankle = off(leg.ankle, 6 * up, 0, 15 * up);
      leg.knee = ik(leg.root, leg.ankle, 44, 44, [1, i ? -.18 : .18, 0]);
      leg.pitch = -14 * up;
    });
  }
  const along = spin(GESLE.along, turn), middle = plus(p.shoulder, spin(GESLE.middle, turn));
  const stroke = strums ? sin(2 * PI * p.u * strums) : 0;
  const right = plus(fwd(middle, along, -13 + 7 * stroke), spin([7, 0, 2 - 4 * stroke], turn));
  p.arms = [arm(p, right, 1), arm(p, plus(fwd(middle, along, 25), [4, 0, -3]), -1)];
  p.weapon = null;
  p.extra = 0;
  const frameOf = renderer.build(p, di), yaw = di * PI / 4, dy = sin(yaw), dx = cos(yaw);
  const depth = a => a[0] * dy + a[1] * dx, project = a => [a[0] * dx - a[1] * dy, depth(a) * .445 - a[2] * .895];
  const tail = project(fwd(middle, along, -GESLE.length / 2)), pegs = project(fwd(middle, along, GESLE.length / 2));
  const v = [pegs[0] - tail[0], pegs[1] - tail[1]], facing = dx < -.00001 ? -1 : 1;
  const mirrored = Math.abs(v[0]) < 12 ? facing < 0 : v[0] < 0;
  const w = Math.max(GESLE.length * .58, hypot(...v)) * (mirrored ? -1 : 1);
  const angle = Math.abs(v[0]) < 12 ? -.42 * facing : atan2(v[1], v[0]) + (mirrored ? PI : 0);
  const near = depth(middle) - depth(p.shoulder) > -5;
  const at = project(middle);
  frameOf.cmds = frameOf.cmds.filter(c => !c[7]);  // without the light of the ritual
  frameOf.cmds.push([layers.indexOf(GESLE.part), at[0], at[1], w, GESLE.height, Math.atan2(sin(angle), cos(angle)), 1, 0, near ? 2 : -40]);
  frameOf.cmds.sort((a, b) => a[8] - b[8]);
  return frameOf;
}

const POSES = {
  herbs(clip, how, f, di) {
    const p = lib.pose(clip, f, 'sickle'), [right, left] = p.arms.map(a => a.hand);
    return draw(p, [{tool: SICKLE, hand: right, dir: p.dir, hands: [right]}, {tool: HERBS, hand: left, dir: ang(10, -20), hands: [left]}], di);
  },
  bucket(clip, how, f, di) {
    const p = lib.pose(clip, f, 'purse'), right = p.arms[0].hand;
    return draw(p, [{tool: BUCKET, hand: right, dir: ang(0), hands: [right]}], di);
  },
  gesle(clip, how, f, di) {
    return musician(clip, f, di, {play: 6, dance: 8}[how] || 0);
  },
  axes(clip, how, f, di) {
    const [p, right, left] = twoAxes(clip, how, f);
    return draw(p, [right, left].map((dir, i) => ({tool: AXE, hand: p.arms[i].hand, dir, hands: [p.arms[i].hand]})), di);
  },
  blade(clip, how, f, di) {  // the poses of an axe leave the left arm free
    const p = lib.pose(clip, f, 'axe');
    return renderer.build({...p, weapon: 'sword', tip: fwd(p.held, p.dir, 81)}, di);
  },
  greatsword(clip, how, f, di) {
    const p = lib.pose(clip, f, 'heavy'), right = p.arms[0].hand;
    let dir = p.dir, hands = [right];
    if (how === 'two hands') {
      if (clip === 'Combat_Idle') dir = ang(24 + 4 * sin(p.u * 2 * PI), -4);
      const left = fwd(right, dir, GREATSWORD.hands);
      p.arms[1] = leftArm(p, left);
      hands = [right, left];
    }
    return draw(p, [{tool: GREATSWORD, hand: right, dir, hands}], di);
  },
  javelin(clip, how, f, di) {
    const p = lib.pose(clip, f, 'spear');
    return renderer.build({...p, weapon: 'throw', tip: fwd(p.held, p.dir, 104)}, di);
  },
};

// A record as in motions.bin: number of pictures, four points, then the pictures.
function record({cmds, sockets}) {
  const b = Buffer.alloc(17 + 14 * cmds.length), s = v => Math.round(v * 16);
  b[0] = cmds.length;
  [sockets.hand_r, sockets.hand_l, sockets.edge || sockets.weapon, sockets.muzzle || sockets.weapon].forEach((q, i) => {
    b.writeInt16LE(s(q[0]), 1 + i * 4);
    b.writeInt16LE(s(q[1]), 3 + i * 4);
  });
  cmds.forEach(([key, x, y, w, h, angle, alpha, fx], i) => {
    const at = 17 + 14 * i;
    [key, s(x), s(y), s(w), s(h), Math.round(angle * 4096)].forEach((v, k) => b.writeInt16LE(v, at + 2 * k));
    b[at + 12] = Math.round(alpha * 255);
    b[at + 13] = fx;
  });
  return b.toString('base64');
}

const gears = {};
for (const gear in GEARS) {
  gears[gear] = {};
  for (const name in GEARS[gear]) {
    const [clip, how] = GEARS[gear][name], records = [];
    for (let di = 0; di < 8; di++) for (let f = 0; f < lib.byId[clip].frames; f++) {
      records.push(record(mode === '--plain' ? renderer.build(lib.pose(clip, f, 'axe'), di) : POSES[gear](clip, how, f, di)));
    }
    gears[gear][name] = {source: clip, records};
  }
}
fs.writeFileSync(out, JSON.stringify({keys: layers, gears}));
