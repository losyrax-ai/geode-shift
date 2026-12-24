// Greffe le jeu emballé (.pck) à la fin du moteur Godot : un seul fichier à partager.
// Usage : node faire_exe.mjs Godot.exe jeu.pck sortie.exe
import fs from 'fs';
const [engine, pack, out] = process.argv.slice(2);
const exe = fs.readFileSync(engine);
const pck = fs.readFileSync(pack);
if (pck.toString('ascii', 0, 4) !== 'GDPC') throw new Error('Ce fichier .pck est invalide.');
const pad = Buffer.alloc((8 - (exe.length % 8)) % 8);
const tail = Buffer.alloc((8 - ((pck.length + 12) % 8)) % 8);
const end = Buffer.alloc(12);
end.writeBigUInt64LE(BigInt(pck.length + tail.length), 0);
end.write('GDPC', 8, 'ascii');
fs.writeFileSync(out, Buffer.concat([exe, pad, pck, tail, end]));
