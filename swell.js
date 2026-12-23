// The swell: it builds, holds or drops for three to five minutes at a time, and sends waves in sets.
const mix = (a, b, t) => a + (b - a) * t, clamp = (x, a, b) => x < a ? a : x > b ? b : x;
export const FACE = 3.9;          // metres from trough to crest of a size 1 wave
export const LOW = 2.3, HIGH = 6; // the smallest and biggest face that comes through at the usual size
export const USUAL = 3.5;         // the average face, in metres, unless the surfer asks for another
export const SIZES = [1, 1.5, 2, 2.5, 3, 3.5, 4, 5, 6, 8, 10, 12, 15, 20, 25, 30, 35, 40]; // averages on offer
export class Swell {
  constructor(rand = Math.random) { this.R = rand; this.avg = USUAL; this.t = 0; this.waves = []; this.id = 0; this.left = 0; this.inSet = false; this.phase = null; this.turn(3.1 + rand() * .7); this.next = 4; this.fill(); }
  // a new spell of building, holding or dropping
  turn(from) {
    const R = this.R, was = this.phase?.dir ?? 0; let dir = was ? (R() < .45 ? 0 : -was) : R() < .5 ? 1 : -1; if (from > 4.3 && dir > 0) dir = -1; if (from < 2.9 && dir < 0) dir = 1;
    this.phase = { dir, from, to: clamp(from + dir * (.8 + .8 * R()), 2.6, 4.7), t0: this.t, len: 180 + 120 * R() };
  }
  // Another average: every wave on its way grows or shrinks with it, and the sets keep their pattern. Giants differ less from one another.
  average(m) { this.avg = m; for (const w of this.waves) w.h = this.face(w.r); }
  face(r) { return this.avg * Math.pow(r / USUAL, this.avg > 6 ? 1 - .5 * Math.min(1, Math.log2(this.avg / 6) / 2.6) : 1); }
  get dir() { return this.phase.dir; }
  // height of an ordinary set wave at a moment of this spell
  height(t = this.t) { const p = this.phase, f = clamp((t - p.t0) / p.len, 0, 1); return mix(p.from, p.to, mix(f, f * f * (3 - 2 * f), .5)); }
  fill() {
    const R = this.R; while (this.next < this.t + 75) {
      if (this.left <= 0) { this.inSet = !this.inSet; this.left = this.n = this.inSet ? 3 + (R() * 3 | 0) : 2 + (R() * 2 | 0); this.mul = this.inSet ? .94 + .46 * R() * (.5 + R() * .5) : .70 + .14 * R(); } // every set has its own size
      const i = this.n - this.left--, m = this.inSet ? [.90, 1, 1.08, 1.02, .93][i] : 1; const r = clamp(this.height(this.next) * this.mul * m * (.97 + .06 * R()), LOW, HIGH);
      this.waves.push({ id: ++this.id, at: this.next, r, h: this.face(r), set: this.inSet, seed: R() * 100 }); this.next += (this.inSet ? 12.2 : 13.5) + 1.6 * (R() - .5);
    }
  }
  step(dt) { this.t += dt; const p = this.phase; if (this.t > p.t0 + p.len) this.turn(p.to); this.fill(); while (this.waves.length && this.waves[0].at < this.t - 42) this.waves.shift(); }
  // let time run on, without anyone watching
  skip(sec) { for (let s = Math.max(0, sec); s > 0; s -= .5) this.step(Math.min(.5, s)); }
}
