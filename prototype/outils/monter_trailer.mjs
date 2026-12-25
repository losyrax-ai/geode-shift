// Monte le trailer : plans tournés par tests/film.gd, coupés sur les mesures du jazz (1,5 s la mesure).
// Usage : node monter_trailer.mjs dossier_des_plans jazz.wav sortie.mp4
import { execFileSync } from 'child_process';

const [folder, jazz, out] = process.argv.slice(2);
const BAR = 1.5;
// [plan, début dans le plan (s), durée en mesures]
const SHOTS = [
  ['c1', 0.3, 2], ['c2', 0.3, 2],
  ['m0', 3.5, 2], ['m1', 1.0, 2], ['at', 2.75, 2], ['m2', 0.5, 2], ['bo', 0.6, 2], ['m3', 1.0, 2],
  ['s0', 3.6, 2], ['s4', 3.8, 2], ['pl', 1.7, 2], ['s6', 3.8, 2],
  ['bc', 0.2, 2], ['b0', 0.5, 2], ['w1', 0.5, 2], ['b2', 1.5, 1], ['m5', 2.5, 1], ['w4', 2.6, 1], ['b3', 2.2, 1], ['m7', 2.8, 1], ['bm', 0.3, 1],
  ['ti', 0.3, 3],
];
const args = ['-v', 'error', '-y'];
const parts = [];
let labels = '';
SHOTS.forEach(([name, start, bars], i) => {
  const length = bars * BAR;
  args.push('-i', `${folder}/${name}.avi`);
  parts.push(`[${i}:v]trim=start=${start}:duration=${length},setpts=PTS-STARTPTS,fps=30,scale=1280:720:flags=lanczos,format=yuv420p[v${i}]`);
  parts.push(`[${i}:a]atrim=start=${start}:duration=${length},asetpts=PTS-STARTPTS,aresample=48000,aformat=channel_layouts=stereo,afade=t=in:d=0.03,afade=t=out:st=${length - 0.05}:d=0.05,apad=whole_dur=${length}[a${i}]`);
  labels += `[v${i}][a${i}]`;
});
const total = SHOTS.reduce((sum, shot) => sum + shot[2] * BAR, 0);
args.push('-i', jazz);
parts.push(`${labels}concat=n=${SHOTS.length}:v=1:a=1[film][bruits]`);
parts.push(`[film]fade=t=in:d=0.4,fade=t=out:st=${total - 0.7}:d=0.7[v]`);
// Les bruits du jeu restent sous la musique : on doit les deviner, pas les subir.
parts.push(`[bruits]volume=0.28[b];[${SHOTS.length}:a]atrim=duration=${total},aresample=48000[j];[j][b]amix=inputs=2:normalize=0,alimiter=limit=0.9,afade=t=out:st=${total - 0.9}:d=0.9[a]`);
args.push('-filter_complex', parts.join(';'), '-map', '[v]', '-map', '[a]', '-t', String(total),
  '-c:v', 'libx264', '-preset', 'slow', '-crf', '20', '-maxrate', '2350k', '-bufsize', '4700k', '-pix_fmt', 'yuv420p', '-r', '30',
  '-c:a', 'aac', '-b:a', '160k', '-movflags', '+faststart', out);
execFileSync('ffmpeg', args, { stdio: 'inherit' });
console.log(`trailer : ${total} s, ${SHOTS.length} plans`);
