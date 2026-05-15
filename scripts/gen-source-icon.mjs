#!/usr/bin/env node
// Generates a 1024x1024 source icon for flutter_launcher_icons.
// Replace assets/icon/source.png with real artwork before public release.

import { mkdirSync, writeFileSync } from 'node:fs';
import { deflateSync } from 'node:zlib';

const SIZE = 1024;
const OUT = 'assets/icon/source.png';
const FG = [255, 255, 255, 255];
const BG = [99, 102, 241, 255]; // indigo

function crc32(buf) {
  let c;
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) { c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; }
  let crc = 0xffffffff;
  for (let i = 0; i < buf.length; i++) crc = t[(crc ^ buf[i]) & 0xff] ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0;
}

function chunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length, 0);
  const tb = Buffer.from(type, 'ascii');
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(Buffer.concat([tb, data])), 0);
  return Buffer.concat([len, tb, data, crc]);
}

function isInsideMail(x, y, size) {
  // crude envelope shape: rectangle 60% × 40% centered, with a "V" on top half
  const cx = size / 2, cy = size / 2;
  const rectW = size * 0.55, rectH = size * 0.36;
  const inRect = x >= cx - rectW / 2 && x <= cx + rectW / 2 && y >= cy - rectH / 2 && y <= cy + rectH / 2;
  if (!inRect) return false;
  const relX = (x - (cx - rectW / 2)) / rectW;
  const relY = (y - (cy - rectH / 2)) / rectH;
  if (relY < 0.5) {
    const distFromV = Math.abs(relY * 2 - Math.abs(relX - 0.5) * 2);
    if (distFromV > 0.05) return true;
    return false;
  }
  return true;
}

function makePng() {
  const sig = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(SIZE, 0); ihdr.writeUInt32BE(SIZE, 4);
  ihdr[8] = 8; ihdr[9] = 6; ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;

  const stride = 1 + SIZE * 4;
  const raw = Buffer.alloc(stride * SIZE);
  for (let y = 0; y < SIZE; y++) {
    const off = y * stride;
    raw[off] = 0;
    for (let x = 0; x < SIZE; x++) {
      const c = isInsideMail(x, y, SIZE) ? FG : BG;
      const p = off + 1 + x * 4;
      raw[p] = c[0]; raw[p + 1] = c[1]; raw[p + 2] = c[2]; raw[p + 3] = c[3];
    }
  }
  const idat = deflateSync(raw, { level: 9 });
  return Buffer.concat([sig, chunk('IHDR', ihdr), chunk('IDAT', idat), chunk('IEND', Buffer.alloc(0))]);
}

mkdirSync('assets/icon', { recursive: true });
writeFileSync(OUT, makePng());
console.log(`wrote ${OUT}`);
