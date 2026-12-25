// Compose le jazz du trailer : un blues swing en fa à 160 à la noire, entièrement synthétisé.
// Usage : node make_trailer_music.mjs sortie.wav
// La mesure dure 1,5 s : le montage coupe sur les mesures (voir outils/monter_trailer.mjs).
// Plan : 4 mesures d'intro (contrebasse et claquements de doigts), 12 de thème, 8 de « stop-time », 12 de thème à pleins cuivres, accord final.
import fs from 'fs';

const SR = 48000, BEAT = 60 / 160, BAR = 4 * BEAT, SWING = 2 / 3;
const LENGTH = 36 * BAR + 4.6;
const N = Math.ceil(LENGTH * SR);
const L = new Float32Array(N), R = new Float32Array(N);
let seed = 20261225;
const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296);
const hz = m => 440 * Math.pow(2, (m - 69) / 12);

function put(t, dur, pan, fn) {
  const a = Math.max(0, Math.round(t * SR)), n = Math.round(dur * SR);
  const gl = Math.cos((pan + 1) * Math.PI / 4), gr = Math.sin((pan + 1) * Math.PI / 4);
  for (let i = 0; i < n && a + i < N; i++) {
    const v = fn(i / SR, i);
    L[a + i] += v * gl; R[a + i] += v * gr;
  }
}
const edge = (tt, dur, a = 0.006, r = 0.02) => Math.min(1, tt / a) * Math.min(1, Math.max(0, (dur - tt) / r));

function bass(t, m, dur, gain) {
  const w = 2 * Math.PI * hz(m);
  put(t, dur, 0, tt => gain * edge(tt, dur, 0.008, 0.03) * Math.exp(-tt / 0.55) *
    (Math.sin(w * tt) + 0.42 * Math.sin(2 * w * tt) * Math.exp(-tt / 0.25) + 0.16 * Math.sin(3 * w * tt) * Math.exp(-tt / 0.12)));
}
function piano(t, m, dur, gain, pan) {
  const w = 2 * Math.PI * hz(m);
  put(t, dur, pan, tt => gain * edge(tt, dur, 0.004, 0.05) *
    (Math.sin(w * tt) * Math.exp(-tt / 0.8) + 0.3 * Math.sin(2 * w * tt) * Math.exp(-tt / 0.35) + 0.1 * Math.sin(4 * w * tt) * Math.exp(-tt / 0.1)));
}
function horn(t, m, dur, gain, pan, fall = 0) {
  const f = hz(m); let phase = 0;
  put(t, dur, pan, tt => {
    const vib = tt > 0.2 ? 0.004 * Math.sin(2 * Math.PI * 5.4 * (tt - 0.2)) * Math.min(1, (tt - 0.2) / 0.25) : 0;
    const drop = fall > 0 && tt > dur - fall ? Math.pow(2, -5 * (tt - (dur - fall)) / fall / 12 * 2.4) : 1;
    phase += 2 * Math.PI * f * (1 + vib) * drop / SR;
    const bright = 0.45 + 0.55 * Math.exp(-tt / 0.18);
    let v = 0;
    for (let k = 1; k <= 9; k++) v += Math.sin(k * phase) * Math.pow(k, -1.15) * (k === 1 ? 1 : bright);
    return gain * edge(tt, dur, 0.022, 0.06) * v * 0.6;
  });
}
function noise(t, dur, gain, pan, decay, tone) {
  let low = 0, prev = 0;
  put(t, dur, pan, tt => {
    const x = rnd() * 2 - 1;
    low += tone * (x - low);          // tone près de 1 : clair ; près de 0 : sourd
    const high = low - prev; prev = low;
    return gain * Math.exp(-tt / decay) * high;
  });
}
function ride(t, gain) {
  noise(t, 0.5, gain * 1.3, 0.35, 0.16, 0.55);
  for (const f of [3150, 4380, 5870]) put(t, 0.5, 0.35, tt => gain * 0.16 * Math.sin(2 * Math.PI * f * tt) * Math.exp(-tt / 0.22) * Math.min(1, tt / 0.002));
}
const chick = (t, gain) => noise(t, 0.08, gain, -0.3, 0.022, 0.7);
const crash = (t, gain) => noise(t, 1.6, gain, 0.1, 0.5, 0.6);
function kick(t, gain) {
  let phase = 0;
  put(t, 0.3, 0, tt => { phase += 2 * Math.PI * (46 + 70 * Math.exp(-tt / 0.03)) / SR; return gain * Math.sin(phase) * Math.exp(-tt / 0.11) * Math.min(1, tt / 0.003); });
}
function snare(t, gain) {
  noise(t, 0.2, gain * 1.6, -0.1, 0.07, 0.5);
  put(t, 0.12, -0.1, tt => gain * 0.5 * Math.sin(2 * Math.PI * 190 * tt) * Math.exp(-tt / 0.04) * Math.min(1, tt / 0.003));
}
function snap(t, gain) {
  let y1 = 0, y2 = 0;
  const w = 2 * Math.PI * 1700 / SR, r = 0.985, a1 = 2 * r * Math.cos(w), a2 = -r * r;
  put(t, 0.09, 0.25, tt => { const y = (tt < 0.004 ? rnd() * 2 - 1 : 0) + a1 * y1 + a2 * y2; y2 = y1; y1 = y; return gain * 0.12 * y; });
}

// Accords : [note de basse, fondamentale (classe de hauteur), mineur ?]
const F7 = [41, 5, false], Bb7 = [34, 10, false], C7 = [36, 0, false], D7 = [38, 2, false], Gm7 = [43, 7, true];
const BLUES = [F7, Bb7, F7, F7, Bb7, Bb7, F7, D7, Gm7, C7, F7, C7];
const chords = [F7, D7, Gm7, C7, ...BLUES, F7, F7, Bb7, Bb7, F7, D7, Gm7, C7, ...BLUES, F7];
const section = bar => bar < 4 ? 'intro' : bar < 16 ? 'theme' : bar < 24 ? 'stop' : bar < 36 ? 'final' : 'fin';
const CUTS = new Set([4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30, 31, 32, 33, 34, 35]); // mesures où l'image change

function voicing([, pc, minor]) {
  const notes = (minor ? [3, 10, 14, 19] : [4, 10, 14, 21]).map(x => 48 + pc + x);
  return notes.map(n => (notes[3] > 73 ? n - 12 : n));
}
function stab(t, chord, dur, gain, fall = 0) {
  const v = voicing(chord);
  horn(t, v[0] + 12, dur, gain, -0.5, fall); horn(t, v[1], dur, gain, 0.5, fall); horn(t, v[2], dur, gain, -0.2, fall); horn(t, v[3], dur, gain * 0.9, 0.2, fall);
}

// Le thème : [temps dans la mesure, note, durée en temps]
const A1 = [[0, 72, .5], [SWING, 75, .33], [1, 77, 1.3], [2 + SWING, 75, .33], [3, 72, .8]];
const HEAD = [
  A1, [[SWING, 70, .33], [1, 68, .6], [1 + SWING, 65, 1.7]],
  A1, [[SWING, 70, .33], [1, 71, .3], [1 + SWING, 72, 1.7]],
  A1, [[SWING, 70, .33], [1, 68, .6], [1 + SWING, 65, 1.7]],
  A1, [[SWING, 70, .33], [1, 68, .6], [1 + SWING, 66, 1.7]],
  [[0, 67, .6], [SWING, 70, .33], [1, 74, .9], [2, 77, 1.7]],
  [[0, 76, .6], [SWING, 74, .33], [1, 72, .6], [1 + SWING, 70, .7], [2 + SWING, 67, 1.1]],
  [[0, 65, 1.8], [2 + SWING, 72, .33], [3, 77, .6]],
  [[1 + SWING, 72, .33], [2, 75, .5], [2 + SWING, 76, 1.0]],
];
const COMPS = [[[0, .35], [1 + SWING, 1.1]], [[SWING, .5], [2 + SWING, .9]], [[1, .4], [2 + SWING, 1.0]], [[0, .3], [SWING, .4], [3, .5]]];

let last = 41;
for (let bar = 0; bar < 36; bar++) {
  const t0 = bar * BAR, chord = chords[bar], next = chords[bar + 1], part = section(bar);
  const loud = part === 'final' ? 1.25 : 1;
  // Contrebasse : fondamentale, deux notes de l'accord, puis une note d'approche vers la mesure suivante.
  const third = chord[2] ? 3 : 4;
  const shapes = [[0, third, 7], [0, 7, 10], [0, third, 5 + 2], [12, 10, 7]];
  const shape = shapes[(bar * 7 + 3) % shapes.length];
  const approach = next[0] + (last >= next[0] ? 1 : -1);
  const line = [...shape.map(x => chord[0] + x), approach].map(n => (n > 50 ? n - 12 : n));
  line.forEach((n, beat) => bass(t0 + beat * BEAT, n, BEAT * 0.98, (part === 'stop' ? 0.2 : 0.3) * (beat === 0 ? 1.1 : 1)));
  last = line[3];
  // Batterie
  if (part === 'intro') {
    snap(t0 + BEAT, 1); snap(t0 + 3 * BEAT, 1);
    if (bar >= 2) [0, 1, 1 + SWING, 2, 3, 3 + SWING].forEach(b => ride(t0 + b * BEAT, 0.022));
    if (bar === 3) { snare(t0 + 3 * BEAT, 0.07); snare(t0 + (3 + SWING) * BEAT, 0.1); }
  } else if (part === 'stop') {
    chick(t0 + BEAT, 0.06); chick(t0 + 3 * BEAT, 0.06);
    if (bar === 23) for (let k = 0; k < 6; k++) snare(t0 + (2 + k / 3) * BEAT, 0.05 + 0.014 * k);
  } else {
    [0, 1, 1 + SWING, 2, 3, 3 + SWING].forEach((b, k) => ride(t0 + b * BEAT, (k === 1 || k === 4 ? 0.042 : 0.03) * loud));
    chick(t0 + BEAT, 0.05); chick(t0 + 3 * BEAT, 0.05);
    for (let b = 0; b < 4; b++) kick(t0 + b * BEAT, 0.06);
    if ((bar * 5) % 3 !== 0) snare(t0 + ((bar % 2 ? 2 : 0) + SWING) * BEAT, 0.035 * loud);
    if (bar === 15 || bar === 35) { snare(t0 + (2 + SWING) * BEAT, 0.07); snare(t0 + 3 * BEAT, 0.09); snare(t0 + (3 + SWING) * BEAT, 0.12); }
  }
  // Coup d'orchestre là où l'image change
  if (CUTS.has(bar)) {
    kick(t0, 0.2); crash(t0, part === 'theme' ? 0.035 : 0.055);
    if (part === 'stop') stab(t0, chord, 0.2, 0.085);
    if (part === 'final') stab(t0, chord, 0.16, 0.06);
  } else if (part === 'stop') {
    kick(t0, 0.12); stab(t0, chord, 0.12, 0.05);
  }
  // Piano électrique
  if (part === 'theme' || part === 'final' || (part === 'intro' && bar >= 2)) {
    for (const [b, d] of COMPS[(bar * 3 + 1) % COMPS.length]) voicing(chord).forEach((n, k) => piano(t0 + b * BEAT + k * 0.004, n, d * BEAT + 0.25, 0.04, -0.45));
  }
  // Le thème, aux cuivres ; doublé à l'octave grave la deuxième fois
  if (part === 'theme' || part === 'final') {
    for (const [b, n, d] of HEAD[(bar - (part === 'theme' ? 4 : 24)) % 12]) {
      horn(t0 + b * BEAT, n, d * BEAT, 0.085 * loud, 0.15);
      if (part === 'final') { horn(t0 + b * BEAT, n - 12, d * BEAT, 0.06, -0.3); horn(t0 + b * BEAT + 0.012, n, d * BEAT, 0.035, 0.6); }
    }
  }
}
// Accord final : fa 13, tenu, qui retombe.
const end = 36 * BAR;
kick(end, 0.26); crash(end, 0.09); snare(end, 0.08);
bass(end, 29, 3.2, 0.34); bass(end, 41, 3.2, 0.2);
[51, 57, 62, 67, 72, 77].forEach((n, k) => horn(end, n, 2.6, 0.07, -0.6 + k * 0.24, 0.7));
[57, 63, 67, 74].forEach(n => piano(end, n, 3.4, 0.05, -0.4));

// Limiteur doux, mise à niveau, fondu de sortie.
let peak = 0;
for (let i = 0; i < N; i++) { L[i] = Math.tanh(L[i] * 1.6); R[i] = Math.tanh(R[i] * 1.6); peak = Math.max(peak, Math.abs(L[i]), Math.abs(R[i])); }
const out = Buffer.alloc(44 + N * 4);
out.write('RIFF', 0); out.writeUInt32LE(36 + N * 4, 4); out.write('WAVEfmt ', 8); out.writeUInt32LE(16, 16); out.writeUInt16LE(1, 20); out.writeUInt16LE(2, 22);
out.writeUInt32LE(SR, 24); out.writeUInt32LE(SR * 4, 28); out.writeUInt16LE(4, 32); out.writeUInt16LE(16, 34); out.write('data', 36); out.writeUInt32LE(N * 4, 40);
let sum = 0;
for (let i = 0; i < N; i++) {
  const fade = Math.min(1, (N - i) / (0.8 * SR));
  const l = L[i] / peak * 0.86 * fade, r = R[i] / peak * 0.86 * fade;
  sum += l * l + r * r;
  out.writeInt16LE(Math.round(l * 32767), 44 + i * 4); out.writeInt16LE(Math.round(r * 32767), 46 + i * 4);
}
fs.writeFileSync(process.argv[2] || 'trailer_jazz.wav', out);
console.log(`jazz : ${LENGTH.toFixed(1)} s, mesure ${BAR} s, niveau moyen ${(10 * Math.log10(sum / (2 * N))).toFixed(1)} dBFS, pic avant mise à niveau ${peak.toFixed(2)}`);
