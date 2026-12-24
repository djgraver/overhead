// Riding: a point on the moving wave face, steered by heading, driven by gravity and the push of the pocket.
import * as THREE from './three.module.min.js';
import { surf, M, C, FLOW, NU, NR, A, wob, deepAt } from './wave.js';
import { B64 } from './wave-data.js';
const V = () => new THREE.Vector3(), clamp = (x, a, b) => x < a ? a : x > b ? b : x, mix = (a, b, t) => a + (b - a) * t, ss = (a, b, x) => { x = clamp((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); };
const h2 = new Uint16Array(Uint8Array.from(atob(B64), c => c.charCodeAt(0)).buffer); const half = h => { const s = h & 32768 ? -1 : 1, e = (h >> 10) & 31, f = h & 1023; return e ? s * Math.pow(2, e - 15) * (1 + f / 1024) : s * f / 16777216; };
const G = 9.81, IC = M.IC, IT = M.IT, TIP = M.TIP, INN = M.INNER, LAND = M.LAND;
const a = {}, b = {}, c = {}, d = {}, e = {};
// Everything the rider does runs on this clock, and so does the peel of the wave, so the two keep step. 1 was too quick to look real.
export const PACE = .86;

export class Player {
  constructor(sea) { this.sea = sea; this.P = V(); this.N = V(); this.dir = V(); this.ex = V(); this.eu = V(); this.vel = V(); this.q = new THREE.Quaternion(); this.trail = []; this.events = []; this.stance = -1; this.reset(); }
  // A wave starts in the water in front of it: prone, well down the line from where it is breaking. late: already being lifted
  reset(late) {
    const xs = this.sea.xb + (late ? 15 : 41); Object.assign(this, { mode: 'paddle', t: 0, x: xs + wob(xs), u: IT + 90, z0: late ? 4.6 : 11.4, lift: 0, th: -1.5, om: 0, v: 1.5, roll: 0, s: 0, h: 1, barrel: 0, barrelT: 0, depth: 0, lipT: 0, spin: 0, yaw: 0, set: 0, room: 1, gap: 9, airT: 0, fallT: 0, foamT: 0, stall: 0, sink: 0, popped: 0, sw: null, backA: 0, out: false, aft: false, wet: 0, open: 1, sunVis: 1, why: '', runT: 0, armed: true, high: 0, strain: 0, edge: 0, bog: 0, wish: 0, go: 0, roomUp: 1, roomDown: 1 });
    this.trail.length = 0; this.sep = null; this.u = this.frontAt(this.z0); this.solve(); this.orient(1);
  }
  solve() {
    const x = this.x, u = this.u, xb = this.sea.xb, P = this.P; surf(x, u, xb, a); P.set(a.x, a.y, a.z); this.s = a.s; this.row = a.row; this.label = a.label;
    const r = .62 * this.sea.k; surf(x + r, u, xb, b); surf(x - r, u, xb, c); surf(x, u + 2, xb, d); surf(x, u - 2, xb, e); // the slope under the whole length of a board, not of a single ripple
   
    this.ex.set(b.x - c.x, b.y - c.y, b.z - c.z).normalize(); this.eu.set(e.x - d.x, e.y - d.y, e.z - d.z); this.mu = Math.max(this.eu.length() / 4, 1e-3); this.eu.normalize(); this.eu.addScaledVector(this.ex, -this.eu.dot(this.ex)).normalize(); this.N.crossVectors(this.ex, this.eu).normalize();
    surf(x, IT, xb, b); surf(x, IC, xb, c); this.yT = b.y; this.yC = c.y; this.zT = b.z; this.h = clamp((P.y - b.y) / (c.y - b.y), 0, 1.2); surf(x, TIP, xb, d); this.tipY = d.y; this.tipZ = d.z;
    const k = (clamp(this.row, 0, NR - 1) | 0) * NU + clamp(u, 0, NU - 1 | 0); const kk = (k | 0) * 4; this.lo = half(h2[kk]); this.hi = half(h2[kk + 1]);
  }
  // the point of the unbroken face, or the flat in front of it, that lies z ahead of the crest line
  frontAt(z) { let lo = TIP - 34, hi = NU - 4; for (let i = 0; i < 18; i++) { const m = (lo + hi) / 2; surf(this.x, m, this.sea.xb, a); if (a.z < z) lo = m; else hi = m; } return (lo + hi) / 2; }
  say(name, pts, big) { this.events.push({ name, pts, big, t: this.t }); }
  step(dt, inp, sunA = 1) {
    dt *= PACE; this.t += dt; const S = this.sea;
    if (this.mode === 'paddle') { // stroking for shore while the wave comes in from behind, lifts the board and starts to carry it
      const up = this.P.z < this.zT ? this.h : 0; this.lift = Math.max(this.lift, ss(.10, .58, up)); const L = this.lift, kick = 1.9 + .7 * ss(6, 3, this.z0); this.v = mix(kick, 6.2, L * L); this.z0 -= (mix(FLOW, C, ss(6, 3.4, this.z0)) - kick) * (1 - .96 * L) * dt; /* the water itself slides toward the wave at FLOW; he has to gain on it */ this.x += mix(.25, 5.0, L * L) * dt; this.th = mix(-1.5, -.72, L); this.om = 0; this.u = this.frontAt(this.z0); this.solve(); this.orient(dt); this.vel.copy(this.dir).multiplyScalar(this.v);
      if ((inp.go && up > .40) || up > .46 || this.s > -6) { this.mode = 'ride'; this.popped = 0; this.t = 0; this.v = 5.6; this.say('up'); } return; }
    if (this.mode === 'ride') return this.ride(dt, inp);
    if (this.mode === 'air') return this.air(dt, inp);
    if (this.mode === 'wipe') { this.fallT += dt; const k = this.sep; this.vel.y -= G * dt * .9 / PACE; this.vel.multiplyScalar(1 - .5 * dt); this.P.addScaledVector(this.vel, dt); const y = this.topAt(this.P.x, this.P.z).y; if (this.P.y < y - .25) { this.P.y += (y - .25 - this.P.y) * Math.min(1, dt * 7); this.vel.y *= 1 - 4 * dt; this.vel.x *= 1 - 1.5 * dt; } this.q.multiply(k.dq.setFromEuler(k.e.set(k.w[0] * dt, k.w[1] * dt, k.w[2] * dt))); k.boardV.y -= G * dt; k.boardPos.addScaledVector(k.boardV, dt); const yb = this.topAt(k.boardPos.x, k.boardPos.z).y; if (k.boardPos.y < yb + .02) { k.boardPos.y = yb + .02; k.boardV.multiplyScalar(1 - 3 * dt); k.w2 *= 1 - 2 * dt; } k.boardQ.multiply(k.dq.setFromEuler(k.e.set(k.w2 * dt, 0, k.w2 * 1.4 * dt))); }
    if (this.mode === 'exit') { this.fallT += dt; this.x += this.v * dt; this.v *= 1 - .25 * dt; this.u = Math.max(IC - 26, this.u - dt * 26); this.th *= 1 - dt * 2; this.om *= 1 - dt * 3; this.solve(); this.orient(dt); }
  }
  // how far up the face a line can be held here, and how far down it is to the bottom, measured along the water
  holds() {
    const xb = this.sea.xb, x = this.x, lim = mix(mix(.20, .28, ss(-5, -1, this.s)), .12, ss(.5, 3, this.s)); let lo = TIP + 11, hi = IT; for (let i = 0; i < 9; i++) { const m = (lo + hi) / 2; surf(x, m, xb, a); surf(x, m + 1, xb, b); surf(x, m - 1, xb, c); const ty = c.y - b.y, tz = c.z - b.z; if (-tz / (Math.hypot(ty, tz) || 1) > lim && a.y < this.yT + .87 * (this.yC - this.yT)) hi = m; else lo = m; }
    surf(x, hi, xb, a); this.roomUp = Math.hypot(a.y - this.P.y, a.z - this.P.z) * (this.u > hi ? 1 : -1); const ub = IT + 5; surf(x, ub, xb, a); this.roomDown = Math.hypot(a.y - this.P.y, a.z - this.P.z) * (this.u < ub ? 1 : -1); }
  // The nose follows the pointer. inp.ahead and inp.rise: how many metres down the line (behind him: negative) and up the face it is.
  // The board swings toward it at one steady rate, faster with inp.hard, all the way round and for as long as it is asked to.
  // inp.x: pace, 0 keeps up with the curl, 1 is flat out. inp.stall: weight on the tail.
  ride(dt, inp) {
    const S = this.sea; this.popped += dt; this.runT += dt; if (this.th > 2.4) this.wind(-2 * Math.PI); else if (this.th < -3.95) this.wind(2 * Math.PI);
    const ey = this.eu.y, s = this.s, early = this.popped < .38, onward = Math.cos(this.th) > -.1; let go = clamp(inp.x, -1, 1), ahead = inp.ahead ?? inp.x * 4.5, rise = clamp(inp.rise ?? inp.y * 4.5, -8, 8); if (early) { go = Math.max(go, .2); ahead = 2; rise = -1.4; }
    // Pointing behind him turns him round. Only close to the curl is there no room for that: there his weight goes back and he waits for the lip.
    const lean = .3 + .15 * Math.abs(rise); let behind = this.aft = (ahead || rise ? ahead < (this.aft ? lean : -lean) : false) && !early, slow = inp.stall ? 1 : 0; if (behind && onward && s > -2.5) { slow = Math.max(slow, clamp(-ahead / 2.5, 0, 1)); behind = false; ahead = 2; } else if (behind) slow = 0; else slow = Math.max(slow, -go); go = slow ? -slow : behind ? 0 : go;
    this.holds(); const top = this.roomUp, bot = this.roomDown;
    // the lip is there to be hit once for every time the rider comes down for speed; otherwise pointing high holds a high line
    if (this.h < .5 || rise < .15) this.armed = true; const attack = this.armed && !early && rise > top + (s > 2.2 ? 1.3 : .55), dive = rise < -bot - 2.4 && go > -.4 && this.h > .07; this.high = this.h > .74 ? .9 : Math.max(0, (this.high || 0) - dt);
    const climb = this.v * Math.sin(this.th), hard = inp.hard ? 1.45 : 1; let to = attack ? rise : clamp(rise, dive ? -9 : -bot, top); to -= climb * .15 / hard; if (!dive) to = Math.max(to, -bot - Math.min(0, climb) * .24 / hard); // starts the bottom turn before the bottom
    let own = to > -bot && to < top, td = Math.atan2(to, behind ? Math.min(ahead, -1.2) : Math.max(ahead, 1.2)); if (!behind) td *= 1 - .3 * slow;
    // not out onto the flat, and not over the top: level off there, facing the way he is going
    const level = a => { if (Math.sin(td) < Math.sin(a)) { td = Math.cos(td) < 0 ? Math.PI - a : a; own = false; } }, under = a => { if (Math.sin(td) > -Math.sin(a)) td = Math.cos(td) < 0 ? a - Math.PI : -a; };
    const flat = Math.max(0, this.P.z - this.zT - 1.2); if (flat > 0) level(Math.min(.9, .12 * flat)); const atLip = this.N.y < mix(.15, .24, ss(-5, -1, s)) * ss(4, 1.5, s) + .10 * ss(1.5, 4, s) || this.u < TIP + 10;
    if (atLip && Math.sin(this.th) > -.1) { if (s < -6.5 && climb > 5.8 && attack && rise > top + (inp.rise === undefined ? 1.2 : 3.8) && this.th > 1.04 && this.th < 1.9) return this.launch(climb); if (s > 3.3 && s < 9 && attack && climb > 2.8) return this.wipe('Pulled over with the lip'); this.lipT = .35; this.armed = false; under(.55); }
    this.lipT = Math.max(0, this.lipT - dt); const lip = this.lipT > 0; if (lip && s > 0) under(.35);
    // the short way round; but turning back he swings down the face, not up over the lip, unless the pointer is clearly up there
    const TAU = 2 * Math.PI, over = lip ? 2.6 : mix(.3, 1.2, ss(.4, 2, bot)); let d = ((td - this.th) % TAU + TAU + Math.PI) % TAU - Math.PI; { const e = d > 0 ? d - TAU : d + TAU, cost = q => { const a = this.th, b = a + q, lo = Math.min(a, b), n = Math.PI / 2 + TAU * Math.ceil((lo - Math.PI / 2) / TAU); return Math.abs(q) + (n < Math.max(a, b) ? over : 0) - (q * this.om > .3 ? .5 : 0); }; if (cost(e) < cost(d)) d = e; }
    const rate = 2.4 * hard * (lip ? 1.35 : 1), want = clamp(d * 6, -rate, rate), gap = Math.abs(want - this.om); this.wish = clamp(d * 2.6, -rate, rate); // where he means to go, for the body to lead with
   
    // thrown from one rail to the other again and again at speed, the board catches an edge
    this.strain = Math.max(0, this.strain - dt * .5); if (gap > 2.2 && want * this.om < 0 && Math.sign(want) !== this.edge) { this.edge = Math.sign(want); if (!lip && own && this.v > 6) this.strain += .46 * Math.min(1, (gap - 1.2) / 2.6) * (.7 + .3 * ss(7, 12, this.v)); }
    this.om += (want - this.om) * (1 - Math.exp(-dt * 15)); this.th += this.om * dt; const fwd = (1 + Math.cos(this.th)) / 2; // 1 down the line, 0 back at the curl
    { if (fwd < .3) this.out = true; else if (fwd > .9 && (this.v > 6.8 || s < 1) || slow > .2) this.out = false; const w = Math.max(behind ? 1 : 0, ss(.75, .35, fwd), this.out ? .85 : 0); this.backA += (w - this.backA) * Math.min(1, dt * (w > this.backA ? 6 : 2.2)); } // the curl waits for a surfer who turns back to it, until he has come round and has his speed again: see peel()
    // speed: the slope and the pocket push; the rider's weight forward lets it run, weight on the tail stops it
    const dy = Math.cos(this.th) * this.ex.y + Math.sin(this.th) * ey, steep = ss(.15, .75, 1 - Math.max(0, this.N.y)), power = ss(-24, -7, s) * (.3 + .7 * Math.max(steep, .35 * ss(3.2, 0, flat))) * Math.max(0, Math.cos(this.th * .8));
    // Too far out in front, or too far out on the flat, nothing pushes any more: the board slows, settles into the water, and in the end goes under.
    const dead = this.dead = Math.max(ss(-16.5, -26, s), ss(1.2, 4.2, flat) * ss(-2, -7, s)) * (1 - deepAt(this.x)) * (1 - .65 * this.backA);
    this.sink = clamp(this.sink + dt * (dead > .12 ? dead * (.16 + .62 * ss(6.4, 3.6, this.v)) : -.9 * ss(3, 5.5, this.v)), 0, 1.05);
    let pace = 7.15 - .45 * ss(-7, -16, s) + (go > 0 ? 4.3 * ss(-28, -13, s) : 3.4 + .6 * ss(-5, -12, s)) * go; pace = (pace - 4.4 * dead) * (1 - .45 * this.sink); pace = mix(4.4, pace, ss(.1, .7, fwd)); /* back toward the curl nothing pushes him */ if (s > 3 && go > -.35) pace += clamp((s - 5) * .4, -.4, 2.4); const push = (1.4 + 3.4 * power) * (1 + .35 * Math.max(0, go)), brake = 1.0 + 6.4 * slow + 6 * ss(.7, .2, fwd) + 3.2 * dead + 2 * this.sink;
    let acc = -G * dy * .62 + clamp((pace - this.v) * 1.9, -brake, push) - Math.abs(this.om) * this.v * .030 - flat * .8; if (this.om > .5 && this.h < .45) acc += 3.2 * Math.min(1.3, this.om) * (1 - slow); if (this.v > 11) acc -= (this.v - 11) * .9; if (Math.abs(this.th) > 1.7) acc -= 1.2;
    this.stall += (slow - this.stall) * Math.min(1, dt * 9); this.go = (this.go || 0) + (go - (this.go || 0)) * Math.min(1, dt * 7);
    this.v = clamp(this.v + acc * dt, 2.5, 14.5); this.bog = this.v < 2.6 && s < 3 && this.popped > 1.5 && this.sink < .1 && this.backA < .1 ? (this.bog || 0) + dt : 0;
    // move
    const cx = Math.cos(this.th) * this.ex.x, tubed = ss(.5, 2.5, s); let up = this.v * Math.sin(this.th); if (up > 0) up *= mix(1, ss(.0, .30, this.N.y), tubed); const lim = mix(-.02, .14, tubed); if (this.N.y < lim) up -= (lim - this.N.y) * 9; /* nobody rides the ceiling */ if (up < 0) up *= 1 - .6 * this.backA * ss(-1.5, 1.5, this.P.z - this.zT); /* the wave keeps drawing him in while he comes round */ this.x += this.v * cx * dt; let du = -up / this.mu * dt; const flow = C * .16 * ss(1.5, 6, flat + 1.2); du -= flow / this.mu * dt; this.u = clamp(this.u + du, IC + 6, NU - 60); this.solve();
    if (this.N.y < .06 && this.u < INN + 12) { this.u += (6 + 40 * (.06 - this.N.y)) * dt / Math.max(this.mu, .02) * .05; this.u = Math.min(this.u, INN + 14); this.solve(); this.lipT = Math.max(this.lipT, .12); }
    this.vel.copy(this.ex).multiplyScalar(this.v * Math.cos(this.th)).addScaledVector(this.eu, this.v * Math.sin(this.th));
    this.orient(dt); this.judge(dt); this.dangers(dt, dive);
    this.trailT = (this.trailT || 0) + dt; if (this.trailT > .0225) { this.trailT = 0; const wide = 1 + 1.1 * ss(.5, .12, S.k), back = .74 * S.k, tx = this.x - back * Math.cos(this.th) * this.ex.x; surf(tx, this.u + back * Math.sin(this.th) / this.mu, S.xb, a); this.trail.push({ x: tx, b: a.label + FLOW * (S.ts ?? S.t), w: (.11 + .08 * Math.min(2, Math.abs(this.om))) * S.k * wide, t: S.ts ?? S.t, a: (.55 + .3 * Math.min(1, Math.abs(this.om))) * ss(.05, .7, this.popped), dx: -Math.sin(this.th), db: 1 }); if (this.trail.length > 130) this.trail.shift(); }
  }
  // the same heading, counted a whole turn on or back
  wind(a) { this.th += a; if (this.sw) this.sw.a += a; }
  dangers(dt, dive) {
    const S = this.sea, s = this.s, dz = this.tipZ - this.P.z, under = dz > .15 && this.u > INN - 30 && s > 2.2 && this.tipY > this.yT + .15 || (dz > .15 && s > 9 && s < 13.6); const was = this.barrel;
    this.barrel += ((under && s > 3.0 ? 1 : 0) - this.barrel) * Math.min(1, dt * 7); const inside = under && s > 3.4;
    if (inside) { this.barrelT += dt; this.depth = Math.max(this.depth, s - 3); } else if (this.barrelT > 0) { this.outT = (this.outT || 0) + dt; if (this.outT > .35) { const T = this.barrelT; if (T > .65) this.say(T > 3 ? 'Deep barrel' : T > 1.3 ? 'Barrel' : 'Head dip', T > .8 ? 1.4 + 2.0 * T + this.depth * .12 * T : .45, T > 1.3); this.barrelT = 0; this.depth = 0; this.outT = 0; } } if (inside) this.outT = 0;
    if (this.popped < 1.2) return; if (this.strain > 1) return this.wipe('Caught a rail'); if (this.sink >= 1) return this.wipe('Sank on the flat', true); if (this.bog > .8) return this.wipe('Ran out of speed', true);
    if (dive && this.high > 0 && this.h < .09 && this.th < -.85 && this.th > -1.8 && this.v > 8) return this.wipe('Buried the nose'); const tall = Math.min(S.k, 1.2), headY = this.P.y + (this.stall > .4 || this.barrel > .5 ? .95 : 1.35) * tall;
    if (s > 4 && s < 13 && dz < .20 && dz > -.60 && this.tipY < headY && this.tipY > this.P.y - .3) return this.wipe('The lip landed on you');
    this.foamT = s > 11.4 ? this.foamT + dt : Math.max(0, this.foamT - dt * 2); if (this.foamT > .24 || s > 14.5) return this.wipe(this.barrelT > .4 ? 'The foam ball got you' : 'Caught by the whitewater');
    if (s < -46) return this.finish('Outran the wave');
  }
  judge(dt) { // a turn is one continuous swing of the board; judge it when the swing ends
    const w = this.om, dir = Math.abs(w) < .32 ? 0 : Math.sign(w), k = this.sw ??= { d: 0 }; if (k.d && dir !== k.d) { this.score(k, this.th); k.d = 0; } if (dir && !k.d) Object.assign(k, { d: dir, a: this.th, h: this.h, v: this.v, w: 0, top: false }); if (k.d) { k.top ||= this.lipT > 0; k.h = k.d < 0 ? Math.max(k.h, this.h) : Math.min(k.h, this.h); k.v = Math.max(k.v, this.v); k.w = Math.max(k.w, Math.abs(w)); }
    this.wrapT = Math.max(0, (this.wrapT || 0) - dt); }
  score(k, end) { const sw = Math.abs(end - k.a); if (this.popped < 1 || sw < .85) return; const pw = clamp((k.v - 4) / 5.5, .25, 1.4) * clamp(sw / 1.7, .5, 1.5) * clamp(k.w / 1.8, .6, 1.25);
    if (Math.abs(end) > 1.4 && sw > 1.3) { this.say('Cutback', 1.35 * pw + .3); this.wrapT = 5; } else if (Math.abs(k.a) > 1.4 && sw > 1.3 && this.wrapT > 0 && this.s > -2) { this.say('Roundhouse', 1.0 * pw + .3, true); this.wrapT = 0; } else if (Math.abs(k.a) > 1.4) return;
    else if (k.d < 0 && (k.h > .58 || k.top)) this.say(sw > 1.45 ? 'Off the lip' : 'Top turn', (sw > 1.45 ? 1.45 : .75) * pw, sw > 1.45 && pw > .8); else if (k.d > 0 && k.h < .45 && sw > 1.25) this.say('Bottom turn', .3 * pw); }
  launch(up) { this.mode = 'air'; this.airT = 0; this.spin = 0; this.vel.copy(this.ex).multiplyScalar(this.v * Math.cos(this.th) * .9 + 1.6).addScaledVector(this.eu, up); this.vel.y = Math.min(5.3, Math.max(this.vel.y, up * .72) + .5); this.vel.z = 1.35; this.yaw = Math.atan2(-this.vel.z, this.vel.x) + .9; this.airQ = this.q.clone(); this.airUp = this.N.clone(); this.say('air'); }
  // gap between the rider's head and the face or the lip, so the body leans away before it touches the water
  headroom() { return this.head && this.s > -4 ? this.gapTo(this.head, 22).r : 9; }
  // nearest water to a point beside the wave: signed distance (negative is under water) and the way out
  gapTo(H, n) {
    const G = this.gapO ||= { r: 9, ny: 1, nz: 0 }; G.r = 9; const u0 = Math.max(this.u + 6, n > 22 ? IT + 30 : 0), du = (u0 - (TIP + 2)) / n; if (du <= 0) return G; let ay = 0, az = 0;
    for (let i = 0; i <= n; i++) { surf(H.x + .1 * (n < 30), u0 - i * du, this.sea.xb, d); if (i) { const ty = d.y - ay, tz = d.z - az, L = ty * ty + tz * tz + 1e-6, q = clamp(((H.y - ay) * ty + (H.z - az) * tz) / L, 0, 1), y = H.y - ay - ty * q, z = H.z - az - tz * q; let r = Math.hypot(y, z); if (z * ty - y * tz < 0) r = -r; if (Math.abs(r) < Math.abs(G.r)) { G.r = r; const l = Math.sqrt(L); G.ny = -tz / l; G.nz = ty / l; } } ay = d.y; az = d.z; }
    return G;
  }
  topAt(x, z) { // highest water at a spot
    let best = -9, bu = IT; const xb = this.sea.xb; let py = 0, pz = 0; for (let u = M.NE; u < NU - M.NE; u += 3) { surf(x, u, xb, e); if (u > M.NE && (pz - z) * (e.z - z) <= 0) { const t = Math.abs(e.z - pz) < 1e-5 ? 0 : (z - pz) / (e.z - pz), y = py + (e.y - py) * t; if (y > best) { best = y; bu = u - 3 + 3 * t; } } pz = e.z; py = e.y; } return { y: best, u: bu }; }
  air(dt, inp) {
    this.airT += dt; this.runT += dt; this.vel.y -= G * dt * .92 / PACE; this.P.addScaledVector(this.vel, dt); this.x = this.P.x; const sp = inp.x < -.3 ? 6.8 * ss(.3, .7, -inp.x) : 0; this.om += (sp - this.om) * Math.min(1, dt * 6); const dyaw = this.om * dt; this.spin += dyaw; const aim = Math.atan2(-this.vel.z, this.vel.x); if (!sp) { let er = Math.atan2(Math.sin(aim - this.yaw), Math.cos(aim - this.yaw)); this.yaw += er * Math.min(1, dt * 6.5); } this.yaw += dyaw;
    surf(this.x, IC, this.sea.xb, a); this.s = a.s; surf(this.x, TIP, this.sea.xb, d); this.tipZ = d.z; this.tipY = d.y; const top = this.topAt(this.x, this.P.z);
    const f = V().set(Math.cos(this.yaw), clamp(this.vel.y * .06, -.4, .4), -Math.sin(this.yaw)).normalize(), upv = V().set(0, 1, .25).normalize(); const l = V().crossVectors(upv, f).normalize(); upv.crossVectors(f, l); const m = new THREE.Matrix4().makeBasis(l, upv, f); const tq = new THREE.Quaternion().setFromRotationMatrix(m); this.q.slerp(tq, Math.min(1, dt * 9)); this.dir.copy(f);
    if (this.airT > .12 && this.P.y <= top.y + .03 && this.vel.y < 0) {
      const er = Math.abs(Math.atan2(Math.sin(aim - this.yaw), Math.cos(aim - this.yaw))), rot = Math.round(Math.abs(this.spin) / Math.PI) * 180; this.u = Math.max(top.u, TIP + 8); 
      if (this.s > 8 || (er > 1.05 && er < 2.2) || (inp.rise ?? 0) > 2.1) /* still looking up at the sky */ return this.wipe(this.s > 8 ? 'Landed in the whitewater' : 'Lost the landing');
      this.mode = 'ride'; this.solve(); this.th = clamp(-.75, -1.2, 1); this.om = 0; this.sw = null; this.v = clamp(Math.hypot(this.vel.x, this.vel.y * .45) * (er > .8 ? .8 : 1), 5, 12); this.lipT = .3; this.say(rot >= 540 ? rot + ' air' : rot >= 360 ? '360 air' : rot >= 180 ? 'Air reverse' : 'Air', 1.4 + this.airT * 1.6 + rot / 360 * 2.4, true); this.landed = 1; }
    if (this.P.y < -4) this.wipe('Lost the landing');
  }
  orient(dt) { // board follows the surface and leans into its turns
    const d3 = this.dir.copy(this.ex).multiplyScalar(Math.cos(this.th)).addScaledVector(this.eu, Math.sin(this.th)); const want = this.mode === 'paddle' ? 0 : clamp(Math.atan(this.v * this.om * PACE * PACE / G) * .74, -.95, .95); this.roll += (want - this.roll) * Math.min(1, dt * 12); const up = V().copy(this.N); if (this.mode === 'ride' || this.mode === 'exit') { this.set += (.62 * this.room * ss(.12, .75, 1 - this.N.y) * (1 - .75 * ss(.35, 1.6, Math.abs(this.om))) * Math.abs(Math.cos(this.th)) - this.set) * Math.min(1, dt * 9); this.room = clamp(this.room + clamp((this.gap = this.mode === 'ride' ? this.headroom() / this.sea.k : 9) - .36, -.3, .12) * 22 * dt, -.7, 1); up.y += this.set; up.normalize(); } const f = V().copy(d3); const l = V().crossVectors(up, f).normalize(); up.addScaledVector(l, Math.tan(this.roll * .85)).normalize(); if (up.y < .12) { const y = .12 - .28 * (1 - Math.exp((up.y - .12) / .28)), h = Math.hypot(up.x, up.z) || 1, k = Math.sqrt(1 - y * y) / h; up.set(up.x * k, y, up.z * k); } /* laid right over at the lip, but never upside down */ f.addScaledVector(this.N, .05).normalize(); l.crossVectors(up, f).normalize(); up.crossVectors(f, l); const q = new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(l, up, f)); this.q.slerp(q, dt >= 1 ? 1 : Math.min(1, dt * 20)); this.up = up; }
  // soft: he topples off a board that has stopped under him, instead of being thrown
  wipe(why, soft) { if (this.mode === 'wipe' || this.mode === 'exit') return; this.why = why; this.mode = 'wipe'; this.fallT = 0; const r = () => Math.random() - .5; const m = soft ? .3 : 1; this.vel.multiplyScalar(.7); this.vel.y = Math.max(this.vel.y * .3, 0) + 1.6 * m; this.vel.z += .8; this.sep = { boardPos: this.P.clone().addScaledVector(this.N, .06 * this.sea.k), boardQ: this.q.clone(), boardV: V().set(this.vel.x * .6, 3.6 * m, (1.6 + r()) * m), w: [(3.2 + r() * 2) * (soft ? .5 : 1), r() * 3 * m, (2.5 + r() * 3) * m], w2: (5 + r() * 3) * m, dq: new THREE.Quaternion(), e: new THREE.Euler() }; if (this.barrelT > .8) this.say('Barrel, not made', .4 + this.barrelT * .35); this.barrelT = 0; this.say('wipe'); }
  finish(why) { if (this.mode === 'wipe' || this.mode === 'exit') return; if (this.barrelT > .45) this.say('Barrel', 1.4 + 2 * this.barrelT, true); this.why = why; this.mode = 'exit'; this.fallT = 0; this.barrelT = 0; this.barrel = 0; }
}

// A rider that plays itself: for the title screen and for testing.
export class Bot {
  constructor(seed = 1) { this.y = 0; this.k = seed; this.t = 0; this.plan = 'down'; this.want = 0; }
  input(p, dt) { const i = this.plot(p, dt); this.y += (i.y - this.y) * (1 - Math.exp(-dt * 7)); i.y = this.y; return i; }
  plot(p, dt) {
    this.t += dt; const s = p.s, i = { x: .75, y: 0, stall: false, go: true }; if (p.mode === 'air') return { x: this.k % 8 === 7 && p.airT < .85 ? -1 : 0, y: 0, stall: false };
    if (p.mode !== 'ride') return i; const T = p.runT % 24;
    if (T > 9 && T < 17.5) { // sit in the barrel: hold back until the lip comes over, keep pace inside, then run for the light
      i.x = T > 15.5 ? 1 : s < 7.5 ? .1 : .6; i.stall = T < 15.5 && s < 4.5; i.y = clamp((.36 - p.h) * 1.6, -.6, .6); return i; }
    if (s > 3) { i.x = 1; i.y = clamp((.45 - p.h) * 1.4, -.6, .6); return i; }
    if (this.plan === 'down') { i.x = .3; i.y = -.7; if (p.h < .28) { this.plan = 'up'; this.k++; } } else if (this.plan === 'up') { i.x = .1; i.y = 1; if (p.lipT > 0 || (this.k % 3 && p.h > .82)) { this.plan = s < -9 ? 'cut' : 'down'; this.t = 0; } } else { i.x = -1; if (p.th < -2.7 || this.t > 1.7 || s > -2.5) this.plan = 'down'; }
    return i; }
}
