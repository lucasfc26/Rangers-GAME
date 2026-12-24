/**
 * Cuts the illustrated characters of tools/characters/reference.png into animated parts:
 *
 *   node tools/make-characters.mjs                  writes client/godot/assets/characters
 *   node tools/make-characters.mjs --grid=<folder>  writes views with coordinates, for editing parts.mjs
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { Image, readPng, writePng } from "./characters/image.mjs";
import { cutOut } from "./characters/matte.mjs";
import { bow, characters } from "./characters/parts.mjs";
import { arm, contains, cutPart, enlarge, faces, rim, trim, VIEW } from "./characters/pieces.mjs";

const RIM = 5;
const GAP = 8;
const root = join(import.meta.dirname, "..");
const output = join(root, "client/godot/assets/characters");
const sheet = readPng(join(root, "tools/characters/reference.png"));
const grid = process.argv.find((argument) => argument.startsWith("--grid="))?.slice(7);

function artOf({ box, seeds, above, solid }) {
  return cutOut(sheet, box, {
    seeds: seeds.map((point) => point.map((v) => Math.floor(v / VIEW))),
    outside: (x, y) => above !== undefined && y * VIEW < above.line && !contains(above.allow, (x + 0.5) * VIEW, (y + 0.5) * VIEW),
    solid: (x, y) => (solid ?? []).some((area) => contains(area, (x + 0.5) * VIEW, (y + 0.5) * VIEW)),
  });
}

/** Rows of parts with room between them, so smaller mipmaps do not mix neighbours. */
function pack(images) {
  const sorted = Object.entries(images).sort(([, a], [, b]) => b.height - a.height);
  const width = 512;
  const frames = {};
  let [x, y, row] = [GAP, GAP, 0];
  for (const [name, image] of sorted) {
    if (x + image.width + GAP > width) [x, y, row] = [GAP, y + row + GAP, 0];
    frames[name] = [x, y, image.width, image.height];
    x += image.width + GAP;
    row = Math.max(row, image.height);
  }
  const atlas = new Image(width, Math.ceil((y + row + GAP) / 4) * 4);
  for (const [name, image] of sorted) atlas.over(image, frames[name][0], frames[name][1]);
  return { atlas, frames };
}

const round = (value) => Math.round(value * 100) / 100;

/** Adds a part and its rim. `origin` is what the part's position is measured from, in box pixels. */
function add(images, places, name, whole, origin, outlined = true) {
  const { image, left, top } = trim(whole);
  images[name] = image;
  places[name] = [round(left - origin[0]), round(top - origin[1])];
  if (!outlined) return;
  const grown = rim(image, RIM);
  images[`${name}_rim`] = grown.image;
  places[`${name}_rim`] = [places[name][0] - grown.pad, places[name][1] - grown.pad];
}

const middle = (points) => ["0", "1"].map((axis) => points.reduce((sum, p) => sum + p[axis], 0) / points.length / VIEW);
const arts = Object.fromEntries(Object.entries(characters).map(([id, character]) => [id, artOf(character)]));
for (const [id, { swap }] of Object.entries(characters)) if (swap) swapDetail(arts[id], arts[swap.from], swap);

if (grid) {
  mkdirSync(grid, { recursive: true });
  for (const [id, art] of Object.entries(arts)) writePng(join(grid, `${id}.png`), gridView(art));
} else {
  mkdirSync(output, { recursive: true });
  const manifest = {};
  for (const [id, character] of Object.entries(characters)) {
    const images = {};
    const places = {};
    const pivots = {};
    const feet = character.feet.map((v) => v / VIEW);
    let head;
    for (const [name, part] of Object.entries(character.parts)) {
      const image = cutPart(arts[id], part);
      if (name === "head") head = image;
      add(images, places, name, image, feet);
      // Legs turn around the middle of their upper edge.
      const pivot = part.pivot ?? [(part.shape[0][0] + part.shape[1][0]) / 2, part.shape[0][1]];
      pivots[name] = pivot.map((v, axis) => round(v / VIEW - feet[axis]));
    }
    for (const [name, image] of Object.entries(faces(head, character.eyes, character.glow))) add(images, places, name, image, feet, false);
    add(images, places, "hand", cutPart(arts[id], { shape: character.hand }), middle(character.hand));
    add(images, places, "arm", arm(character.arm), [14, 22]);
    add(images, places, "bow", cutPart(arts[bow.from], bow), bow.grip.map((v) => v / VIEW));
    const { atlas, frames } = pack(images);
    writePng(join(output, `${id}.png`), atlas);
    const portrait = trim(arts[id]);
    writePng(join(output, `${id}_portrait.png`), enlarge(portrait.image));
    manifest[id] = {
      portrait: [round(portrait.left - feet[0]), round(portrait.top - feet[1]), portrait.image.width, portrait.image.height],
      back_follows: character.parts.back?.with ?? "chest",
      pivots,
      parts: Object.fromEntries(Object.entries(frames).map(([name, frame]) => [name, { frame, at: places[name] }])),
    };
  }
  writeFileSync(join(output, "characters.json"), `${JSON.stringify(manifest, null, 1).replace(/\[\s+([^\]]*?)\s+\]/g, (_, list) => `[${list.replace(/\s+/g, " ")}]`)}\n`);
}

function swapDetail(art, source, { erase, take, shift }) {
  const each = (image, points, action) => {
    for (let y = 0; y < image.height; y++) {
      for (let x = 0; x < image.width; x++) if (contains(points, (x + 0.5) * VIEW, (y + 0.5) * VIEW)) action(x, y);
    }
  };
  each(art, erase, (x, y) => art.data.fill(0, (y * art.width + x) * 4, (y * art.width + x) * 4 + 4));
  const detail = new Image(source.width, source.height);
  each(source, take, (x, y) => {
    const i = (y * source.width + x) * 4;
    detail.data.set(source.data.subarray(i, i + 4), i);
  });
  art.over(detail, ...shift);
}

function gridView(art) {
  const out = new Image(art.width * VIEW, art.height * VIEW);
  for (let y = 0; y < out.height; y++) {
    for (let x = 0; x < out.width; x++) {
      const [r, g, b, a] = art.sample(x / VIEW, y / VIEW);
      const strong = x % 100 === 0 || y % 100 === 0;
      const line = strong ? 0.8 : x % 20 === 0 || y % 20 === 0 ? 0.25 : 0;
      const color = [r, g, b].map((c, i) => c * (a / 255) + [255, 120, 255][i] * (1 - a / 255));
      out.data.set([...color.map((c, i) => c * (1 - line) + [0, 40, 255][i] * line), 255], (y * out.width + x) * 4);
    }
  }
  return out;
}
