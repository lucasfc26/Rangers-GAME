// Minimal RGBA images with PNG reading and writing, so the art tools need no dependencies.
import { readFileSync, writeFileSync } from "node:fs";
import { crc32, deflateSync, inflateSync } from "node:zlib";

const SIGNATURE = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);

export class Image {
  constructor(width, height, data = new Uint8ClampedArray(width * height * 4)) {
    this.width = width;
    this.height = height;
    this.data = data;
  }

  /** Bilinear sample as [r, g, b, a], weighted by alpha so transparent pixels never bleed colour. */
  sample(x, y) {
    const left = Math.floor(x);
    const top = Math.floor(y);
    const sum = [0, 0, 0, 0];
    for (const [px, py, weight] of [
      [left, top, (left + 1 - x) * (top + 1 - y)],
      [left + 1, top, (x - left) * (top + 1 - y)],
      [left, top + 1, (left + 1 - x) * (y - top)],
      [left + 1, top + 1, (x - left) * (y - top)],
    ]) {
      if (px < 0 || py < 0 || px >= this.width || py >= this.height) continue;
      const i = (py * this.width + px) * 4;
      const alpha = (this.data[i + 3] / 255) * weight;
      for (let c = 0; c < 3; c++) sum[c] += this.data[i + c] * alpha;
      sum[3] += alpha;
    }
    return sum[3] > 0 ? [sum[0] / sum[3], sum[1] / sum[3], sum[2] / sum[3], sum[3] * 255] : [0, 0, 0, 0];
  }

  region(x, y, width, height) {
    const out = new Image(width, height);
    for (let row = 0; row < height; row++) {
      for (let column = 0; column < width; column++) {
        const sx = x + column;
        const sy = y + row;
        if (sx < 0 || sy < 0 || sx >= this.width || sy >= this.height) continue;
        const from = (sy * this.width + sx) * 4;
        out.data.set(this.data.subarray(from, from + 4), (row * width + column) * 4);
      }
    }
    return out;
  }

  /** Draws another image over this one. */
  over(image, x, y) {
    for (let row = 0; row < image.height; row++) {
      for (let column = 0; column < image.width; column++) {
        const from = (row * image.width + column) * 4;
        const alpha = image.data[from + 3] / 255;
        const dx = x + column;
        const dy = y + row;
        if (alpha === 0 || dx < 0 || dy < 0 || dx >= this.width || dy >= this.height) continue;
        const to = (dy * this.width + dx) * 4;
        const under = (this.data[to + 3] / 255) * (1 - alpha);
        const total = alpha + under;
        for (let c = 0; c < 3; c++) this.data[to + c] = (image.data[from + c] * alpha + this.data[to + c] * under) / total;
        this.data[to + 3] = total * 255;
      }
    }
  }
}

export function readPng(path) {
  const file = readFileSync(path);
  if (!file.subarray(0, 8).equals(SIGNATURE)) throw new Error(`${path} is not a PNG`);
  let header;
  const chunks = [];
  for (let at = 8; at < file.length; ) {
    const length = file.readUInt32BE(at);
    const type = file.toString("latin1", at + 4, at + 8);
    const body = file.subarray(at + 8, at + 8 + length);
    if (type === "IHDR") header = body;
    if (type === "IDAT") chunks.push(body);
    at += length + 12;
  }
  const width = header.readUInt32BE(0);
  const height = header.readUInt32BE(4);
  const channels = { 2: 3, 6: 4 }[header[9]];
  if (header[8] !== 8 || channels === undefined || header[12] !== 0) throw new Error(`${path}: only plain 8-bit RGB(A) is supported`);
  const raw = inflateSync(Buffer.concat(chunks));
  const stride = width * channels;
  const lines = new Uint8Array(stride * height);
  for (let y = 0; y < height; y++) {
    const filter = raw[y * (stride + 1)];
    for (let x = 0; x < stride; x++) {
      const left = x >= channels ? lines[y * stride + x - channels] : 0;
      const up = y > 0 ? lines[(y - 1) * stride + x] : 0;
      const corner = x >= channels && y > 0 ? lines[(y - 1) * stride + x - channels] : 0;
      let guess = 0;
      if (filter === 1) guess = left;
      else if (filter === 2) guess = up;
      else if (filter === 3) guess = (left + up) >> 1;
      else if (filter === 4) {
        const p = left + up - corner;
        const [a, b, c] = [Math.abs(p - left), Math.abs(p - up), Math.abs(p - corner)];
        guess = a <= b && a <= c ? left : b <= c ? up : corner;
      }
      lines[y * stride + x] = raw[y * (stride + 1) + 1 + x] + guess;
    }
  }
  const image = new Image(width, height);
  for (let i = 0; i < width * height; i++) {
    for (let c = 0; c < 3; c++) image.data[i * 4 + c] = lines[i * channels + c];
    image.data[i * 4 + 3] = channels === 4 ? lines[i * channels + 3] : 255;
  }
  return image;
}

export function writePng(path, image) {
  const { width, height, data } = image;
  const raw = Buffer.alloc((width * 4 + 1) * height);
  for (let y = 0; y < height; y++) raw.set(data.subarray(y * width * 4, (y + 1) * width * 4), y * (width * 4 + 1) + 1);
  const header = Buffer.alloc(13);
  header.writeUInt32BE(width, 0);
  header.writeUInt32BE(height, 4);
  header.set([8, 6, 0, 0, 0], 8);
  const chunk = (type, body) => {
    const out = Buffer.alloc(body.length + 12);
    out.writeUInt32BE(body.length, 0);
    out.write(type, 4, "latin1");
    out.set(body, 8);
    out.writeUInt32BE(crc32(out.subarray(4, body.length + 8)), body.length + 8);
    return out;
  };
  writeFileSync(path, Buffer.concat([SIGNATURE, chunk("IHDR", header), chunk("IDAT", deflateSync(raw, { level: 9 })), chunk("IEND", Buffer.alloc(0))]));
}
