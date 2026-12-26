/**
 * Turns the map illustrations in tools/maps/reference into arenas that break:
 *
 *   node tools/make-maps.mjs [map ...]     writes client/godot/assets/environments/<theme>
 *   node tools/make-maps.mjs --check=<folder> [map ...]   also writes views to compare areas and layout
 *
 * scene.webp    the illustration, with texts removed and a few of its own elements repeated as footing
 * back.webp     the same without anything that can break
 * pieces.png    for every pixel, the piece of the arena it falls with (red, 0: none) and where in it (green, blue)
 *
 * Run it again after changing a map's platforms: pieces follow server/src/maps/cells.ts.
 */
import { execFileSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { layoutCells } from "../server/src/maps/cells.ts";
import { Image, readPng, writePng } from "./characters/image.mjs";
import { contains } from "./characters/pieces.mjs";
import { inpaint } from "./maps/inpaint.mjs";
import { scenes } from "./maps/scenes.mjs";

const root = join(import.meta.dirname, "..");
const options = process.argv.slice(2);
const check = options.find((o) => o.startsWith("--check="))?.slice(8);
const wanted = options.filter((o) => !o.startsWith("--"));
const work = mkdtempSync(join(tmpdir(), "maps-"));
/** Godot reads and writes WebP; everything else here works on PNG. */
const convert = (from, to) => execFileSync(process.execPath, [join(root, "tools/godot.mjs"), "--headless", "--script", join(root, "tools/convert-images.gd"), "--", from, to], { stdio: "ignore" });
convert(join(root, "tools/maps/reference"), work);

const [WIDTH, HEIGHT] = [1600, 900];
const { cellSize } = JSON.parse(readFileSync(join(root, "shared/configurations/terrain.json"), "utf8"));

/** Runs `paint(x, y, index)` for every pixel of a width × height raster inside a shape given in arena units. */
function fill(shape, width, paint) {
  const scale = width / WIDTH;
  const height = Math.round(HEIGHT * scale);
  const points = shape.map(([x, y]) => [x * scale, y * scale]);
  const [xs, ys] = [points.map((p) => p[0]), points.map((p) => p[1])];
  for (let y = Math.max(0, Math.floor(Math.min(...ys))); y < Math.min(height, Math.max(...ys)); y++) {
    for (let x = Math.max(0, Math.floor(Math.min(...xs))); x < Math.min(width, Math.max(...xs)); x++) {
      if (contains(points, x + 0.5, y + 0.5)) paint(x, y, y * width + x);
    }
  }
}

const box = ([x, y, w, h]) => [[x, y], [x + w, y], [x + w, y + h], [x, y + h]];
const shapeOf = (area) => (typeof area[0] === "number" ? box(area) : area);

/** Copies part of the original drawing somewhere else, with a soft edge. */
function stamp(target, source, { shape, dx, dy, flip = false }) {
  const scale = source.width / WIDTH;
  const points = shape.map(([x, y]) => [x * scale, y * scale]);
  const middle = (Math.min(...points.map((p) => p[0])) + Math.max(...points.map((p) => p[0]))) / 2;
  const [xs, ys] = [points.map((p) => p[0]), points.map((p) => p[1])];
  const [left, top] = [Math.floor(Math.min(...xs)), Math.floor(Math.min(...ys))];
  const part = new Image(Math.ceil(Math.max(...xs)) - left + 1, Math.ceil(Math.max(...ys)) - top + 1);
  for (let y = 0; y < part.height; y++) {
    for (let x = 0; x < part.width; x++) {
      let hits = 0;
      const sx = flip ? 2 * middle - (left + x) - 1 : left + x;
      for (let s = 0; s < 16; s++) if (contains(points, sx + ((s % 4) + 0.5) / 4, top + y + ((s >> 2) + 0.5) / 4)) hits++;
      if (hits === 0) continue;
      const i = ((top + y) * source.width + Math.round(sx)) * 4;
      part.data.set([source.data[i], source.data[i + 1], source.data[i + 2], (hits / 16) * 255], (y * part.width + x) * 4);
    }
  }
  target.over(part, left + Math.round(dx * scale), top + Math.round(dy * scale));
}

/** Lays a soft-edged oval copy of the background over the painted parts, such as a cloud over plain sky. */
function patch(target, source, { from: [x, y, fromW, fromH], dx, dy, flip = false, size: [w, h] = [fromW, fromH] }, marked) {
  const scale = source.width / WIDTH;
  for (let py = 0; py < h * scale; py++) {
    for (let px = 0; px < w * scale; px++) {
      const reach = Math.hypot((px / (w * scale)) * 2 - 1, (py / (h * scale)) * 2 - 1);
      const alpha = Math.min(Math.max((1 - reach) / 0.35, 0), 1);
      const [tx, ty] = [Math.round((x + dx) * scale + px), Math.round((y + dy) * scale + py)];
      const across = px / (w * scale);
      const to = ty * target.width + tx;
      if (alpha === 0 || tx < 0 || ty < 0 || tx >= target.width || ty >= target.height || !marked[to]) continue;
      const color = source.sample((x + (flip ? 1 - across : across) * fromW) * scale, (y + (py / (h * scale)) * fromH) * scale);
      for (let c = 0; c < 3; c++) target.data[to * 4 + c] += (color[c] - target.data[to * 4 + c]) * alpha;
    }
  }
}

/** Widens every piece into the empty surroundings, so no rim of the drawing stays behind. */
function grow(pieces, rounds) {
  for (let round = 0; round < rounds; round++) {
    const before = Uint8ClampedArray.from(pieces.data);
    for (let i = 0; i < WIDTH * HEIGHT; i++) {
      if (before[i * 4] > 0) continue;
      const x = i % WIDTH;
      const near = (x > 0 && before[i * 4 - 4]) || (x < WIDTH - 1 && before[i * 4 + 4]) || before[(i - WIDTH) * 4] || before[(i + WIDTH) * 4];
      if (near) pieces.data[i * 4] = pieces.data[i * 4 + 1] = pieces.data[i * 4 + 2] = near;
    }
  }
}

const noise = (n) => {
  const v = Math.sin(n * 127.1 + 11.7) * 43758.5453;
  return v - Math.floor(v);
};
/** Ragged line: straight bits of uneven length and reach. */
function wave(t, seed) {
  const step = 13;
  const k = Math.floor(t / step);
  const at = (n) => (noise(n + seed * 57) - 0.5) * 17;
  return at(k) + (at(k + 1) - at(k)) * (t / step - k);
}

/**
 * Areas are drawn generously. This gives back the background between an area's edge and the outline of
 * the drawing: it spreads inwards over soft colour changes and stops at ink lines.
 */
function tighten(pieces, scene, tolerance, isBackground, solid) {
  const color = new Float32Array(WIDTH * HEIGHT * 3);
  for (let i = 0; i < WIDTH * HEIGHT; i++) color.set(scene.sample(((i % WIDTH) + 0.5) * (scene.width / WIDTH) - 0.5, (Math.floor(i / WIDTH) + 0.5) * (scene.height / HEIGHT) - 0.5).slice(0, 3), i * 3);
  const open = new Uint8Array(WIDTH * HEIGHT);
  const queue = [];
  for (let i = 0; i < open.length; i++) if (pieces.data[i * 4] === 0) (open[i] = 1), queue.push(i);
  for (let k = 0; k < queue.length; k++) {
    const i = queue[k];
    const x = i % WIDTH;
    for (const j of [x > 0 ? i - 1 : -1, x < WIDTH - 1 ? i + 1 : -1, i - WIDTH, i + WIDTH]) {
      if (j < 0 || j >= open.length || open[j] || solid[j]) continue;
      let change = 0;
      for (let c = 0; c < 3; c++) change = Math.max(change, Math.abs(color[i * 3 + c] - color[j * 3 + c]));
      if (change > tolerance || !isBackground(color[j * 3], color[j * 3 + 1], color[j * 3 + 2])) continue;
      open[j] = 1;
      queue.push(j);
    }
  }
  // Keep a rim, so the soft edge of the outline goes with the piece.
  for (let round = 0; round < 3; round++) {
    const before = Uint8Array.from(open);
    for (let i = 0; i < open.length; i++) if (before[i] && pieces.data[i * 4] > 0 && (!before[i - 1] || !before[i + 1] || !before[i - WIDTH] || !before[i + WIDTH])) open[i] = 0;
  }
  // Specks that were enclosed by background.
  const seen = new Uint8Array(open.length);
  for (let start = 0; start < open.length; start++) {
    if (open[start] || seen[start]) continue;
    const group = [start];
    seen[start] = 1;
    for (let k = 0; k < group.length; k++) for (const j of [group[k] - 1, group[k] + 1, group[k] - WIDTH, group[k] + WIDTH]) if (j >= 0 && j < open.length && !open[j] && !seen[j]) (seen[j] = 1), group.push(j);
    if (group.length < 260) for (const i of group) open[i] = 1;
  }
  for (let i = 0; i < open.length; i++) if (open[i]) pieces.data[i * 4] = 0;
}

/** The piece a pixel belongs to: the nearest one of its platform, with ragged borders between them. */
function pieceAt(cells, x, y) {
  const last = cells.at(-1);
  let column = 0;
  while (column < last.column && x > cells[column + 1].x + wave(y, column)) column++;
  let row = 0;
  while (row < last.row && y > cells[(row + 1) * (last.column + 1)].y + wave(x, row + 9)) row++;
  return cells[row * (last.column + 1) + column];
}

/** Green: position across the piece. Blue: 128 plus half the distance below it, or minus above it. */
function describe(pieces, cells, props) {
  const whole = new Uint8Array(WIDTH * HEIGHT);
  for (const { shape } of props) fill(shapeOf(shape), WIDTH, (_x, _y, i) => (whole[i] = 1));
  for (let i = 0; i < WIDTH * HEIGHT; i++) {
    const piece = pieces.data[i * 4];
    pieces.data[i * 4 + 1] = pieces.data[i * 4 + 2] = piece > 0 ? 128 : 0;
    if (piece === 0 || whole[i]) continue;
    const cell = cells[piece - 1];
    const [x, y] = [i % WIDTH, Math.floor(i / WIDTH)];
    const depth = y >= cell.y + cell.h ? y - cell.y - cell.h : Math.min(0, y - cell.y);
    pieces.data[i * 4 + 1] = Math.min(Math.max((x - cell.x) / cell.w, 0), 1) * 255;
    pieces.data[i * 4 + 2] = Math.min(Math.max(128 + depth / 2, 1), 255);
  }
}

function build(id) {
  const map = JSON.parse(readFileSync(join(root, `shared/configurations/maps/${id}.json`), "utf8"));
  const { clear = [], avoid = [], stamps = [], behind = [], even = 0, tolerance = 12, isBackground = () => true, firm = [], shapes, props = [] } = scenes[id];
  const original = readPng(join(work, `${id}.png`));
  const cells = layoutCells(map.platforms, cellSize);
  if (cells.length > 255) throw new Error(`${id}: ${cells.length} pieces do not fit in one byte`);

  const pieces = new Image(WIDTH, HEIGHT);
  for (let i = 0; i < WIDTH * HEIGHT; i++) pieces.data[i * 4 + 3] = 255;
  const cellsOf = Object.fromEntries(map.platforms.map((p, i) => [p.id, cells.filter((c) => c.platform === i)]));
  const claim = (i, cell) => (pieces.data[i * 4] = pieces.data[i * 4 + 1] = pieces.data[i * 4 + 2] = cells.indexOf(cell) + 1);
  for (const { id: name, x, y, w, h } of map.platforms) if (!shapes[name]) throw new Error(`${id}: no area for ${name} (${x}, ${y}, ${w} × ${h})`);
  for (const [name, areas] of Object.entries(shapes)) {
    if (!cellsOf[name]) throw new Error(`${id}: no platform ${name}`);
    for (const area of typeof areas[0][0] === "number" && areas[0].length === 2 ? [areas] : areas) fill(shapeOf(area), WIDTH, (x, y, i) => claim(i, pieceAt(cellsOf[name], x, y)));
  }
  for (const { on, at, shape } of props) {
    const cell = cellsOf[on].find((c) => c.row === 0 && at >= c.x && at < c.x + c.w);
    fill(shapeOf(shape), WIDTH, (_x, _y, i) => claim(i, cell));
  }

  const scene = new Image(original.width, original.height, Uint8ClampedArray.from(original.data));
  for (const entry of stamps) stamp(scene, original, entry);
  const solid = new Uint8Array(WIDTH * HEIGHT);
  for (const { x, y, w, h } of cells) fill(box([x, y, w, h]), WIDTH, (_x, _y, i) => (solid[i] = 1));
  for (const area of firm) fill(shapeOf(area), WIDTH, (_x, _y, i) => (solid[i] = 1));
  // Wider first, so that nothing just outside an area is left hanging in the air.
  grow(pieces, tolerance > 0 ? 13 : 6);
  if (tolerance > 0) tighten(pieces, scene, tolerance, isBackground, solid);

  // Everything that can disappear, and the drawing under repeated elements stays what it was.
  const back = new Image(original.width, original.height, Uint8ClampedArray.from(original.data));
  const marked = new Uint8Array(original.width * original.height);
  const barred = new Uint8Array(marked.length);
  const stamped = new Uint8Array(WIDTH * HEIGHT);
  for (const { shape, dx, dy } of stamps) fill(shape.map(([x, y]) => [x + dx, y + dy]), WIDTH, (_x, _y, i) => (stamped[i] = 1));
  for (let y = 0; y < original.height; y++) {
    for (let x = 0; x < original.width; x++) {
      const i = Math.floor(((y + 0.5) * HEIGHT) / original.height) * WIDTH + Math.floor(((x + 0.5) * WIDTH) / original.width);
      if (pieces.data[i * 4] > 0 && !stamped[i]) marked[y * original.width + x] = 1;
    }
  }
  for (const area of clear) fill(shapeOf(area), original.width, (_x, _y, i) => (marked[i] = 1));
  for (const area of avoid) fill(shapeOf(area), original.width, (_x, _y, i) => (barred[i] = 1));
  inpaint(back, marked, barred, even);
  const plain = new Image(back.width, back.height, Uint8ClampedArray.from(back.data));
  for (const entry of behind) patch(back, plain, entry, marked);
  for (const area of clear) fill(shapeOf(area), original.width, (_x, _y, i) => scene.data.set(back.data.subarray(i * 4, i * 4 + 4), i * 4));
  for (const entry of stamps) stamp(scene, original, entry);
  describe(pieces, cells, props);

  const output = join(root, "client/godot/assets/environments", map.theme);
  mkdirSync(output, { recursive: true });
  for (const [name, image] of Object.entries({ scene, back })) {
    writePng(join(work, `${id}_${name}_out.png`), image);
    convert(join(work, `${id}_${name}_out.png`), join(output, `${name}.webp`));
  }
  writePng(join(output, "pieces.png"), pieces);
  if (check) {
    mkdirSync(check, { recursive: true });
    writePng(join(check, `${id}_back.png`), back);
    writePng(join(check, `${id}_layout.png`), layoutView(scene, pieces, map, cells));
  }
  console.log(`${id}: ${map.platforms.length} platforms, ${cells.length} pieces`);
}

/** Pieces in alternating tints, collision outlines in white, footing in red, spawns as bodies. */
function layoutView(scene, pieces, map, cells) {
  const view = new Image(WIDTH, HEIGHT);
  const tints = [[255, 80, 80], [80, 200, 255], [255, 220, 60], [120, 255, 120]];
  for (let i = 0; i < WIDTH * HEIGHT; i++) {
    const color = scene.sample(((i % WIDTH) * scene.width) / WIDTH, (Math.floor(i / WIDTH) * scene.height) / HEIGHT);
    const piece = pieces.data[i * 4];
    const tint = piece > 0 ? tints[(cells[piece - 1].column + cells[piece - 1].row * 2 + cells[piece - 1].platform) % 4] : null;
    view.data.set([0, 1, 2].map((c) => (tint ? color[c] * 0.7 + tint[c] * 0.3 : color[c])).concat(255), i * 4);
  }
  const block = (x, y, w, h, color) => {
    for (let py = Math.max(0, y); py < Math.min(HEIGHT, y + h); py++) for (let px = Math.max(0, x); px < Math.min(WIDTH, x + w); px++) view.data.set([...color, 255], (py * WIDTH + px) * 4);
  };
  for (const p of map.platforms) {
    block(p.x, p.y, p.w, 3, p.kind === "solid" ? [255, 0, 0] : [255, 0, 255]);
    for (const x of [p.x, p.x + p.w - 2]) block(x, p.y, 2, p.h, [255, 255, 255]);
    if (p.kind === "solid") block(p.x, p.y + p.h - 2, p.w, 2, [255, 255, 255]);
  }
  for (const { x, y } of map.spawns) block(x - 18, y - 56, 36, 56, [20, 20, 60]);
  return view;
}

for (const id of wanted.length > 0 ? wanted : Object.keys(scenes)) build(id);
rmSync(work, { recursive: true });
