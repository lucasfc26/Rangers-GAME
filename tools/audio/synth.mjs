/** Small offline synthesizer: every sound in the game is generated, so there are no licences to track. */

export const RATE = 32000;
const TAU = Math.PI * 2;

/** Repeatable noise, so regenerating gives identical files. */
let noiseState = 1;
export function seedNoise(seed) {
  noiseState = seed;
}
export function noise() {
  noiseState = (noiseState * 48271) % 2147483647;
  return (noiseState / 2147483647) * 2 - 1;
}

export const buffer = (seconds) => new Float32Array(Math.round(seconds * RATE));

/** Fills a new buffer from a function of time in seconds. */
export function render(seconds, sample) {
  const out = buffer(seconds);
  for (let i = 0; i < out.length; i++) out[i] = sample(i / RATE, i);
  return out;
}

/** Attack and exponential decay. */
export const decay = (t, time, attack = 0.002) => Math.min(t / attack, 1) * Math.exp(-t / time);

/** Sine whose frequency glides exponentially from `from` to `to` over `time`. */
export function sweep(seconds, from, to, time, envelope) {
  let phase = 0;
  return render(seconds, (t) => {
    phase += (TAU * from * (to / from) ** Math.min(t / time, 1)) / RATE;
    return Math.sin(phase) * envelope(t);
  });
}

/** Resonant band-pass (state-variable filter); cutoff may be a function of time. */
export function bandpass(input, cutoff, q = 2, mode = "band") {
  const out = new Float32Array(input.length);
  let low = 0;
  let band = 0;
  for (let i = 0; i < input.length; i++) {
    const hz = typeof cutoff === "function" ? cutoff(i / RATE) : cutoff;
    const f = 2 * Math.sin((Math.PI * Math.min(hz, RATE / 6.5)) / RATE);
    low += f * band;
    const high = input[i] - low - band / q;
    band += f * high;
    out[i] = mode === "low" ? low : mode === "high" ? high : band;
  }
  return out;
}
export const lowpass = (input, cutoff, q = 0.8) => bandpass(input, cutoff, q, "low");

/** Plucked string (Karplus-Strong). `bright` from 0 to 1. */
export function pluck(seconds, hz, bright = 0.6, sustain = 0.996) {
  const period = RATE / hz;
  const size = Math.floor(period);
  const line = new Float32Array(size + 1);
  let last = 0;
  for (let i = 0; i <= size; i++) {
    last = last * (1 - bright) + noise() * bright;
    line[i] = last;
  }
  const out = buffer(seconds);
  let at = 0;
  const fraction = period - size;
  for (let i = 0; i < out.length; i++) {
    const next = (at + 1) % size;
    const value = line[at] * (1 - fraction * 0.5) + line[next] * fraction * 0.5;
    out[i] = value;
    line[at] = (line[at] + line[next]) * 0.5 * sustain;
    at = next;
  }
  const fade = Math.min(out.length, RATE * 0.02);
  for (let i = 0; i < fade; i++) out[out.length - 1 - i] *= i / fade;
  return out;
}

/** Adds `source` into `target` from `at` seconds on; `wrap` folds tails back for seamless loops. */
export function mix(target, source, at = 0, gain = 1, wrap = false) {
  const start = Math.round(at * RATE);
  for (let i = 0; i < source.length; i++) {
    let index = start + i;
    if (index >= target.length) {
      if (!wrap) break;
      index %= target.length;
    }
    target[index] += source[i] * gain;
  }
  return target;
}

export function layer(seconds, ...parts) {
  const out = buffer(seconds);
  for (const [source, at = 0, gain = 1] of parts) mix(out, source, at, gain);
  return out;
}

/** Simple room: parallel combs into two all-passes. Loops keep their tail when `wrap` is set. */
export function reverb(input, amount = 0.25, wrap = false) {
  const wet = new Float32Array(input.length);
  const passes = wrap ? 2 : 1;
  for (const [delay, feedback] of [[1423, 0.8], [1777, 0.78], [2011, 0.76], [2311, 0.74]]) {
    const line = new Float32Array(delay);
    let damp = 0;
    for (let i = 0; i < input.length * passes; i++) {
      const at = i % delay;
      const value = line[at];
      damp = damp * 0.35 + value * 0.65;
      line[at] = input[i % input.length] + damp * feedback;
      if (i >= input.length * (passes - 1)) wet[i % input.length] += value * 0.25;
    }
  }
  for (const delay of [347, 113]) {
    const line = new Float32Array(delay);
    for (let i = 0; i < wet.length; i++) {
      const at = i % delay;
      const delayed = line[at];
      const value = wet[i] - delayed * 0.5;
      line[at] = value;
      wet[i] = delayed + value * 0.5;
    }
  }
  return input.map((dry, i) => dry + wet[i] * amount);
}

/** Scales to a peak level with gentle saturation. */
export function finish(input, peak = 0.85, drive = 1) {
  const driven = input.map((x) => Math.tanh(x * drive));
  const loudest = driven.reduce((max, x) => Math.max(max, Math.abs(x)), 1e-6);
  return driven.map((x) => (x / loudest) * peak);
}

/** 16-bit mono WAV. */
export function toWav(samples) {
  const bytes = Buffer.alloc(44 + samples.length * 2);
  bytes.write("RIFF", 0);
  bytes.writeUInt32LE(36 + samples.length * 2, 4);
  bytes.write("WAVEfmt ", 8);
  bytes.writeUInt32LE(16, 16);
  bytes.writeUInt16LE(1, 20);
  bytes.writeUInt16LE(1, 22);
  bytes.writeUInt32LE(RATE, 24);
  bytes.writeUInt32LE(RATE * 2, 28);
  bytes.writeUInt16LE(2, 32);
  bytes.writeUInt16LE(16, 34);
  bytes.write("data", 36);
  bytes.writeUInt32LE(samples.length * 2, 40);
  samples.forEach((x, i) => bytes.writeInt16LE(Math.round(Math.max(-1, Math.min(1, x)) * 32767), 44 + i * 2));
  return bytes;
}
