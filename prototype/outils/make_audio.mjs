// Fabrique tous les sons du prototype par synthèse. Usage : node make_audio.mjs <dossier de sortie>
import fs from 'fs';
import path from 'path';
const SR = 44100, out = process.argv[2];
fs.mkdirSync(out, { recursive: true });
let seed = 1234567;
const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647) * 2 - 1;
const N = s => Math.round(s * SR);
const buf = s => new Float32Array(N(s));
const TAU = Math.PI * 2;
const env = (t, a, d) => (t < a ? t / a : Math.exp(-(t - a) / d));
const add = (b, f, at = 0) => { const o = N(at); for (let i = o; i < b.length; i++) b[i] += f((i - o) / SR, i); return b; };
const filt = (b, type, f0, q = 0.7) => { // biquad, f0 fixe ou fonction du temps
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0; const o = new Float32Array(b.length); let c;
  for (let i = 0; i < b.length; i++) {
    if (i % 32 === 0) {
      const f = Math.min(SR * 0.45, typeof f0 === 'function' ? f0(i / SR) : f0), w = TAU * f / SR, a = Math.sin(w) / (2 * q), k = Math.cos(w);
      const n = type === 'lp' ? [(1 - k) / 2, 1 - k, (1 - k) / 2] : type === 'hp' ? [(1 + k) / 2, -1 - k, (1 + k) / 2] : [a, 0, -a];
      c = [n[0] / (1 + a), n[1] / (1 + a), n[2] / (1 + a), -2 * k / (1 + a), (1 - a) / (1 + a)];
    }
    const y = c[0] * b[i] + c[1] * x1 + c[2] * x2 - c[3] * y1 - c[4] * y2;
    x2 = x1; x1 = b[i]; y2 = y1; y1 = y; o[i] = y;
  } return o;
};
const noise = (s, e = () => 1) => { const b = buf(s); for (let i = 0; i < b.length; i++) b[i] = rnd() * e(i / SR); return b; };
const mix = (...p) => { const n = Math.max(...p.map(([b]) => b.length)), o = new Float32Array(n); for (const [b, g] of p) for (let i = 0; i < b.length; i++) o[i] += b[i] * g; return o; };
const verb = (b, tail = 0.5, wet = 0.25) => { // écho de galerie
  const o = new Float32Array(b.length + N(tail)), w = new Float32Array(o.length);
  for (const [d, g] of [[0.0297, .78], [0.0371, .76], [0.0411, .74], [0.0437, .72]]) { const n = N(d), l = new Float32Array(o.length); for (let i = 0; i < o.length; i++) { l[i] = (b[i] || 0) + (i >= n ? l[i - n] * g : 0); w[i] += l[i] * 0.25; } }
  const f = filt(w, 'lp', 3200); for (let i = 0; i < o.length; i++) o[i] = (b[i] || 0) + f[i] * wet; const e = N(0.05); for (let i = 0; i < e; i++) o[o.length - 1 - i] *= i / e; return o;
};
const seam = (b, s) => { // boucle sans clic : fondu de la fin dans le début
  const n = N(s), o = b.slice(0, b.length - n); for (let i = 0; i < n; i++) { const k = i / n; o[i] = b[i] * Math.sqrt(k) + b[b.length - n + i] * Math.sqrt(1 - k); } return o;
};
const report = [];
const save = (name, b, peak = 0.8, loop = false) => {
  let dc = 0; for (const v of b) dc += v / b.length; let m = 1e-9; for (let i = 0; i < b.length; i++) { b[i] -= dc; m = Math.max(m, Math.abs(b[i])); }
  if (!loop) { const e = Math.min(N(0.006), b.length); for (let i = 0; i < e; i++) b[b.length - 1 - i] *= i / e; }
  const d = Buffer.alloc(44 + b.length * 2); let rms = 0;
  d.write('RIFF', 0); d.writeUInt32LE(36 + b.length * 2, 4); d.write('WAVEfmt ', 8); d.writeUInt32LE(16, 16); d.writeUInt16LE(1, 20); d.writeUInt16LE(1, 22); d.writeUInt32LE(SR, 24); d.writeUInt32LE(SR * 2, 28); d.writeUInt16LE(2, 32); d.writeUInt16LE(16, 34); d.write('data', 36); d.writeUInt32LE(b.length * 2, 40);
  for (let i = 0; i < b.length; i++) { const v = b[i] / m * peak; rms += v * v; d.writeInt16LE(Math.round(v * 32767), 44 + i * 2); }
  fs.writeFileSync(path.join(out, name + '.wav'), d);
  report.push(`${name} ${(b.length / SR).toFixed(2)}s rms ${(10 * Math.log10(rms / b.length)).toFixed(0)}dB` + (loop ? ` raccord ${Math.abs(b[0] - b[b.length - 1]).toFixed(3)}` : ''));
};
const modal = (s, modes) => { const b = buf(s); for (const [f, g, d] of modes) add(b, t => Math.sin(TAU * f * t) * g * env(t, 0.0008, d)); return b; };
const sweep = (s, f, g) => { const b = buf(s); let p = 0; for (let i = 0; i < b.length; i++) { const t = i / SR; p += f(t) / SR; b[i] = Math.sin(TAU * p) * g(t); } return b; };
const vowel = (s, f, formants, g, breath = 0.02) => { // voix chantée : source riche puis formants
  const src = buf(s); let p = 0; for (let i = 0; i < src.length; i++) { const t = i / SR; p += f(t) / SR; src[i] = ((p % 1) * 2 - 1) * 0.6 + rnd() * breath; }
  const parts = formants.map(([ff, q, a]) => [filt(src, 'bp', ff, q), a]); const o = mix(...parts); for (let i = 0; i < o.length; i++) o[i] *= g(i / SR); return o;
};

// pioche et roche
[[1850, 1], [2140, 2], [1640, 3]].forEach(([f, n]) => save('pick' + n, verb(mix([modal(0.22, [[f, 1, .035], [f * 1.51, .6, .025], [f * 2.73, .4, .015], [f * .31, .7, .03]]), .8], [filt(noise(0.09, t => env(t, .0005, .014)), 'bp', 3400, .8), 1.5]), .25, .22), .7));
[1, 2, 3].forEach(n => { const b = mix([filt(noise(.32, t => env(t, .001, .06)), 'lp', t => 2600 - 5200 * t, .8), 1.3], [sweep(.2, t => 170 - 380 * t, t => env(t, .001, .05)), .8]); for (let k = 0; k < 7; k++) add(b, (t => { const f = 700 + 260 * k + 90 * n; return t => Math.sin(TAU * f * t) * .22 * env(t, .0005, .012); })(), .03 + Math.abs(rnd()) * .2); save('break' + n, verb(b, .3, .25), .8); });
{ const b = noise(1.2, t => env(t, .02, .35)); save('crumble', verb(filt(b, 'lp', t => 1500 - 700 * t, .9), .3, .2), .8); }
[1, 2].forEach(n => save('step' + n, filt(noise(.08, t => env(t, .002, .014)), 'lp', 700 + 300 * n), .35));
save('jump', sweep(.16, t => 240 + 1500 * t, t => env(t, .005, .05)), .3);
save('land', mix([filt(noise(.14, t => env(t, .001, .03)), 'lp', 500), 1], [sweep(.14, t => 110 - 260 * t, t => env(t, .001, .04)), 1]), .5);
save('hurt', mix([vowel(.34, t => 330 - 420 * t, [[800, 5, 1], [1250, 6, .7], [2600, 8, .3]], t => env(t, .008, .1)), 1], [filt(noise(.1, t => env(t, .001, .02)), 'lp', 1800), .3]), .8);
// butin
save('nugget', modal(.35, [[1760, 1, .07], [2640, .5, .05], [3520, .3, .04]]), .45);
{ const b = buf(.9);[523, 659, 784, 1047, 1319].forEach((f, k) => add(b, t => (Math.sin(TAU * f * t) + .4 * Math.sin(TAU * f * 2 * t)) * env(t, .004, .16), k * .075)); save('jackpot', verb(b, .5, .3), .7); }
save('coin', mix([modal(.4, [[2093, 1, .09], [3136, .6, .07], [4699, .3, .04]]), 1], [filt(noise(.05, t => env(t, .001, .01)), 'hp', 4000), .4]), .5);
{ const b = buf(.7); add(b, t => Math.sin(TAU * 1568 * t) * env(t, .001, .12)); add(b, t => Math.sin(TAU * 2349 * t) * env(t, .001, .18), .09); save('buy', mix([b, 1], [filt(noise(.12, t => env(t, .002, .03)), 'bp', 2500), .8]), .6); }
// géodes : syllabes, chant, sanglot, rot, aspiration
[['a', [[730, 7, 1], [1090, 8, .7], [2440, 10, .3]]], ['e', [[530, 7, 1], [1840, 9, .6], [2480, 10, .3]]], ['i', [[300, 7, 1], [2290, 10, .5], [3010, 11, .3]]], ['o', [[500, 7, 1], [880, 8, .8], [2400, 10, .2]]]].forEach(([v, f]) => save('vox_' + v, vowel(.12, t => 215 - 120 * t, f, t => Math.min(1, t / .012) * Math.min(1, (.12 - t) / .035)), .6));
save('diva', verb(vowel(1.15, t => 440 * (1 + .012 * Math.sin(TAU * 5.6 * t) * Math.min(1, t * 3)), [[820, 9, 1], [1180, 10, .8], [2900, 12, .55]], t => Math.min(1, t / .08) * Math.min(1, (1.15 - t) / .3)), .6, .35), .65);
{ const b = buf(1.1);[0, .24, .46].forEach((at, k) => { const v = vowel(.3, t => 520 - 520 * t - 40 * k, [[420, 6, 1], [900, 7, .6], [2500, 9, .25]], t => env(t, .03, .09), .06); for (let i = 0; i < v.length; i++) b[N(at) + i] += v[i]; }); save('sob', verb(b, .4, .3), .55); }
save('burp', filt(vowel(.75, t => 82 - 30 * t + 9 * Math.sin(TAU * 21 * t), [[340, 4, 1], [720, 5, .8], [1500, 6, .3]], t => env(t, .02, .3) * (.7 + .3 * Math.sin(TAU * 26 * t)), .12), 'lp', 1900), .85);
save('inhale', filt(noise(.9, t => Math.pow(t / .9, 2)), 'bp', t => 300 + 2200 * t * t, 3), .6);
save('knock', modal(.25, [[190, 1, .04], [410, .5, .025], [830, .3, .012]]), .7);
save('dragon', mix([vowel(.6, t => 620 + 260 * Math.sin(TAU * 3.2 * t), [[900, 5, 1], [2100, 7, .8], [3300, 9, .4]], t => env(t, .02, .22), .1), 1], [filt(noise(.6, t => env(t, .05, .2)), 'bp', 900, 1), .5]), .7);
save('squeak', sweep(.22, t => 1500 + 900 * Math.sin(TAU * 13 * t), t => env(t, .008, .07)), .45);
{ const b = buf(.5);[0, .13, .27].forEach(at => { const c = filt(noise(.09, t => env(t, .002, .02)), 'bp', 1500, 1.2); for (let i = 0; i < c.length; i++) b[N(at) + i] += c[i]; }); save('munch', b, .6); }
// dangers
save('hiss', filt(noise(1.6, t => Math.min(1, t * 8) * (.5 + .5 * t / 1.6)), 'hp', t => 2600 + 1400 * t, .8), .4);
save('boom', verb(mix([sweep(1.1, t => 92 * Math.exp(-t * 2.4) + 26, t => env(t, .002, .34)), 1.6], [filt(noise(1.1, t => env(t, .001, .2)), 'lp', t => 2400 * Math.exp(-t * 4) + 160), 1.5]), .7, .35), .95);
save('steam', verb(mix([filt(noise(.8, t => env(t, .004, .2)), 'bp', t => 5200 - 4600 * t, .7), 1.3], [sweep(.4, t => 130 - 180 * t, t => env(t, .001, .09)), 1]), .4, .25), .75);
save('fire', filt(noise(.5, t => env(t, .05, .14) * (.7 + .3 * Math.sin(TAU * 31 * t))), 'bp', 900, .8), .45);
save('quake', verb(filt(noise(3.2, t => Math.min(1, t * 2) * Math.min(1, (3.2 - t) / 1.2) * (.7 + .3 * Math.sin(TAU * 7.3 * t))), 'lp', 170, 1.1), .6, .3), .9);
save('drip', sweep(.12, t => 900 + 5200 * t, t => env(t, .002, .03)), .3);
{ const b = buf(1.5);[0, .75].forEach(at => add(b, t => t < .7 ? (Math.sin(TAU * (t < .35 ? 740 : 554) * t) + .3 * Math.sin(TAU * (t < .35 ? 1480 : 1108) * t)) * Math.min(1, t * 60) * Math.min(1, Math.max(0, .7 - t) * 30) : 0, at)); save('siren', verb(b, .5, .35), .55); }
save('shard', modal(.3, [[2900, 1, .05], [4350, .7, .04], [5900, .4, .03]]), .35);
save('echo', verb(modal(.25, [[1240, 1, .05], [1865, .5, .04]]), .5, .6), .4);
save('tick', modal(.06, [[1900, 1, .008], [950, .6, .01]]), .4);
save('beat', modal(.2, [[1318, 1, .06], [1976, .7, .05]]), .5);
// ascenseur
save('ding', verb(modal(1.1, [[1046, 1, .35], [2093, .5, .22], [3150, .25, .12]]), .4, .3), .55);
save('clonk', verb(modal(.3, [[210, 1, .05], [530, .7, .04], [1270, .4, .02]]), .25, .2), .7);
{ const b = buf(2.4); add(b, t => { const w = TAU * 55; return .5 * Math.sin(w * t) + .28 * Math.sin(w * 2 * t) + .16 * Math.sin(w * 3 * t + Math.sin(TAU * 5 * t)); }); save('lift', seam(mix([b, 1], [filt(noise(2.4), 'bp', 600, 1.5), .25]), .4), .4, true); }
save('whistle', sweep(.5, t => 1900 + 380 * Math.sin(TAU * 9 * t) + (t > .25 ? 500 : 0), t => Math.min(1, t * 40) * Math.min(1, (.5 - t) * 12)), .35);
// atelier
save('ui', modal(.08, [[880, 1, .015], [1320, .5, .01]]), .3);
save('crack', verb(mix([filt(noise(.3, t => env(t, .0005, .05)), 'hp', 900), 1], [modal(.3, [[620, 1, .03], [1430, .8, .02], [2870, .5, .015]]), 1]), .4, .3), .8);
{ const b = buf(1.6);[1047, 1319, 1568, 2093, 2637, 3136].forEach((f, k) => add(b, t => Math.sin(TAU * f * t) * env(t, .003, .3) * .6, k * .06)); save('reveal', verb(b, .6, .4), .6); }
{ const b = buf(1.2);[392, 349, 311, 233].forEach((f, k) => add(b, t => (Math.sin(TAU * f * t) + .5 * Math.sin(TAU * f * 2 * t) + .3 * Math.sin(TAU * f * 3 * t)) * env(t, .01, .16), k * .22)); save('fail', b, .55); }
{ const b = buf(1.8);[523, 523, 523, 698, 880, 1047].forEach((f, k) => add(b, t => (Math.sin(TAU * f * t) + .45 * Math.sin(TAU * f * 2 * t) + .2 * Math.sin(TAU * f * 3 * t)) * env(t, .006, .22), [0, .12, .24, .36, .54, .72][k])); save('win', verb(b, .5, .3), .65); }
// ambiance et musiques en boucle
{ const L = 16, b = filt(noise(L + 2), 'lp', t => 240 + 90 * Math.sin(TAU * t / 8), .8); const d = buf(L + 2); add(d, t => (Math.sin(TAU * 55 * t) + .6 * Math.sin(TAU * 82.4 * t) + .3 * Math.sin(TAU * 110.3 * t)) * (.6 + .4 * Math.sin(TAU * t / 8)) * .16); for (let k = 0; k < 9; k++) { const at = 1 + Math.abs(rnd()) * 13, f = 900 + Math.abs(rnd()) * 900; add(d, t => Math.sin(TAU * (f + 3000 * t) * t) * env(t, .002, .03) * .22, at); } save('ambiance', seam(verb(mix([b, 1.1], [d, 1]), 0.05, .5), 2), .5, true); }
const pluck = (b, f, at, g, d = .28) => add(b, t => (Math.sin(TAU * f * t) + .5 * Math.sin(TAU * 2 * f * t) * Math.exp(-t * 8) + .25 * Math.sin(TAU * 3 * f * t) * Math.exp(-t * 14)) * env(t, .003, d) * g, at);
const wrap = (b, len) => { const n = N(len), o = b.slice(0, n); for (let i = n; i < b.length; i++) o[i - n] += b[i]; return o; };
const hz = m => 440 * Math.pow(2, (m - 69) / 12);
{ // atelier : petit swing nonchalant, huit mesures
  const bpm = 104, q = 60 / bpm, len = q * 32, b = buf(len + 2), ch = [[45, 60, 64, 67], [50, 60, 65, 69], [43, 59, 62, 65], [48, 59, 64, 67], [41, 57, 60, 64], [47, 57, 62, 65], [40, 56, 59, 62], [45, 57, 60, 64]];
  ch.forEach((c, m) => { [0, 1, 2, 3].forEach(k => pluck(b, hz(c[0] - 5 + [0, 7, 12, 7][k]), (m * 4 + k) * q, .5, .22)); [1, 2.67].forEach(k => c.slice(1).forEach(n => pluck(b, hz(n), (m * 4 + k) * q, .16, .12))); });
  [[0, 76], [.67, 74], [1, 72], [2.67, 69], [4, 72], [5, 74], [5.67, 77], [6.67, 76], [8, 74], [9, 71], [10.67, 67], [12, 71], [12.67, 72], [13.67, 76], [16, 81], [16.67, 79], [17.67, 76], [19, 72], [20, 74], [21, 77], [22.67, 74], [24, 71], [24.67, 74], [25.67, 80], [28, 81], [29, 76], [30.67, 72]].forEach(([k, n]) => pluck(b, hz(n), k * q, .3, .2));
  for (let k = 0; k < 32; k++) { const h = filt(noise(.05, t => env(t, .001, .012)), 'hp', 6500), at = N((k + (k % 2 ? 0 : 0)) * q), a2 = N((k + .67) * q); for (let i = 0; i < h.length; i++) { b[at + i] += h[i] * (k % 2 ? .3 : .12); if (k % 2) b[a2 + i] += h[i] * .14; } }
  save('atelier', wrap(b, len), .55, true);
}
{ // fin de poste : basse pressée à 150 à la minute
  const q = 60 / 150, len = q * 32, b = buf(len + 1), r = [38, 38, 41, 43, 38, 38, 46, 45];
  for (let k = 0; k < 64; k++) pluck(b, hz(r[k >> 3] + (k % 4 === 2 ? 12 : k % 8 === 7 ? 10 : 0)), k * q / 2, .5, .1);
  for (let k = 0; k < 32; k++) { const at = N(k * q); add(b, t => t < .2 ? Math.sin(TAU * (50 + 70 * Math.exp(-t * 40)) * t) * env(t, .001, .06) * .8 : 0, k * q); const h = filt(noise(.05, t => env(t, .001, .014)), 'hp', 5000); for (let i = 0; i < h.length; i++) b[at + N(q / 2) + i] += h[i] * .35; }
  [[0, 74], [1.5, 77], [3, 74], [4, 81], [6, 79], [8, 77], [9.5, 81], [11, 77], [12, 86], [14, 84], [16, 74], [17.5, 77], [19, 74], [20, 81], [22, 79], [24, 82], [25, 81], [26, 79], [28, 81], [30, 85]].forEach(([k, n]) => pluck(b, hz(n), k * q, .22, .12));
  save('course', wrap(b, len), .6, true);
}
console.log(report.join('\n'));
