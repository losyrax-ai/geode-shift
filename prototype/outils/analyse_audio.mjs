// Mesure chaque son du jeu et signale ceux qui sortent des règles de confort.
// Usage : node analyse_audio.mjs <dossier> [--filtre=texte] [--json=fichier] [--strict]
// Les fonctions de mesure sont aussi utilisées par make_audio.mjs.
import fs from 'fs';
import path from 'path';
import { spawnSync } from 'child_process';
import { pathToFileURL } from 'url';

// ---------- lecture ----------
export function readWav(file) {
  const d = fs.readFileSync(file);
  if (d.toString('latin1', 0, 4) !== 'RIFF' || d.toString('latin1', 8, 12) !== 'WAVE') throw new Error('pas un WAV : ' + file);
  let p = 12, fmt = null, data = null;
  while (p + 8 <= d.length) {
    const id = d.toString('latin1', p, p + 4), size = d.readUInt32LE(p + 4);
    if (id === 'fmt ') fmt = { channels: d.readUInt16LE(p + 10), sr: d.readUInt32LE(p + 12), bits: d.readUInt16LE(p + 22) };
    else if (id === 'data') data = d.subarray(p + 8, Math.min(d.length, p + 8 + size));
    p += 8 + size + (size & 1);
  }
  if (!fmt || !data || fmt.bits !== 16) throw new Error('WAV 16 bits attendu : ' + file);
  const n = Math.floor(data.length / 2 / fmt.channels), x = new Float32Array(n);
  for (let i = 0; i < n; i++) { let s = 0; for (let c = 0; c < fmt.channels; c++) s += data.readInt16LE((i * fmt.channels + c) * 2); x[i] = s / fmt.channels / 32768; }
  return { sr: fmt.sr, x, channels: fmt.channels };
}

let ffmpegOk = null;
export function hasFfmpeg() {
  if (ffmpegOk === null) ffmpegOk = spawnSync('ffmpeg', ['-version'], { stdio: 'ignore' }).status === 0;
  return ffmpegOk;
}

// Décode n'importe quel fichier compressé avec ffmpeg, sans changer sa fréquence d'échantillonnage.
export function readCompressed(file) {
  if (!hasFfmpeg()) throw new Error('ffmpeg introuvable');
  const probe = spawnSync('ffprobe', ['-v', 'error', '-select_streams', 'a:0', '-show_entries', 'stream=sample_rate,channels', '-of', 'csv=p=0', file], { encoding: 'utf8' });
  const [sr, channels] = probe.stdout.trim().split(',').map(Number);
  const r = spawnSync('ffmpeg', ['-v', 'error', '-i', file, '-f', 's16le', '-acodec', 'pcm_s16le', '-ac', '1', '-'], { maxBuffer: 1 << 28 });
  if (r.status !== 0) throw new Error('décodage impossible : ' + file + ' ' + r.stderr);
  const n = r.stdout.length >> 1, x = new Float32Array(n);
  for (let i = 0; i < n; i++) x[i] = r.stdout.readInt16LE(i * 2) / 32768;
  return { sr, x, channels };
}

export const readAudio = file => (/\.wav$/i.test(file) ? readWav(file) : readCompressed(file));

// ---------- transformée de Fourier ----------
export function fft(re, im) {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) {
    let bit = n >> 1;
    for (; j & bit; bit >>= 1) j ^= bit;
    j ^= bit;
    if (i < j) { let t = re[i]; re[i] = re[j]; re[j] = t; t = im[i]; im[i] = im[j]; im[j] = t; }
  }
  for (let len = 2; len <= n; len <<= 1) {
    const ang = -2 * Math.PI / len, wr = Math.cos(ang), wi = Math.sin(ang);
    for (let i = 0; i < n; i += len) {
      let cr = 1, ci = 0;
      for (let k = 0; k < len / 2; k++) {
        const a = i + k, b = a + len / 2, xr = re[b] * cr - im[b] * ci, xi = re[b] * ci + im[b] * cr;
        re[b] = re[a] - xr; im[b] = im[a] - xi; re[a] += xr; im[a] += xi;
        const t = cr * wr - ci * wi; ci = cr * wi + ci * wr; cr = t;
      }
    }
  }
}

const hann = n => { const w = new Float64Array(n); for (let i = 0; i < n; i++) w[i] = 0.5 - 0.5 * Math.cos(2 * Math.PI * i / n); return w; };
const dB = v => (v > 1e-12 ? 20 * Math.log10(v) : -240);
const W4 = hann(4096), W1 = hann(1024);

// Spectre de puissance moyen (Welch), le son étant entouré de silence pour compter aussi ses bords.
export function spectrum(x, size = 4096) {
  const w = size === 4096 ? W4 : hann(size), hop = size >> 2, P = new Float64Array(size / 2 + 1);
  const re = new Float64Array(size), im = new Float64Array(size);
  for (let start = -size + hop; start < x.length; start += hop) {
    for (let i = 0; i < size; i++) { const k = start + i; re[i] = k >= 0 && k < x.length ? x[k] * w[i] : 0; im[i] = 0; }
    fft(re, im);
    for (let k = 0; k <= size / 2; k++) P[k] += re[k] * re[k] + im[k] * im[k];
  }
  return P;
}

// ---------- mesures ----------
export function measure(x, sr = 44100) {
  const n = x.length;
  let peak = 0, sq = 0, maxStep = 0;
  for (let i = 0; i < n; i++) { const a = Math.abs(x[i]); if (a > peak) peak = a; sq += x[i] * x[i]; if (i) { const s = Math.abs(x[i] - x[i - 1]); if (s > maxStep) maxStep = s; } }
  const rms = Math.sqrt(sq / Math.max(1, n));

  // spectre : centroïde (pondéré par la puissance), fréquence du pic, part d'énergie au-dessus de 2,5 kHz
  const P = spectrum(x), bin = sr / 4096;
  let tot = 0, cen = 0, hi = 0, harsh = 0, kmax = 1;
  for (let k = 1; k < P.length; k++) { const f = k * bin; tot += P[k]; cen += f * P[k]; if (f > 2500) hi += P[k]; if (f >= 1500 && f <= 4000) harsh += P[k]; if (P[k] > P[kmax]) kmax = k; }
  let fpeak = kmax * bin;
  if (kmax > 1 && kmax < P.length - 1) { // affinage parabolique sur l'échelle logarithmique
    const a = Math.log(P[kmax - 1] + 1e-30), b = Math.log(P[kmax] + 1e-30), c = Math.log(P[kmax + 1] + 1e-30), den = a - 2 * b + c;
    if (den !== 0) fpeak = (kmax + 0.5 * (a - c) / den) * bin;
  }

  // attaque : temps entre 1 % et 90 % du pic
  let t1 = -1, t90 = -1;
  for (let i = 0; i < n; i++) { const a = Math.abs(x[i]); if (t1 < 0 && a >= 0.01 * peak) t1 = i; if (a >= 0.9 * peak) { t90 = i; break; } }
  const attackMs = t1 >= 0 && t90 >= 0 ? (t90 - t1) / sr * 1000 : 0;

  // plus longue tenue d'une sinusoïde presque pure au-dessus de 1,2 kHz
  const size = 1024, hop = 256, re = new Float64Array(size), im = new Float64Array(size), frames = [];
  let loud = 0;
  for (let start = -size + hop; start < n; start += hop) {
    let e = 0;
    for (let i = 0; i < size; i++) { const k = start + i; re[i] = k >= 0 && k < n ? x[k] * W1[i] : 0; im[i] = 0; }
    fft(re, im);
    const p = new Float64Array(size / 2 + 1);
    for (let k = 1; k <= size / 2; k++) { p[k] = re[k] * re[k] + im[k] * im[k]; e += p[k]; }
    let km = 0; const k0 = Math.ceil(1200 / (sr / size));
    for (let k = k0; k < size / 2; k++) if (p[k] > p[km] || km === 0) km = k;
    let tone = 0; for (let k = Math.max(1, km - 2); k <= Math.min(size / 2, km + 2); k++) tone += p[k];
    frames.push({ e, pure: e > 0 && tone / e > 0.5 }); if (e > loud) loud = e;
  }
  let run = 0, best = 0;
  for (const f of frames) { if (f.pure && f.e > loud * 0.001) { run++; if (run > best) best = run; } else run = 0; } // jusqu'à 30 dB sous le passage le plus fort
  const toneMs = best > 1 ? (best - 1) * hop / sr * 1000 + size / sr * 500 : 0;

  // bords : pour les sons courts ils doivent être à zéro, pour les boucles ils doivent se rejoindre
  const w = Math.min(n >> 1, Math.round(0.05 * sr));
  let a = 0, b = 0; for (let i = 0; i < w; i++) { a += x[i] * x[i]; b += x[n - 1 - i] * x[n - 1 - i]; }
  const headDb = dB(Math.sqrt(a / Math.max(1, w))), tailDb = dB(Math.sqrt(b / Math.max(1, w)));
  const edgeDb = headDb < -70 && tailDb < -70 ? 0 : Math.abs(headDb - tailDb);
  // à la jointure, le pas entre le dernier et le premier échantillon, comparé au pas que prolongeait la courbe
  const jump = n > 2 ? Math.abs(x[0] - x[n - 1]) : 0;
  const bend = n > 3 ? Math.abs((x[0] - x[n - 1]) - ((x[n - 1] - x[n - 2]) + (x[1] - x[0])) / 2) : 0;

  return {
    samples: n, dur: n / sr, peak, rms, rmsDb: dB(rms), centroid: tot ? cen / tot : 0, fpeak, hi: tot ? hi / tot : 0, harsh: tot ? harsh / tot : 0,
    attackMs, toneMs, first: Math.abs(x[0] || 0), last: Math.abs(x[n - 1] || 0), maxStep, jump, bend, edgeDb,
  };
}

// Niveau des passages qui jouent vraiment (les silences ne comptent pas), utile pour les couches de musique.
export function activeRmsDb(x, sr = 44100) {
  const w = Math.round(0.05 * sr), levels = [];
  for (let s = 0; s + w <= x.length; s += w) { let e = 0; for (let i = 0; i < w; i++) e += x[s + i] * x[s + i]; levels.push(e / w); }
  if (!levels.length) return -240;
  const top = Math.max(...levels), keep = levels.filter(v => v > top * 0.001);
  return dB(Math.sqrt(keep.reduce((p, v) => p + v, 0) / keep.length));
}

// ---------- catégories et cibles ----------
const FREQUENT = /^(pick|step|nugget|break|vox_|ui|clonk|tick|hit|whoosh|beep|like)/;
const BIG = /^(boom|quake|roar|stomp)/;
const LOOP = /^(lift|rail|amb_|mus_|ambiance$|atelier$|course$)/;
export function category(name) {
  if (/^mus_/.test(name)) return 'musique';
  if (LOOP.test(name)) return 'boucle';
  if (FREQUENT.test(name)) return 'fréquent';
  if (BIG.test(name)) return 'gros';
  return 'ponctuel';
}

export const TARGETS = {
  'fréquent': { rms: [-27, -23], centroid: 1300, hi: 0.08, harsh: 0.2, tone: 120, attack: 2 },
  'ponctuel': { rms: [-22, -18], hi: 0.15, harsh: 0.35, fpeakSoft: 1500 },
  'gros': { rms: [-18, -15], centroid: 900, harsh: 0.2 },
  'boucle': { harsh: 0.25, rmsMax: -19 },
  'musique': { harsh: 0.3, rmsMax: -19 },
};
export const PEAK_MAX = 0.8;

// Renvoie les écarts durs ("!") et les simples préférences non tenues ("~").
export function judge(name, m) {
  const cat = category(name), t = TARGETS[cat], out = [];
  if (m.peak > PEAK_MAX + 0.004) out.push(`! pic ${m.peak.toFixed(2)} > ${PEAK_MAX}`);
  if (t.rms && (m.rmsDb < t.rms[0] - 0.05 || m.rmsDb > t.rms[1] + 0.05)) out.push(`! RMS ${m.rmsDb.toFixed(1)} hors ${t.rms[0]}..${t.rms[1]}`);
  if (t.centroid && m.centroid >= t.centroid) out.push(`! centroïde ${m.centroid.toFixed(0)} >= ${t.centroid}`);
  if (t.rmsMax !== undefined && m.rmsDb > t.rmsMax) out.push(`! RMS ${m.rmsDb.toFixed(1)} trop fort (max ${t.rmsMax})`);
  // pic agressif : le pic du spectre tombe entre 1,5 et 4 kHz, ou cette zone pèse trop lourd dans le son
  if (m.fpeak >= 1500 && m.fpeak <= 4000 && (!t.fpeakSoft || m.harsh >= 0.2)) out.push(`! pic spectral à ${m.fpeak.toFixed(0)} Hz, dans la zone 1,5-4 kHz`);
  if (t.harsh && m.harsh >= t.harsh) out.push(`! ${(m.harsh * 100).toFixed(0)} % de l'énergie entre 1,5 et 4 kHz (max ${t.harsh * 100})`);
  if (t.hi && m.hi >= t.hi) out.push(`! ${(m.hi * 100).toFixed(1)} % au-dessus de 2,5 kHz (max ${t.hi * 100})`);
  if (t.tone && m.toneMs > t.tone) out.push(`! sinusoïde pure > 1,2 kHz tenue ${m.toneMs.toFixed(0)} ms`);
  if (t.attack && m.attackMs < t.attack) out.push(`! attaque ${m.attackMs.toFixed(1)} ms < ${t.attack}`);
  if (t.fpeakSoft && m.fpeak >= t.fpeakSoft && !(m.fpeak <= 4000 && m.harsh >= 0.2)) out.push(`~ pic spectral ${m.fpeak.toFixed(0)} Hz`);
  if (cat === 'boucle' || cat === 'musique') {
    // un raccord propre ne fait pas de marche plus haute que celles qu'on trouve déjà dans le son
    if (m.bend > Math.max(0.004, m.maxStep)) out.push(`! raccord : cassure ${m.bend.toFixed(4)} (pas max ${m.maxStep.toFixed(4)})`);
    if (cat === 'boucle' && m.edgeDb > 6) out.push(`! raccord : ${m.edgeDb.toFixed(1)} dB d'écart entre la fin et le début`);
  } else if (m.first > 0.01 || m.last > 0.01) out.push(`! clic possible : bords à ${m.first.toFixed(3)} / ${m.last.toFixed(3)}`);
  return out;
}

export function analyseFolder(dir, filter = '') {
  const rows = [];
  for (const file of fs.readdirSync(dir).sort()) {
    if (!/\.(wav|ogg)$/i.test(file) || (filter && !file.includes(filter))) continue;
    const name = file.replace(/\.[^.]+$/, ''), full = path.join(dir, file);
    let audio;
    try { audio = readAudio(full); } catch (e) { rows.push({ file, name, error: String(e.message || e) }); continue; }
    const m = measure(audio.x, audio.sr);
    rows.push({ file, name, cat: category(name), bytes: fs.statSync(full).size, sr: audio.sr, channels: audio.channels, ...m, activeDb: activeRmsDb(audio.x, audio.sr), notes: judge(name, m) });
  }
  return rows;
}

const pad = (s, n) => String(s).padEnd(n), lpad = (s, n) => String(s).padStart(n);
export function table(rows) {
  const lines = [`${pad('fichier', 24)}${pad('catégorie', 10)}${lpad('durée', 7)}${lpad('pic', 6)}${lpad('RMS dB', 8)}${lpad('centr.', 8)}${lpad('pic Hz', 8)}${lpad('>2,5k', 7)}${lpad('1,5-4k', 7)}${lpad('att.ms', 8)}${lpad('ton ms', 8)}  remarques`];
  for (const r of rows) {
    if (r.error) { lines.push(`${pad(r.file, 24)}ILLISIBLE ${r.error}`); continue; }
    lines.push(`${pad(r.file, 24)}${pad(r.cat, 10)}${lpad(r.dur.toFixed(2), 7)}${lpad(r.peak.toFixed(2), 6)}${lpad(r.rmsDb.toFixed(1), 8)}${lpad(r.centroid.toFixed(0), 8)}${lpad(r.fpeak.toFixed(0), 8)}${lpad((r.hi * 100).toFixed(1) + '%', 7)}${lpad((r.harsh * 100).toFixed(0) + '%', 7)}${lpad(r.attackMs.toFixed(1), 8)}${lpad(r.toneMs.toFixed(0), 8)}  ${r.notes.join(' ; ')}`);
  }
  return lines.join('\n');
}

// Les couches d'un même thème doivent avoir exactement le même nombre d'échantillons.
export function layerReport(rows) {
  const themes = {}, lines = [], bad = [];
  for (const r of rows) { const m = /^mus_(.+)_([a-z0-9]+)$/.exec(r.name); if (m && !r.error) (themes[m[1]] ||= []).push(r); }
  for (const [theme, list] of Object.entries(themes)) {
    const counts = [...new Set(list.map(r => r.samples))], ok = counts.length === 1;
    lines.push(`${pad('mus_' + theme, 16)}${lpad(list.length, 2)} couches  ${ok ? counts[0] + ' échantillons, ' + (counts[0] / list[0].sr).toFixed(3) + ' s' : 'LONGUEURS DIFFÉRENTES ' + counts.join(', ')}`);
    if (!ok) bad.push(theme);
  }
  return { lines, bad };
}

function main() {
  const args = process.argv.slice(2), dir = args.find(a => !a.startsWith('--'));
  if (!dir) { console.error('Usage : node analyse_audio.mjs <dossier> [--filtre=texte] [--json=fichier] [--strict]'); process.exit(2); }
  const opt = k => (args.find(a => a.startsWith('--' + k + '=')) || '').split('=')[1] || '';
  const rows = analyseFolder(dir, opt('filtre'));
  console.log(table(rows));
  const layers = layerReport(rows);
  if (layers.lines.length) console.log('\nCouches de musique\n' + layers.lines.join('\n'));
  const loops = rows.filter(r => !r.error && (r.cat === 'boucle' || r.cat === 'musique'));
  if (loops.length) {
    console.log('\nRaccords de boucle (saut entre dernier et premier échantillon, cassure par rapport à la pente, écart de niveau fin/début sur 50 ms)');
    for (const r of loops) console.log(`${pad(r.file, 24)}saut ${r.jump.toFixed(4)}  cassure ${r.bend.toFixed(4)}  pas max du son ${r.maxStep.toFixed(4)}  écart ${r.edgeDb.toFixed(1)} dB`);
  }
  const hard = rows.filter(r => r.error || r.notes.some(n => n.startsWith('!'))), soft = rows.filter(r => !r.error && !r.notes.some(n => n.startsWith('!')) && r.notes.length);
  const bytes = rows.reduce((p, r) => p + (r.bytes || 0), 0);
  console.log(`\n${rows.length} fichiers, ${(bytes / 1048576).toFixed(2)} Mo (budget 25 Mo${bytes > 25 * 1048576 ? ' DÉPASSÉ' : ''})`);
  console.log(`Hors cible : ${hard.length}${hard.length ? ' -> ' + hard.map(r => r.name).join(', ') : ''}`);
  console.log(`Préférences non tenues : ${soft.length}${soft.length ? ' -> ' + soft.map(r => r.name).join(', ') : ''}`);
  if (layers.bad.length) console.log('Couches de longueurs différentes : ' + layers.bad.join(', '));
  if (opt('json')) fs.writeFileSync(opt('json'), JSON.stringify(rows.map(({ notes, ...r }) => ({ ...r, notes })), null, 1));
  if (args.includes('--strict') && (hard.length || layers.bad.length)) process.exit(1);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) main();
