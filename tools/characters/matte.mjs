// Separates a drawn character from the parchment behind it.
import { Image } from "./image.mjs";

const luminance = (r, g, b) => 0.3 * r + 0.59 * g + 0.11 * b;

/** Parchment, its ornaments, sparkles and the drop shadow are all light and yellowish; outlines are not. */
function isPaper(r, g, b) {
  return luminance(r, g, b) > 138 && r >= g - 4 && g >= b - 4 && r > 165;
}

/**
 * Returns the character alone. `box` is [x, y, width, height] in the sheet; the rest is in box pixels:
 * `seeds` are points in enclosed background, `outside(x, y)` marks pixels that are never the character,
 * for places where the drawing leaves its card, and `solid(x, y)` pixels that always are.
 */
export function cutOut(sheet, box, { seeds = [], outside = () => false, solid = () => false }) {
  const [left, top, width, height] = box;
  const image = sheet.region(left, top, width, height);
  const { data } = image;
  const background = new Uint8Array(width * height);
  const queue = [];
  const visit = (x, y) => {
    const i = y * width + x;
    if (x < 0 || y < 0 || x >= width || y >= height || background[i]) return;
    if (!outside(x, y) && (solid(x, y) || !isPaper(data[i * 4], data[i * 4 + 1], data[i * 4 + 2]))) return;
    background[i] = 1;
    queue.push(i);
  };
  for (let x = 0; x < width; x++) for (const y of [0, height - 1]) visit(x, y);
  for (let y = 0; y < height; y++) for (const x of [0, width - 1]) visit(x, y);
  for (const [x, y] of seeds) visit(x, y);
  while (queue.length > 0) {
    const i = queue.pop();
    const x = i % width;
    const y = (i - x) / width;
    visit(x + 1, y);
    visit(x - 1, y);
    visit(x, y + 1);
    visit(x, y - 1);
  }
  keepLargest(background, width, height);
  return feather(image, background);
}

/** Sparkle outlines and other islands are not part of the character. */
function keepLargest(background, width, height) {
  const label = new Int32Array(width * height);
  const sizes = [0];
  for (let start = 0; start < label.length; start++) {
    if (background[start] || label[start]) continue;
    const id = sizes.length;
    let size = 0;
    const stack = [start];
    label[start] = id;
    while (stack.length > 0) {
      const i = stack.pop();
      size++;
      for (const j of [i - 1, i + 1, i - width, i + width]) {
        if (j < 0 || j >= label.length || background[j] || label[j]) continue;
        label[j] = id;
        stack.push(j);
      }
    }
    sizes.push(size);
  }
  const largest = sizes.indexOf(Math.max(...sizes));
  for (let i = 0; i < label.length; i++) if (label[i] !== largest) background[i] = 1;
}

/** Pixels on the outline are a blend of ink and paper: turn the paper's share into transparency. */
function feather(image, background) {
  const { width, height, data } = image;
  const out = new Image(width, height);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const i = y * width + x;
      if (background[i]) continue;
      let edge = false;
      let paper = 0;
      let ink = 255;
      for (let dy = -2; dy <= 2; dy++) {
        for (let dx = -2; dx <= 2; dx++) {
          const [nx, ny] = [x + dx, y + dy];
          if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
          const j = ny * width + nx;
          const light = luminance(data[j * 4], data[j * 4 + 1], data[j * 4 + 2]);
          if (background[j]) {
            if (Math.abs(dx) + Math.abs(dy) === 1) edge = true;
            paper = Math.max(paper, light);
          } else ink = Math.min(ink, light);
        }
      }
      const light = luminance(data[i * 4], data[i * 4 + 1], data[i * 4 + 2]);
      if (edge && paper > ink + 20) {
        const alpha = Math.min(Math.max((paper - light) / (paper - ink), 0), 1);
        // The colour left once the paper is taken out is the outline itself.
        out.data.set([44, 28, 34, alpha * 255], i * 4);
      } else out.data.set([data[i * 4], data[i * 4 + 1], data[i * 4 + 2], 255], i * 4);
    }
  }
  return out;
}
