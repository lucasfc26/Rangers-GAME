/**
 * Cuts the interface art out of the mockups in tools/interface/reference:
 *
 *   node tools/make-interface.mjs   writes client/godot/assets/UI/art
 */
import { execFileSync } from "node:child_process";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { Image, readPng, writePng } from "./characters/image.mjs";
import { cutOut } from "./characters/matte.mjs";
import { contains, enlarge, heal, trim } from "./characters/pieces.mjs";
import { logo, medals, pieces } from "./interface/pieces.mjs";

const root = join(import.meta.dirname, "..");
const output = join(root, "client/godot/assets/UI/art");
const work = mkdtempSync(join(tmpdir(), "interface-"));
/** Godot reads and writes WebP; everything else here works on PNG. */
const convert = (from, to) => execFileSync(process.execPath, [join(root, "tools/godot.mjs"), "--headless", "--script", join(root, "tools/convert-images.gd"), "--", from, to], { stdio: ["ignore", "ignore", "ignore"] });
convert(join(root, "tools/interface/reference"), work);
const mockups = {};
const mockup = (name) => (mockups[name] ??= readPng(join(work, `${name}.png`)));

function inside(mask, x, y) {
  if (Array.isArray(mask)) return contains(mask, x, y);
  const [left, top, right, bottom] = mask.box;
  const dx = Math.max(left + mask.radius - x, x - right + mask.radius, 0);
  const dy = Math.max(top + mask.radius - y, y - bottom + mask.radius, 0);
  return Math.hypot(dx, dy) < mask.radius;
}

/** Clears pixels of clear blue that touch the outside. */
function clearSky(image) {
  const { width, height, data } = image;
  const stack = [];
  const outside = (x, y) => x < 0 || y < 0 || x >= width || y >= height || data[(y * width + x) * 4 + 3] === 0;
  const sky = (i) => data[i + 3] > 0 && data[i + 2] - data[i] > 34 && data[i + 1] > 105;
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) if (outside(x - 1, y) || outside(x + 1, y) || outside(x, y - 1) || outside(x, y + 1)) stack.push([x, y]);
  }
  while (stack.length > 0) {
    const [x, y] = stack.pop();
    const i = (y * width + x) * 4;
    if (x < 0 || y < 0 || x >= width || y >= height || !sky(i)) continue;
    data[i + 3] = 0;
    stack.push([x - 1, y], [x + 1, y], [x, y - 1], [x, y + 1]);
  }
}

function cut({ image, mask, holes = [], sky = false }) {
  const points = Array.isArray(mask) ? mask : [mask.box.slice(0, 2), mask.box.slice(2)];
  const [left, right] = [Math.floor(Math.min(...points.map((p) => p[0]))), Math.ceil(Math.max(...points.map((p) => p[0])))];
  const [top, bottom] = [Math.floor(Math.min(...points.map((p) => p[1]))), Math.ceil(Math.max(...points.map((p) => p[1])))];
  const out = mockup(image).region(left, top, right - left, bottom - top);
  for (let y = 0; y < out.height; y++) {
    for (let x = 0; x < out.width; x++) {
      let hits = 0;
      for (let s = 0; s < 16; s++) {
        const [px, py] = [left + x + ((s % 4) + 0.5) / 4, top + y + (Math.floor(s / 4) + 0.5) / 4];
        if (inside(mask, px, py) && !holes.some((hole) => contains(hole, px, py))) hits++;
      }
      out.data[(y * out.width + x) * 4 + 3] = (hits / 16) * 255;
    }
  }
  if (sky) clearSky(out);
  return { image: out, left };
}

function flip(image, vertical = false) {
  const out = new Image(image.width, image.height);
  for (let y = 0; y < image.height; y++) {
    for (let x = 0; x < image.width; x++) {
      const from = (vertical ? (image.height - 1 - y) * image.width + x : y * image.width + image.width - 1 - x) * 4;
      out.data.set(image.data.subarray(from, from + 4), (y * image.width + x) * 4);
    }
  }
  return out;
}

/** Both ends with a few copies of one clean column between them. */
function stretchable(piece) {
  const { image, left } = cut(piece);
  const [until, from] = piece.ends.map((x) => x - left);
  const right = image.region(from, 0, image.width - from, image.height);
  const start = piece.mirror ? flip(right) : image.region(0, 0, until, image.height);
  const middle = 4;
  const out = new Image(start.width + middle + right.width, image.height);
  out.over(start, 0, 0);
  for (let i = 0; i < middle; i++) out.over(image.region(piece.column - left, 0, 1, image.height), start.width + i, 0);
  out.over(right, start.width + middle, 0);
  return { image: out, left: start.width, right: right.width };
}

/** The room's golden frame: two drawn corners, mirrored, and one slice of each edge. Empty inside. */
function frame() {
  const room = mockup("room");
  const corner = 34;
  const middle = 4;
  const size = 2 * corner + middle;
  const outer = { box: [51.6, 147.2, 656.2, 730.1], radius: 8.5 };
  const upper = [[51, 147], [90, 147], [90, 155.2], [79.4, 155.2], [74.6, 159], [66.6, 160.6], [64, 164], [63.2, 169.6], [59.2, 175], [59.2, 185], [51, 185]];
  const lower = [[51, 690], [59.2, 690], [59.2, 702.6], [63.6, 708.4], [67.8, 717.6], [74.4, 718], [79.6, 722.8], [90, 722.8], [90, 731], [51, 731]];
  const part = (x, y, width, height, areas) => {
    const out = room.region(x, y, width, height);
    for (let j = 0; j < height; j++) {
      for (let i = 0; i < width; i++) {
        let hits = 0;
        for (let s = 0; s < 16; s++) {
          const [px, py] = [x + i + ((s % 4) + 0.5) / 4, y + j + (Math.floor(s / 4) + 0.5) / 4];
          if (inside(outer, px, py) && areas.some((area) => contains(area, px, py))) hits++;
        }
        out.data[(j * width + i) * 4 + 3] = (hits / 16) * 255;
      }
    }
    return out;
  };
  const band = (left, top, right, bottom) => [[[left, top], [right, top], [right, bottom], [left, bottom]]];
  const out = new Image(size, size);
  const topLeft = part(51, 147, corner, corner, [upper]);
  const bottomLeft = part(51, 731 - corner, corner, corner, [lower]);
  out.over(topLeft, 0, 0);
  out.over(flip(topLeft), corner + middle, 0);
  out.over(bottomLeft, 0, corner + middle);
  out.over(flip(bottomLeft), corner + middle, corner + middle);
  const top = part(150, 147, 1, corner, band(149, 146, 152, 155.2));
  const bottom = part(250, 731 - corner, 1, corner, band(249, 722.8, 252, 732));
  const side = part(51, 640, corner, 1, band(50, 639, 59.2, 642));
  for (let i = 0; i < middle; i++) {
    out.over(top, corner + i, 0);
    out.over(bottom, corner + i, corner + middle);
    out.over(side, 0, corner + i);
    out.over(flip(side), corner + middle, corner + i);
  }
  return { image: out, left: corner, right: corner, top: corner, bottom: corner };
}

/** Shrinks and blurs a picture: a calm backdrop behind panels. */
function backdrop(image, factor) {
  let small = new Image(Math.floor(image.width / factor), Math.floor(image.height / factor));
  for (let y = 0; y < small.height; y++) {
    for (let x = 0; x < small.width; x++) {
      const sum = [0, 0, 0];
      for (let i = 0; i < factor * factor; i++) {
        const at = ((y * factor + Math.floor(i / factor)) * image.width + x * factor + (i % factor)) * 4;
        for (let c = 0; c < 3; c++) sum[c] += image.data[at + c];
      }
      small.data.set([...sum.map((v) => v / factor ** 2), 255], (y * small.width + x) * 4);
    }
  }
  for (const [dx, dy] of [[1, 0], [0, 1], [1, 0], [0, 1]]) {
    const soft = new Image(small.width, small.height);
    for (let y = 0; y < small.height; y++) {
      for (let x = 0; x < small.width; x++) {
        const sum = [0, 0, 0];
        for (const [step, weight] of [[-2, 1], [-1, 4], [0, 6], [1, 4], [2, 1]]) {
          const px = Math.min(Math.max(x + dx * step, 0), small.width - 1);
          const py = Math.min(Math.max(y + dy * step, 0), small.height - 1);
          for (let c = 0; c < 3; c++) sum[c] += (small.data[(py * small.width + px) * 4 + c] * weight) / 16;
        }
        soft.data.set([...sum, 255], (y * small.width + x) * 4);
      }
    }
    small = soft;
  }
  return small;
}

mkdirSync(output, { recursive: true });
const manifest = {};
function save(id, { image, ...ends }) {
  writePng(join(output, `${id}.png`), enlarge(image));
  manifest[id] = { width: image.width, height: image.height, ...ends };
}
for (const [id, piece] of Object.entries(pieces)) save(id, piece.column ? stretchable(piece) : { image: cut(piece).image });
for (const [id, box] of Object.entries(medals)) save(id, { image: trim(cutOut(mockup("achievements"), box, {})).image });
save("frame", frame());
save("logo", { image: cut(logo).image });
writeFileSync(join(output, "pieces.json"), `${JSON.stringify(manifest, null, 1)}\n`);
writePng(join(output, "backdrop.png"), backdrop(mockup("sky"), 3));

// The start screen: the mockup without its version and copyright lines. Its buttons lie under the real ones.
const title = mockup("title");
const marked = new Uint8Array(title.width * title.height);
for (const [left, top, right, bottom] of [[1268, 8, 1332, 36], [492, 726, 852, 752]]) {
  for (let y = top; y < bottom; y++) marked.fill(1, y * title.width + left, y * title.width + right);
}
heal(title, marked);
writePng(join(work, "out.png"), enlarge(title));
convert(join(work, "out.png"), join(output, "title.webp"));
rmSync(work, { recursive: true });
