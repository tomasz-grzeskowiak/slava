'use strict';
// The sheepdog. The animal pack ("Wilk i krowa") has no dog, but it holds the program that
// draws the wolf: a small 3D model with a skeleton, seen from eight sides. This script runs
// that program with a dog's coat, hanging ears, a full tail and a collar, after the picture
// "06_Pies_pasterski" of the art pack. All motion is the pack's own.
//
// tools/import_animals.py runs it and packs the result with the other animals.
//
//   node tools/render_dog.cjs "<path>/SLAVA-Wilk-i-Krowa/src" out.bin clip:step,clip:step...
//
// out.bin: for every clip, direction and frame one 256 x 204 RGBA picture, one after another.

const fs = require('node:fs'), path = require('node:path');
const [src, out, list] = process.argv.slice(2);
const read = name => fs.readFileSync(path.join(src, name), 'utf8');
const [WIDTH, HEIGHT, PIVOT, SCALE] = [256, 204, [128, 157], .9];  // as in the pack

/// Changes one place in the pack's program; stops when the program is not the one we know.
function change(text, from, to) {
  if (text.split(from).length !== 2) throw Error('not found once: ' + from);
  return text.replace(from, () => to);
}

const COAT = [
  // back to belly: honey, gold, cream
  ['0xf4ddae,0xad875f,r', '0xfbeed4,0xe2a75c,r'], ['col=blend(col,0x807267', 'col=blend(col,0xcf8a3e'],
  ['col=blend(col,0x3b3440', 'col=blend(col,0xa9642a'],
];
const BODY = [
  ['4,.26,0x443c3a,3)', '4,.26,0xb06c2f,3)'],                               // hair along the back
  ['blend(0x362d30,0x908579,tip*.74)', 'blend(0x9c5b27,0xd79a52,tip*.74)'],   // and on the neck
  ['blend(fur,deep,.28+.66*ease((t-.72)/.28))', 'blend(fur,cream,.12+.8*ease((t-.5)/.4))'],
  ['0x726150', '0xc98540'], ['0xad875f,7)', '0xf0d3a2,7)'], ['0x43313a', '0x2e1d1e'],
  ['4.35,0x3c2d2b)', '4.35,0xb5702f)'],
  // the ears hang and swing with the head
  ["let base=q(-6,8*s,10),tip=q(-8+ear,(13+ear*.22)*s,26+ear*.42-rest*8)", "let base=q(-4,9*s,11),tip=q(-3+ear*.6,(17.5+ear*.3)*s,-7+ear*.5)"],
  ['line(base,tip,7.5,.7,0x443738);line(q(-9,9*s,11),add(tip,-.83,0,-1),4.2,.45,0x6b5750)', 'line(base,tip,4.6,6.2,0x9a5526);line(q(-5,11*s,9),add(tip,.8,s,2),4,4.8,0xb0682f)'],
  ['line(q(-1,9*s,12),add(tip,2.1,0,-3),4.8,.58,0xb9896a)', ''],
  ['line(q(-.6,9*s,12),add(tip,2,0,-5),2.45,.42,0xe3bd91)', ''],
  // a red collar with a brass disc
  ["const hackles=is('Growl')?1:0", `const hackles=0,ring=local(mix(baseNeck,nape,.62),nb)
  for(let i=0;i<24;i++){let t=i*T/24;rod(ring(0,18.6*C(t),17.6*S(t)),ring(0,18.6*C(t+T/24),17.6*S(t+T/24)),2.9,2.9,0x8f2f1c)
   if(i%4===0)dotBall(ring(0,21*C(t),20*S(t)),1.1,0xffcf61)}
  let disc=ring(3,0,-22+.8*beat);ball(disc,2.2,5.2,5.2,0xf0b13c,nb);ball(add(disc,1.4,0,0),1.6,2.2,2.2,0xb8741c,nb)`],
];

let engine = read('engine.js'), animal = read('animal.js');
for (const [from, to] of COAT) engine = change(engine, from, to);
for (const [from, to] of BODY) animal = change(animal, from, to);
const book = JSON.parse(read('animacje.json'));
const wolf = book.cast.find(a => a.id === 'wolf');
const dog = {...wolf, colors: [0xcf8c42, 0xfbe9c8, 0x8a4f22, 0xc18a3c, 0x7a4a24]};
const rig = Function('module', engine.replace('// __MODELS__', () => animal) + '\nreturn bestiary')({})(book);

const file = fs.openSync(out, 'w');
for (const item of list.split(',')) {
  const [clip, step] = item.split(':'), poses = [];
  for (let f = 0; f < book.anim[clip].frames; f += Number(step)) poses.push(rig.model(dog, clip, f));
  for (let di = 0; di < 8; di++) for (const pose of poses) {
    const picture = rig.render(pose, di, WIDTH, HEIGHT, ...PIVOT, SCALE, false);
    fs.writeSync(file, Buffer.from(picture.pixels.buffer));
  }
}
fs.closeSync(file);
