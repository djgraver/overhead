// Moves the wave along and throws its spray.
import { surf, M, C, FLOW, wob, reef, deepAt } from './wave.js';
const o = {}, o2 = {}; const R = () => Math.random(), N = () => (R() + R() + R() - 1.5) * 1.15;
export class Sea {
  constructor(g) { this.g = g; this.t = 40; this.xb = 0; this.speed = 7.6; this.acc = 0; this.x0 = 0; this.setSize(1); this.wind = 1; this.dens = 1; }
  // A bigger wave is the same wave seen by a smaller surfer, in slower time. k: metres to wave units; q: how fast the wave's clock runs.
  setSize(z) { this.g.setTone?.(z); this.size = z; this.k = 1 / z; this.q = z < 1 ? Math.pow(z, -.25) : Math.pow(z, -.42); }
  step(dt, viewX) {
    this.t += dt; this.xb += this.speed * dt; if (reef.end < 1e8) reef.fade = Math.min(1, reef.fade + dt / 7); const sp = this.g.spray, xb = this.xb; let k = this.acc += dt;
    const V = -0; // world-fixed particles: no drift along x
    while (this.acc > 1 / 60) { this.acc -= 1 / 60; this.emitAll(sp, xb); }
    sp.step(dt, [0, .25, -C * 1.0 - 2.2 * this.wind], -2.6);
  }
  at(s, u, out) { const x = this.xb - s; const xw = x + wob(x); surf(xw, u, this.xb, out); return deepAt(xw) <= R(); } // false where the break has died in deep water, so nothing is thrown there
  emitAll(spr, xb) {
    const tip = M.TIP, ic = M.IC;
    // drops and puffs keep closer to their own size than the wave does: finer beside a big one, fewer and coarser beside a small one
    const z = this.size, fc = z > 1 ? Math.pow(z, -.42) : Math.pow(z, -.22), fs = z > 1 ? Math.pow(z, -.14) : Math.pow(z, -.12), hang = z > 1 ? Math.pow(z, .12) : Math.pow(z, .3), sp = this.out ||= {}; sp.emit = (x, y, zz, vx, vy, vz, life, s0, s1, al, dr, gr, st, cr) => { const f = cr ? fc : fs; spr.emit(x, y, zz, vx, vy, vz, life * hang, s0 * f, s1 * f, al, dr, gr, st, cr); };
    // droplets tearing off the throwing edge
    const K = this.dens * (z > 1 ? Math.min(1.2, Math.pow(z, .1)) : Math.pow(z, .55)); for (let i = 0; i < 11 * K; i++) { const s = .5 + R() * 11.5; if (!this.at(s, tip - 3 + N() * 5, o)) continue; const f = (s - .5) / 11.5; sp.emit(o.x + N() * .15, o.y + N() * .06, o.z + .10 + R() * .12, N() * .4, -.4 - 3.4 * f + N() * .4, 1.5 + N() * .8, .3 + R() * .4, .05, .11 + R() * R() * .30, .7, .5, 9.8, 2.2, 1); }
    for (let i = 0; i < 9 * K; i++) { const s = -1.5 + R() * 13; if (!this.at(s, tip - 6 + N() * 7, o)) continue; const f = Math.max(0, (s + 1.5) / 13); sp.emit(o.x + N() * .2, o.y + .03, o.z + N() * .12, N() * .4, .5 - 2.6 * f + N() * .5, .8 * f + N() * .5, .35 + R() * .45, .14, .4 + R() * .6, .33, .9, 7.5, 1, R() < .35); }
    // feathering crest, blown back over the top by the offshore wind
    for (let i = 0; i < 18 * K; i++) { const s = -9 + R() * 28; if (!this.at(s, ic + 8 + R() * 22, o)) continue; const a = Math.min(1, (s + 10) / 7); sp.emit(o.x, o.y + .02, o.z, N() * .4, 1.6 + R() * 1.9, -.6 - R() * 1.8, .7 + R() * 1.0, .14, .8 + R() * 1.3, .33 * a * this.wind, 1.6, 3.0, .5, R() < .3); }
    // the explosion where the lip lands
    for (let i = 0; i < 11 * K; i++) { const s = 11 + R() * R() * 12; if (!this.at(s, M.LAND + 2 + R() * 18, o)) continue; const e = 1 - (s - 11) / 15, pw = R(); sp.emit(o.x + N() * .3, o.y + R() * .3, o.z + N() * .4, N() * 1.5 + .8, 1.4 + 5.6 * pw * e, N() * 1.3 + .8, .6 + R() * .8, .35, .9 + R() * .9, .85, .75, 9.0, .8, i & 1); }
    // the lip itself bursting as it meets the flat water: a fan of splash, thrown up and forward
    for (let i = 0; i < 15 * K; i++) { const s = 9.6 + R() * 5.2; if (!this.at(s, tip + N() * 3, o)) continue; this.at(s, M.LAND + 6, o2); if (o.y - o2.y > .75) continue; const pw = R(), c = R() < .55; sp.emit(o.x + N() * .3, o2.y + R() * .25, o.z + N() * .35 + .1, N() * 1.4 + .6, .7 + 4.4 * pw * pw + R(), .4 + R() * 2.6, .4 + R() * .6, .22, (c ? .45 : .85) + R() * .7, .9, .8, 9.2, 1, c); }
    // churning whitewater: rolls of mist over the front and the top
    for (let i = 0; i < 8 * K; i++) { const s = 13 + R() * R() * 60; if (!this.at(s, ic + R() * (M.TIP - ic + 4), o)) continue; const e = Math.exp(-(s - 13) / 45); sp.emit(o.x, o.y + .1, o.z + .2, N() * .8, .9 + 3.2 * R() * R() * e, N() * .9 + .5, .6 + R() * .9, .4, 1.1 + R() * 1.0, .66 * e, .9, 7.5, .5, i % 3 === 0); }
    for (let i = 0; i < 6 * K; i++) { const s = 14 + R() * R() * 46; if (!this.at(s, ic + 20 + R() * (M.LAND + 10 - ic - 20), o)) continue; const e = Math.exp(-(s - 14) / 40); sp.emit(o.x + N() * .5, o.y + .2, o.z + .45, N() * .5 + .3, .5 + R() * 1.6 * e, .5 + R() * .8, .7 + R() * .8, .8, 1.7 + R() * 1.3, .62 * (.4 + .6 * e), 1.2, 4.5, .3); }
    // ragged plumes and mist in front of the broken wave, which is never a clean surface
    for (let i = 0; i < 9 * K; i++) { const s = 12 + R() * 34; if (!this.at(s, M.LAND + R() * R() * 26, o)) continue; const e = Math.exp(-(s - 12) / 26), c = R() < .5; sp.emit(o.x + N() * .3, o.y + R() * .5, o.z + .15 + R() * .5, N() * 1.1 + .5, .8 + (c ? 4.4 : 2.4) * R() * e, .5 + R() * 1.4, .5 + R() * .7, .3, (c ? .7 : 1.1) + R() * .8, .75, .8, 8.8, 1, c); }
    // breath of the barrel
    if (R() < .7) { const s = 9.5 + R() * 5; if (this.at(s, M.INNER + N() * 14, o)) sp.emit(o.x, o.y, o.z + .7 + R() * 1.4, 3 + R() * 3, N() * .4, N() * .4, .5 + R() * .5, .25, .8, .22, 1.2, 1.5, .4); }
  }
  uniforms() { const U = this.g.U; U.uTime.value = this.t; U.uXb.value = this.xb; const st = .16; U.uSnap.value = Math.round(this.xb / st) * st; U.uCt.value = FLOW * this.t; U.uXe.value = reef.end; U.uFade.value = reef.fade; }
}
