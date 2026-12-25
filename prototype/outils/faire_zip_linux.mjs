// ZIP qui garde le droit d'exécution Linux, que les outils Windows perdent.
// Usage : node faire_zip_linux.mjs sortie.zip dossier_dans_le_zip fichier...
import fs from 'fs';
import path from 'path';
import zlib from 'zlib';
const [out, folder, ...files] = process.argv.slice(2);
const parts = [], central = [];
let offset = 0;
for (const f of files) {
  const data = fs.readFileSync(f), body = zlib.deflateRawSync(data, { level: 9 });
  const name = Buffer.from(`${folder}/${path.basename(f)}`);
  const d = fs.statSync(f).mtime;
  const head = Buffer.alloc(26);
  head.writeUInt16LE(20, 0);
  head.writeUInt16LE(0x800, 2);
  head.writeUInt16LE(8, 4);
  head.writeUInt16LE((d.getHours() << 11) | (d.getMinutes() << 5) | (d.getSeconds() >> 1), 6);
  head.writeUInt16LE(((d.getFullYear() - 1980) << 9) | ((d.getMonth() + 1) << 5) | d.getDate(), 8);
  head.writeUInt32LE(zlib.crc32(data), 10);
  head.writeUInt32LE(body.length, 14);
  head.writeUInt32LE(data.length, 18);
  head.writeUInt16LE(name.length, 22);
  const tail = Buffer.alloc(14);
  const mode = f.endsWith('.x86_64') ? 0o100755 : 0o100644;
  tail.writeUInt32LE((mode << 16) >>> 0, 6);
  tail.writeUInt32LE(offset, 10);
  parts.push(Buffer.from('PK\x03\x04'), head, name, body);
  central.push(Buffer.from('PK\x01\x02'), Buffer.from([20, 3]), head, tail, name);
  offset += 30 + name.length + body.length;
}
const dir = Buffer.concat(central), end = Buffer.alloc(22);
end.write('PK\x05\x06', 0, 'latin1');
end.writeUInt16LE(files.length, 8);
end.writeUInt16LE(files.length, 10);
end.writeUInt32LE(dir.length, 12);
end.writeUInt32LE(offset, 16);
fs.writeFileSync(out, Buffer.concat([...parts, dir, end]));
