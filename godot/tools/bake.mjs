// Writes the tables in assets/data from the browser version next door: the shape of the wave, the marks on its water,
// the surfer's body and the board. Only needed again when wave-data.js, wave.js, surfer-data.js or surfer.js change.
//   node tools/bake.mjs            compares with what is there
//   node tools/bake.mjs --write    writes it
import fs from 'node:fs';
import path from 'node:path';
import { browser, here } from './browser.mjs';

const data = path.join(here, '..', 'assets', 'data');
const [wave, { makeRider }, { default: rig }] = await browser('wave.js', 'surfer.js', 'surfer-data.js');

const bytes = a => Buffer.from(a.buffer, a.byteOffset, a.byteLength);
const floats = a => bytes(Float32Array.from(a));
const ints = a => bytes(Int32Array.from(a));
const all = (n, f) => Array.from({ length: n }, (_, i) => f(i)).flat();

const arc = wave.uniforms.tC.value.image.data; // four numbers a point, of which two are used
const { body, board } = makeRider({ uCap: { value: [] }, uCapB: { value: [] }, uBody: {} });
const b = body.geometry.attributes, d = board.geometry.attributes, n = b.position.count, m = d.position.count;
const four = (a, from) => { const out = Buffer.alloc(n * 4); for (let i = 0; i < n; i++) for (let k = 0; k < 4; k++) out[i * 4 + k] = a[i * 8 + from + k]; return out; };
const bones = b.si.data.array, weights = b.sw.data.array;

const files = {
  'shape.bin': bytes(wave.A),
  'light.bin': bytes(wave.uniforms.tB.value.image.data),
  'arc.bin': floats(all(arc.length / 4, i => [arc[i * 4], arc[i * 4 + 1]])),
  'marks.bin': bytes(wave.lab),
  'stages.bin': bytes(wave.stage),
  'body.bin': Buffer.concat([
    floats(b.position.array), floats(b.normal.array), floats(all(n, i => [b.uv.getX(i), b.uv.getY(i)])), floats(all(n, i => [b.mt.getX(i), 0])),
    four(bones, 0), four(weights, 0), four(bones, 4), four(weights, 4), ints(body.geometry.index.array),
  ]),
  'board.bin': Buffer.concat([
    floats(d.position.array), floats(d.normal.array), floats(all(m, i => [d.bc.getX(i), d.bc.getY(i)])), floats(all(m, i => [d.bc.getZ(i), 0])),
    ints(board.geometry.index.array),
  ]),
  'rig.json': Buffer.from(JSON.stringify({ bones: rig.bones, palm: rig.palm })),
};
for (const [name, now] of Object.entries(files)) {
  const file = path.join(data, name), same = fs.existsSync(file) && now.equals(fs.readFileSync(file));
  if (process.argv.includes('--write')) fs.writeFileSync(file, now);
  console.log(name.padEnd(12), now.length, same ? 'the same' : 'different');
}
