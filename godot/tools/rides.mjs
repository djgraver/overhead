// Rides the waves in tests/rides.json with the browser version and writes down where the surfer was, for tests/parity.gd to compare.
//   node tools/rides.mjs <folder>
import fs from 'node:fs';
import path from 'node:path';
import { browser, here } from './browser.mjs';

const to = process.argv[2];
if (!to) throw new Error('say which folder to write to');
fs.mkdirSync(to, { recursive: true });
const [{ Player, PACE }, { Sea }, { reef }, { makeRider }, THREE] = await browser('player.js', 'sea.js', 'wave.js', 'surfer.js', 'three.module.min.js');
Math.random = () => .5;

// Each ride: name, late (starts on its feet), size, end (where the reef stops), n steps, and keys of [time, x, ahead, rise, hard, stall].
const rides = JSON.parse(fs.readFileSync(path.join(here, '..', 'tests', 'rides.json'))).map(c => {
  const sea = new Sea({ spray: { step() {}, emit() {} } });
  reef.end = c.end ?? 1e9; reef.fade = 0;
  sea.setSize(c.size || 1); sea.t = 50; sea.xb = 0;
  const p = new Player(sea), rows = [], ev = [], dt = 1 / 90;
  p.reset(!!c.late);
  for (let i = 0, t = 0; i < c.n; i++) {
    const k = c.keys.findLast(k => k[0] <= t), speed = PACE * (p.mode === 'paddle' ? 6.6 : 7.05 - 4.6 * p.backA);
    t += dt; sea.speed = speed; sea.t += dt; sea.ts = sea.t; sea.xb += speed * dt;
    if (reef.end < 1e8) reef.fade = Math.min(1, reef.fade + dt / 7);
    p.step(dt, { x: k[1], ahead: k[2], rise: k[3], hard: !!k[4], stall: !!k[5], go: true });
    for (const e of p.events) ev.push([+t.toFixed(3), e.name, +(e.pts || 0).toFixed(3)]);
    p.events.length = 0;
    if (i % 30 === 29) rows.push([p.mode, p.x - sea.xb, p.u, p.th, p.v, p.s, p.P.y, p.P.z, p.barrelT, p.sink]);
  }
  return { name: c.name, rows, ev, why: p.why };
});
fs.writeFileSync(path.join(to, 'rides.json'), JSON.stringify(rides));

const caps = () => ({ value: Array.from({ length: 11 }, () => ({ set() {} })) });
const rider = makeRider({ uCap: caps(), uCapB: caps(), uBody: { value: { set() {} } } }), st = rider.st;
const turn = new THREE.Quaternion().setFromEuler(new THREE.Euler(.3, .9, .2));
const poses = [ // the poses, which foot is in front, and whether the board has come off
  [{ trim: 1 }, -1], [{ grab: 1 }, -1], [{ grabBack: 1 }, 1], [{ prone: 1 }, 1], [{ push: 1 }, -1], [{ toeLow: .7, trim: .3 }, 1],
  [{ heelTop: 1 }, -1], [{ air: 1 }, 1], [{ claim: 1 }, -1], [{ loose: 1 }, 1, true],
].map(([w, stance, sep = false]) => {
  const fall = sep ? { boardPos: new THREE.Vector3(9, 8, 7), boardQ: new THREE.Quaternion() } : null;
  Object.assign(st, { stance, weights: w, time: 1, fresh: true, flail: sep ? 1 : 0, paddleOn: !!w.prone });
  rider.k = .7; rider.pose(0); rider.update(new THREE.Vector3(3, 2, 1), turn, fall);
  for (let i = 0; i < 20; i++) {
    st.time += 1 / 60; st.paddle += .02; st.turn = .5 * Math.sin(i * .3); st.pump = .4; st.lead = .3;
    rider.pose(1 / 60); rider.update(new THREE.Vector3(3 + i * .02, 2, 1), turn, fall);
  }
  return { w, stance, sep, X: rider.X.map(v => [v.x, v.y, v.z]), R: rider.R.map(v => [v.x, v.y, v.z, v.w]) };
});
fs.writeFileSync(path.join(to, 'poses.json'), JSON.stringify(poses));
console.log(rides.length, 'rides and', poses.length, 'poses written to', to);
