// All sound is synthesised: rumble of the break, hiss of the board, the hollow inside of a barrel.
export class Sound {
  constructor() { this.on = true; }
  start() {
    if (this.ctx) { this.ctx.resume?.(); return; } const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return; const c = this.ctx = new AC(); const n = c.sampleRate * 4, buf = c.createBuffer(2, n, c.sampleRate);
    for (let ch = 0; ch < 2; ch++) { const d = buf.getChannelData(ch); let b = 0, p = 0; for (let i = 0; i < n; i++) { const w = Math.random() * 2 - 1; b = (b + .02 * w) / 1.02; p = .97 * p + .03 * w; d[i] = b * 2.6 + p * .5 + w * .10; } const f = 4000; for (let i = 0; i < f; i++) { const t = i / f; d[i] = d[i] * t + d[n - f + i] * (1 - t); } }
    this.master = c.createGain(); this.master.gain.value = this.on ? .8 : 0; const comp = c.createDynamicsCompressor(); this.master.connect(comp).connect(c.destination);
    const layer = (type, f, q, off) => { const s = c.createBufferSource(); s.buffer = buf; s.loop = true; s.loopEnd = 3.9; const b = c.createBiquadFilter(); b.type = type; b.frequency.value = f; b.Q.value = q; const g = c.createGain(); g.gain.value = 0; s.connect(b).connect(g).connect(this.master); s.start(0, off); return { b, g }; };
    this.roar = layer('lowpass', 420, .4, 0); this.wash = layer('bandpass', 1400, .4, 1.1); this.hiss = layer('highpass', 2600, .3, 2.2); this.tube = layer('bandpass', 210, 2.2, .6);
  }
  set(k, v, t = .12) { this[k]?.g.gain.setTargetAtTime(v, this.ctx.currentTime, t); }
  update(p, playing) { if (!this.ctx) return; const near = Math.exp(-Math.abs(Math.min(0, p.s - 9)) / 14), b = p.barrel || 0, under = p.mode === 'wipe' && p.fallT > .5; this.roar.b.frequency.setTargetAtTime(under ? 160 : 320 + 500 * near, this.ctx.currentTime, .15); this.set('roar', .55 + .9 * near + b * .3); this.set('wash', under ? .03 : (.05 + .22 * near) * (1 - b * .45)); const ride = p.mode === 'ride' && playing; this.set('hiss', ride ? Math.min(.26, .012 * p.v + .055 * Math.abs(p.om)) : 0, .05); this.set('tube', b * 1.7); }
  crash() { if (!this.ctx) return; this.set('wash', 1.1, .02); this.set('roar', 2.4, .02); }
  mute(m) { this.on = !m; if (this.master) this.master.gain.setTargetAtTime(m ? 0 : .8, this.ctx.currentTime, .05); }
}
