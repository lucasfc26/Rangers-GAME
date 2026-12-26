// Paints over marked areas with what plausibly lies behind them, by copying small patches from the
// rest of the picture (PatchMatch), coarse to fine.
const PATCH = 3; // radius
const FINEST = 2; // the result is made at half size: behind the arena, soft is good
const COARSEST = 24;

function shrink(rgb, marked, barred, width, height) {
  const [w, h] = [width >> 1, height >> 1];
  const out = { rgb: new Float32Array(w * h * 3), marked: new Uint8Array(w * h), barred: new Uint8Array(w * h), width: w, height: h };
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const i = y * w + x;
      let known = 0;
      for (const j of [2 * y * width + 2 * x, 2 * y * width + 2 * x + 1, (2 * y + 1) * width + 2 * x, (2 * y + 1) * width + 2 * x + 1]) {
        if (barred[j]) out.barred[i] = 1;
        if (marked[j]) continue;
        known++;
        for (let c = 0; c < 3; c++) out.rgb[i * 3 + c] += rgb[j * 3 + c];
      }
      if (known < 4) out.marked[i] = 1;
      if (known > 0) for (let c = 0; c < 3; c++) out.rgb[i * 3 + c] /= known;
    }
  }
  return out;
}

/** Smooth membrane over the marked pixels, held by the ones around them. */
function diffuse(values, marked, width, height, channels, rounds) {
  const cells = [];
  for (let i = 0; i < marked.length; i++) if (marked[i]) cells.push(i);
  for (let round = 0; round < rounds; round++) {
    for (let k = 0; k < cells.length; k++) {
      const i = cells[round % 2 ? cells.length - 1 - k : k];
      const x = i % width;
      const y = (i - x) / width;
      for (let c = 0; c < channels; c++) {
        let sum = 0;
        let count = 0;
        if (x > 0) (sum += values[(i - 1) * channels + c]), count++;
        if (x < width - 1) (sum += values[(i + 1) * channels + c]), count++;
        if (y > 0) (sum += values[(i - width) * channels + c]), count++;
        if (y < height - 1) (sum += values[(i + width) * channels + c]), count++;
        const at = i * channels + c;
        values[at] += (sum / count - values[at]) * 1.7;
      }
    }
  }
}

function patchFill(level, seedMap, random, rounds) {
  const { rgb, marked, barred, width, height } = level;
  const inner = (x, y) => x >= PATCH && y >= PATCH && x < width - PATCH && y < height - PATCH;
  // Patches that may be copied: whole, untouched and allowed.
  const usable = new Uint8Array(width * height);
  const sources = [];
  for (let y = PATCH; y < height - PATCH; y++) {
    for (let x = PATCH; x < width - PATCH; x++) {
      let fine = true;
      for (let dy = -PATCH; fine && dy <= PATCH; dy++) for (let dx = -PATCH; dx <= PATCH; dx++) if (marked[(y + dy) * width + x + dx] || barred[(y + dy) * width + x + dx]) { fine = false; break; }
      if (fine) (usable[y * width + x] = 1), sources.push(y * width + x);
    }
  }
  const targets = [];
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      let near = false;
      for (let dy = -PATCH; !near && dy <= PATCH; dy++) for (let dx = -PATCH; dx <= PATCH; dx++) {
        const [px, py] = [x + dx, y + dy];
        if (px >= 0 && py >= 0 && px < width && py < height && marked[py * width + px]) { near = true; break; }
      }
      if (near) targets.push(y * width + x);
    }
  }
  const match = new Int32Array(width * height).fill(-1);
  for (const i of targets) {
    const x = i % width;
    const y = (i - x) / width;
    let guess = -1;
    if (seedMap) {
      const from = seedMap.match[Math.min(y >> 1, seedMap.height - 1) * seedMap.width + Math.min(x >> 1, seedMap.width - 1)];
      if (from >= 0) {
        const fx = from % seedMap.width;
        const candidate = (((from - fx) / seedMap.width) * 2 + (y & 1)) * width + fx * 2 + (x & 1);
        if (usable[candidate]) guess = candidate;
      }
    }
    match[i] = guess >= 0 ? guess : sources[Math.floor(random() * sources.length)];
  }
  const cost = (i, source, limit) => {
    const x = i % width;
    const y = (i - x) / width;
    const sx = source % width;
    const sy = (source - sx) / width;
    // Staying at the same height keeps skies light where they are light.
    let sum = Math.abs(sy - y) * (900 / height) * 5 + Math.abs(sx - x) * (900 / height) * 0.6;
    let count = 0;
    for (let dy = -PATCH; dy <= PATCH; dy++) {
      const py = y + dy;
      if (py < 0 || py >= height) continue;
      for (let dx = -PATCH; dx <= PATCH; dx++) {
        const px = x + dx;
        if (px < 0 || px >= width) continue;
        const a = (py * width + px) * 3;
        const b = ((sy + dy) * width + sx + dx) * 3;
        const weight = marked[py * width + px] ? 1 : 3;
        sum += ((rgb[a] - rgb[b]) ** 2 + (rgb[a + 1] - rgb[b + 1]) ** 2 + (rgb[a + 2] - rgb[b + 2]) ** 2) * weight * 0.05;
        count++;
      }
      if (sum > limit) return Infinity;
    }
    return count > 0 ? sum : Infinity;
  };
  const best = new Float32Array(width * height);
  for (let round = 0; round < rounds; round++) {
    for (const i of targets) best[i] = cost(i, match[i], Infinity);
    for (let pass = 0; pass < 3; pass++) {
      const step = pass % 2 ? -1 : 1;
      for (let k = 0; k < targets.length; k++) {
        const i = targets[step > 0 ? k : targets.length - 1 - k];
        const attempt = (source) => {
          if (source < 0 || source >= usable.length || !usable[source] || source === match[i]) return;
          const value = cost(i, source, best[i]);
          if (value < best[i]) (best[i] = value), (match[i] = source);
        };
        for (const offset of [step, step * width]) if (i - offset >= 0 && i - offset < match.length && match[i - offset] >= 0) attempt(match[i - offset] + offset);
        for (let reach = width; reach >= 1; reach >>= 1) {
          const sx = (match[i] % width) + Math.round((random() * 2 - 1) * reach);
          const sy = Math.floor(match[i] / width) + Math.round((random() * 2 - 1) * reach);
          if (inner(sx, sy)) attempt(sy * width + sx);
        }
      }
    }
    // Every patch votes for the pixels it covers.
    const votes = new Float32Array(width * height * 3);
    const weights = new Float32Array(width * height);
    for (const i of targets) {
      const x = i % width;
      const y = (i - x) / width;
      const source = match[i];
      const weight = 1 / (1 + best[i] * best[i] * 1e-4);
      for (let dy = -PATCH; dy <= PATCH; dy++) {
        for (let dx = -PATCH; dx <= PATCH; dx++) {
          const [px, py] = [x + dx, y + dy];
          if (px < 0 || py < 0 || px >= width || py >= height) continue;
          const to = py * width + px;
          if (!marked[to]) continue;
          const from = source + dy * width + dx;
          const w = weight * (dx === 0 && dy === 0 ? 6 : 1);
          weights[to] += w;
          for (let c = 0; c < 3; c++) votes[to * 3 + c] += rgb[from * 3 + c] * w;
        }
      }
    }
    for (let i = 0; i < marked.length; i++) if (marked[i] && weights[i] > 0) for (let c = 0; c < 3; c++) rgb[i * 3 + c] = votes[i * 3 + c] / weights[i];
  }
  return { match, width, height };
}

/** What the light would be if it changed evenly across the marked areas, in blocks of 8 pixels. */
function evenLight(rgb, marked, width, height) {
  const [w, h] = [Math.ceil(width / 8), Math.ceil(height / 8)];
  const known = new Float32Array(w * h * 3);
  const painted = new Float32Array(w * h * 3);
  const counts = new Float32Array(w * h);
  const all = new Float32Array(w * h);
  for (let i = 0; i < marked.length; i++) {
    const x = i % width;
    const j = (((i - x) / width) >> 3) * w + (x >> 3);
    all[j]++;
    if (!marked[i]) counts[j]++;
    for (let c = 0; c < 3; c++) {
      painted[j * 3 + c] += rgb[i * 3 + c];
      if (!marked[i]) known[j * 3 + c] += rgb[i * 3 + c];
    }
  }
  const unknown = new Uint8Array(w * h);
  const mean = [0, 0, 0];
  let blocks = 0;
  for (let j = 0; j < w * h; j++) {
    if (counts[j] < all[j] * 0.6) unknown[j] = 1;
    else blocks++;
    for (let c = 0; c < 3; c++) {
      painted[j * 3 + c] /= all[j];
      if (!unknown[j]) mean[c] += known[j * 3 + c] /= counts[j];
    }
  }
  for (let j = 0; j < w * h; j++) if (unknown[j]) for (let c = 0; c < 3; c++) known[j * 3 + c] = mean[c] / blocks;
  diffuse(known, unknown, w, h, 3, 300);
  const change = new Float32Array(w * h * 3);
  for (let j = 0; j < change.length; j++) change[j] = unknown[Math.floor(j / 3)] ? known[j] - painted[j] : 0;
  return (x, y, c) => {
    const [bx, by] = [Math.min(Math.max(x / 8 - 0.5, 0), w - 1.001), Math.min(Math.max(y / 8 - 0.5, 0), h - 1.001)];
    const [left, top] = [Math.floor(bx), Math.floor(by)];
    const [fx, fy] = [bx - left, by - top];
    const at = (px, py) => change[(py * w + px) * 3 + c];
    return (at(left, top) * (1 - fx) + at(left + 1, top) * fx) * (1 - fy) + (at(left, top + 1) * (1 - fx) + at(left + 1, top + 1) * fx) * fy;
  };
}

/**
 * `marked` pixels are replaced, `barred` ones stay but are never copied. `even` from 0 to 1 pulls the
 * light of what was painted towards that of its surroundings. Changes `image`.
 */
export function inpaint(image, marked, barred, even = 0) {
  let state = 7;
  const random = () => ((state = (state * 48271) % 2147483647) / 2147483647);
  const { width, height, data } = image;
  const full = { rgb: new Float32Array(width * height * 3), marked, barred, width, height };
  for (let i = 0; i < width * height; i++) for (let c = 0; c < 3; c++) full.rgb[i * 3 + c] = data[i * 4 + c];
  const levels = [full];
  while (levels.at(-1).height / 2 >= COARSEST) {
    const last = levels.at(-1);
    levels.push(shrink(last.rgb, last.marked, last.barred, last.width, last.height));
  }
  let seedMap = null;
  for (let l = levels.length - 1; l >= Math.log2(FINEST); l--) {
    const level = levels[l];
    const above = levels[l + 1];
    if (above) {
      for (let i = 0; i < level.marked.length; i++) {
        if (!level.marked[i]) continue;
        const x = i % level.width;
        const j = Math.min(((i - x) / level.width) >> 1, above.height - 1) * above.width + Math.min(x >> 1, above.width - 1);
        for (let c = 0; c < 3; c++) level.rgb[i * 3 + c] = above.rgb[j * 3 + c];
      }
    } else diffuse(level.rgb, level.marked, level.width, level.height, 3, 200);
    if (level.height < 40) continue;
    seedMap = patchFill(level, seedMap, random, l > 2 ? 8 : 5);
  }
  // Bring the half-size result up, then bend its colours until they meet the picture at every edge.
  const soft = levels[Math.log2(FINEST)];
  const at = (x, y, c) => soft.rgb[(Math.min(Math.max(y, 0), soft.height - 1) * soft.width + Math.min(Math.max(x, 0), soft.width - 1)) * 3 + c];
  const filled = new Float32Array(width * height * 3);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const [sx, sy] = [(x + 0.5) / FINEST - 0.5, (y + 0.5) / FINEST - 0.5];
      const [left, top] = [Math.floor(sx), Math.floor(sy)];
      const [fx, fy] = [sx - left, sy - top];
      for (let c = 0; c < 3; c++) filled[(y * width + x) * 3 + c] = (at(left, top, c) * (1 - fx) + at(left + 1, top, c) * fx) * (1 - fy) + (at(left, top + 1, c) * (1 - fx) + at(left + 1, top + 1, c) * fx) * fy;
    }
  }
  if (even > 0) {
    for (let i = 0; i < marked.length; i++) if (!marked[i]) for (let c = 0; c < 3; c++) filled[i * 3 + c] = data[i * 4 + c];
    const light = evenLight(filled, marked, width, height);
    for (let i = 0; i < marked.length; i++) if (marked[i]) for (let c = 0; c < 3; c++) filled[i * 3 + c] += even * light(i % width, Math.floor(i / width), c);
  }
  const bend = new Float32Array(width * height * 3);
  for (let i = 0; i < marked.length; i++) if (!marked[i]) for (let c = 0; c < 3; c++) bend[i * 3 + c] = Math.min(Math.max(data[i * 4 + c] - filled[i * 3 + c], -60), 60);
  diffuse(bend, marked, width, height, 3, 40);
  for (let i = 0; i < marked.length; i++) if (marked[i]) for (let c = 0; c < 3; c++) data[i * 4 + c] = filled[i * 3 + c] + bend[i * 3 + c];
}
