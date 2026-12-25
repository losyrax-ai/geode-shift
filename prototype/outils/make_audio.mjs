// Fabrique tous les sons, toutes les ambiances et toute la musique de Geode Shift par synthèse.
// Rien n'est écouté : chaque fichier est mesuré (voir analyse_audio.mjs) et ramené dans les règles de confort.
// Usage : node make_audio.mjs <dossier de sortie> [--seulement=sons|boucles|musique] [--filtre=texte]
// Avec une option, seuls les fichiers demandés sont refaits et rien n'est supprimé.
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';
import { measure, activeRmsDb, category, hasFfmpeg, analyseFolder, table, layerReport } from './analyse_audio.mjs';

const SR = 44100, TAU = Math.PI * 2;
const args = process.argv.slice(2), out = args.find(a => !a.startsWith('--'));
if (!out) { console.error('Usage : node make_audio.mjs <dossier de sortie> [--seulement=sons|boucles|musique] [--filtre=texte]'); process.exit(2); }
const option = k => (args.find(a => a.startsWith('--' + k + '=')) || '').split('=')[1] || '';
const ONLY = option('seulement'), FILTER = option('filtre'), PARTIAL = !!(ONLY || FILTER);
const want = (kind, name) => (!ONLY || ONLY === kind) && (!FILTER || name.includes(FILTER));
fs.mkdirSync(out, { recursive: true });
const OGG = hasFfmpeg();

// ===================== hasard reproductible =====================
const mulberry = seed => { let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; };
const hash = s => { let h = 2166136261; for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619); } return h >>> 0; };
let R = mulberry(1);
const reseed = name => { R = mulberry(hash('geode:' + name)); }; // chaque son a sa graine : en retoucher un ne change pas les autres
const rnd = () => R() * 2 - 1, uni = (a, b) => a + (b - a) * R(), irnd = n => Math.floor(R() * n), choice = a => a[irnd(a.length)];

// ===================== boîte à outils =====================
const N = s => Math.max(0, Math.round(s * SR));
const buf = s => new Float32Array(Math.max(1, N(s)));
const ease = x => (x <= 0 ? 0 : x >= 1 ? 1 : 0.5 - 0.5 * Math.cos(Math.PI * x));
const clamp01 = x => (x < 0 ? 0 : x > 1 ? 1 : x);
const lerp = (a, b, k) => a + (b - a) * clamp01(k);
const xp = (a, b, k) => a * Math.pow(b / a, clamp01(k)); // glissement de fréquence
const ATK = 0.003; // aucune attaque plus courte que 3 ms : jamais de clic
const ad = (t, a, d) => (t < 0 ? 0 : t < a ? ease(t / a) : Math.exp(-(t - a) / d)); // attaque puis extinction
const hold = (t, a, len, r) => ease(t / a) * (1 - ease((t - (len - r)) / r)); // attaque, plateau, relâchement terminé à "len"
const dbLin = db => Math.pow(10, db / 20);

// filtre du second ordre ; fréquence et résonance peuvent dépendre du temps ; "circular" pour les boucles
function filt(b, type, f0, q = 0.7071, gain = 0, circular = false) {
  const o = new Float32Array(b.length), fn = typeof f0 === 'function', qn = typeof q === 'function';
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0, b0, b1, b2, a1, a2;
  const coef = t => {
    const f = Math.min(SR * 0.45, Math.max(10, fn ? f0(t) : f0)), w = TAU * f / SR, cs = Math.cos(w), al = Math.sin(w) / (2 * (qn ? q(t) : q));
    let a0 = 1 + al; a1 = -2 * cs; a2 = 1 - al;
    if (type === 'lp') { b0 = (1 - cs) / 2; b1 = 1 - cs; b2 = b0; }
    else if (type === 'hp') { b0 = (1 + cs) / 2; b1 = -1 - cs; b2 = b0; }
    else if (type === 'bp') { b0 = al; b1 = 0; b2 = -al; }
    else if (type === 'pk') { const A = Math.pow(10, gain / 40); b0 = 1 + al * A; b1 = -2 * cs; b2 = 1 - al * A; a0 = 1 + al / A; a2 = 1 - al / A; }
    else throw new Error('filtre inconnu ' + type);
    b0 /= a0; b1 /= a0; b2 /= a0; a1 /= a0; a2 /= a0;
  };
  coef(0);
  for (let pass = circular ? 0 : 1; pass < 2; pass++)
    for (let i = 0; i < b.length; i++) {
      if ((fn || qn) && (i & 15) === 0) coef(i / SR);
      const x = b[i], y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
      x2 = x1; x1 = x; y2 = y1; y1 = y; o[i] = y;
    }
  return o;
}
const lp = (b, f, q) => filt(b, 'lp', f, q), hp = (b, f, q) => filt(b, 'hp', f, q), bp = (b, f, q = 1) => filt(b, 'bp', f, q), pk = (b, f, q, g) => filt(b, 'pk', f, q, g);
const lp1 = (b, f) => { const o = new Float32Array(b.length), k = 1 - Math.exp(-TAU * f / SR); let y = 0; for (let i = 0; i < b.length; i++) { y += k * (b[i] - y); o[i] = y; } return o; };

const noise = (s, e) => { const b = buf(s); for (let i = 0; i < b.length; i++) b[i] = rnd() * (e ? e(i / SR) : 1); return b; };
function mix(...parts) { // [tampon, gain, départ en secondes]
  let n = 1; for (const [b, , at = 0] of parts) n = Math.max(n, N(at) + b.length);
  const o = new Float32Array(n);
  for (const [b, g = 1, at = 0] of parts) { const k = N(at); for (let i = 0; i < b.length; i++) o[k + i] += b[i] * g; }
  return o;
}
const put = (dst, src, at, g = 1) => { const k = N(at), n = Math.min(src.length, dst.length - k); for (let i = 0; i < n; i++) dst[k + i] += src[i] * g; return dst; };
const shape = (b, e) => { for (let i = 0; i < b.length; i++) b[i] *= e(i / SR); return b; };
const peakOf = b => { let m = 0; for (let i = 0; i < b.length; i++) { const a = Math.abs(b[i]); if (a > m) m = a; } return m; };
const rmsOf = b => { let s = 0; for (let i = 0; i < b.length; i++) s += b[i] * b[i]; return Math.sqrt(s / Math.max(1, b.length)); };
const fold = (b, n) => { const o = b.slice(0, n); for (let i = n; i < b.length; i++) o[(i - n) % n] += b[i]; return o; }; // replie la queue sur le début : boucle sans raccord

// sinusoïde amortie calculée par récurrence : brique de tout ce qui est frappé ou pincé
function ping(dst, at, f, amp, tau, o = {}) {
  if (f >= SR * 0.4 || f <= 0) return;
  const atk = o.atk ?? ATK, dur = o.dur ?? 1e9, rel = o.rel ?? 0.03, k0 = N(at);
  const n = Math.min(N(Math.min(dur + rel, tau * 9 + atk)), dst.length - k0), w = TAU * f / SR, c = 2 * Math.cos(w), ph = o.ph ?? 0;
  const dec = Math.exp(-1 / (tau * SR)), na = N(atk), nr0 = N(dur), nr = Math.max(1, N(rel));
  let s1 = Math.sin(ph - w), s2 = Math.sin(ph - 2 * w), e = amp;
  for (let i = 0; i < n; i++) {
    const s = c * s1 - s2; s2 = s1; s1 = s;
    let g = e; if (i < na) g *= ease(i / na); if (i > nr0) g *= 1 - ease((i - nr0) / nr);
    dst[k0 + i] += s * g; e *= dec;
  }
}
const modal = (s, modes, atk = ATK) => { const b = buf(s); for (const [f, g, d] of modes) ping(b, 0, f, g, d, { atk }); return b; };

// tables d'onde : un cycle fait d'harmoniques choisis, donc jamais de dent de scie nue
const TL = 2048;
function wave(harm) {
  const t = new Float32Array(TL + 1);
  harm.forEach((a, h) => { if (a) for (let i = 0; i <= TL; i++) t[i] += a * Math.sin(TAU * (h + 1) * i / TL + h * 2.399963); });
  const m = peakOf(t); for (let i = 0; i <= TL; i++) t[i] /= m;
  return t;
}
const polyblep = (p, dp) => (p < dp ? ((p /= dp), p + p - p * p - 1) : p > 1 - dp ? ((p = (p - 1) / dp), p * p + p + p + 1) : 0);
// oscillateur dont la fréquence et le volume suivent le temps ; forme : 'sin', 'tri', 'saw', 'sq' ou une table d'onde
function osc(s, f, amp, form = 'sin', o = {}) {
  const b = buf(s), ff = typeof f === 'function', af = typeof amp === 'function', pw = o.pw ?? 0.5; let p = o.ph ?? 0;
  for (let i = 0; i < b.length; i++) {
    const t = i / SR, dp = (ff ? f(t) : f) / SR; p += dp; p -= Math.floor(p);
    let v;
    if (form === 'sin') v = Math.sin(TAU * p);
    else if (form === 'tri') v = 1 - 4 * Math.abs(p - 0.5);
    else if (form === 'saw') v = 2 * p - 1 - polyblep(p, dp);
    else if (form === 'sq') { let q = p + 1 - pw; q -= Math.floor(q); v = (p < pw ? 1 : -1) + polyblep(p, dp) - polyblep(q, dp); }
    else { const x = p * TL, j = x | 0; v = form[j] + (form[j + 1] - form[j]) * (x - j); }
    b[i] = v * (af ? amp(t) : amp);
  }
  return b;
}

// débit des cordes vocales (ou de lèvres qui vibrent) : impulsions arrondies, irrégulières comme dans la vraie vie
function pulses(s, f0, o = {}) {
  const { open = 0.42, close = 0.16, jitter = 0.012, shimmer = 0.04, sub = 0 } = o, b = buf(s), ff = typeof f0 === 'function';
  let t = 0, k = 0;
  while (t < s) {
    const f = Math.max(12, (ff ? f0(t) : f0) * (1 + jitter * rnd())), T = 1 / f, a = (1 + shimmer * rnd()) * (sub && (k & 1) ? 1 - sub : 1);
    const n0 = t * SR, np = open * T * SR, nc = close * T * SR, i1 = Math.min(b.length, Math.floor(n0 + np + nc));
    for (let i = Math.ceil(n0); i < i1; i++) { const x = i - n0; b[i] += a * (x < np ? 0.5 - 0.5 * Math.cos(Math.PI * x / np) : Math.cos(Math.PI / 2 * (x - np) / nc)); }
    t += T; k++;
  }
  return b;
}
// voix : source glottique, souffle, puis résonances de la bouche (formants [fréquence, finesse, niveau])
function voice(s, f0, formants, amp, o = {}) {
  const { breath = 0.03, tilt = 1400, warm = 0.06, ...po } = o, g = pulses(s, f0, po), src = new Float32Array(g.length);
  for (let i = 1; i < g.length; i++) src[i] = (g[i] - g[i - 1]) * 12 + rnd() * breath;
  const soft = lp1(src, tilt), parts = formants.map(([f, q, a]) => [bp(soft, f, q), a]);
  if (warm) parts.push([hp(lp(g, 300), 70), warm]);
  return shape(mix(...parts), amp);
}

// réverbe de galerie : six peignes amortis et deux passe-tout. "len" fixe la longueur de sortie, "dry: false" ne rend que l'écho.
function verb(b, o = {}) {
  const { rt = 0.5, wet = 0.2, damp = 2600, size = 1, pre = 0.006, dry = true } = o, tail = o.tail ?? rt * 1.2 + 0.05;
  const n = o.len ?? b.length + N(tail), np = N(pre), kd = 1 - Math.exp(-TAU * damp / SR);
  let w = new Float32Array(n);
  for (const d0 of [0.0297, 0.0371, 0.0411, 0.0437, 0.0503, 0.0571]) {
    const D = Math.max(8, Math.round(d0 * size * SR)), g = Math.pow(10, -3 * D / SR / rt), line = new Float32Array(D); let p = 0, z = 0;
    for (let i = 0; i < n; i++) {
      const y = line[p]; z += kd * (y - z);
      line[p] = (i >= np && i - np < b.length ? b[i - np] : 0) + z * g; if (++p === D) p = 0; w[i] += y;
    }
  }
  for (const d0 of [0.0051, 0.0017]) {
    const D = Math.max(4, Math.round(d0 * size * SR)), line = new Float32Array(D), o2 = new Float32Array(n); let p = 0;
    for (let i = 0; i < n; i++) { const y = line[p] - 0.6 * w[i]; line[p] = w[i] + 0.6 * y; if (++p === D) p = 0; o2[i] = y; }
    w = o2;
  }
  const res = new Float32Array(n), k = wet / 3;
  for (let i = 0; i < n; i++) res[i] = (dry && i < b.length ? b[i] : 0) + w[i] * k;
  if (o.len === undefined) { const e = Math.min(n, N(0.04)); for (let i = 0; i < e; i++) res[n - 1 - i] *= i / e; }
  return res;
}
const echo = (b, time, fb, reps, lpf = 2500) => { const parts = [[b, 1, 0]]; let tap = b; for (let k = 1; k <= reps; k++) { tap = lp1(tap, lpf); parts.push([tap, Math.pow(fb, k), time * k]); } return mix(...parts); };
const sat = (b, drive) => { const m = peakOf(b) || 1, o = new Float32Array(b.length), k = 1 / Math.tanh(drive); for (let i = 0; i < b.length; i++) o[i] = Math.tanh(b[i] / m * drive) * k * m; return o; }; // écrêtage doux
const crush = (b, step, bits) => { const o = new Float32Array(b.length), q = Math.pow(2, bits - 1), m = peakOf(b) || 1; let v = 0; for (let i = 0; i < b.length; i++) { if (i % step === 0) v = Math.round(b[i] / m * q) / q * m; o[i] = v; } return o; };
// gravillons : petits chocs éparpillés
function grains(s, n, o = {}) {
  const { f = [500, 1500], tau = [0.004, 0.012], from = 0, to = s - 0.03, g = [0.3, 1], curve = 1.5 } = o, b = buf(s);
  for (let k = 0; k < n; k++) {
    const x = Math.pow(R(), curve), at = from + (to - from) * x, fr = xp(f[0], f[1], R()), a = uni(g[0], g[1]) * (1 - 0.5 * x), t = uni(tau[0], tau[1]);
    ping(b, at, fr, a, t, { atk: 0.002 }); if (R() < 0.5) ping(b, at, fr * uni(1.4, 1.9), a * 0.4, t * 0.6, { atk: 0.002 });
  }
  return b;
}
// modulation lente au hasard, entre 0 et 1, qui se referme sur elle-même (pour les boucles)
const wander = (L, f) => { const w = filt(noise(L), 'lp', f, 0.7, 0, true), m = peakOf(w) || 1; for (let i = 0; i < w.length; i++) w[i] = 0.5 + 0.5 * w[i] / m; return w; };

// ===================== écriture et mise aux normes =====================
const produced = new Set(), log = [];
function wavBytes(x, sr = SR) {
  const d = Buffer.alloc(44 + x.length * 2);
  d.write('RIFF', 0); d.writeUInt32LE(36 + x.length * 2, 4); d.write('WAVEfmt ', 8); d.writeUInt32LE(16, 16); d.writeUInt16LE(1, 20); d.writeUInt16LE(1, 22);
  d.writeUInt32LE(sr, 24); d.writeUInt32LE(sr * 2, 28); d.writeUInt16LE(2, 32); d.writeUInt16LE(16, 34); d.write('data', 36); d.writeUInt32LE(x.length * 2, 40);
  for (let i = 0; i < x.length; i++) d.writeInt16LE(Math.max(-32767, Math.min(32767, Math.round(x[i] * 32767))), 44 + i * 2);
  return d;
}
const RMS_TARGET = { 'fréquent': -25, 'ponctuel': -20, 'gros': -16.5 };
const GUARD = { 'fréquent': { centroid: 1230, hi: 0.07, harsh: 0.17 }, 'ponctuel': { centroid: 1e9, hi: 0.135, harsh: 0.3 }, 'gros': { centroid: 850, hi: 0.1, harsh: 0.17 } };

// Son court : filtres de sécurité, fondus, niveau visé pour sa catégorie, et rabotage des aigus s'il dépasse encore.
function save(name, b, o = {}) {
  const cat = category(name), target = dbLin(o.rms ?? RMS_TARGET[cat]), cap = o.peak ?? 0.8, notes = [];
  const clean = lp(hp(b, o.hpf ?? 35), o.lpf ?? 6500);
  if (!(peakOf(clean) > 1e-6)) throw new Error('son vide : ' + name);
  // trop de crête pour atteindre le niveau visé sans dépasser le pic : écrêtage doux, de plus en plus appuyé
  let x = clean, drive = 0;
  for (const d of [1.4, 2, 2.8, 3.8, 5]) { if (peakOf(x) / rmsOf(x) <= cap / target * 0.97) break; x = sat(clean, d); drive = d; }
  if (drive) notes.push('écrêtage doux ' + drive);
  // encore trop d'aigus pour sa catégorie : passe-bas de plus en plus bas
  const guard = GUARD[cat];
  if (guard) {
    const x0 = x; let cut = 0;
    for (const f of [0, 5200, 4400, 3700, 3100, 2600, 2200, 1900, 1650, 1400, 1200, 1000, 850]) {
      if (f) { x = lp(lp(x0, f), f); cut = f; }
      const m = measure(x); if (m.centroid < guard.centroid && m.hi < guard.hi && m.harsh < guard.harsh) break;
    }
    if (cut) notes.push('garde-fou passe-bas ' + cut + ' Hz');
  }
  const fade = (y, fin) => { const z = y.slice(), ni = Math.min(z.length >> 1, N(fin)), no = Math.min(z.length >> 1, N(o.fout ?? 0.012)); for (let i = 0; i < ni; i++) z[i] *= ease(i / ni); for (let i = 0; i < no; i++) z[z.length - 1 - i] *= ease(i / no); return z; };
  let y = fade(x, o.fin ?? ATK);
  if (cat === 'fréquent') { let longer = 0; for (const fin of [0.004, 0.005, 0.0065, 0.008, 0.01, 0.013]) { if (measure(y).attackMs >= 2.2) break; y = fade(x, fin); longer = fin; } if (longer) notes.push('attaque allongée à ' + longer * 1000 + ' ms'); }
  const g = Math.min(target / rmsOf(y), cap / peakOf(y));
  for (let i = 0; i < y.length; i++) y[i] *= g;
  fs.writeFileSync(path.join(out, name + '.wav'), wavBytes(y));
  produced.add(name + '.wav');
  if (notes.length) log.push(`${name} : ${notes.join(', ')}`);
}

// Boucle : pas de fondu, filtres appliqués en rond, puis OGG si ffmpeg est là (sinon WAV à 22,05 kHz).
const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'geode-audio-'));
function writeLoop(name, y) {
  if (OGG) {
    const tmp = path.join(tmpDir, name + '.wav'), file = path.join(out, name + '.ogg');
    fs.writeFileSync(tmp, wavBytes(y));
    const r = spawnSync('ffmpeg', ['-y', '-v', 'error', '-i', tmp, '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', '-c:a', 'libvorbis', '-q:a', '3', '-ac', '1', file], { encoding: 'utf8' });
    fs.unlinkSync(tmp);
    if (r.status !== 0) throw new Error('ffmpeg a échoué pour ' + name + ' : ' + r.stderr);
    produced.add(name + '.ogg');
  } else {
    const z = lp(lp(y, 8000, 0.7071), 8000), half = new Float32Array(z.length >> 1);
    for (let i = 0; i < half.length; i++) half[i] = z[i * 2];
    fs.writeFileSync(path.join(out, name + '.wav'), wavBytes(half, SR / 2));
    produced.add(name + '.wav');
  }
}
function saveLoop(name, b, o = {}) {
  let y = filt(filt(b, 'hp', 35, 0.7071, 0, true), 'lp', o.lpf ?? 6500, 0.7071, 0, true);
  const g = Math.min(dbLin(o.rms ?? -25) / rmsOf(y), (o.peak ?? 0.6) / peakOf(y));
  for (let i = 0; i < y.length; i++) y[i] *= g;
  writeLoop(name, y);
}

// ===================== instruments (sons courts et musique) =====================
reseed('kit');
const MALLET = lp(noise(0.03, t => ad(t, 0.002, 0.005)), 900); // feutre de la mailloche, pulpe du doigt
const THUMP = mix([lp(noise(0.08, t => ad(t, 0.003, 0.02)), 300), 1], [osc(0.12, t => xp(110, 60, t / 0.06), t => ad(t, 0.004, 0.035)), 1]);
const AIR = filt(noise(1.5), 'bp', 1500, 1.2, 0, true); // souffle des instruments à vent
const W = {
  sine: wave([1]), tuba: wave([1, 0.6, 0.38, 0.22, 0.12, 0.07, 0.04, 0.02]), reed: wave([1, 0.25, 0.55, 0.15, 0.3, 0.08, 0.16, 0.05, 0.08, 0.03, 0.04]),
  clar: wave([1, 0.04, 0.32, 0.03, 0.12, 0.02, 0.05, 0.01, 0.02]), flute: wave([1, 0.09, 0.03]),
  brassDull: wave([1, 0.5, 0.25, 0.1, 0.04]), brassBright: wave([1, 0.8, 0.65, 0.5, 0.38, 0.28, 0.2, 0.14, 0.1, 0.07, 0.05, 0.03]),
  string: wave([1, 0.5, 0.33, 0.25, 0.2, 0.16, 0.13, 0.1, 0.08, 0.06]), chip: wave(Array.from({ length: 12 }, (_, h) => Math.abs(Math.sin(Math.PI * (h + 1) * 0.3)) / Math.pow(h + 1, 1.6))),
  pad: wave([1, 0.3, 0.1, 0.04]), horn: wave([1, 0.7, 0.5, 0.32, 0.2, 0.12, 0.07, 0.04]), tromb: wave([1, 0.75, 0.55, 0.4, 0.3, 0.22, 0.15, 0.1, 0.07, 0.05]),
  honk: wave([1, 0.9, 0.8, 0.65, 0.5, 0.4, 0.3, 0.22, 0.15, 0.1, 0.07, 0.05]), mains: wave([1, 0.5, 0.35, 0.1, 0.2, 0.05, 0.1]),
};
// note tenue : table d'onde, vibrato, petit glissé d'attaque, deuxième voix désaccordée, souffle
function sing(b, t, f, d, v, o) {
  const k0 = N(t), n = Math.min(N(d + o.rel), b.length - k0), na = Math.max(1, N(o.atk)), nr0 = N(d), nr = Math.max(1, N(o.rel));
  const [vr, vd, vdel] = o.vib || [0, 0, 0], det = o.detune ? Math.pow(2, o.detune / 1200) : 0, tab = o.tab, tab2 = o.tab2, air = o.air || 0, a0 = irnd(AIR.length), mix2 = o.mix2 ?? 1;
  let p = R(), p2 = R();
  for (let i = 0; i < n; i++) {
    const tt = i / SR; let e = i < na ? ease(i / na) : 1; if (i > nr0) e *= 1 - ease((i - nr0) / nr); if (o.decay) e *= Math.exp(-tt / o.decay);
    let fr = f; if (vr && tt > vdel) fr *= 1 + vd * Math.sin(TAU * vr * (tt - vdel)) * Math.min(1, (tt - vdel) / 0.15);
    if (o.scoop && tt < o.scoop[1] * 6) fr *= Math.pow(2, o.scoop[0] / 1200 * Math.exp(-tt / o.scoop[1]));
    p += fr / SR; if (p >= 1) p -= 1;
    let x = p * TL, j = x | 0, s = tab[j] + (tab[j + 1] - tab[j]) * (x - j);
    if (tab2) { const s2 = tab2[j] + (tab2[j + 1] - tab2[j]) * (x - j); s += (s2 - s) * mix2 * (o.bright ? Math.pow(e, o.bright) : e); }
    if (det) { p2 += fr * det / SR; if (p2 >= 1) p2 -= 1; x = p2 * TL; j = x | 0; s = s * 0.84 + (tab[j] + (tab[j + 1] - tab[j]) * (x - j)) * 0.16; }
    if (air) s += AIR[(a0 + i) % AIR.length] * air;
    b[k0 + i] += s * e * v;
  }
}
// Chaque instrument : (tampon, instant en secondes, fréquence, durée, force)
const I = {
  kalimba(b, t, f, d, v = 1) { const tau = 0.42 * Math.pow(523 / f, 0.45); ping(b, t, f, v, tau, { dur: d, rel: 0.06 }); ping(b, t, f * 2.004, v * 0.11, tau * 0.45, { dur: d }); if (f * 3.01 < 2600) ping(b, t, f * 3.01, v * 0.05, tau * 0.25, { dur: d }); ping(b, t, f * 0.5, v * 0.07, 0.03); put(b, MALLET, t, v * 0.1); },
  marimba(b, t, f, d, v = 1) { const tau = 0.3 * Math.pow(262 / f, 0.55); ping(b, t, f, v, tau, { dur: d, atk: 0.004, rel: 0.06 }); if (f * 3.93 < 3200) ping(b, t, f * 3.93, v * 0.2, tau * 0.22, { dur: d }); if (f * 9.5 < 2600) ping(b, t, f * 9.5, v * 0.05, tau * 0.08); put(b, MALLET, t, v * 0.12); },
  xylo(b, t, f, d, v = 1) { const tau = 0.13 * Math.pow(523 / f, 0.5); ping(b, t, f, v, tau, { dur: d }); if (f * 3 < 3300) ping(b, t, f * 3, v * 0.2, tau * 0.4, { dur: d }); put(b, MALLET, t, v * 0.2); },
  vibes(b, t, f, d, v = 1) { const tau = 1.2 * Math.pow(349 / f, 0.4); ping(b, t, f, v, tau, { dur: d, rel: 0.12, atk: 0.004 }); if (f * 4 < 3400) ping(b, t, f * 4, v * 0.1, tau * 0.3, { dur: d, rel: 0.1 }); put(b, MALLET, t, v * 0.08); },
  bell(b, t, f, d, v = 1) { const tau = 0.6 * Math.pow(523 / f, 0.5); ping(b, t, f, v, tau, { dur: d, rel: 0.1 }); ping(b, t, f * 2, v * 0.22, tau * 0.55, { dur: d, rel: 0.1 }); if (f * 3 < 3200) ping(b, t, f * 3, v * 0.1, tau * 0.35, { dur: d }); if (f * 4.2 < 3000) ping(b, t, f * 4.2, v * 0.04, tau * 0.2); },
  epiano(b, t, f, d, v = 1) { const tau = 0.8 * Math.pow(262 / f, 0.4); ping(b, t, f, v, tau, { dur: d, rel: 0.08 }); ping(b, t, f * 2, v * 0.28, tau * 0.5, { dur: d, rel: 0.08 }); ping(b, t, f * 3, v * 0.09, tau * 0.3, { dur: d }); if (f * 7 < 2800) ping(b, t, f * 7, v * 0.05, 0.04); },
  fmbell(b, t, f, d, v = 1) { const tau = 0.7 * Math.pow(523 / f, 0.4); ping(b, t, f, v, tau, { dur: d, rel: 0.1 }); ping(b, t, f * 1.006, v * 0.5, tau, { dur: d, rel: 0.1 }); if (f * 2.41 < 3000) ping(b, t, f * 2.41, v * 0.16, tau * 0.4, { dur: d }); if (f * 3.6 < 3000) ping(b, t, f * 3.6, v * 0.06, tau * 0.2); },
  bass(b, t, f, d, v = 1) { [1, 0.55, 0.3, 0.16, 0.08, 0.04].forEach((a, h) => ping(b, t, f * (h + 1) * (1 + 0.0004 * h * h), v * a, 0.5 / Math.pow(h + 1, 0.75), { dur: d, rel: 0.05, atk: 0.006 })); put(b, MALLET, t, v * 0.1); },
  pizz(b, t, f, d, v = 1) { for (let h = 1; h <= 8 && f * h < 3400; h++) ping(b, t, f * h * (1 + 0.0006 * h * h), v * Math.pow(h, -0.8) * (1 + 0.8 * Math.exp(-(((f * h - 900) / 500) ** 2))), 0.2 / Math.pow(h, 0.6), { dur: d, rel: 0.04, atk: 0.0025 }); },
  timp(b, t, f, d, v = 1) { [[1, 1, 0.5], [1.5, 0.6, 0.38], [1.99, 0.35, 0.26], [2.44, 0.2, 0.18], [2.89, 0.1, 0.12]].forEach(([r, a, tau]) => ping(b, t, f * r, v * a, tau, { atk: 0.005 })); put(b, THUMP, t, v * 0.5); },
  tuba: (b, t, f, d, v = 1) => sing(b, t, f, d, v, { tab: W.tuba, atk: 0.03, rel: 0.07, scoop: [-40, 0.03] }),
  bassoon: (b, t, f, d, v = 1) => sing(b, t, f, d, v, { tab: W.reed, atk: 0.02, rel: 0.05, vib: [5.2, 0.004, 0.2] }),
  clar: (b, t, f, d, v = 1) => sing(b, t, f, d, v, { tab: W.clar, atk: 0.025, rel: 0.06, vib: [5, 0.003, 0.25] }),
  flute: (b, t, f, d, v = 1) => sing(b, t, f, d, v, { tab: W.flute, atk: 0.045, rel: 0.09, vib: [5.2, 0.005, 0.18], scoop: [-25, 0.04], air: 0.05 }),
  whistle: (b, t, f, d, v = 1) => sing(b, t, f, d, v, { tab: W.sine, atk: 0.04, rel: 0.08, vib: [5.6, 0.006, 0.15], scoop: [-50, 0.035], air: 0.07 }),
  brass: (b, t, f, d, v = 1) => sing(b, t, f, d, v, { tab: W.brassDull, tab2: W.brassBright, bright: 2, mix2: 0.45, atk: 0.028, rel: 0.07, detune: 5, vib: [5.5, 0.003, 0.3], scoop: [-30, 0.025] }),
  horn: (b, t, f, d, v = 1) => sing(b, t, f, d, v, { tab: W.brassDull, tab2: W.brassBright, mix2: 0.25, atk: 0.06, rel: 0.12, detune: 4 }),
  strings: (b, t, f, d, v = 1) => sing(b, t, f, d, v, { tab: W.string, atk: 0.02, rel: 0.08, detune: 8 }),
  chip: (b, t, f, d, v = 1) => sing(b, t, f, d, v, { tab: W.chip, atk: 0.005, rel: 0.03, vib: [6, 0.004, 0.15] }),
  pad: (b, t, f, d, v = 1) => sing(b, t, f, d, v, { tab: W.pad, atk: 0.35, rel: 0.6, detune: 6 }),
  sub: (b, t, f, d, v = 1) => sing(b, t, f, d, v, { tab: W.pad, atk: 0.012, rel: 0.08 }),
};
const bellDing = (b, t, f, v, tau = 0.4) => { ping(b, t, f, v, tau, { atk: 0.004 }); ping(b, t, f * 2, v * 0.2, tau * 0.5); ping(b, t, f * 2.99, v * 0.08, tau * 0.3); ping(b, t, f * 0.5, v * 0.15, tau * 0.7); put(b, MALLET, t, v * 0.1); };
// percussions : plusieurs prises de chaque, tirées au sort à chaque coup
const KIT = {
  kick: [0, 1, 2].map(k => mix([osc(0.28, t => xp(108 - 6 * k, 46, t / 0.08), t => ad(t, 0.004, 0.08)), 1], [lp(noise(0.03, t => ad(t, 0.003, 0.006)), 1100), 0.12])),
  snare: [0, 1, 2].map(k => lp(mix([bp(noise(0.22, t => ad(t, 0.003, 0.05 + 0.01 * k)), 1450 + 90 * k, 0.7), 1], [modal(0.15, [[186 + 5 * k, 1, 0.045], [332, 0.4, 0.03]]), 0.7]), 3600)),
  brush: [0, 1, 2].map(k => lp(bp(noise(0.24, t => hold(t, 0.04, 0.22 + 0.01 * k, 0.15)), 950 + 110 * k, 0.6), 2400)),
  hat: [0, 1, 2].map(k => lp(bp(noise(0.08, t => ad(t, 0.003, 0.016)), 1250 + 70 * k, 0.9), 2500)),
  ride: [0, 1, 2].map(k => mix([lp(bp(noise(0.35, t => ad(t, 0.004, 0.09)), 900 + 50 * k, 0.7), 2200), 1], [modal(0.35, [[640 + 20 * k, 0.1, 0.12], [955, 0.06, 0.08]], 0.004), 1])),
  shaker: [0, 1, 2, 3].map(k => lp(bp(noise(0.1, t => ad(t, 0.01, 0.022)), 1700 + 70 * k, 0.9), 3200)),
  rim: [0, 1, 2].map(k => mix([modal(0.1, [[430 + 12 * k, 1, 0.018], [1040 + 20 * k, 0.5, 0.011], [1650, 0.12, 0.006]]), 1], [lp(noise(0.02, t => ad(t, 0.002, 0.004)), 1800), 0.2])),
  stroke: [0, 1, 2, 3].map(k => lp(mix([bp(noise(0.1, t => ad(t, 0.003, 0.02)), 1050 + 50 * k, 0.7), 1], [modal(0.09, [[195, 1, 0.03], [345, 0.4, 0.02]]), 0.12]), 3000)),
  cowbell: [modal(0.3, [[545, 1, 0.07], [815, 0.7, 0.055], [1090, 0.15, 0.03]]), modal(0.3, [[552, 1, 0.065], [822, 0.65, 0.05], [1100, 0.15, 0.03]])],
  icetick: [0, 1, 2].map(k => modal(0.2, [[830 + 80 * k, 1, 0.035], [1250 + 60 * k, 0.25, 0.015], [540, 0.3, 0.02]], 0.004)),
  glitch: [220, 330, 440, 277, 554].map(f => lp(crush(osc(0.035, f, t => hold(t, 0.003, 0.035, 0.008), 'sq', { pw: 0.25 }), 7, 4), 2400)),
  swell: [lp(noise(1.4, t => Math.pow(t / 1.4, 2) * hold(t, 0.1, 1.4, 0.25)), 3200)],
};
const hit = (b, kit, t, v = 1) => put(b, kit[irnd(kit.length)], t, v);
const wood = (b, t, f, v = 1) => { ping(b, t, f, v, 0.028); ping(b, t, f * 2.47, v * 0.25, 0.012); };
const tom = (b, t, f, v = 1) => put(b, mix([osc(0.3, x => xp(f * 1.35, f, x / 0.05), x => ad(x, 0.004, 0.11)), 1], [THUMP, 0.3]), t, v);
const bubble = (b, t, f, v = 1) => put(b, osc(0.09, x => xp(f, f * 1.9, x / 0.05), x => ad(x, 0.004, 0.02)), t, v);
const unit = b => { const r = rmsOf(b) || 1; for (let i = 0; i < b.length; i++) b[i] /= r; return b; };  // niveau moyen ramené à 1
const norm = b => { const m = peakOf(b) || 1; for (let i = 0; i < b.length; i++) b[i] /= m; return b; };  // pic ramené à 1

function sfx(name, count, make, opts = {}) {
  for (let k = 0; k < count; k++) {
    const full = count > 1 ? name + (k + 1) : name;
    if (!want('sons', full)) continue;
    reseed(full); save(full, make(k), typeof opts === 'function' ? opts(k) : opts);
  }
}
function loop(name, seconds, make, opts = {}) {
  if (!want('boucles', name)) return;
  reseed(name); const b = make(seconds);
  if (b.length !== N(seconds)) throw new Error(`boucle ${name} : ${b.length} échantillons au lieu de ${N(seconds)}`);
  saveLoop(name, b, opts);
}

// ===================== MINE =====================
// Pioche : six « toc » mats, chacun avec sa roche (modes), son éclat (bruit) et parfois un gravillon qui suit.
const PICKS = [
  { m: [[520, 1, 0.028], [845, 0.55, 0.02], [1330, 0.2, 0.011], [190, 0.5, 0.03]], nf: 1500, ng: 0.9, nt: 0.007 },
  { m: [[610, 1, 0.022], [985, 0.5, 0.016], [410, 0.6, 0.03], [1620, 0.14, 0.008]], nf: 1700, ng: 1, nt: 0.006, tap: [0.05, 0.22] },
  { m: [[455, 1, 0.036], [700, 0.7, 0.026], [1150, 0.22, 0.012], [160, 0.6, 0.04]], nf: 1250, ng: 0.8, nt: 0.009 },
  { m: [[690, 1, 0.018], [1085, 0.4, 0.012], [330, 0.8, 0.03], [1490, 0.18, 0.007]], nf: 1900, ng: 1.1, nt: 0.005 },
  { m: [[560, 1, 0.03], [760, 0.8, 0.03], [1240, 0.28, 0.014], [215, 0.5, 0.035]], nf: 1400, ng: 0.8, nt: 0.008, tap: [0.065, 0.16] },
  { m: [[480, 1, 0.042], [905, 0.45, 0.02], [1410, 0.16, 0.01], [250, 0.7, 0.03]], nf: 1600, ng: 0.9, nt: 0.006 },
];
sfx('pick', 6, k => {
  const p = PICKS[k];
  let b = mix([modal(0.2, p.m), 1], [lp(bp(noise(0.06, t => ad(t, 0.002, p.nt)), p.nf, 1.1), 2600), p.ng]);
  if (p.tap) b = mix([b, 1], [modal(0.08, [[p.m[0][0] * 1.9, 1, 0.008], [p.m[0][0] * 2.6, 0.5, 0.006]]), p.tap[1], p.tap[0]]);
  return verb(b, { rt: 0.16 + 0.02 * k, wet: 0.25, damp: 1800, size: 0.5 + 0.07 * k });
});
const BREAKS = [
  { d: 0.42, th: [150, 55, 0.06], nz: [1700, 350, 0.07], gr: 9 },
  { d: 0.52, th: [120, 45, 0.085], nz: [1300, 280, 0.1], gr: 14 },
  { d: 0.34, th: [185, 75, 0.045], nz: [2000, 450, 0.05], gr: 6, crack: true },
  { d: 0.6, th: [135, 50, 0.07], nz: [1500, 300, 0.09], gr: 20, late: true },
  { d: 0.46, th: [165, 60, 0.055], nz: [1600, 380, 0.06], gr: 10, twice: 0.13 },
];
sfx('break', 5, k => {
  const p = BREAKS[k], thump = osc(0.3, t => xp(p.th[0], p.th[1], t / 0.12), t => ad(t, 0.004, p.th[2]));
  const body = filt(noise(p.d, t => ad(t, 0.004, p.nz[2])), 'lp', t => xp(p.nz[0], p.nz[1], t / p.d), 0.8);
  const parts = [[thump, 0.3], [body, 1.3], [bp(noise(p.d, t => ad(t, 0.004, p.nz[2] * 0.8)), p.nz[1] * 1.4, 1), 0.9], [grains(p.d, p.gr, { f: [450, 1500], from: 0.02, to: p.d - 0.05, curve: p.late ? 0.8 : 1.6 }), 0.55]];
  if (p.crack) parts.push([modal(0.1, [[380, 1, 0.02], [730, 0.6, 0.014], [1180, 0.25, 0.008]]), 0.8]);
  if (p.twice) parts.push([thump, 0.2, p.twice], [lp(noise(0.2, t => ad(t, 0.004, 0.05)), 900), 0.8, p.twice]);
  return verb(mix(...parts), { rt: 0.25, wet: 0.2, damp: 1500 });
});
sfx('crumble', 2, k => {
  const d = [1.2, 1.5][k], am = [9, 6.5][k];
  const bed = filt(noise(d, t => ad(t, 0.03, [0.33, 0.45][k])), 'lp', t => xp(1300, 450, t / d), 0.8);
  const low = lp(noise(d, t => ad(t, 0.02, 0.3) * (0.7 + 0.3 * Math.sin(TAU * am * t))), 160);
  return verb(mix([bed, 1], [low, 1.5], [grains(d, [26, 40][k], { f: [400, 1400], to: d - 0.15, curve: [1.3, 1][k] }), 0.4]), { rt: 0.35, wet: 0.2, damp: 1400 });
});
const STEPS = [[650, 0.018, 120, 70, 0.25], [860, 0.014, 140, 82, 0.4], [520, 0.024, 104, 60, 0.15], [740, 0.016, 128, 74, 0.3]];
sfx('step', 4, k => {
  const [f, tau, h0, h1, crunch] = STEPS[k];
  const n = noise(0.1, t => ad(t, 0.003, tau)), parts = [[bp(n, f, 1), 1], [lp(n, 300), 0.35], [osc(0.09, t => xp(h0, h1, t / 0.05), t => ad(t, 0.004, 0.022)), 0.1], [grains(0.1, 3 + k, { f: [450, 1100], from: 0.005, to: 0.06, tau: [0.003, 0.007] }), crunch]];
  if (k === 3) parts.push([bp(noise(0.06, t => ad(t, 0.003, 0.01)), 900, 1), 0.6, 0.04]); // talon puis pointe
  return mix(...parts);
}, { lpf: 2300, rms: -26.5 });
sfx('jump', 2, k => (k === 0
  ? mix([osc(0.2, t => xp(190, 430, t / 0.13), t => ad(t, 0.008, 0.06), 'tri'), 1], [bp(noise(0.2, t => hold(t, 0.02, 0.18, 0.1)), t => xp(500, 1500, t / 0.18), 2), 0.25])
  : mix([voice(0.17, t => xp(150, 245, t / 0.1), [[520, 5, 1], [900, 6, 0.5]], t => hold(t, 0.012, 0.17, 0.08), { breath: 0.06 }), 1], [lp(noise(0.05, t => ad(t, 0.003, 0.012)), 700), 0.3]))); // « hop ! »
sfx('land', 2, k => mix(
  [osc(0.2, t => xp([135, 115][k], [60, 50][k], t / 0.09), t => ad(t, 0.004, [0.04, 0.06][k])), 0.12],
  [bp(noise(0.16, t => ad(t, 0.003, [0.03, 0.045][k])), [420, 330][k], 0.9), 1],
  [grains(0.2, 3 + 3 * k, { f: [500, 1200], from: 0.02, to: 0.12 }), 0.3]));
sfx('hurt', 3, k => {
  if (k === 0) return mix( // « ouf »
    [voice(0.26, t => xp(170, 105, t / 0.22), [[t => lerp(330, 470, t / 0.2), 5, 1], [t => lerp(780, 920, t / 0.2), 6, 0.5], [2300, 8, 0.06]], t => hold(t, 0.01, 0.24, 0.1), { breath: 0.05 }), 1],
    [bp(noise(0.14, t => hold(t, 0.03, 0.14, 0.08)), 1500, 1.2), 0.12, 0.17]);
  if (k === 1) return voice(0.34, t => (t < 0.07 ? lerp(180, 235, t / 0.07) : xp(235, 125, (t - 0.07) / 0.25)), // « aïe »
    [[t => lerp(790, 330, (t - 0.06) / 0.16), 5, 1], [t => lerp(1150, 1950, (t - 0.06) / 0.16), 7, 0.45], [2500, 9, 0.08]], t => hold(t, 0.012, 0.33, 0.14), { breath: 0.04 });
  return voice(0.3, t => xp(150, 92, t / 0.26), [[620, 4, 1], [1020, 6, 0.6], [2300, 8, 0.08]], t => hold(t, 0.01, 0.29, 0.12), { breath: 0.08, sub: 0.35, jitter: 0.04 }); // « argh »
});
// Pépites : do ré mi sol la sur une kalimba, pour qu'une série ramassée fasse une petite mélodie.
sfx('nugget', 5, k => {
  const f = [523.25, 587.33, 659.25, 783.99, 880][k], tau = [0.11, 0.1, 0.12, 0.095, 0.105][k];
  const b = modal(0.42, [[f, 1, tau], [f * 2.005, [0.1, 0.14, 0.08, 0.12, 0.1][k], tau * 0.5], [f * [3, 2.76, 3, 2.9, 3][k], [0.05, 0.04, 0.06, 0.03, 0.04][k], tau * 0.3], [f * 0.5, [0.08, 0.05, 0.1, 0.06, 0.08][k], 0.03]]);
  return verb(mix([b, 1], [lp(noise(0.03, t => ad(t, 0.002, 0.006)), 1200), 0.12]), { rt: 0.25, wet: 0.12, damp: 2000 });
});
sfx('jackpot', 1, () => {
  const b = buf(1.5);
  [523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5, 1318.5].forEach((f, i) => I.kalimba(b, 0.02 + [0, 0.08, 0.16, 0.24, 0.34, 0.42, 0.5][i], f, 1, 0.7 + 0.05 * i));
  [523.25, 659.25, 783.99, 1046.5].forEach(f => I.bell(b, 0.6, f, 1, 0.35));
  for (let i = 0; i < 7; i++) ping(b, 0.62 + 0.05 * i + 0.02 * R(), uni(900, 1400), 0.12, 0.03);
  return verb(b, { rt: 0.6, wet: 0.25, tail: 0.4 });
});
sfx('coin', 3, k => {
  const [f1, f2, gap] = [[783.99, 1046.5, 0.07], [698.46, 932.33, 0.06], [739.99, 987.77, 0.085]][k], b = buf(0.5);
  ping(b, 0, f1, 0.8, 0.05); ping(b, 0, f1 * 2.02, 0.1, 0.02);
  ping(b, gap, f2, 1, [0.13, 0.11, 0.15][k]); ping(b, gap, f2 * 2.01, 0.1, 0.04); ping(b, gap, f2 * [0.75, 0.667, 0.8][k], 0.12, 0.05);
  put(b, lp(noise(0.02, t => ad(t, 0.002, 0.004)), 2000), 0, 0.12);
  return verb(b, { rt: 0.3, wet: 0.15, tail: 0.2 });
});
sfx('buy', 2, k => {
  const b = buf(0.8);
  if (k === 0) { I.marimba(b, 0, 523.25, 0.2, 0.8); I.marimba(b, 0.1, 783.99, 0.5, 1); I.bell(b, 0.1, 1046.5, 0.5, 0.25); }
  else { I.kalimba(b, 0, 659.25, 0.2, 0.8); I.kalimba(b, 0.09, 783.99, 0.2, 0.8); I.kalimba(b, 0.18, 1046.5, 0.5, 1); }
  put(b, lp(noise(0.08, t => ad(t, 0.004, 0.02)), 700), 0, 0.5);
  return verb(b, { rt: 0.35, wet: 0.18, tail: 0.2 });
});
sfx('cash', 1, () => { // « ka-ching »
  const b = buf(1.1);
  put(b, modal(0.15, [[310, 1, 0.03], [640, 0.7, 0.02], [1120, 0.3, 0.012]]), 0, 0.9); put(b, lp(noise(0.1, t => ad(t, 0.003, 0.02)), 1500), 0, 0.5);
  put(b, lp(noise(0.2, t => hold(t, 0.03, 0.2, 0.1)), 500), 0.05, 0.35); // le tiroir roule
  [[1245, 1, 0.3], [1865, 0.3, 0.2], [2490, 0.08, 0.1], [933, 0.25, 0.2]].forEach(([f, a, tau]) => ping(b, 0.17, f, a, tau, { atk: 0.004 }));
  for (let i = 0; i < 5; i++) ping(b, 0.3 + 0.07 * i + 0.03 * R(), uni(950, 1350), 0.12 - 0.015 * i, 0.03); // les pièces
  put(b, modal(0.12, [[240, 1, 0.03], [520, 0.5, 0.02]]), 0.5, 0.5); // le tiroir en butée
  return verb(b, { rt: 0.4, wet: 0.18, tail: 0.25 });
});

// ===================== VOIX DES GÉODES =====================
// Syllabes « animalese » : cinq voyelles douces autour de 180 Hz, chacune avec sa durée et son intonation.
const VOX = [
  ['a', 0.105, t => 188 - 380 * t, [[730, 6, 1], [1090, 7, 0.55], [2440, 9, 0.07]], 0.012, 0.04],
  ['e', 0.095, t => 174 + 300 * t, [[480, 6, 1], [1600, 7, 1.1], [2300, 9, 0.1]], 0.01, 0.035],
  ['i', 0.09, t => 192 + 12 * Math.sin(TAU * 11 * t), [[300, 6, 1], [1850, 8, 1], [2600, 10, 0.06]], 0.014, 0.03],
  ['o', 0.11, t => 186 - 250 * t, [[500, 6, 1], [850, 7, 0.6], [2300, 9, 0.04]], 0.016, 0.045],
  ['u', 0.1, t => 170 + 840 * t * (1 - t / 0.1), [[320, 6, 1], [780, 7, 0.45], [2200, 9, 0.03]], 0.012, 0.04],
];
for (const [v, d, f0, F, a, r] of VOX) sfx('vox_' + v, 1, () => voice(d, f0, F.map(([f, q, g], i) => [i ? f : t => f * (0.72 + 0.28 * clamp01(t / 0.025)), q, g]), t => hold(t, a, d, r), { breath: 0.02, tilt: 1200, jitter: 0.006 }), { rms: -23 });
sfx('diva', 4, k => {
  const f = [261.63, 329.63, 392, 440][k], d = [0.6, 0.52, 0.58, 0.5][k], vr = [5.2, 5.7, 4.9, 6][k], vd = [0.01, 0.008, 0.011, 0.007][k], del = [0.16, 0.1, 0.2, 0.08][k];
  const F = [[[800, 6, 1], [1150, 7, 0.6], [2700, 9, 0.08]], [[450, 6, 1], [800, 7, 0.6], [2600, 9, 0.05]], [[700, 6, 1], [1220, 7, 0.5], [2600, 9, 0.08]], [[350, 6, 1], [750, 7, 0.5], [2500, 9, 0.04]]][k];
  const a = [0.07, 0.05, 0.09, 0.04][k], r = [0.24, 0.2, 0.26, 0.18][k];
  const v = voice(d, t => f * (1 + vd * Math.sin(TAU * vr * t) * clamp01((t - del) / 0.15)) * (1 - 0.03 * Math.exp(-t / 0.04)), F, t => hold(t, a, d, r), { breath: 0.02, tilt: 1100, jitter: 0.004 });
  return verb(v, { rt: 0.5, wet: 0.28, tail: 0.18 });
});
sfx('sob', 3, k => {
  const pat = [[[0, 0.26, 430], [0.25, 0.22, 390], [0.46, 0.34, 350]], [[0, 0.16, 470], [0.17, 0.16, 440], [0.34, 0.16, 410], [0.52, 0.3, 360]], [[0, 0.7, 400]]][k], b = buf([0.85, 0.87, 0.75][k]);
  pat.forEach(([at, len, f0]) => put(b, voice(len, t => f0 * (1 - 0.45 * t / len), [[430, 5, 1], [900, 6, 0.5], [2300, 8, 0.05]],
    t => ad(t, 0.03, len * 0.4) * hold(t, 0.01, len, 0.05) * (k === 2 ? 0.65 + 0.35 * Math.sin(TAU * 7.5 * t) : 1), { breath: 0.08, tilt: 1100 }), at));
  if (k < 2) put(b, bp(noise(0.12, t => hold(t, 0.03, 0.12, 0.06)), 1300, 2), [0.7, 0.72][k], 0.12); // reniflement
  return verb(b, { rt: 0.4, wet: 0.2, tail: 0.25 });
});
sfx('burp', 3, k => {
  const d = [0.3, 0.75, 0.55][k], am = [31, 24, 27][k];
  const f0 = [t => 95 - 60 * t, t => 84 - 37 * t + 8 * Math.sin(TAU * 19 * t), t => (t < 0.2 ? 78 + 40 * t : 86 + 110 * (t - 0.2))][k];
  const v = voice(d, f0, [[t => 360 + 80 * Math.sin(TAU * 3 * t), 4, 1], [740, 5, 0.7], [1450, 6, 0.25]], t => hold(t, 0.015, d, d * 0.4) * (0.75 + 0.25 * Math.sin(TAU * am * t)), { breath: 0.12, jitter: 0.08, shimmer: 0.25, sub: 0.4, tilt: 1600 });
  return lp(v, 1900);
});
// Pets : lèvres qui vibrent, irrégulières, dans une petite résonance
function fart(d, f0, amp, o = {}) {
  const { jit = 0.07, shim = 0.3, res = [[330, 2.2, 1], [760, 3, 0.35]], open = 0.3, close = 0.12, sub = 0.2 } = o;
  const x = hp(pulses(d, f0, { open, close, jitter: jit, shimmer: shim, sub }), 70);
  return shape(mix(...res.map(([f, q, a]) => [bp(x, f, q), a]), [lp(x, 500), 0.6]), amp);
}
sfx('prout', 5, k => {
  if (k === 0) return fart(0.13, t => 150 - 250 * t, t => hold(t, 0.006, 0.13, 0.05)); // court et sec
  if (k === 1) return fart(0.9, t => xp(175, 62, t / 0.9) * (1 + 0.05 * Math.sin(TAU * 6 * t)), t => hold(t, 0.02, 0.9, 0.35) * (0.8 + 0.2 * Math.sin(TAU * 11 * t)), { jit: 0.09 }); // long qui descend
  if (k === 2) return fart(0.42, t => xp(260, 640, Math.pow(t / 0.42, 1.6)), t => hold(t, 0.01, 0.42, 0.12), { open: 0.22, close: 0.08, res: [[700, 3, 1], [1300, 4, 0.5]], jit: 0.03, sub: 0 }); // aigu qui couine
  if (k === 3) { // mouillé
    const base = fart(0.5, t => 110 - 50 * t + 14 * Math.sin(TAU * 9 * t), t => hold(t, 0.01, 0.5, 0.2), { jit: 0.16, shim: 0.5, sub: 0.5 }), bub = buf(0.5);
    for (let i = 0; i < 9; i++) bubble(bub, 0.03 + 0.045 * i + 0.02 * R(), uni(260, 620), uni(0.4, 1));
    return mix([base, 1], [bub, 0.3], [lp(bp(noise(0.5, t => hold(t, 0.02, 0.5, 0.2) * (0.5 + 0.5 * Math.sin(TAU * 23 * t))), 900, 1.5), 2000), 0.3]);
  }
  return mix([fart(0.12, t => 170 - 150 * t, t => hold(t, 0.006, 0.12, 0.04)), 1], [fart(0.26, t => 140 - 180 * t, t => hold(t, 0.008, 0.26, 0.14), { jit: 0.1 }), 1, 0.19]); // double
});
sfx('inhale', 1, () => {
  const d = 0.85, n = noise(d, t => Math.pow(t / d, 1.6) * hold(t, 0.05, d, 0.06));
  return mix([bp(n, t => xp(380, 1500, t / d), 2.2), 1], [bp(n, t => xp(900, 2100, t / d), 3), 0.3]);
});
sfx('knock', 2, k => {
  const b = buf(0.6), m = [[[190, 1, 0.04], [415, 0.5, 0.025], [840, 0.25, 0.012]], [[150, 1, 0.05], [330, 0.7, 0.035], [620, 0.3, 0.02], [990, 0.12, 0.01]]][k];
  [[[0, 1], [0.17, 0.85]], [[0, 1], [0.13, 0.8], [0.26, 0.9]]][k].forEach(([at, g]) => {
    const dt = uni(0.98, 1.02); put(b, modal(0.25, m.map(([f, a, tau]) => [f * dt, a, tau])), at, g); put(b, lp(noise(0.03, t => ad(t, 0.003, 0.008)), 900), at, 0.3 * g);
  });
  return verb(b, { rt: 0.2, wet: 0.15, damp: 1500, tail: 0.15 });
});
sfx('dragon', 2, k => (k === 0
  ? mix( // petit rugissement « graou »
    [voice(0.6, t => xp(215, 118, t / 0.55) * (1 + 0.03 * Math.sin(TAU * 28 * t)), [[t => 480 + 330 * Math.sin(Math.PI * t / 0.6), 4, 1], [t => 1050 + 350 * Math.sin(Math.PI * t / 0.6), 5, 0.55], [2200, 7, 0.08]], t => hold(t, 0.03, 0.6, 0.25), { breath: 0.12, sub: 0.45, jitter: 0.05, shimmer: 0.2 }), 1],
    [bp(noise(0.6, t => hold(t, 0.08, 0.6, 0.3)), 750, 1), 0.25])
  : mix( // hoquet puis petite flamme
    [voice(0.1, t => xp(330, 520, t / 0.08), [[600, 5, 1], [1300, 6, 0.5]], t => hold(t, 0.008, 0.1, 0.04), { breath: 0.05 }), 0.9],
    [bp(noise(0.45, t => ad(t, 0.03, 0.13) * (0.7 + 0.3 * Math.sin(TAU * 33 * t))), t => xp(700, 320, t / 0.4), 1), 1, 0.12],
    [osc(0.2, t => xp(140, 80, t / 0.15), t => ad(t, 0.01, 0.06)), 0.12, 0.12])));
sfx('squeak', 3, k => {
  const mk = (d, f) => osc(d, f, t => hold(t, 0.012, d, d * 0.45), 'tri');
  const b = k === 0 ? mk(0.2, t => 760 + 400 * Math.sin(Math.PI * t / 0.2) + 35 * Math.sin(TAU * 38 * t)) // « couic »
    : k === 1 ? mix([mk(0.09, t => xp(800, 1170, t / 0.09)), 1], [mk(0.11, t => xp(880, 1190, t / 0.08)), 0.9, 0.12]) // « cui-cui »
      : mk(0.26, t => xp(1190, 660, t / 0.26) * (1 + 0.04 * Math.sin(TAU * 24 * t))); // plainte qui descend
  return lp(b, 2400);
}, { rms: -21.5 });
sfx('munch', 2, k => {
  const b = buf(0.55), d = [0.1, 0.16][k];
  [[0, 0.15, 0.3], [0, 0.2]][k].forEach(at => {
    put(b, bp(noise(d, t => ad(t, 0.004, [0.022, 0.04][k])), t => xp([1300, 900][k], [600, 350][k], t / d), 1.4), at, 1);
    put(b, osc(0.08, t => xp(160, 90, t / 0.05), t => ad(t, 0.004, 0.02)), at, 0.5);
    if (k === 0) put(b, grains(0.1, 4, { f: [800, 1500], to: 0.06 }), at, 0.4);
  });
  return lp(b, 2600);
});
sfx('blabla', 3, k => { // charabia de bureau : trombone bouché qui fait « wah wah »
  const syl = [[0.16, 0.12, 0.2, 0.14, 0.22], [0.12, 0.12, 0.18, 0.1, 0.14, 0.26], [0.2, 0.16, 0.3, 0.12]][k], tone = [[118, 124, 112, 120, 100], [110, 118, 114, 122, 130, 150], [128, 112, 92, 84]][k], parts = [];
  let at = 0;
  syl.forEach((d, i) => {
    const f0 = tone[i], sp = [1, 1.3, 0.8][i % 3];
    parts.push([voice(d, t => f0 * (1 + 0.04 * Math.sin(Math.PI * t / d)), [[t => 330 + 520 * Math.sin(Math.PI * Math.min(1, t / d * sp)), 4, 1], [t => 900 + 300 * Math.sin(Math.PI * t / d), 5, 0.4]], t => hold(t, 0.02, d, d * 0.35), { breath: 0.03, tilt: 900, jitter: 0.02 }), 1, at]);
    at += d + [0.02, 0.03, 0.015][i % 3];
  });
  return lp(mix(...parts), 1500);
});
sfx('snore', 1, () => {
  const inh = voice(0.95, t => 34 + 6 * Math.sin(TAU * 1.1 * t), [[t => 300 + 150 * t, 3, 1], [800, 4, 0.6], [1400, 5, 0.25]], t => hold(t, 0.15, 0.95, 0.25), { breath: 0.5, jitter: 0.12, shimmer: 0.4, tilt: 1500 });
  const e = t => hold(t, 0.12, 0.9, 0.5);
  const exh = mix([bp(noise(0.9, e), t => xp(900, 500, t / 0.9), 2.5), 1], [osc(0.9, t => xp(1050, 620, t / 0.8), t => e(t) * 0.1), 1]); // « pfiou »
  return mix([inh, 1], [exh, 0.5, 1.05]);
});
sfx('gasp', 1, () => {
  const d = 0.42, e = t => Math.pow(Math.min(1, t / 0.3), 1.5) * hold(t, 0.02, d, 0.09), n = noise(d, e);
  return mix([bp(n, t => xp(450, 1400, t / 0.3), 2.5), 1], [bp(n, t => xp(1000, 2200, t / 0.3), 3.5), 0.25], [voice(d, t => xp(260, 430, t / 0.3), [[700, 5, 1], [1200, 6, 0.4]], t => e(t) * 0.6, { breath: 0.2 }), 0.5]);
});
sfx('laugh', 2, k => {
  const n = [5, 6][k], gap = [0.15, 0.12][k], d = [0.1, 0.075][k], b = buf(n * gap + 0.5);
  const F = k === 0 ? [[420, 5, 1], [820, 6, 0.5], [2200, 8, 0.05]] : [[380, 6, 1], [1100, 6, 0.35], [1900, 9, 0.2]];
  for (let i = 0; i < n; i++) {
    const f0 = [150, 235][k] * Math.pow([0.94, 0.95][k], i) * (i === 1 ? 1.06 : 1), at = i * gap * (1 + 0.04 * rnd());
    put(b, voice(d + 0.03, t => f0 * (1 + 0.25 * Math.exp(-t / 0.02)) * (1 - 0.15 * t / d), F, t => hold(t, 0.012, d + 0.03, 0.05), { breath: 0.1, tilt: 1300 }), at, 1 - 0.08 * i);
    put(b, bp(noise(0.05, t => hold(t, 0.01, 0.05, 0.03)), 1100, 1.5), at + d, 0.12); // le « h » entre deux éclats
  }
  if (k === 1) put(b, voice(0.3, t => xp(300, 420, t / 0.3), [[400, 6, 1], [1800, 9, 0.15]], t => hold(t, 0.06, 0.3, 0.12) * 0.6, { breath: 0.4 }), n * gap + 0.03, 0.7); // reprise de souffle qui siffle
  return b;
});

// ===================== DANGERS =====================
sfx('hiss', 1, () => { // fuite de gaz : un souffle, pas un sifflement
  const d = 1.6, n = noise(d, t => hold(t, 0.12, d, 0.25) * (0.55 + 0.45 * t / d) * (0.85 + 0.15 * Math.sin(TAU * 13 * t + 2 * Math.sin(TAU * 3.1 * t))));
  return lp(lp(mix([bp(n, 1450, 0.9), 1], [bp(n, 850, 1.5), 0.4]), 2300), 2600);
}, { rms: -22 });
sfx('boom', 3, k => {
  const d = [1.2, 0.7, 1.5][k];
  const sub = osc(d, t => [88, 120, 76][k] * Math.exp(-t * [2.4, 4, 1.8][k]) + [28, 38, 26][k], t => ad(t, 0.004, [0.32, 0.16, 0.4][k]));
  const blast = filt(noise(d, t => ad(t, 0.004, [0.2, 0.1, 0.26][k])), 'lp', t => 2200 * Math.exp(-t * [4, 7, 3][k]) + 170, 0.8);
  const parts = [[sub, 0.25], [blast, 1.8], [bp(noise(d, t => ad(t, 0.004, [0.12, 0.07, 0.16][k])), [420, 520, 360][k], 0.8), 0.9]];
  if (k === 1) parts.push([grains(0.6, 14, { f: [400, 1300], from: 0.08, to: 0.5 }), 0.25]);
  if (k === 2) parts.push([sub, 0.3, 0.16], [lp(noise(1.5, t => ad(t, 0.2, 0.45) * (0.7 + 0.3 * Math.sin(TAU * 8 * t))), 140), 1.2]);
  return sat(verb(mix(...parts), { rt: [0.7, 0.4, 0.9][k], wet: 0.3, damp: 1200, tail: [0.5, 0.3, 0.6][k] }), 1.6);
});
sfx('steam', 2, k => {
  const d = [0.6, 1.1][k], n = noise(d, k ? t => hold(t, 0.04, d, 0.4) * (0.8 + 0.2 * Math.sin(TAU * 17 * t)) : t => ad(t, 0.008, 0.16));
  const jet = lp(mix([bp(n, t => xp([2300, 1900][k], [800, 1100][k], t / d), 0.9), 1], [bp(n, 600, 1.2), 0.3]), 2700);
  return verb(mix([jet, 1], [osc(0.3, t => xp(130, 60, t / 0.2), t => ad(t, 0.004, 0.07)), k ? 0.3 : 0.7]), { rt: 0.3, wet: 0.2, damp: 1800, tail: 0.2 });
});
sfx('fire', 2, k => {
  const d = [0.5, 0.8][k], am = [31, 23][k], n = noise(d, t => (k ? hold(t, 0.1, d, 0.4) : ad(t, 0.05, 0.14)) * (0.7 + 0.3 * Math.sin(TAU * am * t + Math.sin(TAU * 4 * t))));
  return lp(mix([bp(n, t => xp([500, 380][k], [900, 620][k], t / 0.2), 0.8), 1], [lp(n, 180), 0.8], [grains(d, [6, 12][k], { f: [900, 1800], tau: [0.002, 0.005], to: d - 0.1 }), 0.2]), 2400);
});
sfx('quake', 1, () => {
  const d = 3.2, e = t => hold(t, 0.5, d, 1.3);
  const rumble = lp(noise(d, t => e(t) * (0.7 + 0.3 * Math.sin(TAU * 7.3 * t))), 170, 1.1), mid = bp(noise(d, t => e(t) * (0.5 + 0.5 * Math.sin(TAU * 4.1 * t + 1))), 260, 1.2);
  const hum = osc(d, t => 48 + 5 * Math.sin(TAU * 0.7 * t), t => e(t) * 0.5);
  return sat(verb(mix([unit(rumble), 1], [unit(mid), 0.5], [hum, 1.2], [grains(d, 30, { f: [300, 1100], from: 0.4, to: d - 0.6, curve: 1, tau: [0.006, 0.016] }), 0.5]), { rt: 0.6, wet: 0.25, damp: 900, tail: 0.4 }), 1.4);
});
sfx('drip', 3, k => {
  const mk = (f0, f1, d, tau) => osc(d, t => xp(f0, f1, t / (d * 0.6)), t => ad(t, 0.004, tau));
  const b = k === 0 ? mk(620, 1320, 0.12, 0.03) : k === 1 ? mk(360, 760, 0.16, 0.045) : mix([mk(820, 1440, 0.09, 0.022), 1], [mk(430, 880, 0.14, 0.04), 0.8, 0.11]);
  return verb(mix([b, 1], [lp(noise(0.02, t => ad(t, 0.003, 0.004)), 1500), 0.15]), { rt: 0.5, wet: 0.3, damp: 2200, tail: 0.3 });
});
sfx('siren', 1, () => { // corne de mine à deux tons, grave
  const b = buf(1.7), o = { tab: W.horn, atk: 0.03, rel: 0.08 };
  [[0, 415.3], [0.4, 311.13], [0.8, 415.3], [1.2, 311.13]].forEach(([at, f]) => { sing(b, at, f, 0.34, 0.5, o); sing(b, at, f * 1.007, 0.34, 0.5, o); });
  return verb(lp(b, 1500), { rt: 0.6, wet: 0.3, damp: 1500, tail: 0.4 });
}, { rms: -21 });
sfx('fuse', 1, () => { // mèche qui grésille
  const d = 1.1, n = noise(d, t => hold(t, 0.03, d, 0.15) * (0.5 + 0.5 * Math.abs(Math.sin(TAU * 41 * t + 3 * Math.sin(TAU * 7 * t)))));
  return lp(mix([bp(n, 1500, 1.2), 0.6], [bp(n, 900, 2), 0.3], [grains(d, 60, { f: [1100, 2100], tau: [0.0015, 0.004], to: d - 0.08, curve: 1, g: [0.3, 1] }), 0.3]), 2500);
}, { rms: -22 });
sfx('splat', 3, k => {
  const d = [0.36, 0.5, 0.3][k], n = noise(d, t => ad(t, 0.006, [0.06, 0.09, 0.045][k]));
  const b = mix([bp(n, t => xp([950, 700, 1100][k], [300, 240, 380][k], t / (d * 0.7)), 1.6), 1.3], [lp(n, 400), 0.3], [osc(0.2, t => xp(150, 70, t / 0.12), t => ad(t, 0.005, 0.05)), 0.1]);
  for (let i = 0; i < [3, 6, 2][k]; i++) bubble(b, 0.06 + 0.05 * i + 0.03 * R(), uni(280, 620), 0.12); // bulles de boue
  if (k === 1) put(b, bp(noise(0.2, t => ad(t, 0.01, 0.05)), t => xp(500, 900, t / 0.15), 2.5), 0.22, 0.6);
  return lp(b, 2200);
});
sfx('ice', 2, k => {
  const d = [0.5, 0.8][k], b = buf(d), n = [6, 4][k];
  for (let i = 0; i < n; i++) {
    const at = (k ? 0.05 : 0) + Math.pow(i / n, 1.4) * (d - 0.25), f = uni(850, 1450);
    ping(b, at, f, uni(0.5, 1), uni(0.02, 0.05)); ping(b, at, f * 1.47, 0.3, 0.015); put(b, lp(noise(0.02, t => ad(t, 0.002, 0.004)), 2400), at, 0.25);
  }
  put(b, osc(0.3, t => xp([1350, 1250][k], [700, 520][k], t / 0.25), t => ad(t, 0.006, [0.06, 0.1][k]) * 0.5), k ? 0.35 : 0.12); // la glace qui chante
  if (k) put(b, lp(noise(0.5, t => hold(t, 0.1, 0.5, 0.3) * (0.5 + 0.5 * Math.sin(TAU * 30 * t))), 600), 0, 0.3); // long craquement
  return verb(b, { rt: 0.5, wet: 0.3, damp: 2400, tail: 0.3 });
});
sfx('boing', 2, k => {
  const d = [0.6, 0.32][k], f0 = [150, 230][k], wob = [0.13, 0.09][k], wt = [0.22, 0.1][k], wr = [13, 19][k], at = [0.2, 0.1][k], ft = [0.15, 0.07][k];
  const src = osc(d, t => f0 * (1 + 0.7 * (1 - Math.exp(-t / 0.03))) * (1 + wob * Math.exp(-t / wt) * Math.sin(TAU * wr * t)), t => ad(t, 0.004, at), 'saw');
  return lp(mix([bp(src, t => 600 + 700 * Math.exp(-t / ft), 3), 1], [lp(src, 400), 0.6]), 2400);
});
sfx('glitch', 3, k => {
  const d = [0.11, 0.16, 0.2][k], steps = [3, 5, 7][k], b = buf(d);
  for (let i = 0; i < steps; i++) {
    const len = d / steps * uni(0.6, 1), f = choice([196, 247, 294, 370, 440, 587, 698]), pw = choice([0.5, 0.25, 0.125]), g = R() < 0.2 && i ? 0 : 1;
    put(b, osc(len, f, t => hold(t, 0.003, len, 0.006), 'sq', { pw }), i * d / steps, g);
  }
  return lp(crush(lp(b, 2500), [6, 9, 7][k], [5, 4, 5][k]), 2800);
}, { rms: -22 });
sfx('zap', 1, () => {
  const d = 0.36, src = osc(d, t => xp(640, 110, t / d) * (1 + 0.25 * Math.sin(TAU * 57 * t)), t => hold(t, 0.004, d, 0.12) * (0.6 + 0.4 * Math.abs(Math.sin(TAU * 43 * t))), 'saw');
  return lp(mix([lp(src, 1800), 1], [grains(d, 16, { f: [900, 1900], tau: [0.002, 0.004], to: d - 0.05 }), 0.3]), 2600);
}, { rms: -21 });

// ===================== PIERRES DE PIOCHE =====================
sfx('shard', 2, k => { // cristal, mais doux
  const f = [1175, 1319][k], b = buf(0.45);
  [[1, 1, 0.09], [[2.32, 2.13][k], 0.16, 0.04], [[0.5, 0.667][k], 0.3, 0.06], [[1.5, 1.26][k], 0.22, 0.05]].forEach(([r, a, tau]) => ping(b, 0, f * r, a, tau, { atk: 0.0025 }));
  ping(b, [0.04, 0.055][k], f * [0.84, 1.122][k], 0.35, 0.06);
  put(b, lp(noise(0.02, t => ad(t, 0.002, 0.004)), 2200), 0, 0.2);
  return verb(b, { rt: 0.4, wet: 0.22, damp: 2600, tail: 0.25 });
});
sfx('echo', 2, k => {
  const f = [622, 740][k], b = modal(0.3, [[f, 1, 0.06], [f * 1.5, 0.35, 0.04], [f * [2.02, 2.4][k], 0.12, 0.02]], 0.004);
  return verb(echo(b, [0.16, 0.21][k], [0.5, 0.45][k], [3, 2][k], 1800), { rt: 0.7, wet: 0.35, damp: 2000, tail: 0.4 });
});
sfx('tick', 1, () => mix([modal(0.07, [[760, 1, 0.011], [1130, 0.4, 0.007], [380, 0.5, 0.014]]), 1], [lp(noise(0.02, t => ad(t, 0.002, 0.004)), 1500), 0.25]));
sfx('beat', 1, () => { const b = buf(0.4); I.marimba(b, 0, 329.63, 0.3, 1); put(b, osc(0.2, t => xp(130, 62, t / 0.08), t => ad(t, 0.004, 0.06)), 0, 0.8); return b; });

// ===================== ASCENSEUR =====================
sfx('ding', 2, k => {
  const b = buf(1.3);
  if (k === 0) bellDing(b, 0, 880, 1); else { bellDing(b, 0, 659.25, 1, 0.35); bellDing(b, 0.32, 523.25, 0.9, 0.45); }
  return verb(b, { rt: 0.6, wet: 0.25, tail: 0.4 });
});
const CLONKS = [[[205, 1, 0.05], [525, 0.7, 0.035], [1180, 0.25, 0.015]], [[170, 1, 0.06], [460, 0.8, 0.03], [845, 0.4, 0.02], [1390, 0.12, 0.01]], [[240, 1, 0.04], [610, 0.6, 0.03], [1010, 0.3, 0.016]]];
sfx('clonk', 3, k => {
  let b = mix([modal(0.3, CLONKS[k]), 1], [lp(noise(0.05, t => ad(t, 0.003, 0.012)), 1300), 0.35]);
  if (k === 1) b = mix([b, 1], [grains(0.25, 5, { f: [600, 1300], from: 0.05, to: 0.2 }), 0.2]); // la chaîne qui cliquette
  if (k === 2) b = mix([b, 1], [modal(0.2, CLONKS[0].map(([f, g, t]) => [f * 0.8, g, t])), 0.6, 0.09]); // double choc
  return verb(b, { rt: 0.22, wet: 0.2, damp: 1600, tail: 0.15 });
});
sfx('whistle', 2, k => { // sifflement humain, deux notes
  const d = 0.52, f = k === 0 ? t => 1000 + 250 * ease((t - 0.22) / 0.05) : t => 1240 - 300 * ease((t - 0.2) / 0.08);
  const vib = t => 1 + 0.006 * Math.sin(TAU * 5.5 * t), e = t => hold(t, 0.03, d, 0.1) * (1 - 0.5 * Math.exp(-((t - 0.23) ** 2) / 0.0008));
  return verb(mix([osc(d, t => f(t) * vib(t), e), 1], [osc(d, t => 2 * f(t) * vib(t), e), 0.05], [bp(noise(d, e), f, 6), 0.25]), { rt: 0.4, wet: 0.2, tail: 0.25 });
}, { rms: -21.5 });

// ===================== INTERFACE =====================
const UIS = [[[340, 1, 0.014], [690, 0.5, 0.009]], [[420, 1, 0.011], [880, 0.35, 0.007], [210, 0.5, 0.016]], [[290, 1, 0.018], [600, 0.4, 0.01]]];
sfx('ui', 3, k => mix([modal(0.07, UIS[k]), 1], [lp(noise(0.03, t => ad(t, 0.003, [0.006, 0.004, 0.008][k])), [900, 1200, 700][k]), [0.5, 0.35, 0.6][k]]));
sfx('ui_back', 1, () => mix([osc(0.14, t => xp(520, 370, t / 0.1), t => hold(t, 0.004, 0.14, 0.08)), 1], [lp(noise(0.03, t => ad(t, 0.003, 0.006)), 800), 0.3]));
sfx('crack', 2, k => {
  const d = [0.4, 0.55][k];
  const snap = modal(0.15, [[[620, 540][k], 1, 0.03], [[1430, 1180][k], 0.6, 0.018], [[2100, 1750][k], 0.2, 0.008], [240, 0.7, 0.04]]);
  const tear = filt(noise(d, t => ad(t, 0.004, [0.05, 0.08][k])), 'lp', t => xp(2400, 500, t / d), 0.8);
  const parts = [[snap, 1], [tear, 0.9], [grains(d, [8, 14][k], { f: [600, 1700], from: 0.03, to: d - 0.08 }), 0.4]];
  if (k) parts.push([snap, 0.6, 0.1]);
  return verb(mix(...parts), { rt: 0.35, wet: 0.22, tail: 0.25 });
});
sfx('reveal', 1, () => {
  const b = buf(1.5);
  [523.25, 659.25, 783.99, 987.77, 1174.7, 1318.5].forEach((f, i) => I.bell(b, 0.05 * i, f, 1, 0.55 + 0.05 * i));
  for (let i = 0; i < 9; i++) ping(b, 0.36 + 0.06 * i + 0.02 * R(), choice([1046.5, 1174.7, 1318.5, 987.77]), 0.07, 0.08);
  return verb(b, { rt: 0.9, wet: 0.35, tail: 0.6 });
});
sfx('fail', 1, () => { // trombone triste : « wah wah wah waaah »
  const b = buf(2.15);
  [[0, 0.3, 293.66], [0.36, 0.3, 277.18], [0.72, 0.3, 261.63], [1.08, 0.95, 246.94]].forEach(([at, d, f], i) => {
    const last = i === 3, fr = t => f * (1 - 0.04 * Math.exp(-t / 0.04)) * (last ? (1 + 0.018 * Math.sin(TAU * 5.5 * t) * Math.min(1, t / 0.3)) * (1 - 0.12 * ease((t - 0.55) / 0.4)) : 1);
    const g = osc(d + 0.05, fr, t => hold(t, 0.04, d + 0.05, last ? 0.3 : 0.08), W.tromb);
    put(b, mix([bp(g, t => 480 + 650 * Math.sin(Math.PI * Math.min(1, t / (d * 0.9))), 2.2), 1], [lp(g, 420), 0.5]), at);
  });
  return verb(lp(b, 1800), { rt: 0.5, wet: 0.2, tail: 0.3 });
});
sfx('win', 1, () => {
  const b = buf(1.9);
  [[0, 523.25, 0.12], [0.13, 523.25, 0.12], [0.26, 523.25, 0.12], [0.39, 698.46, 0.2], [0.6, 880, 0.14], [0.75, 1046.5, 0.8]].forEach(([at, f, d]) => { I.marimba(b, at, f, d + 0.1, 1); I.bell(b, at, f, d + 0.2, 0.4); });
  [349.23, 440, 523.25].forEach(f => I.epiano(b, 0.75, f, 0.9, 0.3));
  return verb(b, { rt: 0.7, wet: 0.25, tail: 0.4 });
});
sfx('medal', 1, () => {
  const b = buf(1);
  [[0, 659.25], [0.09, 783.99], [0.18, 1046.5]].forEach(([at, f]) => I.kalimba(b, at, f, 0.4, 0.9));
  I.bell(b, 0.18, 1318.5, 0.7, 0.45); I.bell(b, 0.18, 523.25, 0.7, 0.4);
  return verb(b, { rt: 0.6, wet: 0.25, tail: 0.35 });
});
sfx('level', 1, () => { // fanfare de fin de chapitre : « ta, ta-ta, taa, taa, taaaa »
  const br = buf(2.4), b = buf(2.4);
  [[0, 0.22, [392, 523.25, 659.25]], [0.3, 0.1, [392, 523.25, 659.25]], [0.45, 0.1, [392, 523.25, 659.25]], [0.6, 0.3, [349.23, 440, 523.25]], [0.95, 0.3, [392, 493.88, 587.33]], [1.3, 0.95, [523.25, 659.25, 783.99, 261.63]]]
    .forEach(([at, d, fs]) => fs.forEach(f => I.brass(br, at, f, d, 0.5)));
  [[0, 130.81], [0.6, 87.31], [0.95, 98], [1.3, 130.81]].forEach(([at, f]) => I.timp(b, at, f, 1, 0.22));
  I.bell(b, 1.3, 1046.5, 1, 0.3); I.bell(b, 1.3, 783.99, 1, 0.25);
  return verb(mix([lp(pk(br, 1100, 1, 3), 2600), 1], [b, 1]), { rt: 0.8, wet: 0.25, tail: 0.5 });
});
sfx('error', 1, () => { // « bo-donk » : deux grappes de notes qui frottent, rien à voir avec le son de Windows
  const b = buf(0.6);
  [311.13, 329.63, 466.16].forEach(f => I.epiano(b, 0, f, 0.16, 0.7)); [233.08, 246.94].forEach(f => I.epiano(b, 0.17, f, 0.3, 0.8)); put(b, THUMP, 0.17, 0.5);
  return verb(b, { rt: 0.3, wet: 0.15, tail: 0.2 });
});
sfx('stamp', 1, () => mix( // coup de tampon sur un bureau
  [osc(0.25, t => xp(140, 70, t / 0.08), t => ad(t, 0.004, 0.05)), 0.3], [modal(0.15, [[310, 1, 0.025], [520, 0.6, 0.018], [880, 0.25, 0.01]]), 1],
  [lp(noise(0.08, t => ad(t, 0.003, 0.014)), 1600), 0.6], [bp(noise(0.1, t => hold(t, 0.02, 0.1, 0.06)), 700, 2), 0.15, 0.06]));
sfx('paper', 2, k => {
  const d = [0.28, 0.5][k];
  const n = noise(d, k === 0 ? t => hold(t, 0.03, d, 0.12) : t => hold(t, 0.02, d, 0.15) * (0.3 + 0.7 * Math.abs(Math.sin(TAU * 9 * t + 2 * Math.sin(TAU * 2.3 * t)))));
  const b = mix([bp(n, k === 0 ? t => xp(900, 1900, t / d) : t => 1300 + 400 * Math.sin(TAU * 5 * t), 1.1), 1], [grains(d, [10, 30][k], { f: [1100, 2100], tau: [0.001, 0.003], to: d - 0.04, curve: 1 }), 0.2]);
  return lp(lp(b, 2600), 3000);
});
sfx('phone', 1, () => { // interphone : déclic du micro puis trois notes dans un petit haut-parleur
  const b = buf(1.3);
  put(b, lp(noise(0.05, t => ad(t, 0.003, 0.01)), 1200), 0, 0.5);
  [[0.12, 392], [0.42, 523.25], [0.72, 659.25]].forEach(([at, f]) => bellDing(b, at, f, 1, 0.28));
  return mix([sat(hp(lp(b, 2000), 350), 1.5), 1], [bp(noise(1.3, t => hold(t, 0.05, 1.3, 0.3)), 1000, 0.8), 0.02]);
});

// ===================== COMÉDIE =====================
sfx('rimshot', 1, () => { // « ba-dum tss »
  const b = buf(1.25);
  put(b, lp(bp(noise(0.16, t => ad(t, 0.003, 0.05)), 1500, 0.7), 3500), 0, 0.8); put(b, modal(0.15, [[190, 1, 0.05], [340, 0.45, 0.03]]), 0, 0.25);
  put(b, osc(0.3, t => xp(190, 110, t / 0.1), t => ad(t, 0.004, 0.09)), 0.17, 0.2); put(b, bp(noise(0.12, t => ad(t, 0.003, 0.03)), 420, 1), 0.17, 0.9);
  put(b, lp(bp(noise(0.7, t => ad(t, 0.004, 0.16)), 1400, 0.6), 3200), 0.42, 0.5); put(b, modal(0.5, [[1180, 0.2, 0.15], [1420, 0.12, 0.1]], 0.004), 0.42, 0.3); // cymbale étouffée
  return verb(b, { rt: 0.3, wet: 0.15, tail: 0.15 });
});
sfx('crickets', 1, () => { // grillons du grand silence gêné
  const d = 2, b = buf(d);
  const chirp = (at, f, g) => { for (let i = 0; i < 3; i++) put(b, osc(0.026, f * (1 + 0.01 * i), t => hold(t, 0.006, 0.026, 0.01)), at + i * 0.034, g); };
  for (let t = 0.1; t < d - 0.25; t += 0.5) chirp(t + 0.01 * rnd(), 1380, 1);
  for (let t = 0.33; t < d - 0.25; t += 0.62) chirp(t, 1230, 0.4);
  put(b, unit(lp(noise(d, t => hold(t, 0.2, d, 0.4)), 300)), 0, 0.05);
  return verb(b, { rt: 0.5, wet: 0.25, damp: 2200, len: N(d) });
}, { rms: -22 });
sfx('honk', 1, () => { // klaxon de clown : « pouet-pouet »
  const b = buf(0.5);
  [[0, 0.16, 329.63], [0.2, 0.22, 277.18]].forEach(([at, d, f]) => put(b, osc(d, t => f * (1 + 0.05 * Math.exp(-t / 0.02)) * (1 - 0.03 * t / d), t => hold(t, 0.01, d, 0.05), W.honk), at));
  return lp(mix([bp(b, 850, 1.5), 1], [bp(b, 1500, 3), 0.35], [lp(b, 400), 0.5]), 2300);
});
['up', 'down'].forEach((dir, k) => sfx('slide_' + dir, 1, () => { // flûte à coulisse
  const d = 0.75, f = t => (k ? xp(1250, 420, ease(t / (d - 0.05))) : xp(420, 1250, ease(t / (d - 0.05)))) * (1 + 0.012 * Math.sin(TAU * 6.5 * t) * Math.min(1, t / 0.3)), e = t => hold(t, 0.04, d, 0.12);
  return verb(mix([osc(d, f, e), 1], [osc(d, t => 2 * f(t), e), 0.06], [bp(noise(d, e), f, 5), 0.3]), { rt: 0.3, wet: 0.15, tail: 0.2 });
}));
sfx('drumroll', 1, () => {
  const d = 1.5, b = buf(d); let t = 0.01, i = 0;
  while (t < d - 0.22) { put(b, KIT.stroke[i % 4], t, (0.25 + 0.75 * Math.pow(t / d, 1.5)) * (i % 2 ? 0.8 : 1) * uni(0.85, 1)); t += 0.034 * uni(0.92, 1.08); i++; }
  put(b, KIT.stroke[0], d - 0.19, 1.5); put(b, osc(0.15, x => xp(200, 140, x / 0.05), x => ad(x, 0.004, 0.05)), d - 0.19, 0.2);
  return verb(lp(b, 3600), { rt: 0.3, wet: 0.15, len: N(d) });
});
sfx('applause', 1, () => {
  const d = 2, b = buf(d);
  for (let p = 0; p < 26; p++) {
    const rate = uni(3.2, 5.2), f = uni(850, 1500), g = uni(0.4, 1); let t = uni(0, 0.3);
    while (t < d - 0.08) { const fc = f * uni(0.95, 1.05); put(b, bp(noise(0.04, x => ad(x, 0.002, 0.009)), fc, 1.6), t, g * hold(t, 0.25, d, 0.9)); t += uni(0.85, 1.15) / rate; }
  }
  return verb(lp(b, 3000), { rt: 0.4, wet: 0.2, len: N(d) });
});
sfx('boo', 1, () => { // la foule : « bouuuh »
  const d = 1.5, parts = [];
  for (let p = 0; p < 6; p++) {
    const f0 = uni(105, 165), st = uni(0, 0.15), len = d - st - uni(0, 0.15), vr = uni(4, 6);
    parts.push([voice(len, t => f0 * (1 + 0.02 * Math.sin(TAU * vr * t)) * (1 - 0.22 * t / len), [[t => 330 - 40 * t, 5, 1], [t => 820 - 100 * t, 6, 0.45]], t => hold(t, 0.12, len, 0.45), { breath: 0.06, tilt: 1000, jitter: 0.02 }), uni(0.6, 1), st]);
  }
  return verb(lp(mix(...parts), 1500), { rt: 0.5, wet: 0.25, tail: 0.3 });
});
sfx('scratch', 1, () => { // disque rayé : le bras va et vient
  const d = 0.42, v = t => Math.abs(Math.sin(TAU * t / 0.27)) * (1 - 0.3 * t / d), e = t => Math.pow(v(t), 0.7) * hold(t, 0.005, d, 0.05);
  return lp(mix([bp(noise(d, e), t => 300 + 1050 * v(t), 2), 1], [bp(osc(d, t => 160 + 560 * v(t), e, 'saw'), t => 350 + 900 * v(t), 2.5), 0.6]), 2200);
});

// ===================== COMBAT =====================
sfx('whoosh', 3, k => {
  const d = [0.2, 0.3, 0.26][k];
  const e = [t => Math.pow(Math.sin(Math.PI * t / d), 1.5), t => Math.pow(Math.sin(Math.PI * Math.pow(t / d, 0.7)), 2), t => Math.pow(Math.abs(Math.sin(TAU * t / d)), 1.3) * (t < d / 2 ? 1 : 0.7)][k];
  const f = [t => xp(350, 1000, t / d), t => xp(900, 260, t / d), t => 400 + 500 * Math.abs(Math.sin(TAU * t / d))][k];
  const n = noise(d, e);
  return lp(mix([bp(n, f, 2.2), 1], [bp(n, t => f(t) * 0.5, 1.5), 0.5]), 2200);
});
sfx('hit', 3, k => {
  const parts = [[osc(0.22, t => xp([150, 125, 180][k], [70, 60, 95][k], t / 0.07), t => ad(t, 0.004, [0.05, 0.07, 0.04][k])), 0.12], [bp(noise(0.1, t => ad(t, 0.003, [0.02, 0.03, 0.015][k])), [380, 300, 480][k], 0.8), 1]];
  if (k === 1) parts.push([bp(noise(0.06, t => ad(t, 0.003, 0.012)), 1000, 1.5), 0.5]); // claque
  if (k === 2) parts.push([modal(0.2, [[300, 1, 0.05], [472, 0.6, 0.04], [790, 0.2, 0.02]]), 0.8]); // « bonk » creux
  return mix(...parts);
});
sfx('roar', 2, k => {
  const d = [1.4, 1][k], e = t => hold(t, 0.1, d, d * 0.5);
  const f0 = k === 0 ? t => xp(95, 62, t / d) * (1 + 0.05 * Math.sin(TAU * 23 * t)) : t => xp(190, 120, t / d) * (1 + 0.08 * Math.sin(TAU * 31 * t));
  const v = voice(d, f0, [[t => [420, 560][k] + 260 * Math.sin(Math.PI * t / d), 3.5, 1], [t => [900, 1150][k] + 300 * Math.sin(Math.PI * t / d), 4.5, 0.6], [[1900, 2200][k], 6, 0.12]], t => hold(t, 0.08, d, d * 0.4), { breath: 0.25, jitter: 0.08, shimmer: 0.35, sub: 0.5, tilt: 1700 });
  return sat(verb(mix([unit(v), 1], [unit(bp(noise(d, e), t => 500 + 300 * Math.sin(Math.PI * t / d), 0.9)), 0.25], [unit(lp(noise(d, e), 120)), 0.5]), { rt: 0.7, wet: 0.25, damp: 1500, tail: 0.4 }), 1.8);
});
sfx('stomp', 1, () => sat(verb(mix(
  [osc(0.5, t => xp(120, 55, t / 0.15), t => ad(t, 0.005, 0.12)), 0.2], [lp(noise(0.4, t => ad(t, 0.004, 0.07)), 600), 1.6], [bp(noise(0.3, t => ad(t, 0.004, 0.06)), 330, 1), 1.6],
  [grains(0.6, 12, { f: [300, 1000], from: 0.06, to: 0.45, tau: [0.006, 0.014] }), 0.25]), { rt: 0.5, wet: 0.3, damp: 1000, tail: 0.3 }), 1.8));
sfx('charge', 1, () => { // la tension monte en 0,8 s
  const d = 0.8, f = t => xp(110, 440, t / d), e = t => Math.pow(t / d, 1.3) * (0.6 + 0.4 * Math.sin(TAU * (6 * t + 14 * t * t))) * hold(t, 0.01, d, 0.03);
  return lp(mix([filt(osc(d, f, e, 'saw'), 'lp', t => xp(400, 1900, t / d), 2), 1], [osc(d, t => f(t) * 0.5, e), 0.5], [bp(noise(d, e), t => xp(500, 1800, t / d), 3), 0.2]), 2500);
});
sfx('laser', 1, () => { // « piou » grave
  const d = 0.3;
  return lp(mix([lp(osc(d, t => xp(720, 140, t / d), t => hold(t, 0.004, d, 0.12), 'sq', { pw: 0.35 }), 1500), 1], [osc(d, t => xp(360, 70, t / d), t => ad(t, 0.004, 0.1)), 0.6]), 2200);
});
sfx('heal', 1, () => {
  const b = buf(1.3);
  [523.25, 659.25, 783.99, 1046.5].forEach((f, i) => I.bell(b, 0.09 * i, f, 0.6, 0.7)); [261.63, 329.63, 392].forEach(f => I.pad(b, 0, f, 0.5, 0.35));
  return verb(b, { rt: 0.7, wet: 0.3, tail: 0.3 });
});

// ===================== BESTIOLES, OBJETS, DÉTECTEUR =====================
sfx('spit', 2, k => { // une bestiole crache une spore : « pfut »
  const d = [0.12, 0.16][k], n = noise(d, t => ad(t, 0.004, [0.022, 0.035][k]));
  return lp(mix([bp(n, t => xp([1350, 1100][k], [480, 380][k], t / d), 1.8), 1], [osc(0.08, t => xp([420, 330][k], 190, t / 0.06), t => ad(t, 0.004, 0.02)), 0.35], [bp(n, 700, 1), 0.3]), 2300);
});
sfx('slurp', 1, () => { // la gorgée de café
  const d = 0.5, e = t => hold(t, 0.03, d, 0.1) * (0.45 + 0.55 * Math.abs(Math.sin(TAU * (16 + 30 * t) * t))), n = noise(d, e);
  return lp(mix([bp(n, t => xp(380, 1350, Math.pow(t / d, 1.4)), 2.6), 1], [bp(n, t => xp(250, 700, t / d), 2), 0.5], [voice(d, t => xp(150, 260, t / d), [[t => xp(350, 700, t / d), 5, 1]], t => e(t) * 0.5, { breath: 0.1 }), 0.4]), 2300);
});
sfx('like', 3, k => { // petit cœur : deux notes rondes qui montent
  const [f1, f2] = [[659.25, 880], [587.33, 783.99], [698.46, 932.33]][k], b = buf(0.36);
  ping(b, 0, f1, 0.8, 0.045, { atk: 0.004 }); ping(b, 0, f1 * 2, 0.08, 0.02); ping(b, [0.07, 0.08, 0.065][k], f2, 1, [0.09, 0.08, 0.1][k], { atk: 0.004 }); ping(b, [0.07, 0.08, 0.065][k], f2 * 2.003, 0.07, 0.03);
  put(b, lp(noise(0.03, t => ad(t, 0.003, 0.006)), 900), 0, 0.2);
  return verb(b, { rt: 0.2, wet: 0.12, tail: 0.1 });
});
sfx('shutter', 1, () => { // appareil photo : « ka-chic »
  const b = buf(0.24);
  [[0, 1, 1], [0.075, 0.8, 1.25]].forEach(([at, g, r]) => { put(b, modal(0.08, [[520 * r, 1, 0.012], [930 * r, 0.6, 0.008], [1380 * r, 0.25, 0.005], [240, 0.5, 0.015]]), at, g); put(b, lp(bp(noise(0.04, t => ad(t, 0.003, 0.008)), 1300, 1), 2400), at, 0.7 * g); });
  put(b, bp(noise(0.07, t => hold(t, 0.01, 0.07, 0.03)), 800, 2), 0.01, 0.15); // le rideau qui glisse
  return b;
});
sfx('chirp', 2, k => { // le canari sent le gaz : « cui ! »
  const mk = (d, f0, f1) => osc(d, t => xp(f0, f1, t / d) * (1 + 0.02 * Math.sin(TAU * 45 * t)), t => hold(t, 0.01, d, d * 0.5), 'tri');
  const b = k === 0 ? mix([mk(0.07, 980, 1420), 1], [mk(0.09, 1080, 1460), 0.9, 0.1]) : mix([mk(0.06, 1150, 1450), 0.9], [mk(0.06, 1000, 1380), 1, 0.085], [mk(0.08, 1100, 1470), 0.8, 0.17]);
  return verb(lp(b, 2300), { rt: 0.25, wet: 0.12, tail: 0.12 });
}, { rms: -21.5 });
sfx('crate', 2, k => { // caisse en bois qui éclate
  const d = [0.4, 0.5][k], n = noise(d, t => ad(t, 0.004, [0.05, 0.07][k]));
  const wood = modal(0.2, [[[215, 180][k], 1, 0.04], [[405, 350][k], 0.8, 0.03], [[690, 610][k], 0.5, 0.02], [[1090, 960][k], 0.25, 0.012]]);
  const parts = [[wood, 1], [bp(n, [520, 440][k], 0.8), 0.9], [grains(d, [10, 16][k], { f: [450, 1400], tau: [0.004, 0.012], from: 0.03, to: d - 0.08 }), 0.5]];
  if (k) parts.push([wood, 0.5, 0.09]); // une planche retombe
  return verb(mix(...parts), { rt: 0.25, wet: 0.18, damp: 1600, tail: 0.15 });
});
sfx('radio', 1, () => { // l'interphone s'ouvre : souffle bref puis deux notes dans un petit haut-parleur
  const b = buf(0.34);
  put(b, bp(noise(0.09, t => hold(t, 0.01, 0.09, 0.04)), 1000, 0.9), 0, 0.35);
  ping(b, 0.08, 523.25, 0.8, 0.05, { atk: 0.005 }); ping(b, 0.16, 698.46, 1, 0.07, { atk: 0.005 }); ping(b, 0.16, 1396.9, 0.08, 0.03);
  return sat(hp(lp(b, 1900), 300), 1.4);
});
sfx('beep', 1, () => { const b = buf(0.12); ping(b, 0, 620, 1, 0.03, { atk: 0.006 }); ping(b, 0, 1240, 0.06, 0.015, { atk: 0.006 }); ping(b, 0, 310, 0.25, 0.03, { atk: 0.006 }); return b; }, { rms: -23 }); // détecteur de géodes : le jeu le transpose

// ===================== WAGONNET =====================
sfx('cartjump', 1, () => mix(
  [modal(0.25, [[230, 1, 0.05], [560, 0.6, 0.03], [1150, 0.2, 0.015]]), 1], [lp(noise(0.05, t => ad(t, 0.003, 0.012)), 1200), 0.4],
  [bp(noise(0.3, t => Math.pow(Math.sin(Math.PI * t / 0.3), 1.5)), t => xp(350, 1100, t / 0.3), 2.2), 0.6, 0.04], [osc(0.3, t => xp(160, 420, t / 0.25), t => hold(t, 0.02, 0.3, 0.2) * 0.4, 'tri'), 0.5, 0.04]));
sfx('screech', 1, () => { // coup de frein, bref et sans stridence
  const d = 0.42, f = t => xp(960, 720, t / d) * (1 + 0.01 * Math.sin(TAU * 37 * t)), e = t => hold(t, 0.03, d, 0.15) * (0.7 + 0.3 * Math.sin(TAU * 68 * t));
  return lp(mix([osc(d, f, e, 'tri'), 1], [osc(d, t => f(t) * 1.5, e), 0.25], [bp(noise(d, e), 1150, 2), 0.5]), 2200);
}, { rms: -22 });

// ===================== BOUCLES ET AMBIANCES =====================
// Toutes les fréquences et toutes les modulations font un nombre entier de tours dans la boucle ;
// les événements sont posés dans un tampon plus long dont la queue est repliée sur le début.
const cyc = (L, k) => t => Math.sin(TAU * k * t / L);
const mul = (b, m, lo = 0) => { for (let i = 0; i < b.length; i++) b[i] *= lo + (1 - lo) * m[i]; return b; };
const ring = (L, modes) => { const b = buf(L); for (let i = 0; i < b.length; i++) { const t = i / SR; let s = 0; for (const [f, a] of modes) s += a * Math.sin(TAU * Math.round(f * L) / L * t); b[i] = s; } return b; }; // sinusoïdes calées sur la boucle

loop('lift', 2.4, L => { // moteur d'ascenseur
  const b = buf(L);
  for (let i = 0; i < b.length; i++) { const t = i / SR, w = TAU * 55 * t; b[i] = (0.5 * Math.sin(w) + 0.3 * Math.sin(2 * w + 0.6 * Math.sin(TAU * 5 * t)) + 0.2 * Math.sin(3 * w + Math.sin(TAU * 2.5 * t)) + 0.12 * Math.sin(4 * w) + 0.08 * Math.sin(6 * w + 1)) * (1 + 0.08 * Math.sin(TAU * 10 * t)); }
  const whir = filt(noise(L), 'bp', 520, 1.5, 0, true), cable = filt(noise(L, t => 0.6 + 0.4 * Math.sin(TAU * 1.25 * t)), 'bp', 950, 3, 0, true);
  return mix([unit(b), 1], [unit(whir), 0.55], [unit(cable), 0.15]);
}, { rms: -20 });
loop('rail', 3.2, L => { // roulement de wagonnet : grondement, et quatre joints de rail « ta-tac »
  const rumble = filt(noise(L, t => 0.8 + 0.2 * Math.sin(TAU * 2.5 * t)), 'lp', 220, 0.9, 0, true), roll = filt(noise(L, t => 0.7 + 0.3 * Math.sin(TAU * 5 * t + 1)), 'bp', 480, 1.2, 0, true);
  const b = buf(L + 1);
  for (let k = 0; k < 4; k++) [[0, 1], [0.11, 0.8]].forEach(([dt, g]) => { const at = 0.1 + k * 0.8 + dt; put(b, modal(0.25, [[260 * (1 + 0.03 * rnd()), 1, 0.04], [610, 0.5, 0.025], [1240, 0.2, 0.012]]), at, g); put(b, lp(noise(0.04, t => ad(t, 0.003, 0.01)), 1300), at, 0.4 * g); });
  const clacks = fold(verb(b, { rt: 0.2, wet: 0.15, len: b.length }), N(L));
  return mix([unit(rumble), 1], [unit(roll), 0.45], [norm(clacks), 2.2], [unit(ring(L, [[82.5, 1], [165, 0.4]])), 0.3]);
}, { rms: -20 });

loop('amb_carriere', 16, L => { // grotte : air lourd, bourdon, gouttes et cailloux lointains
  const air = filt(noise(L, t => 0.75 + 0.25 * cyc(L, 2)(t)), 'lp', t => 250 + 80 * cyc(L, 3)(t), 0.8, 0, true);
  const hum = shape(ring(L, [[55, 1], [82.5, 0.6], [110.25, 0.3]]), t => 0.6 + 0.4 * cyc(L, 1)(t)), ev = buf(L + 3);
  for (let k = 0; k < 10; k++) {
    const at = uni(0, L), f = uni(480, 1050), g = uni(0.3, 1);
    put(ev, osc(0.1, t => xp(f, f * 2, t / 0.06), t => ad(t, 0.004, 0.025)), at, g);
    if (R() < 0.35) put(ev, osc(0.1, t => xp(f * 0.8, f * 1.5, t / 0.06), t => ad(t, 0.004, 0.025)), at + uni(0.12, 0.25), g * 0.6);
  }
  for (let k = 0; k < 3; k++) { const f = uni(380, 700); put(ev, modal(0.2, [[f, 1, 0.03], [f * 1.63, 0.5, 0.02]]), uni(0, L), 0.5); }
  const far = fold(verb(ev, { rt: 1.8, wet: 1.2, damp: 1700, len: ev.length }), N(L));
  return mix([unit(air), 1], [unit(hum), 0.45], [norm(far), 2.2]);
});
loop('amb_egouts', 15, L => { // égout : ça coule, ça ruisselle, ça glougloute
  const flow = mul(filt(noise(L), 'bp', 620, 0.7, 0, true), wander(L, 3), 0.45), trickle = mul(filt(noise(L), 'bp', 1500, 2, 0, true), wander(L, 8), 0.1);
  const pipe = mul(filt(noise(L), 'bp', 130, 5, 0, true), wander(L, 0.5), 0.5), ev = buf(L + 2);
  for (let k = 0; k < 9; k++) { const at = uni(0, L), n = 2 + irnd(3), f = uni(170, 330); for (let i = 0; i < n; i++) bubble(ev, at + i * uni(0.07, 0.12), f * uni(0.85, 1.4), uni(0.5, 1)); }
  for (let k = 0; k < 4; k++) { const f = uni(600, 1000); put(ev, osc(0.1, t => xp(f, f * 1.9, t / 0.06), t => ad(t, 0.004, 0.025)), uni(0, L), 0.5); }
  const glou = fold(verb(ev, { rt: 0.9, wet: 0.7, damp: 1500, len: ev.length }), N(L));
  return mix([unit(flow), 1], [unit(trickle), 0.3], [unit(pipe), 0.6], [norm(glou), 2.4]);
});
loop('amb_fournaise', 17, L => { // fournaise : grondement, souffle du feu, braises qui claquent
  const rumble = mul(filt(noise(L), 'lp', 110, 0.9, 0, true), wander(L, 0.3), 0.6), roar = mul(filt(noise(L), 'bp', 420, 0.7, 0, true), wander(L, 9), 0.4), ev = buf(L + 2);
  for (let k = 0; k < 70; k++) { const at = uni(0, L), f = uni(900, 2200), g = Math.pow(R(), 2); ping(ev, at, f, 0.2 + 0.8 * g, uni(0.0015, 0.004), { atk: 0.002 }); if (R() < 0.3) ping(ev, at + 0.012, f * 0.8, 0.3 * g, 0.003, { atk: 0.002 }); }
  const whoomp = buf(L + 2);
  for (let k = 0; k < 2; k++) { const at = uni(1, L - 1); put(whoomp, lp(noise(1.2, t => hold(t, 0.4, 1.2, 0.7)), 200), at, 1); put(whoomp, osc(1.2, t => xp(62, 44, t / 1.2), t => hold(t, 0.3, 1.2, 0.8) * 0.2), at, 1); }
  return mix([unit(rumble), 1], [unit(roar), 0.7], [norm(fold(ev, N(L))), 1.6], [norm(fold(whoomp, N(L))), 1.2]);
});
loop('amb_glace', 18, L => { // glace : vent lointain, craquements, la banquise qui chante
  const w1 = wander(L, 0.25), w2 = wander(L, 0.35), w3 = wander(L, 0.2), n = N(L), at = (w, t) => w[Math.min(n - 1, Math.floor(t * SR))];
  const wind = mul(filt(noise(L), 'bp', t => 380 + 380 * at(w1, t), 3, 0, true), w2, 0.3), high = mul(filt(noise(L), 'bp', t => 950 + 350 * at(w3, t), 6, 0, true), w1, 0.1), ev = buf(L + 4);
  for (let k = 0; k < 6; k++) { const t0 = uni(0, L), c = 2 + irnd(3); for (let i = 0; i < c; i++) { const f = uni(900, 1500); ping(ev, t0 + i * uni(0.04, 0.13), f, uni(0.4, 1), uni(0.02, 0.04)); } }
  for (let k = 0; k < 2; k++) put(ev, osc(0.3, t => xp(1300, 560, t / 0.25), t => ad(t, 0.006, 0.08)), uni(2, L - 2), 0.5);
  const far = fold(verb(ev, { rt: 2.2, wet: 1.5, damp: 2200, len: ev.length }), N(L));
  return mix([unit(wind), 1], [unit(high), 0.25], [norm(far), 1.6]);
});
loop('amb_jardin', 16, L => { // jardin souterrain : bêtes graves qui stridulent, spores qui tombent
  const bed = mul(filt(noise(L), 'lp', 300, 0.8, 0, true), wander(L, 0.4), 0.6), ev = buf(L + 3);
  const strid = (at, f, rate, d, g) => put(ev, osc(d, t => f * (1 + 0.015 * Math.sin(TAU * 3 * t)), t => hold(t, 0.03, d, 0.08) * Math.pow(0.5 + 0.5 * Math.sin(TAU * rate * t), 2), 'tri'), at, g);
  for (let t = uni(0.3, 1.2); t < L - 0.6; t += uni(2.2, 3.4)) { const f = 330 * uni(0.97, 1.03); strid(t, f, 22, 0.5, 1); if (R() < 0.7) { const a = t + uni(0.7, 1.1); strid(a, f * 1.5, 31, 0.18, 0.6); strid(a + 0.24, f * 1.5, 31, 0.18, 0.5); } }
  for (let k = 0; k < 2; k++) strid(uni(1, L - 1), 165, 12, 0.7, 0.8);
  for (let k = 0; k < 7; k++) { const at = uni(0, L); put(ev, lp(noise(0.12, t => ad(t, 0.01, 0.03)), 500), at, 0.6); for (let i = 0; i < 4; i++) ping(ev, at + 0.08 + 0.05 * i, 1100 - 90 * i, 0.12, 0.02); } // « pof » puis poussière
  const life = fold(verb(lp(ev, 2200), { rt: 1, wet: 0.6, damp: 1800, len: ev.length }), N(L));
  return mix([unit(bed), 1], [unit(ring(L, [[73.5, 1], [110.25, 0.3]])), 0.35], [norm(life), 1.8]);
});
loop('amb_bug', 14.4, L => { // zone buguée : le bourdonnement du secteur hésite, saute, bavarde en bips
  const ev = buf(L + 1); let t = 0;
  while (t < L) { const d = Math.min(L - t, choice([0.3, 0.6, 0.9, 1.2, 0.15])), f = choice([50, 50, 50, 50, 53, 47, 100, 37.5]), g = choice([1, 1, 1, 0.6, 0.25, 1]); put(ev, osc(d + 0.01, f, x => hold(x, 0.01, d + 0.01, 0.01), W.mains), t, g); t += d; }
  const chat = buf(L + 1);
  for (let k = 0; k < 6; k++) { let at = uni(0.5, L - 1.5); const n = 8 + irnd(7); for (let i = 0; i < n; i++) { const len = uni(0.025, 0.04); if (R() < 0.8) put(chat, KIT.glitch[irnd(KIT.glitch.length)], at, uni(0.5, 1)); at += len; } }
  for (let k = 0; k < 25; k++) ping(chat, uni(0, L), uni(700, 1800), uni(0.3, 0.8), 0.0025, { atk: 0.002 });
  return mix([unit(fold(lp(ev, 1800), N(L))), 1], [norm(fold(chat, N(L))), 0.9], [unit(filt(noise(L), 'bp', 300, 0.6, 0, true)), 0.15]);
});
loop('amb_vide', 18, L => { // le vide : un bourdon très grave qui bat, et quelque chose qui respire
  const drone = shape(ring(L, [[42, 1], [63, 0.5], [84, 0.5], [84 + 2 / 18, 0.5], [126, 0.25], [168 + 1 / 18, 0.15]]), t => 0.75 + 0.25 * cyc(L, 1)(t));
  const breath = shape(filt(noise(L), 'bp', t => 420 + 140 * cyc(L, 4)(t), 1.4, 0, true), t => { const p = (t % 4.5) / 4.5; return p < 0.36 ? Math.pow(Math.sin(Math.PI * p / 0.36), 2) * 0.7 : Math.pow(Math.sin(Math.PI * (p - 0.36) / 0.64), 2); });
  const ev = buf(L + 4); put(ev, osc(1.6, t => xp(185, 140, t / 1.6) * (1 + 0.01 * Math.sin(TAU * 4 * t)), t => hold(t, 0.5, 1.6, 0.9), 'tri'), 7.5, 1);
  const moan = fold(verb(lp(ev, 900), { rt: 2.5, wet: 1.5, damp: 1200, len: ev.length }), N(L));
  return mix([unit(drone), 1], [unit(breath), 0.5], [norm(moan), 0.9]);
});
loop('amb_siege', 16, L => { // siège social : climatisation, néon, un téléphone qui sonne derrière une cloison
  const clim = mul(filt(filt(noise(L), 'lp', 900, 0.7, 0, true), 'hp', 120, 0.7, 0, true), wander(L, 0.25), 0.85), fan = ring(L, [[120, 1], [240, 0.3], [360, 0.12]]);
  const neon = shape(ring(L, [[100, 1], [200, 0.6], [300, 0.45], [400, 0.25], [500, 0.2], [700, 0.08]]), t => 1 - 0.8 * Math.exp(-(((t - 5.1) / 0.03) ** 2)) - 0.6 * Math.exp(-(((t - 5.25) / 0.02) ** 2)) - 0.7 * Math.exp(-(((t - 12.4) / 0.04) ** 2)));
  const ev = buf(L + 3);
  for (const at of [3, 6.2]) put(ev, osc(0.9, 440, t => hold(t, 0.02, 0.9, 0.05) * (0.6 + 0.4 * Math.sin(TAU * 22 * t)), W.pad), at, 1);
  const phone = fold(verb(lp(lp(ev, 800), 800), { rt: 1.2, wet: 1.2, damp: 900, len: ev.length }), N(L));
  return mix([unit(clim), 1], [unit(fan), 0.12], [unit(neon), 0.22], [norm(phone), 0.6]);
});

// ===================== MUSIQUE EN COUCHES =====================
// Chaque thème a une grille d'accords. Toutes ses couches (base, perc, mel1, mel2, mel3, extra) suivent cette grille,
// ont exactement le même nombre d'échantillons et bouclent seules : le jeu les superpose et change de mélodie à chaque tour.
const LETTERS = 'CDEFGAB', LETTER_PC = [0, 2, 4, 5, 7, 9, 11];
const hz = m => 440 * Math.pow(2, (m - 69) / 12), mod = (a, n) => ((a % n) + n) % n, mod12 = x => mod(x, 12);
const noteName = s => { const m = /^([A-Ga-g])([#b]?)$/.exec(s); if (!m) throw new Error('note inconnue ' + s); const letter = LETTERS.indexOf(m[1].toUpperCase()); return { letter, pc: mod12(LETTER_PC[letter] + (m[2] === '#' ? 1 : m[2] === 'b' ? -1 : 0)) }; };
const midiOf = s => { const m = /^([a-g])([#b]?)(-?\d)$/.exec(s); if (!m) throw new Error('note inconnue ' + s); return 12 * (+m[3] + 1) + LETTER_PC[LETTERS.indexOf(m[1].toUpperCase())] + (m[2] === '#' ? 1 : m[2] === 'b' ? -1 : 0); };
const QUAL = { '': [0, 4, 7], m: [0, 3, 7], 7: [0, 4, 7, 10], maj7: [0, 4, 7, 11], m7: [0, 3, 7, 10], m7b5: [0, 3, 6, 10], '+': [0, 4, 8], sus: [0, 5, 7], '7sus': [0, 5, 7, 10], 6: [0, 4, 7, 9] };
const STEP_OF = { 0: 0, 3: 2, 4: 2, 5: 3, 6: 4, 7: 4, 8: 4, 9: 5, 10: 6, 11: 6 }; // intervalle -> nombre de lettres au-dessus de la fondamentale
const chordCache = {};
function parseChord(sym) {
  if (chordCache[sym]) return chordCache[sym];
  const m = /^([A-G][#b]?)(.*)$/.exec(sym); if (!m || !(m[2] in QUAL)) throw new Error('accord inconnu ' + sym);
  const root = noteName(m[1]), iv = QUAL[m[2]];
  return (chordCache[sym] = { sym, root: root.pc, third: iv[1], pcs: iv.map(i => mod12(root.pc + i)), tones: iv.map(i => ({ pc: mod12(root.pc + i), letter: (root.letter + STEP_OF[i]) % 7 })) });
}
// Gamme à utiliser sous un accord : celle du thème, où une note étrangère de l'accord remplace la note de même lettre
// (do dièse remplace do sous la7, la bémol remplace la sous fa mineur...).
function fitScale(scale, ch) {
  const byLetter = new Map(scale.map(n => [n.letter, n.pc])), has = new Set(scale.map(n => n.pc));
  for (const t of ch.tones) if (!has.has(t.pc)) byLetter.set(t.letter, t.pc);
  return [...new Set([...byLetter.values(), ...ch.pcs])].sort((a, b) => a - b);
}
const nearestIn = (m, pcs, dir = 0) => { for (let d = 0; d < 12; d++) { const up = pcs.includes(mod12(m + d)), dn = pcs.includes(mod12(m - d)); if (up && dn) return dir < 0 ? m - d : m + d; if (up) return m + d; if (dn) return m - d; } return m; };
const stepIn = (m, steps, pcs) => { let x = nearestIn(m, pcs); const s = Math.sign(steps); for (let k = 0; k < Math.abs(steps); k++) do x += s; while (!pcs.includes(mod12(x))); return x; };
const loudest = b => { const w = N(0.1), h = w >> 1; let best = 0; for (let s = 0; s + w <= b.length; s += h) { let e = 0; for (let i = s; i < s + w; i++) e += b[i] * b[i]; if (e > best) best = e; } return Math.sqrt(best / w); };

// cellules rythmiques d'une mesure [temps, durée], par caractère de mélodie
const STYLES = {
  long: [[[0, 2], [2, 2]], [[0, 3], [3, 1]], [[0, 1.5], [1.5, 0.5], [2, 2]], [[0, 4]], [[0, 1], [1, 1], [2, 2]], [[1, 1], [2, 2]]],
  bouncy: [[[0, 0.5], [0.5, 0.5], [1, 1], [2, 0.5], [2.5, 0.5], [3, 1]], [[0, 1], [1, 0.5], [1.5, 0.5], [2, 1]], [[0, 0.5], [0.5, 0.5], [1, 0.5], [1.5, 0.5], [2, 2]], [[0, 1], [1, 1], [2, 0.5], [2.5, 0.5], [3, 1]], [[0, 0.5], [0.5, 0.5], [1, 1], [2, 1]]],
  synco: [[[0, 1.5], [1.5, 1], [2.5, 1.5]], [[0.5, 0.5], [1, 1], [2.5, 1.5]], [[0, 0.5], [0.5, 1], [1.5, 0.5], [2, 1.5]], [[0, 1], [1.5, 0.5], [2, 1], [3.5, 0.5]], [[1, 0.5], [1.5, 1.5], [3, 1]]],
  run: [[[0, 0.5], [0.5, 0.5], [1, 0.5], [1.5, 0.5], [2, 0.5], [2.5, 0.5], [3, 1]], [[0, 0.5], [0.5, 0.5], [1, 1], [2, 0.5], [2.5, 0.5], [3, 0.5], [3.5, 0.5]], [[0, 1], [1, 0.5], [1.5, 0.5], [2, 0.5], [2.5, 0.5], [3, 1]], [[0, 1.5], [1.5, 0.5], [2, 0.5], [2.5, 0.5], [3, 1]]],
  gallop: [[[0, 0.5], [0.5, 0.25], [0.75, 0.25], [1, 1], [2, 0.5], [2.5, 0.25], [2.75, 0.25], [3, 1]], [[0, 1], [1, 0.5], [1.5, 0.25], [1.75, 0.25], [2, 2]], [[0, 0.5], [0.5, 0.5], [1, 0.5], [1.5, 0.25], [1.75, 0.25], [2, 1], [3, 1]]],
};
// Mélodie composée par règles : des motifs de deux mesures qui reviennent (A B A C...), transposés sur l'accord du moment ;
// les notes appuyées tombent sur l'accord, les autres passent par la gamme, les grands sauts repartent en sens inverse.
function genMelody(T, o) {
  const r = mulberry(o.seed), cells = STYLES[o.style], lo = o.lo ?? 62, hi = o.hi ?? 84, center = o.center ?? Math.round((lo + hi) / 2);
  const plan = (o.plan ?? (T.bars === 24 ? 'ABACDEDFABAG' : 'ABACDEAF')).replace(/\s/g, ''), motifs = {}, out = [];
  if (plan.length * 2 !== T.bars) throw new Error('plan de mélodie incohérent pour ' + T.name);
  const motif = letter => (motifs[letter] ||= (() => {
    const notes = [], form = ['arch', 'down', 'up', 'wave'][Math.floor(r() * 4)];
    for (let bar = 0; bar < 2; bar++) for (const [p, d] of cells[Math.floor(r() * cells.length)]) notes.push({ p: p + bar * 4, d });
    let last = 0;
    notes.forEach((n, i) => {
      if (!i) { n.delta = 0; return; }
      const up = form === 'arch' ? i < notes.length / 2 : form === 'up' ? true : form === 'down' ? false : (i >> 1) % 2 === 0;
      let d;
      if (Math.abs(last) >= 3) d = -Math.sign(last);
      else { const x = r(), mag = x < 0.48 ? 1 : x < 0.74 ? 2 : x < 0.84 ? 0 : x < 0.94 ? 3 : 4; d = mag * ((r() < 0.72) === up ? 1 : -1); }
      n.delta = d; last = d;
    });
    return { notes, start: Math.floor(r() * 3) };
  })());
  [...plan].forEach((letter, s) => {
    if (letter === '-') return;
    const mo = motif(letter), b0 = s * 8, phraseEnd = s % 2 === 1, cadence = s % 4 === 3 || s === plan.length - 1;
    let cur = null;
    mo.notes.forEach((n, i) => {
      const beat = b0 + n.p, ch = T.chordAt(beat), lastNote = i === mo.notes.length - 1;
      if (cur === null) { const cand = []; for (let m = center - 6; m <= center + 6; m++) if (ch.pcs.includes(mod12(m))) cand.push(m); cur = cand[(mo.start + letter.charCodeAt(0)) % cand.length]; }
      else cur = stepIn(cur, n.delta, T.scaleAt(beat));
      if (n.p % 2 === 0 || n.d >= 1 || lastNote) cur = nearestIn(cur, ch.pcs, n.delta);
      if (lastNote && cadence) cur = nearestIn(cur, [ch.pcs[0], ch.pcs[1]], -1);
      while (cur > hi) cur -= 12; while (cur < lo) cur += 12;
      const k = out.length;
      if (k >= 2 && out[k - 1].midi === cur && out[k - 2].midi === cur) { cur = stepIn(cur, cur > center ? -1 : 1, ch.pcs); }
      out.push({ beat, dur: lastNote && phraseEnd ? Math.max(n.d, Math.min(3, b0 + 7 - beat)) : n.d, midi: cur });
    });
  });
  out.sort((a, b) => a.beat - b.beat);
  for (let i = 0; i + 1 < out.length; i++) out[i].dur = Math.min(out[i].dur, out[i + 1].beat - out[i].beat);
  return out;
}

const LAYERS = ['base', 'perc', 'mel1', 'mel2', 'mel3', 'extra'], LAYER_DB = { base: -28, perc: -33, mel1: -28.5, mel2: -28.5, mel3: -28.5, extra: -32 }, LAYER_PEAK = { base: 0.23, perc: 0.21, mel1: 0.2, mel2: 0.2, mel3: 0.2, extra: 0.13 }, MIX_PEAK = 0.5;
const themes = [];
function theme(name, spec, build) {
  if (!want('musique', 'mus_' + name)) return;
  const { bpm, bars, swing = 0 } = spec, beat = 60 / bpm, beats = bars * 4, len = Math.round(beats * beat * SR), total = len + N(4);
  const chords = [], gridBars = spec.grid.split('|').map(s => s.trim()).filter(Boolean);
  if (gridBars.length !== bars) throw new Error(`${name} : grille de ${gridBars.length} mesures au lieu de ${bars}`);
  for (const bar of gridBars) { const c = bar.split(/\s+/).map(parseChord); if (![1, 2, 4].includes(c.length)) throw new Error(`${name} : mesure « ${bar} »`); for (let k = 0; k < 4; k++) chords.push(c[Math.floor(k * c.length / 4)]); }
  const baseScale = spec.scale.split(/\s+/).map(noteName), scaleCache = new Map();
  const T = {
    name, bpm, bars, beats, len, total, checks: {},
    layers: Object.fromEntries(LAYERS.map(id => [id, new Float32Array(total)])), sends: Object.fromEntries(LAYERS.map(id => [id, new Float32Array(total)])),
    t: b => { const i = Math.floor(b), f = b - i; return (i + (swing ? (f < 0.5 ? f * 2 * swing : swing + (f - 0.5) * 2 * (1 - swing)) : f)) * beat; }, // le swing retarde les croches
    chordAt: b => chords[mod(Math.floor(b + 1e-6), beats)],
    scaleAt: b => { const bi = mod(Math.floor(b + 1e-6), beats), bar = bi >> 2, ch = chords[bi], key = bar + ':' + ch.sym; if (!scaleCache.has(key)) scaleCache.set(key, fitScale(spec.scales?.[bar] ? spec.scales[bar].split(/\s+/).map(noteName) : baseScale, ch)); return scaleCache.get(key); },
    bus: id => { reseed(`mus:${name}:${id}`); return new Float32Array(total); },
  };
  T.note = (b, inst, at, midi, d, v = 1, o = {}) => inst(b, Math.max(0, T.t(at) + (o.human ?? 0.004) * rnd()), hz(midi), Math.max(0.04, (T.t(at + d) - T.t(at)) * (o.gate ?? 0.9)), v * (1 + 0.07 * rnd()));
  T.play = (b, inst, notes, o = {}) => { for (const n of notes) T.note(b, inst, n.beat, n.midi + (o.transpose ?? 0), n.dur, (o.vel ?? 1) * (n.beat % 4 === 0 ? 1.08 : n.beat % 1 === 0 ? 1 : 0.92), o); return notes; };
  T.mel = str => { // « note:durée » séparées par des espaces, mesures séparées par « | », « - » pour un silence
    const out = [], list = str.split('|').map(s => s.trim()).filter(Boolean);
    if (list.length !== bars) throw new Error(`${name} : mélodie de ${list.length} mesures au lieu de ${bars}`);
    list.forEach((bar, bi) => { let p = 0; for (const tok of bar.split(/\s+/)) { const [n, d] = tok.split(':'), dur = +d; if (!(dur > 0)) throw new Error(`${name} : « ${tok} »`); if (n !== '-') out.push({ beat: bi * 4 + p, dur, midi: midiOf(n) }); p += dur; } if (Math.abs(p - 4) > 1e-6) throw new Error(`${name} : la mesure ${bi + 1} dure ${p} temps`); });
    return out;
  };
  T.gen = o => genMelody(T, o);
  T.check = (id, notes) => { // les notes appuyées sont-elles sur l'accord ? une note un demi-ton au-dessus d'une note de l'accord frotte
    let strong = 0, on = 0, lo = 999, hi = 0; const clashes = [];
    for (const n of notes) {
      lo = Math.min(lo, n.midi); hi = Math.max(hi, n.midi);
      if (!(n.beat % 2 === 0 || n.dur >= 1)) continue;
      const ch = T.chordAt(n.beat), pc = mod12(n.midi); strong++;
      if (ch.pcs.includes(pc)) on++; else if (ch.pcs.some(c => mod12(pc - c) === 1)) clashes.push(`mesure ${Math.floor(n.beat / 4) + 1} temps ${(n.beat % 4) + 1} sur ${ch.sym}`);
    }
    T.checks[id] = { notes: notes.length, strong, on, lo, hi, clashes };
    return notes;
  };
  const rootAt = (ch, lo) => lo + mod12(ch.root - lo);
  T.bassLine = (b, inst, pat, o = {}) => { // rôles : R fondamentale, 5 quinte, 3 tierce, 8 octave, t triton, a approche chromatique, w approche par la gamme
    const lo = o.lo ?? 38;
    for (let bar = 0; bar < bars; bar++) {
      let prev = null;
      for (const [pos, d, role0, vel = 1] of (typeof pat === 'function' ? pat(bar) : pat)) {
        const at = bar * 4 + pos, ch = T.chordAt(at), root = rootAt(ch, lo), next = rootAt(T.chordAt((bar + 1) * 4), lo);
        const role = prev && prev !== ch && !'Raw'.includes(role0) ? 'R' : role0; prev = ch;
        const m = role === 'R' ? root : role === '8' ? root + 12 : role === '5' ? (root + 7 > lo + 14 ? root - 5 : root + 7) : role === '3' ? root + ch.third : role === 't' ? root + 6
          : role === 'a' ? next + (o.above?.(bar) ? 1 : -1) : stepIn(next, next > root ? -1 : 1, T.scaleAt(at));
        T.note(b, inst, at, m, d, (o.vel ?? 1) * vel, { gate: o.gate ?? 0.9, human: 0.002 });
      }
    }
  };
  T.comp = (b, inst, pat, o = {}) => { // accords plaqués (sans la fondamentale pour les accords de quatre sons : la basse la joue)
    const lo = o.lo ?? 55;
    for (let bar = 0; bar < bars; bar++) for (const [pos, d, vel = 1] of (typeof pat === 'function' ? pat(bar) : pat)) {
      const at = bar * 4 + pos, ch = T.chordAt(at), pcs = ch.pcs.length > 3 && !o.root ? ch.pcs.slice(1) : ch.pcs, ms = pcs.map(pc => lo + mod12(pc - lo)).sort((x, y) => x - y);
      ms.forEach((m, i) => T.note(b, inst, at + (o.strum ?? 0) * i, m, d, (o.vel ?? 1) * vel, { gate: o.gate ?? 0.9 }));
    }
  };
  T.arp = (b, inst, o) => { // arpège : "pattern" donne le rang de la note de l'accord à chaque pas (null = silence)
    const { step = 0.5, pattern, lo = 72, vel = 1, gate = 0.9, when = () => true } = o, perBar = Math.round(4 / step);
    for (let bar = 0; bar < bars; bar++) for (let k = 0; k < perBar; k++) {
      const idx = pattern[k % pattern.length]; if (idx === null || idx === undefined || !when(bar, k)) continue;
      const at = bar * 4 + k * step, ch = T.chordAt(at), tones = [];
      for (let m = lo; tones.length < 8; m++) if (ch.pcs.includes(mod12(m))) tones.push(m);
      let m = tones[idx]; while (m > (o.hi ?? 84)) m -= 12;
      T.note(b, inst, at, m, o.len ?? step, vel * (Number.isInteger(k * step) ? 1.1 : 0.9), { gate });
    }
  };
  T.hits = (b, fn, pat, o = {}) => { // percussions : une chaîne par mesure, X fort, x moyen, o doux, - très doux, . rien
    for (let bar = 0; bar < bars; bar++) {
      const p = typeof pat === 'function' ? pat(bar) : Array.isArray(pat) ? pat[bar % pat.length] : pat; if (!p) continue;
      for (let k = 0; k < p.length; k++) { const c = p[k]; if (c === '.') continue; fn(b, Math.max(0, T.t(bar * 4 + k * 4 / p.length) + (o.human ?? 0.003) * rnd()), (c === 'X' ? 1 : c === 'x' ? 0.7 : c === 'o' ? 0.42 : 0.25) * (o.vel ?? 1) * (1 + 0.08 * rnd()), bar, k); }
    }
  };
  T.add = (layer, b, o = {}) => { // range un instrument dans une couche, à un niveau relatif, avec sa part de réverbe
    const x = o.fx ? o.fx(b) : b, g = dbLin(o.db ?? 0) * 0.2 / (loudest(x) || 1), L = T.layers[layer], S = T.sends[layer], s = o.send ?? 0;
    for (let i = 0; i < total; i++) { const v = (x[i] || 0) * g; L[i] += v; if (s) S[i] += v * s; }
  };
  build(T);
  const res = {}, softened = {};
  for (const id of LAYERS) {
    let x = T.layers[id];
    if (peakOf(T.sends[id]) > 0) { const w = verb(lp(T.sends[id], 1500), { rt: spec.rt ?? 1.1, wet: 2, damp: 1900, len: total, dry: false }); for (let i = 0; i < total; i++) x[i] += w[i]; }
    x = lp(hp(x, 30), 6500);
    const e = N(0.05); for (let i = 0; i < e; i++) x[total - 1 - i] *= i / e;
    x = fold(x, len);
    if (!(peakOf(x) > 1e-5)) throw new Error(`couche vide : mus_${name}_${id}`);
    // une couche trop « pointue » (quelques coups très forts) est arrondie plutôt que de faire baisser tout le thème
    let y = x;
    for (const d of [0, 1.3, 1.8, 2.4, 3.2]) {
      y = d ? sat(x, d) : Float32Array.from(x);
      const g = dbLin(LAYER_DB[id] - activeRmsDb(y)); for (let i = 0; i < len; i++) y[i] *= g;
      if (peakOf(y) <= LAYER_PEAK[id]) break;
      softened[id] = d || 1.3;
    }
    res[id] = y;
  }
  // l'ensemble le plus chargé (base + percussions + une mélodie + contre-chant) ne doit jamais dépasser MIX_PEAK
  let worst = 0;
  for (const m of ['mel1', 'mel2', 'mel3']) for (let i = 0; i < len; i++) { const s = Math.abs(res.base[i] + res.perc[i] + res[m][i] + res.extra[i]); if (s > worst) worst = s; }
  const k = worst > MIX_PEAK ? MIX_PEAK / worst : 1;
  for (const id of LAYERS) { if (k < 1) for (let i = 0; i < len; i++) res[id][i] *= k; writeLoop(`mus_${name}_${id}`, res[id]); }
  themes.push({ name, bpm, bars, samples: len, seconds: len / SR, mixPeak: worst * k, trim: 20 * Math.log10(k), checks: T.checks, softened });
}

// traitement propre à chaque instrument
const FX = {
  bass: b => lp(b, 1100), tuba: b => lp(pk(b, 280, 1, 3), 900), bassoon: b => lp(pk(pk(b, 500, 2, 7), 1150, 3, 4), 2100), clar: b => lp(b, 2100), flute: b => lp(b, 2800),
  brass: b => lp(pk(b, 750, 1, 2), 2300), horn: b => lp(b, 1500), strings: b => lp(b, 2400), chip: b => lp(b, 1700), pizz: b => lp(pk(b, 700, 1, 3), 2800), sub: b => lp(b, 500),
  vibes: b => shape(b, t => 1 - 0.22 * (0.5 + 0.5 * Math.sin(TAU * 4.6 * t))), // le moteur du vibraphone
  echo: (time, fb = 0.4, reps = 2) => b => echo(b, time, fb, reps, 2200),
};
const drum = kit => (b, t, v) => hit(b, kit, t, v);

theme('titre', { bpm: 100, bars: 16, scale: 'C D E F G A B', grid: 'C | C | F | G7 | C | Am | Dm | G7 | C | C7 | F | Fm | C | A7 | Dm G7 | C G7' }, T => {
  // base : tuba « oum », marimba « pah », un piano électrique très discret pour lier
  let b = T.bus('tuba'); T.bassLine(b, I.tuba, bar => (bar % 4 === 3 ? [[0, 0.8, 'R'], [2, 0.5, '5'], [3, 0.45, '3'], [3.5, 0.45, 'a']] : [[0, 0.8, 'R'], [2, 0.8, '5']]), { gate: 0.8 }); T.add('base', b, { fx: FX.tuba, send: 0.04 });
  b = T.bus('pah'); T.comp(b, I.marimba, [[1, 0.5], [3, 0.5]], { lo: 57 }); T.add('base', b, { db: -6, send: 0.2 });
  b = T.bus('lien'); T.comp(b, I.epiano, [[0, 3.6]], { lo: 55, gate: 1 }); T.add('base', b, { db: -13, send: 0.25 });
  b = T.bus('bois'); T.hits(b, (x, t, v, bar, k) => wood(x, t, [830, 0, 620, 830, 830, 0, 830, 620][k] || 830, v), ['x.xxx.x.', 'x.xxx.xx']); T.add('perc', b, { db: -5, send: 0.15 });
  b = T.bus('caisse'); T.hits(b, drum(KIT.snare), '..x...x.'); T.add('perc', b, { db: -3, send: 0.2 });
  b = T.bus('pied'); T.hits(b, drum(KIT.kick), 'x...x...'); T.add('perc', b, { db: -1 });
  b = T.bus('cloche'); T.hits(b, drum(KIT.cowbell), bar => (bar % 8 === 7 ? '......xx' : bar % 4 === 3 ? '......x.' : null)); T.add('perc', b, { db: -9, send: 0.2 });
  b = T.bus('mel1'); T.play(b, I.clar, T.check('mel1', T.mel(`e5:.5 e5:.5 g5:.5 e5:.5 c5:1 -:1 | e5:.5 e5:.5 g5:.5 e5:.5 c5:1 g4:1 | a4:.5 c5:.5 f5:.5 a5:.5 g5:.5 f5:.5 e5:.5 d5:.5 | d5:1 b4:.5 d5:.5 g4:1 -:1 |
    e5:.5 e5:.5 g5:.5 e5:.5 c5:1 -:1 | e5:.5 e5:.5 a5:.5 e5:.5 c5:1 a4:1 | d5:.5 f5:.5 a5:.5 f5:.5 d5:.5 e5:.5 f5:.5 d5:.5 | g5:1 f5:.5 d5:.5 b4:1 -:1 |
    c6:1 g5:.5 e5:.5 g5:1 e5:.5 c5:.5 | c6:1 g5:.5 e5:.5 bb5:1.5 -:.5 | a5:1 f5:.5 c5:.5 f5:1 a5:1 | ab5:1 f5:.5 c5:.5 f5:1 ab5:.5 g5:.5 |
    g5:.5 e5:.5 c5:.5 e5:.5 g5:1 e5:1 | g5:.5 e5:.5 c#5:.5 e5:.5 a5:1 g5:1 | f5:.5 e5:.5 d5:.5 f5:.5 e5:.5 d5:.5 b4:.5 d5:.5 | c5:1 e5:.5 c5:.5 g4:1 -:1`)), { gate: 0.85 }); T.add('mel1', b, { fx: FX.clar, send: 0.12 });
  b = T.bus('mel2'); T.play(b, I.whistle, T.check('mel2', T.gen({ seed: 101, style: 'long', lo: 72, hi: 84 })), { gate: 1 }); T.add('mel2', b, { send: 0.12 });
  b = T.bus('mel3'); T.play(b, I.xylo, T.check('mel3', T.gen({ seed: 102, style: 'bouncy', lo: 65, hi: 84 }))); T.add('mel3', b, { send: 0.25 });
  b = T.bus('extra'); T.arp(b, I.bell, { pattern: [0, 2, 1, 2, 3, 2, 1, 2], lo: 72 }); T.add('extra', b, { send: 0.3 });
});

theme('hub', { bpm: 104, bars: 16, swing: 2 / 3, scale: 'A B C D E F G', grid: 'Am7 | Dm7 | G7 | Cmaj7 | Fmaj7 | Bm7b5 | E7 | Am7 | Am7 | Dm7 | G7 | Cmaj7 | Fmaj7 | Bm7b5 E7 | Am7 | Bm7b5 E7' }, T => {
  // salle de pause : contrebasse qui marche, vibraphone, balais
  let b = T.bus('contrebasse'); T.bassLine(b, I.bass, bar => [[0, 1, 'R'], [1, 1, bar % 2 ? '5' : '3'], [2, 1, bar % 2 ? '3' : '5'], [3, 1, 'a']], { gate: 0.95, above: bar => bar % 3 === 2 }); T.add('base', b, { fx: FX.bass, send: 0.08 });
  b = T.bus('vibra'); T.comp(b, I.vibes, bar => (bar % 2 ? [[1.5, 1], [3, 0.9]] : [[0, 1.4], [1.5, 1]]), { lo: 55 }); T.add('base', b, { fx: FX.vibes, db: -8, send: 0.3 });
  b = T.bus('ride'); T.hits(b, drum(KIT.ride), 'x.Xox.Xo'); T.add('perc', b, { db: -4, send: 0.15 });
  b = T.bus('charley'); T.hits(b, drum(KIT.hat), '..x...x.'); T.add('perc', b, { db: -7 });
  b = T.bus('balais'); T.hits(b, drum(KIT.brush), ['x...x...', 'x...x..o']); T.add('perc', b, { db: -5, send: 0.15 });
  b = T.bus('mel1'); T.play(b, I.vibes, T.check('mel1', T.mel(`e5:.5 d5:.5 c5:1.5 a4:1.5 | c5:1 d5:.5 f5:1 e5:1.5 | d5:1 b4:1.5 g4:1.5 | b4:.5 c5:1 e5:2.5 |
    a5:.5 g5:1 e5:1.5 c5:1 | d5:1 f5:1.5 d5:1.5 | b4:.5 d5:1 g#5:2.5 | a5:1 e5:1.5 c5:1.5 |
    c5:.5 e5:.5 a5:1.5 g5:.5 e5:1 | f5:1 d5:.5 a4:1 d5:1.5 | f5:.5 d5:.5 b4:1.5 d5:.5 f5:1 | e5:1.5 g5:.5 e5:2 |
    a5:.5 c6:1 a5:.5 f5:1 e5:1 | d5:.5 f5:.5 d5:1 e5:.5 g#5:.5 b5:1 | a5:1.5 e5:.5 c5:1 a4:1 | -:1 b4:.5 d5:.5 e5:1 -:1`)), { gate: 1 }); T.add('mel1', b, { fx: FX.vibes, send: 0.3 });
  b = T.bus('mel2'); T.play(b, I.flute, T.check('mel2', T.gen({ seed: 201, style: 'long', lo: 67, hi: 84 })), { gate: 1 }); T.add('mel2', b, { fx: FX.flute, send: 0.12 });
  b = T.bus('mel3'); T.play(b, I.epiano, T.check('mel3', T.gen({ seed: 202, style: 'synco', lo: 64, hi: 84 })), { gate: 1 }); T.add('mel3', b, { send: 0.25 });
  b = T.bus('extra'); T.arp(b, I.bell, { pattern: [0, 1, 2, 3, null, 2, 1, null], lo: 72, when: bar => bar % 2 === 1 }); T.arp(b, I.bell, { step: 1, pattern: [2, null, 3, null], lo: 72, when: bar => bar % 2 === 0 }); T.add('extra', b, { send: 0.35 });
});

theme('mine1', { bpm: 84, bars: 16, rt: 1.6, scale: 'A B C D E F G', grid: 'Am | Am | Fmaj7 | Fmaj7 | C | C | G | Em | Am | Am | Fmaj7 | Fmaj7 | Dm | Dm | Em | Em' }, T => {
  // carrière : calme, souterrain, kalimba et contrebasse
  let b = T.bus('contrebasse'); T.bassLine(b, I.bass, bar => (bar % 2 ? [[0, 1.5, 'R'], [1.5, 1, '8', 0.6], [3, 1, 'w', 0.8]] : [[0, 3, 'R'], [3, 1, '5', 0.7]]), { gate: 0.95 }); T.add('base', b, { fx: FX.bass, send: 0.1 });
  b = T.bus('nappe'); T.comp(b, I.pad, [[0, 4]], { lo: 55, gate: 1 }); T.add('base', b, { db: -11, send: 0.15 });
  b = T.bus('kalimba'); T.arp(b, I.kalimba, { step: 1, pattern: [0, 2, 1, 2], lo: 57, gate: 1 }); T.add('base', b, { db: -9, send: 0.3 });
  b = T.bus('graines'); T.hits(b, drum(KIT.shaker), ['.o.x.o.x', '.o.x.oox']); T.add('perc', b, { db: -6, send: 0.1 });
  b = T.bus('coeur'); T.hits(b, (x, t, v) => tom(x, t, 82, v), 'x....o..'); T.add('perc', b, { db: -2, send: 0.15 });
  b = T.bus('clic'); T.hits(b, drum(KIT.rim), bar => (bar % 2 ? '......x.' : null)); T.add('perc', b, { db: -8, send: 0.3 });
  b = T.bus('gouttes'); for (let bar = 0; bar < T.bars; bar++) for (let k = 0; k < 2; k++) if (R() < 0.55) { const at = bar * 4 + irnd(16) / 4, tones = T.chordAt(at).pcs; bubble(b, T.t(at), hz(72 + tones[irnd(tones.length)]), uni(0.4, 1)); } T.add('perc', b, { db: -9, send: 0.6 });
  b = T.bus('mel1'); T.play(b, I.kalimba, T.check('mel1', T.mel(`e5:1 a5:1 g5:.5 e5:1.5 | d5:.5 e5:.5 c5:1 a4:2 | c5:1 f5:1 e5:.5 c5:1.5 | a4:.5 c5:.5 d5:1 c5:2 |
    e5:1 g5:1 e5:.5 c5:1.5 | d5:.5 e5:.5 g5:1 e5:2 | d5:1 g5:1 b4:.5 d5:1.5 | e5:.5 g5:.5 e5:1 b4:2 |
    a5:1.5 g5:.5 e5:1 c5:1 | e5:.5 d5:.5 c5:1 a4:2 | a5:1.5 g5:.5 f5:1 c5:1 | e5:.5 f5:.5 e5:1 c5:2 |
    d5:1 f5:1 a5:.5 f5:1.5 | e5:.5 f5:.5 d5:1 a4:2 | e5:1 g5:1 b5:.5 g5:1.5 | e5:.5 d5:.5 b4:1 e5:2`)), { gate: 1 }); T.add('mel1', b, { send: 0.35 });
  b = T.bus('mel2'); T.play(b, I.bell, T.check('mel2', T.gen({ seed: 301, style: 'long', lo: 67, hi: 84, plan: 'ABACD-AF' })), { gate: 1 }); T.add('mel2', b, { send: 0.45 });
  b = T.bus('mel3'); T.play(b, I.kalimba, T.check('mel3', T.gen({ seed: 302, style: 'synco', lo: 64, hi: 84 })), { gate: 1 }); T.add('mel3', b, { fx: FX.echo(60 / 84 * 0.75, 0.38, 2), send: 0.3 });
  b = T.bus('extra'); T.arp(b, I.kalimba, { pattern: [0, 2, 4, 2, 1, 3, 2, 3], lo: 72, vel: 0.9, gate: 1 }); T.add('extra', b, { fx: FX.echo(60 / 84 * 0.75, 0.3, 2), send: 0.35 });
});

theme('mine2', { bpm: 92, bars: 16, scale: 'G A Bb C D Eb F', grid: 'Gm | Gm | Cm | Gm | Eb | D7 | Gm | D7 | Gm | Gm | Cm | Gm | Ab | D7 | Gm | D7' }, T => {
  // égouts : louche et poisseux, tuba et basson sur la pointe des pieds
  let b = T.bus('tuba'); T.bassLine(b, I.tuba, bar => (bar % 2 ? [[0, 0.6, 'R'], [2, 0.6, '5'], [3.5, 0.4, 'a', 0.8]] : [[0, 0.6, 'R'], [1.5, 0.4, 'R', 0.7], [2, 0.6, '5']]), { gate: 0.75 }); T.add('base', b, { fx: FX.tuba, send: 0.04 });
  b = T.bus('pizz'); T.comp(b, I.pizz, bar => (bar % 2 ? [[1, 0.3], [2.5, 0.3, 0.7], [3, 0.3]] : [[1, 0.3], [3, 0.3]]), { lo: 55 }); T.add('base', b, { fx: FX.pizz, db: -7, send: 0.25 });
  b = T.bus('clic'); T.hits(b, drum(KIT.rim), '..x...x.'); T.add('perc', b, { db: -3, send: 0.25 });
  b = T.bus('graines'); T.hits(b, drum(KIT.shaker), ['o.o.o.oo', 'o.o.oo.o']); T.add('perc', b, { db: -8 });
  b = T.bus('tom'); T.hits(b, (x, t, v, bar, k) => tom(x, t, k % 2 ? 98 : 73, v), bar => (bar % 4 === 3 ? 'x.....xx' : 'x.......')); T.add('perc', b, { db: -3, send: 0.1 });
  b = T.bus('bulles'); for (let bar = 0; bar < T.bars; bar++) for (let k = 0; k < 3; k++) if (R() < 0.5) { const at = bar * 4 + (irnd(8) + 0.5) / 2, tones = T.chordAt(at).pcs; bubble(b, T.t(at), hz(60 + tones[irnd(tones.length)]), uni(0.4, 1)); } T.add('perc', b, { db: -7, send: 0.5 });
  b = T.bus('mel1'); T.play(b, I.bassoon, T.check('mel1', T.mel(`g4:.5 -:.5 bb4:.5 -:.5 d5:.5 c5:.5 bb4:.5 a4:.5 | g4:.5 -:.5 d4:.5 -:.5 g4:1 -:1 | c5:.5 -:.5 eb5:.5 -:.5 g5:.5 f5:.5 eb5:.5 d5:.5 | d5:.5 -:.5 bb4:.5 -:.5 g4:1 -:1 |
    eb5:1 d5:.5 eb5:.5 g5:1 eb5:1 | d5:1 c5:.5 d5:.5 f#5:1 d5:1 | g5:.5 f5:.5 eb5:.5 d5:.5 c5:.5 bb4:.5 a4:.5 g4:.5 | f#4:.5 -:.5 a4:.5 -:.5 d5:1 -:1 |
    g4:.5 -:.5 bb4:.5 -:.5 d5:.5 c5:.5 bb4:.5 a4:.5 | g4:.5 -:.5 d5:.5 -:.5 g5:1 -:1 | c5:.5 -:.5 eb5:.5 -:.5 g5:.5 f5:.5 eb5:.5 d5:.5 | d5:.5 -:.5 bb4:.5 -:.5 d5:1 -:1 |
    eb5:.5 c5:.5 ab4:.5 c5:.5 eb5:1 ab5:1 | f#5:.5 d5:.5 a4:.5 d5:.5 c5:1 a4:1 | bb4:.5 a4:.5 g4:.5 bb4:.5 d5:1 g4:1 | -:1 d5:.5 c5:.5 a4:.5 f#4:.5 d4:1`)), { gate: 0.8 }); T.add('mel1', b, { fx: FX.bassoon, send: 0.12 });
  b = T.bus('mel2'); T.play(b, I.clar, T.check('mel2', T.gen({ seed: 401, style: 'synco', lo: 60, hi: 79 })), { gate: 0.9 }); T.add('mel2', b, { fx: FX.clar, send: 0.12 });
  b = T.bus('mel3'); T.play(b, I.xylo, T.check('mel3', T.gen({ seed: 402, style: 'bouncy', lo: 67, hi: 84 })), { gate: 0.8 }); T.add('mel3', b, { send: 0.3 });
  b = T.bus('extra'); T.arp(b, I.pizz, { pattern: [null, 0, null, 2, null, 1, 3, 2], lo: 67 }); T.add('extra', b, { fx: FX.pizz, send: 0.3 });
});

theme('mine3', { bpm: 96, bars: 16, rt: 1.4, scale: 'F G A Bb C D E', grid: 'F | Bb | F | C7 | Dm | Bb | Gm | C7 | Dm | Dm | Bb | Bb | Gm | A7 | Dm | C7' }, T => {
  // fournaise puis glace : huit mesures chaudes au marimba, huit mesures froides aux cloches
  const warm = bar => bar < 8, cold = bar => bar >= 8;
  let b = T.bus('basse'); T.bassLine(b, I.bass, bar => (warm(bar) ? [[0, 1.5, 'R'], [1.5, 0.5, '5', 0.7], [2, 1, 'R'], [3, 1, '5', 0.8]] : [[0, 3.7, 'R']]), { gate: 0.95 }); T.add('base', b, { fx: FX.bass, send: 0.1 });
  b = T.bus('marimba'); T.arp(b, I.marimba, { pattern: [0, 2, 1, 2, 0, 2, 1, 3], lo: 53, when: warm }); T.add('base', b, { db: -5, send: 0.2 });
  b = T.bus('givre'); T.comp(b, I.bell, bar => (cold(bar) ? [[0, 4], [2, 2, 0.5]] : []), { lo: 60, strum: 0.12, gate: 1 }); T.comp(b, I.pad, bar => (cold(bar) ? [[0, 4]] : []), { lo: 55, gate: 1, vel: 0.5 }); T.add('base', b, { db: -5, send: 0.3 });
  b = T.bus('graines'); T.hits(b, drum(KIT.shaker), bar => (warm(bar) ? 'xoxoxoxo' : null)); T.add('perc', b, { db: -7 });
  b = T.bus('pied'); T.hits(b, drum(KIT.kick), bar => (warm(bar) ? 'x..x..x.' : bar % 2 ? null : 'x.......')); T.add('perc', b, { db: -2 });
  b = T.bus('bois'); T.hits(b, (x, t, v, bar, k) => wood(x, t, k === 2 ? 700 : 880, v), bar => (warm(bar) ? (bar % 2 ? '..x...x.' : '....x...') : null)); T.add('perc', b, { db: -6, send: 0.2 });
  b = T.bus('glace'); T.hits(b, drum(KIT.icetick), bar => (cold(bar) ? (bar % 2 ? '...o....o.......' : 'x.....o.....o...') : null)); T.add('perc', b, { db: -6, send: 0.6 });
  const tune = T.check('mel1', T.mel(`a4:.5 c5:.5 f5:1 a5:.5 g5:.5 f5:1 | d5:.5 f5:.5 bb5:1 a5:.5 g5:.5 f5:1 | a5:.5 f5:.5 c5:.5 f5:.5 a5:1 c6:1 | bb5:.5 g5:.5 e5:.5 g5:.5 c5:1 -:1 |
    f5:.5 e5:.5 d5:1 a4:.5 d5:.5 f5:1 | f5:.5 e5:.5 d5:1 bb4:.5 d5:.5 f5:1 | g5:.5 a5:.5 bb5:1 a5:.5 g5:.5 d5:1 | e5:.5 g5:.5 bb5:.5 g5:.5 c5:2 |
    a5:2 f5:1 d5:1 | e5:1.5 f5:.5 a5:2 | bb5:2 f5:1 d5:1 | c5:1.5 d5:.5 f5:2 | g5:2 d5:1 bb4:1 | a4:1 c#5:1 e5:1 g5:1 | a5:1.5 f5:.5 d5:2 | e5:1 g5:1 bb5:1 c6:1`));
  b = T.bus('mel1'); T.play(b, I.marimba, tune.filter(n => n.beat < 32), { gate: 1 }); T.play(b, I.bell, tune.filter(n => n.beat >= 32), { gate: 1, vel: 0.8 }); T.add('mel1', b, { send: 0.35 });
  b = T.bus('mel2'); T.play(b, I.flute, T.check('mel2', T.gen({ seed: 501, style: 'long', lo: 67, hi: 84 })), { gate: 1 }); T.add('mel2', b, { fx: FX.flute, send: 0.12 });
  b = T.bus('mel3'); T.play(b, I.vibes, T.check('mel3', T.gen({ seed: 502, style: 'synco', lo: 65, hi: 84 })), { gate: 1 }); T.add('mel3', b, { fx: FX.vibes, send: 0.3 });
  b = T.bus('extra'); T.arp(b, I.bell, { pattern: [0, 2, 4, 2, 1, 3, 2, 3], lo: 72, when: warm }); T.arp(b, I.bell, { step: 1, pattern: [0, 2, 1, 3], lo: 72, when: cold, gate: 1 }); T.add('extra', b, { send: 0.4 });
});

const WT1 = 'C# D# F G A B';
theme('mine4', { bpm: 88, bars: 16, scale: 'C D E F# G# A#', scales: { 8: WT1, 9: WT1, 10: WT1, 11: WT1 }, grid: 'C+ | C+ | D+ | D+ | E+ | E+ | F#+ | G#+ | A+ | A+ | G+ | F+ | E+ | D+ | C+ | A#+' }, T => {
  // zone buguée : gamme par tons, sons numériques, la grille glisse d'un demi-ton au milieu puis revient
  let b = T.bus('sub'); T.bassLine(b, I.sub, [[0, 1.4, 'R'], [1.5, 0.5, '8', 0.6], [2.5, 0.9, 't', 0.8], [3.5, 0.4, 'R', 0.6]], { gate: 0.85 }); T.add('base', b, { fx: FX.sub, send: 0.05 });
  b = T.bus('sequence'); T.comp(b, I.chip, bar => (bar % 2 ? [[0, 0.25], [0.75, 0.25, 0.6], [1.5, 0.25], [2.5, 0.25, 0.7], [3, 0.25], [3.75, 0.25, 0.5]] : [[0, 0.25], [0.75, 0.25, 0.6], [1.5, 0.25], [2, 0.25, 0.7], [2.75, 0.25], [3.5, 0.25, 0.6]]), { lo: 58 }); T.add('base', b, { fx: FX.chip, db: -8, send: 0.3 });
  b = T.bus('nappe'); T.comp(b, I.pad, [[0, 4]], { lo: 55, gate: 1 }); T.add('base', b, { db: -13, send: 0.15 });
  b = T.bus('tics'); T.hits(b, drum(KIT.glitch), ['x..x..o.x..x.o..', 'x..x..o.x.o.x.xo']); T.add('perc', b, { db: -6, send: 0.1 });
  b = T.bus('pied'); T.hits(b, drum(KIT.kick), 'x.....x...x.....'); T.add('perc', b, { db: -1 });
  b = T.bus('zap'); T.hits(b, (x, t, v) => tom(x, t, 140, v), '............x...'); T.add('perc', b, { db: -5, send: 0.2 });
  b = T.bus('mel1'); T.play(b, I.chip, T.check('mel1', T.mel(`e5:.5 g#5:.5 c6:1 a#5:.5 g#5:.5 e5:1 | f#5:.5 e5:.5 c5:1 -:2 | f#5:.5 a#5:.5 d5:1 e5:.5 f#5:.5 a#5:1 | g#5:.5 f#5:.5 d5:1 -:2 |
    g#5:.5 c6:.5 e5:1 f#5:.5 g#5:.5 c6:1 | a#5:.5 g#5:.5 e5:1 -:2 | f#5:1 a#5:1 d5:1 f#5:1 | g#5:1 c6:1 e5:2 |
    c#5:.5 f5:.5 a5:1 g5:.5 f5:.5 c#5:1 | d#5:.5 c#5:.5 a4:1 -:2 | b4:.5 d#5:.5 g5:1 f5:.5 d#5:.5 b4:1 | a4:.5 c#5:.5 f5:1 g5:.5 a5:.5 b5:1 |
    c6:1 g#5:1 e5:1 g#5:1 | a#5:1 f#5:1 d5:1 f#5:1 | g#5:.5 e5:.5 c5:1 d5:.5 e5:.5 g#5:1 | f#5:.5 d5:.5 a#4:1 -:2`)), { gate: 0.85 }); T.add('mel1', b, { fx: FX.chip, send: 0.3 });
  b = T.bus('mel2'); T.play(b, I.fmbell, T.check('mel2', T.gen({ seed: 601, style: 'long', lo: 66, hi: 84 })), { gate: 1 }); T.add('mel2', b, { send: 0.45 });
  b = T.bus('mel3'); T.play(b, I.chip, T.check('mel3', T.gen({ seed: 602, style: 'run', lo: 67, hi: 84, plan: 'AB-CDEAF' })), { gate: 0.6 }); T.add('mel3', b, { fx: x => FX.echo(60 / 88 * 0.75, 0.35, 2)(FX.chip(x)), send: 0.25 });
  b = T.bus('extra'); T.arp(b, I.fmbell, { step: 0.25, pattern: [0, 1, 2, 3, 4, 3, 2, 1], lo: 72, vel: 0.8, when: (bar, k) => (bar % 2 === 0 ? k < 8 : k >= 8) }); T.add('extra', b, { fx: FX.echo(60 / 88 * 0.75, 0.3, 2), send: 0.3 });
});

theme('rush', { bpm: 150, bars: 24, rt: 0.8, scale: 'D E F G A Bb C', grid: 'Dm | Dm | F | G | Dm | Dm | Bb | A7 | Gm | Gm | Dm | Dm | Bb | C | Dm | A7 | Dm | Dm | F | G | Bb | C | Dm | A7' }, T => {
  // fin de poste : la basse court, le reste reste léger pour ne pas stresser l'oreille
  let b = T.bus('basse'); T.bassLine(b, I.bass, bar => [[0, 0.5, 'R'], [0.5, 0.5, 'R', 0.7], [1, 0.5, '8', 0.85], [1.5, 0.5, 'R', 0.7], [2, 0.5, '5'], [2.5, 0.5, 'R', 0.7], [3, 0.5, '8', 0.85], [3.5, 0.5, bar % 2 ? 'a' : '5', 0.8]], { gate: 0.8 }); T.add('base', b, { fx: FX.bass, send: 0.06 });
  b = T.bus('marimba'); T.comp(b, I.marimba, bar => (bar % 4 === 3 ? [[1, 0.4], [2, 0.4], [3, 0.4]] : [[1.5, 0.4], [3.5, 0.4, 0.8]]), { lo: 57 }); T.add('base', b, { db: -7, send: 0.2 });
  b = T.bus('pied'); T.hits(b, drum(KIT.kick), 'x...x...'); T.add('perc', b, { db: -2 });
  b = T.bus('clic'); T.hits(b, drum(KIT.rim), '..x...x.'); T.add('perc', b, { db: -4, send: 0.2 });
  b = T.bus('graines'); T.hits(b, drum(KIT.shaker), 'oxoxoxox'); T.add('perc', b, { db: -9 });
  b = T.bus('toms'); T.hits(b, (x, t, v, bar, k) => tom(x, t, [150, 150, 130, 130, 110, 110, 92, 92][k - 8] || 120, v), bar => (bar % 8 === 7 ? '........x.x.xxxx' : null)); T.add('perc', b, { db: -3, send: 0.15 });
  b = T.bus('mel1'); T.play(b, I.marimba, T.check('mel1', T.mel(`d5:1.5 f5:1.5 d5:1 | a5:2 g5:2 | f5:1.5 a5:1.5 f5:1 | b5:2 g5:1 d5:1 | d5:1.5 f5:1.5 d5:1 | a5:2 g5:1 f5:1 | bb5:1 a5:1 g5:1 f5:1 | e5:1.5 a5:1.5 c#5:1 |
    bb5:1 g5:.5 d5:.5 g5:1 bb5:1 | c6:.5 bb5:.5 a5:.5 g5:.5 bb5:2 | a5:1 f5:.5 d5:.5 f5:1 a5:1 | g5:.5 f5:.5 e5:.5 d5:.5 f5:2 | f5:1 d5:.5 bb4:.5 d5:1 f5:1 | g5:1 e5:.5 c5:.5 e5:1 g5:1 | d5:1.5 a5:1.5 f5:1 | g5:1 e5:1 c#5:1 e5:1 |
    d5:1.5 f5:1.5 d5:1 | a5:2 g5:2 | f5:1.5 a5:1.5 c6:1 | b5:2 g5:1 d5:1 | d5:.5 f5:.5 g5:.5 a5:.5 bb5:2 | e5:.5 f5:.5 g5:.5 a5:.5 c6:2 | a5:1 f5:1 d5:1 a4:1 | e5:1 a5:1 e5:1 c#5:1`)), { gate: 1 }); T.add('mel1', b, { send: 0.3 });
  b = T.bus('mel2'); T.play(b, I.flute, T.check('mel2', T.gen({ seed: 701, style: 'long', lo: 67, hi: 84 })), { gate: 1 }); T.add('mel2', b, { fx: FX.flute, send: 0.12 });
  b = T.bus('mel3'); T.play(b, I.pizz, T.check('mel3', T.gen({ seed: 702, style: 'run', lo: 64, hi: 84 })), { gate: 0.9 }); T.add('mel3', b, { fx: FX.pizz, send: 0.25 });
  b = T.bus('extra'); T.arp(b, I.bell, { pattern: [0, 2, 1, 2, 3, 2, 1, 2], lo: 72 }); T.add('extra', b, { send: 0.3 });
});

theme('boss', { bpm: 132, bars: 24, rt: 1.2, scale: 'C D Eb F G Ab Bb', grid: 'Cm | Cm | Ab | Bb | Cm | Cm | Ab | G7 | Fm | Fm | Cm | Cm | Db | Db | G7 | G7 | Cm | Cm | Ab | Bb | Eb | Fm | G7 | Cm G7' }, T => {
  // combat : cuivres trop sérieux pour l'être vraiment, timbales
  const timpNote = at => 41 + mod12(T.chordAt(at).root - 41);
  let b = T.bus('tuba'); T.bassLine(b, I.tuba, bar => [[0, 0.5, 'R'], [1, 0.4, 'R', 0.8], [1.5, 0.4, 'R', 0.8], [2, 0.5, '5'], [3, 0.5, 'R'], [3.5, 0.4, bar % 4 === 3 ? 'a' : '5', 0.8]], { gate: 0.8, lo: 36 }); T.add('base', b, { fx: FX.tuba, send: 0.04 });
  b = T.bus('cors'); T.comp(b, I.horn, [[0, 3.8]], { lo: 53, gate: 1 }); T.add('base', b, { fx: FX.horn, db: -7, send: 0.12 });
  b = T.bus('timbales'); T.hits(b, (x, t, v, bar, k) => I.timp(x, t, hz(timpNote(bar * 4 + k / 2) - (k === 6 ? 5 : 0)), 1, v), bar => (bar % 8 === 7 ? null : 'X.....xx'));
  T.hits(b, (x, t, v, bar, k) => I.timp(x, t, hz(timpNote(bar * 4)), 1, v * (0.35 + 0.65 * k / 15)), bar => (bar % 8 === 7 ? 'xxxxxxxxxxxxxxxx' : null)); T.add('perc', b, { send: 0.25 });
  b = T.bus('caisse'); T.hits(b, drum(KIT.snare), ['o...x.oox...x.oo', 'o...x.oox..ox.xx']); T.add('perc', b, { db: -7, send: 0.2 });
  b = T.bus('souffle'); for (const bar of [0, 8, 16]) put(b, KIT.swell[0], T.t(mod(bar * 4 - 2, T.beats)), 1); T.add('perc', b, { db: -9, send: 0.3 });
  b = T.bus('mel1'); T.play(b, I.brass, T.check('mel1', T.mel(`c5:1.5 g4:.5 c5:.5 d5:.5 eb5:1 | g5:2 eb5:1 c5:1 | c5:1.5 ab4:.5 c5:.5 d5:.5 eb5:1 | f5:2 d5:1 bb4:1 | c5:1.5 g4:.5 c5:.5 d5:.5 eb5:1 | g5:1.5 ab5:.5 g5:1 eb5:1 | f5:.5 eb5:.5 d5:.5 c5:.5 eb5:1 c5:1 | d5:1 b4:1 g4:1 -:1 |
    f5:1 ab5:1 c6:1.5 ab5:.5 | g5:.5 f5:.5 eb5:.5 f5:.5 ab5:2 | eb5:1 g5:1 c6:1.5 g5:.5 | f5:.5 eb5:.5 d5:.5 eb5:.5 g5:2 | f5:1 ab5:1 f5:1.5 db5:.5 | f5:.5 ab5:.5 f5:.5 db5:.5 f5:2 | g5:1 b4:.5 d5:.5 g5:1 f5:1 | d5:.5 d5:.5 d5:.5 d5:.5 g5:1 -:1 |
    c5:1.5 g4:.5 c5:.5 d5:.5 eb5:1 | g5:2 eb5:1 c5:1 | c5:1.5 ab4:.5 c5:.5 d5:.5 eb5:1 | f5:2 d5:1 f5:1 | g5:1.5 eb5:.5 g5:.5 ab5:.5 bb5:1 | c6:1.5 ab5:.5 f5:1 ab5:1 | g5:.5 f5:.5 d5:.5 b4:.5 d5:1 g5:1 | c5:2 g4:.5 g4:.5 b4:1`)), { gate: 0.9 }); T.add('mel1', b, { fx: FX.brass, send: 0.12 });
  b = T.bus('mel2'); T.play(b, I.xylo, T.check('mel2', T.gen({ seed: 801, style: 'bouncy', lo: 67, hi: 84 })), { gate: 0.8 }); T.add('mel2', b, { send: 0.3 });
  b = T.bus('mel3'); T.play(b, I.horn, T.check('mel3', T.gen({ seed: 802, style: 'long', lo: 60, hi: 77 })), { gate: 1 }); T.add('mel3', b, { fx: FX.horn, send: 0.12 });
  b = T.bus('extra'); T.arp(b, I.strings, { pattern: [0, 2, 1, 2, 0, 2, 1, 3], lo: 60, gate: 0.6 }); T.add('extra', b, { fx: FX.strings, send: 0.12 });
});

theme('wagon', { bpm: 140, bars: 24, rt: 0.8, scale: 'G A B C D E F#', grid: 'G | G | C | G | G | Em | A7 | D7 | C | C | G | G | D7 | D7 | G | G7 | C | C | G | E7 | Am | D7 | G | D7' }, T => {
  // wagonnet : western au galop, cordes pincées façon banjo, sabots en noix de coco
  let b = T.bus('basse'); T.bassLine(b, I.bass, bar => (bar % 4 === 3 ? [[0, 0.8, 'R'], [2, 0.5, '5'], [3, 0.45, 'w'], [3.5, 0.45, 'a']] : [[0, 0.8, 'R'], [2, 0.8, '5']]), { gate: 0.85 }); T.add('base', b, { fx: FX.bass, send: 0.06 });
  b = T.bus('gratte'); T.comp(b, I.pizz, [[1, 0.25], [1.5, 0.2, 0.55], [1.75, 0.2, 0.55], [3, 0.25], [3.5, 0.2, 0.55], [3.75, 0.2, 0.55]], { lo: 57, strum: 0.025 }); T.add('base', b, { fx: FX.pizz, db: -7, send: 0.2 });
  b = T.bus('sabots'); T.hits(b, (x, t, v, bar, k) => wood(x, t, k % 4 === 0 ? 600 : 820, v), 'x.xox.xox.xox.xo'); T.add('perc', b, { db: -3, send: 0.2 });
  b = T.bus('balais'); T.hits(b, drum(KIT.snare), '....o.......o...'); T.add('perc', b, { db: -5, send: 0.15 });
  b = T.bus('cloche'); T.hits(b, drum(KIT.cowbell), bar => (bar % 8 === 7 ? '........x...x.x.' : null)); T.add('perc', b, { db: -8, send: 0.2 });
  b = T.bus('mel1'); T.play(b, I.pizz, T.check('mel1', T.mel(`d5:.5 g5:.5 b5:.5 g5:.5 a5:.5 g5:.5 e5:.5 d5:.5 | g5:1 b5:1 g5:1 d5:1 | e5:.5 g5:.5 c6:.5 g5:.5 a5:.5 g5:.5 e5:.5 c5:.5 | d5:1 g5:1 b5:2 | d5:.5 g5:.5 b5:.5 g5:.5 a5:.5 g5:.5 e5:.5 d5:.5 | e5:1 g5:1 b5:1 g5:1 | a5:.5 g5:.5 e5:.5 c#5:.5 e5:.5 g5:.5 a5:1 | f#5:1 d5:1 a4:1 -:1 |
    c6:1.5 b5:.5 a5:1 g5:1 | e5:.5 g5:.5 c6:1 g5:2 | b5:1.5 a5:.5 g5:1 d5:1 | b4:.5 d5:.5 g5:1 d5:2 | a5:1.5 g5:.5 f#5:1 d5:1 | c5:.5 d5:.5 f#5:1 a5:2 | g5:.5 a5:.5 b5:.5 a5:.5 g5:1 d5:1 | f5:1 d5:1 b4:1 g4:1 |
    e5:.5 g5:.5 c6:.5 g5:.5 a5:.5 g5:.5 e5:.5 c5:.5 | e5:1 g5:1 c6:2 | d5:.5 g5:.5 b5:.5 g5:.5 a5:.5 g5:.5 e5:.5 d5:.5 | e5:1 g#5:1 b5:1 g#5:1 | c6:1 a5:.5 e5:.5 a5:1 c6:1 | a5:.5 f#5:.5 d5:.5 f#5:.5 a5:1 c6:1 | b5:.5 g5:.5 d5:.5 g5:.5 b5:1 g5:1 | a5:.5 f#5:.5 d5:1 -:2`)), { gate: 1 }); T.add('mel1', b, { fx: FX.pizz, send: 0.25 });
  b = T.bus('mel2'); T.play(b, I.whistle, T.check('mel2', T.gen({ seed: 901, style: 'long', lo: 72, hi: 84 })), { gate: 1 }); T.add('mel2', b, { send: 0.12 });
  b = T.bus('mel3'); T.play(b, I.epiano, T.check('mel3', T.gen({ seed: 902, style: 'gallop', lo: 64, hi: 84 })), { gate: 0.9 }); T.add('mel3', b, { send: 0.25 });
  b = T.bus('extra'); T.arp(b, I.pizz, { step: 0.25, pattern: [0, 1, 2, 0, 1, 2, 0, 1, 2, 1, 0, 2, 1, 2, 0, 1], lo: 67, vel: 0.8 }); T.add('extra', b, { fx: FX.pizz, send: 0.2 });
});

// ===================== ménage et rapport =====================
fs.rmSync(tmpDir, { recursive: true, force: true });
if (!PARTIAL) for (const file of fs.readdirSync(out)) {
  const source = file.replace(/\.import$/, '');
  if (/\.(wav|ogg)$/i.test(source) && !produced.has(source)) fs.unlinkSync(path.join(out, file)); // anciens sons et leurs fiches d'import
}
const rows = analyseFolder(out).filter(r => produced.has(r.file));
console.log(table(rows));
if (themes.length) {
  console.log('\nThèmes (toutes les couches d\'un thème ont la même longueur)');
  for (const t of themes) {
    console.log(`mus_${t.name.padEnd(8)} ${String(t.bpm).padStart(3)} bpm  ${t.bars} mesures  ${t.seconds.toFixed(3)} s  ${t.samples} échantillons  pic de l'ensemble ${t.mixPeak.toFixed(2)}${t.trim < -0.05 ? ' (baissé de ' + (-t.trim).toFixed(1) + ' dB)' : ''}${Object.keys(t.softened).length ? '  couches arrondies : ' + Object.entries(t.softened).map(([k, v]) => k + ' ' + v).join(', ') : ''}`);
    for (const [id, c] of Object.entries(t.checks)) console.log(`    ${id} : ${c.notes} notes, ${c.on}/${c.strong} notes appuyées sur l'accord, de ${c.lo} à ${c.hi} (MIDI)${c.clashes.length ? ', FROTTEMENTS : ' + c.clashes.join(' ; ') : ''}`);
  }
  const lay = layerReport(rows); console.log(lay.lines.join('\n'));
}
if (log.length) console.log('\nCorrections automatiques\n' + log.join('\n'));
const hard = rows.filter(r => r.error || r.notes.some(n => n.startsWith('!')));
const bytes = fs.readdirSync(out).filter(f => /\.(wav|ogg)$/i.test(f)).reduce((p, f) => p + fs.statSync(path.join(out, f)).size, 0);
console.log(`\n${produced.size} fichiers écrits${PARTIAL ? ' (fabrication partielle)' : ''}, dossier : ${(bytes / 1048576).toFixed(2)} Mo sur 25. Encodage : ${OGG ? 'OGG Vorbis pour les boucles et la musique' : 'WAV 22,05 kHz (ffmpeg absent)'}.`);
console.log(`Hors cible : ${hard.length}${hard.length ? ' -> ' + hard.map(r => r.name).join(', ') : ''}`);

