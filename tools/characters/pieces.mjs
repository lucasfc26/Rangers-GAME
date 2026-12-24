// Turns part descriptions into images: masks, repairs, ink lines, faces, arms and coloured rims.
import { Image } from "./image.mjs";

export const VIEW = 3;
export const INK = [44, 28, 34];

export const hex = (text) => [1, 3, 5].map((i) => parseInt(text.slice(i, i + 2), 16));

export function contains(points, x, y) {
  let inside = false;
  for (let i = 0, j = points.length - 1; i < points.length; j = i++) {
    const [ax, ay] = points[i];
    const [bx, by] = points[j];
    if (ay > y !== by > y && x < ((bx - ax) * (y - ay)) / (by - ay) + ax) inside = !inside;
  }
  return inside;
}

function distanceToLine(points, x, y, closed) {
  let best = Infinity;
  for (let i = closed ? 0 : 1; i < points.length; i++) {
    const [ax, ay] = points[(i + points.length - 1) % points.length];
    const [bx, by] = points[i];
    const [dx, dy] = [bx - ax, by - ay];
    const t = Math.min(Math.max(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy || 1), 0), 1);
    best = Math.min(best, Math.hypot(x - ax - t * dx, y - ay - t * dy));
  }
  return best;
}

function blend(image, x, y, color, alpha) {
  if (alpha <= 0) return;
  const i = (y * image.width + x) * 4;
  const under = (image.data[i + 3] / 255) * (1 - alpha);
  const total = alpha + under;
  for (let c = 0; c < 3; c++) image.data[i + c] = (color[c] * alpha + image.data[i + c] * under) / total;
  image.data[i + 3] = total * 255;
}

/** Points and radius in image pixels. */
export function stroke(image, points, radius, color, { closed = false, where = () => true } = {}) {
  const reach = radius + 1;
  const xs = points.map((p) => p[0]);
  const ys = points.map((p) => p[1]);
  for (let y = Math.max(0, Math.floor(Math.min(...ys) - reach)); y < Math.min(image.height, Math.max(...ys) + reach); y++) {
    for (let x = Math.max(0, Math.floor(Math.min(...xs) - reach)); x < Math.min(image.width, Math.max(...xs) + reach); x++) {
      const alpha = Math.min(Math.max(radius + 0.5 - distanceToLine(points, x + 0.5, y + 0.5, closed), 0), 1);
      if (alpha > 0 && where(x, y)) blend(image, x, y, color, alpha);
    }
  }
}

/** Fills the marked pixels smoothly from the ones around them, ignoring lines darker than `floor`. */
export function heal(image, marked, floor = 0) {
  const { width, height, data } = image;
  const cells = [];
  for (let i = 0; i < marked.length; i++) if (marked[i] && data[i * 4 + 3] > 0) cells.push(i);
  const value = Float32Array.from(data);
  const known = (i) => data[i * 4 + 3] > 200 && (marked[i] || data[i * 4] + data[i * 4 + 1] + data[i * 4 + 2] >= floor * 3);
  for (let round = 0; round < 260; round++) {
    for (const i of cells) {
      const near = [i - 1, i + 1, i - width, i + width].filter((j) => j >= 0 && j < width * height && known(j));
      if (near.length === 0) continue;
      for (let c = 0; c < 3; c++) value[i * 4 + c] = near.reduce((sum, j) => sum + value[j * 4 + c], 0) / near.length;
    }
  }
  for (const i of cells) for (let c = 0; c < 3; c++) data[i * 4 + c] = value[i * 4 + c];
}

const toPixels = (points) => points.map(([x, y]) => [x / VIEW, y / VIEW]);

export function cutPart(art, part) {
  const shape = toPixels(part.shape);
  const keep = (part.keep ?? [part.shape]).map(toPixels);
  const fill = part.fill && hex(part.fill);
  const out = new Image(art.width, art.height);
  const edges = new Uint8Array(art.width * art.height);
  for (let y = 0; y < art.height; y++) {
    for (let x = 0; x < art.width; x++) {
      if (!contains(shape, x + 0.5, y + 0.5)) continue;
      const i = (y * art.width + x) * 4;
      const drawn = keep.some((area) => contains(area, x + 0.5, y + 0.5));
      if (drawn) out.data.set(art.data.subarray(i, i + 4), i);
      else if (fill) out.data.set([...fill, 255], i);
      edges[i / 4] = 1;
    }
  }
  for (const [area, color] of part.paint ?? []) {
    const points = toPixels(area);
    const marked = new Uint8Array(art.width * art.height);
    for (let y = 0; y < art.height; y++) {
      for (let x = 0; x < art.width; x++) {
        const i = y * art.width + x;
        if (!edges[i] || !contains(points, x + 0.5, y + 0.5)) continue;
        if (color) out.data.set([...hex(color), 255], i * 4);
        else marked[i] = 1;
      }
    }
    if (!color) heal(out, marked);
  }
  // An ink line only where the cut goes through the drawing, not where the shape runs through thin air.
  const solid = Uint8Array.from({ length: edges.length }, (_, i) => (out.data[i * 4 + 3] > 200 ? 1 : 0));
  const near = (x, y) => {
    for (const [dx, dy] of [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const j = (y + dy) * art.width + x + dx;
      if (x + dx >= 0 && x + dx < art.width && solid[j]) return true;
    }
    return false;
  };
  stroke(out, shape, 1.1, INK, { closed: true, where: near });
  return out;
}

/** The area around the eyes, redrawn shut or screwed up, to lay over the head. */
export function faces(head, eyes, glow) {
  const line = glow ? hex(glow) : INK;
  const patched = new Image(head.width, head.height, Uint8ClampedArray.from(head.data));
  const area = (scale) => (x, y) => eyes.some(([cx, cy, rx, ry]) => ((x + 0.5) * VIEW - cx) ** 2 / (rx * scale) ** 2 + ((y + 0.5) * VIEW - cy) ** 2 / (ry * scale) ** 2 < 1);
  const mark = (test) => Uint8Array.from({ length: head.width * head.height }, (_, i) => (test(i % head.width, Math.floor(i / head.width)) ? 1 : 0));
  heal(patched, mark(area(1)), glow ? 0 : 120);
  const shown = area(1);
  const base = new Image(head.width, head.height);
  for (let i = 0; i < head.width * head.height; i++) if (shown(i % head.width, Math.floor(i / head.width))) base.data.set(patched.data.subarray(i * 4, i * 4 + 4), i * 4);
  const draw = (lines) => {
    const image = new Image(base.width, base.height, Uint8ClampedArray.from(base.data));
    eyes.forEach(([cx, cy, rx, ry], index) => {
      const size = Math.min(rx, 40);
      for (const points of lines(index === 0 ? 1 : -1)) stroke(image, points.map(([x, y]) => [(cx + x * size) / VIEW, (cy + y * Math.max(Math.min(ry, 34), 26)) / VIEW]), 1.6, line);
    });
    return image;
  };
  const arch = Array.from({ length: 9 }, (_, i) => [-0.8 + 0.2 * i, 0.35 - 0.75 * Math.sin((Math.PI * i) / 8)]);
  return {
    eyes_shut: draw(() => [arch]),
    eyes_hurt: draw((side) => [[[-0.65 * side, -0.6], [0.6 * side, 0], [-0.65 * side, 0.6]]]),
    eyes_out: draw(() => [[[-0.6, -0.6], [0.6, 0.6]], [[-0.6, 0.6], [0.6, -0.6]]]),
  };
}

/** A straight arm, shoulder on the left, with light from above. */
export function arm({ sleeve, cuff, band, bone }) {
  const image = new Image(100, 44);
  const [from, to] = [[14, 22], [86, 22]];
  const radius = (t) => (bone ? 7.5 + 3.5 * Math.abs(2 * t - 1) ** 3 : 11.5 - 1.5 * t);
  for (let y = 0; y < image.height; y++) {
    for (let x = 0; x < image.width; x++) {
      const t = Math.min(Math.max((x + 0.5 - from[0]) / (to[0] - from[0]), 0), 1);
      const dx = x + 0.5 - (from[0] + t * (to[0] - from[0]));
      const dy = y + 0.5 - 22;
      const wide = radius(t) + (t > 0.5 && t < 0.86 && !bone ? 1.2 : 0);
      const distance = Math.hypot(dx, dy);
      const tone = hex(t > 0.5 && t < 0.86 ? band : t >= 0.86 ? cuff : sleeve);
      const light = dy < -wide * 0.35 ? 1.13 : dy > wide * 0.3 ? 0.78 : 1;
      const seam = !bone && (Math.abs(t - 0.5) < 0.018 || Math.abs(t - 0.86) < 0.018);
      blend(image, x, y, INK, Math.min(Math.max(wide + 3.2 - distance, 0), 1));
      blend(image, x, y, seam ? INK : tone.map((c) => Math.min(c * light, 255)), Math.min(Math.max(wide + 0.5 - distance, 0), 1));
    }
  }
  return image;
}

/** The silhouette grown by `radius`, white, to be tinted with the player's colour. */
export function rim(image, radius) {
  const pad = Math.ceil(radius) + 1;
  const out = new Image(image.width + pad * 2, image.height + pad * 2);
  const offsets = [];
  for (let y = -pad; y <= pad; y++) {
    for (let x = -pad; x <= pad; x++) {
      const weight = Math.min(Math.max(radius + 0.5 - Math.hypot(x, y), 0), 1);
      if (weight > 0) offsets.push([x, y, weight]);
    }
  }
  for (let y = 0; y < image.height; y++) {
    for (let x = 0; x < image.width; x++) {
      const alpha = image.data[(y * image.width + x) * 4 + 3];
      if (alpha === 0) continue;
      for (const [dx, dy, weight] of offsets) {
        const i = ((y + pad + dy) * out.width + x + pad + dx) * 4;
        if (out.data[i + 3] < alpha * weight) out.data.set([255, 255, 255, alpha * weight], i);
      }
    }
  }
  return { image: out, pad };
}

/** Cuts away empty borders; returns the image and where its corner was. */
export function trim(image) {
  let [left, top, right, bottom] = [image.width, image.height, 0, 0];
  for (let y = 0; y < image.height; y++) {
    for (let x = 0; x < image.width; x++) {
      if (image.data[(y * image.width + x) * 4 + 3] === 0) continue;
      left = Math.min(left, x);
      right = Math.max(right, x + 1);
      top = Math.min(top, y);
      bottom = Math.max(bottom, y + 1);
    }
  }
  return { image: image.region(left, top, right - left, bottom - top), left, top };
}

/** Twice the size with Catmull-Rom weights, which keeps outlines crisper than the graphics card would. */
export function enlarge(image) {
  const cubic = (t) => [((-t + 2) * t - 1) * t * 0.5, ((3 * t - 5) * t * t + 2) * 0.5, ((-3 * t + 4) * t + 1) * t * 0.5, (t - 1) * t * t * 0.5];
  const out = new Image(image.width * 2, image.height * 2);
  for (let y = 0; y < out.height; y++) {
    const sy = (y + 0.5) / 2 - 0.5;
    const wy = cubic(sy - Math.floor(sy));
    for (let x = 0; x < out.width; x++) {
      const sx = (x + 0.5) / 2 - 0.5;
      const wx = cubic(sx - Math.floor(sx));
      const sum = [0, 0, 0, 0];
      for (let j = 0; j < 4; j++) {
        for (let i = 0; i < 4; i++) {
          const px = Math.floor(sx) + i - 1;
          const py = Math.floor(sy) + j - 1;
          if (px < 0 || py < 0 || px >= image.width || py >= image.height) continue;
          const at = (py * image.width + px) * 4;
          const alpha = (image.data[at + 3] / 255) * wx[i] * wy[j];
          for (let c = 0; c < 3; c++) sum[c] += image.data[at + c] * alpha;
          sum[3] += alpha;
        }
      }
      if (sum[3] > 0.004) out.data.set([sum[0] / sum[3], sum[1] / sum[3], sum[2] / sum[3], sum[3] * 255], (y * out.width + x) * 4);
    }
  }
  return out;
}
