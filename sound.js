// All sound is synthesised: rumble of the break, hiss of the board, the hollow inside of a barrel. A bigger wave is louder, deeper and slower.
const cl = (x, a, b) => x < a ? a : x > b ? b : x;
export class Sound {
  constructor() { this.on = true; this.next = 2; this.t = 0; }
  start() {
    if (this.ctx) { this.ctx.resume?.(); return; } const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return; const c = this.ctx = new AC(); const n = c.sampleRate * 4, buf = this.buf = c.createBuffer(2, n, c.sampleRate);
    for (let ch = 0; ch < 2; ch++) { const d = buf.getChannelData(ch); let b = 0, p = 0; for (let i = 0; i < n; i++) { const w = Math.random() * 2 - 1; b = (b + .02 * w) / 1.02; p = .97 * p + .03 * w; d[i] = b * 2.6 + p * .5 + w * .10; } const f = 4000; for (let i = 0; i < f; i++) { const t = i / f; d[i] = d[i] * t + d[n - f + i] * (1 - t); } }
    this.master = c.createGain(); this.master.gain.value = this.on ? .8 : 0; this.level = c.createGain(); this.level.gain.value = 1; const comp = c.createDynamicsCompressor(), stop = c.createDynamicsCompressor(); stop.threshold.value = -5; stop.knee.value = 3; stop.ratio.value = 20; stop.attack.value = .001; stop.release.value = .12; const out = c.createGain(); out.gain.value = .86; this.level.connect(this.master).connect(comp).connect(out).connect(stop).connect(c.destination);
    const layer = (type, f, q, off, rate = 1) => { const s = c.createBufferSource(); s.buffer = buf; s.loop = true; s.loopEnd = 3.9; s.playbackRate.value = rate; const b = c.createBiquadFilter(); b.type = type; b.frequency.value = f; b.Q.value = q; const g = c.createGain(); g.gain.value = 0; s.connect(b).connect(g).connect(this.level); s.start(0, off); return { b, g }; };
    this.roar = layer('lowpass', 420, .4, 0); this.wash = layer('bandpass', 1400, .4, 1.1); this.hiss = layer('highpass', 2600, .3, 2.2); this.tube = layer('bandpass', 210, 2.2, .6); this.deep = layer('lowpass', 95, .9, 1.7, .5); this.growl = layer('bandpass', 150, 1.1, .3, .6); this.howl = layer('bandpass', 620, 9, 2.9, .8);
  }
  set(k, v, t = .12) { this[k]?.g.gain.setTargetAtTime(v, this.ctx.currentTime, t); }
  // size: 1 is a 3.9 m face. Returns how hard the lip has just landed, so the picture can shake with it.
  update(p, playing, size = 1, dt = 0) {
    const l = Math.log2(size), big = cl(l / 3.3, 0, 1), small = cl(-l / 1.9, 0, 1), near = Math.exp(-Math.abs(Math.min(0, p.s - 9)) / (14 + 14 * big)), b = p.barrel || 0, under = p.mode === 'wipe' && p.fallT > .5; let hit = 0; this.t += dt;
    if (big > .12 && this.t > this.next) { this.next = this.t + (1.5 + 2.6 * Math.random()) * (1 + .5 * big); hit = Math.sqrt(big) * (.45 + .55 * Math.random()) * (.35 + .65 * near); }
    if (!this.ctx) return hit; const at = this.ctx.currentTime, swell = 1 + .28 * Math.sin(this.t * .9) + .2 * Math.sin(this.t * 2.3 + 1);
    this.level.gain.setTargetAtTime(1 + .9 * big - .5 * small, at, .3); this.roar.b.frequency.setTargetAtTime((under ? 160 : 320 + 500 * near) * (1 - .38 * big + .5 * small), at, .15); this.set('roar', (.55 + .9 * near + b * .3) * (1 + .5 * big - .45 * small));
    this.wash.b.frequency.setTargetAtTime(1400 * (1 - .35 * big + .35 * small), at, .3); this.set('wash', under ? .03 : (.05 + .22 * near) * (1 - b * .45) * (1 + .5 * big)); const ride = p.mode === 'ride' && playing; this.set('hiss', ride ? Math.min(.26, .012 * p.v + .055 * Math.abs(p.om)) / (1 + .9 * big) : 0, .05); this.set('tube', b * 1.7);
    this.set('deep', big * (1.1 + 2.6 * near) * swell, .3); this.set('growl', big * (.5 + 1.5 * near) * swell, .3); this.set('howl', under ? 0 : big * big * (.35 + .3 * Math.sin(this.t * .7)), .5); this.howl.b.frequency.setTargetAtTime(560 + 130 * Math.sin(this.t * .43) + 60 * Math.sin(this.t * 1.7), at, .3);
    if (hit) this.boom(hit); return hit;
  }
  // tonnes of water landing: a crack, then a thud that rolls away
  boom(v) { const c = this.ctx, at = c.currentTime + .01; for (const [type, f0, f1, q, g0, len] of [['lowpass', 230, 45, 1.2, 5.2, 1.9], ['bandpass', 900, 260, .6, .7, .7]]) { const s = c.createBufferSource(), b = c.createBiquadFilter(), g = c.createGain(); s.buffer = this.buf; s.playbackRate.value = .55 + .2 * Math.random(); b.type = type; b.Q.value = q; b.frequency.setValueAtTime(f0, at); b.frequency.exponentialRampToValueAtTime(f1, at + len); g.gain.setValueAtTime(0, at); g.gain.linearRampToValueAtTime(g0 * v, at + .03); g.gain.exponentialRampToValueAtTime(.001, at + len); s.connect(b).connect(g).connect(this.level); s.start(at, Math.random() * 1.5, len + .1); } }
  crash(size = 1) { if (!this.ctx) return; const big = cl(Math.log2(size) / 3.3, 0, 1); this.set('wash', 1.1, .02); this.set('roar', 2.4, .02); if (big > .1) this.boom(.6 + .8 * big); }
  mute(m) { this.on = !m; if (this.master) this.master.gain.setTargetAtTime(m ? 0 : .8, this.ctx.currentTime, .05); }
}
