import { bandpass, decay, finish, layer, lowpass, noise, pluck, RATE, render, reverb, sweep } from "./synth.mjs";

const TAU = Math.PI * 2;
const hiss = (seconds, envelope) => render(seconds, (t) => noise() * envelope(t));
const bump = (t, length) => Math.sin(Math.PI * Math.min(t / length, 1)) ** 2;
const thump = (from, to, time, seconds = time * 5) => sweep(seconds, from, to, time * 0.8, (t) => decay(t, time));
const whoosh = (seconds, from, to, q = 1.6) =>
  bandpass(hiss(seconds, (t) => bump(t, seconds)), (t) => from * (to / from) ** (t / seconds), q);
/** Something spinning through the air. */
const pulsing = (input, rate) => input.map((x, i) => x * (0.3 + 0.7 * Math.abs(Math.sin((TAU * rate * i) / RATE))));
/** Struck metal: inharmonic partials. */
const metal = (seconds, base, ratios, time) =>
  render(seconds, (t) => ratios.reduce((sum, r, i) => sum + Math.sin(TAU * base * r * t) * decay(t, time / (1 + i * 0.5)) * (1 - i * 0.12), 0));
/** Irregular ticks, for creaking wood and falling rubble. */
const crackle = (seconds, perSecond, envelope) => {
  let level = 0;
  return render(seconds, (t) => {
    if (Math.abs(noise()) < perSecond(t) / RATE) level = 1;
    level *= 0.985;
    return noise() * level * envelope(t);
  });
};
const notes = (list, step, seconds, bright = 0.7) =>
  layer(seconds, ...list.map((hz, i) => [pluck(seconds - i * step, hz, bright), i * step, 1]));

/** name → samples. Names are the ones SoundDirector plays. */
export const EFFECTS = {
  bow_draw: () =>
    finish(layer(1.1, [bandpass(crackle(1.1, (t) => 60 + 90 * t, (t) => 0.4 + 0.6 * t), (t) => 420 + 520 * t, 5), 0, 1], [sweep(1.1, 90, 170, 1.1, (t) => 0.16 * bump(t, 1.4)), 0, 1]), 0.4),
  arrow_shot: () =>
    finish(layer(0.5, [pluck(0.4, 196, 0.9, 0.985), 0, 1], [whoosh(0.28, 2600, 700), 0.01, 2.2], [thump(240, 110, 0.03, 0.2), 0, 0.6]), 0.75),
  arrow_wood: () =>
    finish(layer(0.35, [thump(300, 150, 0.045), 0, 1], [bandpass(hiss(0.2, (t) => decay(t, 0.02)), 1100, 2), 0, 1.6], [sweep(0.3, 420, 380, 0.3, (t) => decay(t, 0.06) * Math.sin(TAU * 34 * t)), 0.02, 0.5]), 0.7),
  arrow_stone: () =>
    finish(layer(0.4, [metal(0.35, 1850, [1, 1.52, 2.33, 3.1], 0.07), 0, 0.5], [bandpass(hiss(0.1, (t) => decay(t, 0.012)), 3800, 1.5), 0, 1.8], [thump(260, 170, 0.02, 0.1), 0, 0.5]), 0.6),
  arrow_player: () =>
    finish(layer(0.4, [thump(190, 70, 0.07), 0, 1.2], [bandpass(hiss(0.12, (t) => decay(t, 0.022)), 1500, 1), 0, 1.5], [pluck(0.2, 150, 0.9, 0.96), 0, 0.5]), 0.85, 1.6),
  hurt: () => finish(layer(0.35, [bandpass(render(0.3, (t) => Math.sign(Math.sin(TAU * (330 - 420 * t) * t)) * bump(t, 0.3)), (t) => 900 - 1200 * t, 2), 0, 1]), 0.5),
  arrow_pickup: () => finish(reverb(notes([587, 880], 0.055, 0.5), 0.15), 0.5),
  weapon_pickup: () => finish(reverb(layer(0.7, [notes([392, 587, 784], 0.05, 0.6), 0, 1], [metal(0.4, 1200, [1, 1.5, 2.4], 0.1), 0.02, 0.18]), 0.2), 0.55),
  returned: () => finish(reverb(layer(0.6, [sweep(0.4, 500, 1400, 0.3, (t) => bump(t, 0.4) * 0.5), 0, 1], [notes([1175, 1568], 0.08, 0.45), 0.1, 0.5]), 0.3), 0.35),
  block: () => finish(metal(0.4, 980, [1, 1.41, 2.2, 2.9], 0.09), 0.4),
  crate_warning: () => finish(reverb(layer(0.9, [notes([523, 659, 523, 659], 0.13, 0.85, 0.5), 0, 1]), 0.25), 0.4),
  crate_land: () => finish(layer(0.5, [thump(150, 60, 0.08), 0, 1.3], [lowpass(crackle(0.4, () => 260, (t) => decay(t, 0.1)), 1500), 0.02, 1.4], [bandpass(hiss(0.15, (t) => decay(t, 0.03)), 600, 1.5), 0, 1.4]), 0.75),
  crate_open: () =>
    finish(reverb(layer(1.0, [bandpass(crackle(0.3, () => 500, (t) => decay(t, 0.09)), 1300, 1.2), 0, 2.4], [thump(220, 100, 0.04), 0, 0.7], [notes([659, 784, 988, 1319], 0.06, 0.8), 0.08, 0.7]), 0.25), 0.65),
  throw_hammer: () => finish(layer(0.5, [whoosh(0.45, 260, 620, 1.4), 0, 1], [thump(120, 70, 0.06), 0, 0.3]), 0.65),
  throw_dagger: () => finish(layer(0.3, [whoosh(0.2, 2200, 4200, 2.4), 0, 1], [metal(0.2, 3100, [1, 1.6], 0.04), 0, 0.1]), 0.5),
  throw_sword: () => finish(layer(0.5, [metal(0.45, 1720, [1, 1.38, 2.1, 2.76, 3.9], 0.12), 0, 0.22], [whoosh(0.32, 900, 2400, 1.8), 0.02, 1]), 0.6),
  throw_axe: () => finish(pulsing(whoosh(0.6, 380, 900, 1.6), 7), 0.65),
  throw_bomb: () => finish(layer(0.6, [whoosh(0.3, 400, 800, 1.4), 0, 1], [bandpass(hiss(0.5, (t) => 0.25 * bump(t, 0.6)), 5000, 1), 0.05, 1]), 0.5),
  throw_boomerang: () => finish(pulsing(whoosh(0.7, 700, 1300, 2.2), 11), 0.55),
  throw_spear: () => finish(layer(0.45, [whoosh(0.4, 1500, 500, 2), 0, 1], [thump(180, 90, 0.04), 0, 0.3]), 0.6),
  axe_impact: () => finish(layer(0.5, [thump(230, 80, 0.07), 0, 1.2], [bandpass(crackle(0.25, () => 700, (t) => decay(t, 0.05)), 1700, 1.2), 0, 2], [metal(0.4, 740, [1, 1.7, 2.6], 0.08), 0, 0.22]), 0.8, 1.3),
  clang: () => finish(layer(0.5, [metal(0.45, 860, [1, 1.47, 2.09, 2.9, 3.7], 0.13), 0, 0.5], [thump(200, 120, 0.03), 0, 0.6]), 0.55),
  shatter: () => finish(layer(0.6, [bandpass(crackle(0.5, () => 900, (t) => decay(t, 0.11)), 3200, 1), 0, 2], [metal(0.4, 2100, [1, 1.33, 1.9, 2.7], 0.08), 0, 0.3]), 0.55),
  explosion: () =>
    finish(reverb(layer(1.6, [thump(110, 28, 0.28, 1.5), 0, 1.6], [lowpass(hiss(1.5, (t) => decay(t, 0.3)), (t) => 2600 * Math.exp(-t * 4) + 120), 0, 2.4], [lowpass(crackle(1.4, () => 160, (t) => decay(t, 0.4)), 900), 0.1, 1.4]), 0.25), 0.95, 2),
  meteor: () => finish(layer(1.25, [sweep(1.25, 1500, 260, 1.25, (t) => 0.35 * bump(t, 1.6)), 0, 1], [bandpass(hiss(1.25, (t) => bump(t, 1.7)), (t) => 1700 - 1000 * t, 2), 0, 0.8]), 0.4),
  crack: () => finish(layer(0.3, [bandpass(crackle(0.25, () => 420, (t) => decay(t, 0.06)), 1500, 1.1), 0, 2], [thump(170, 90, 0.02, 0.1), 0, 0.5]), 0.5),
  collapse: () =>
    finish(layer(0.9, [lowpass(crackle(0.9, (t) => 420 * Math.exp(-t * 2), (t) => decay(t, 0.3)), 1300), 0, 2.2], [lowpass(hiss(0.8, (t) => decay(t, 0.16)), 420), 0, 1.6], [thump(95, 45, 0.12), 0, 0.9]), 0.75, 1.3),
  quake: () => finish(lowpass(hiss(1.0, (t) => bump(t, 1.0)), (t) => 90 + 40 * Math.sin(t * 40), 1.4), 0.8, 1.6),
  hazard: () => finish(reverb(render(1.3, (t) => { const n = t % 0.65; const hz = n < 0.3 ? 233 : 311; return n < 0.58 ? (((hz * t) % 1) - 0.5 + (((hz * 1.006 * t) % 1) - 0.5)) * Math.min(n / 0.03, 1) * Math.min((0.58 - n) / 0.05, 1) : 0; }).map(((s) => (x) => (s += 0.22 * (x - s)))(0)), 0.3), 0.5),
  wind: () => finish(bandpass(hiss(4, (t) => 0.25 + bump(t, 4)), (t) => 520 + 260 * Math.sin(t * 2.1) + 120 * Math.sin(t * 5), 1.3), 0.45),
  low_gravity: () => finish(reverb(render(1.6, (t) => Math.sin(TAU * (330 + 220 * t) * t + 3 * Math.sin(TAU * 6 * t)) * bump(t, 1.6)), 0.5), 0.35),
  jump: () => finish(layer(0.2, [sweep(0.18, 260, 520, 0.12, (t) => decay(t, 0.06, 0.008)), 0, 0.8], [whoosh(0.14, 700, 1500), 0, 0.6]), 0.3),
  double_jump: () => finish(layer(0.3, [sweep(0.26, 380, 880, 0.16, (t) => decay(t, 0.09, 0.008)), 0, 0.8], [whoosh(0.2, 1100, 2600), 0, 0.8]), 0.35),
  land: () => finish(layer(0.2, [thump(130, 70, 0.03), 0, 1], [lowpass(hiss(0.1, (t) => decay(t, 0.02)), 900), 0, 0.9]), 0.35),
  eliminated: () => finish(reverb(layer(1.1, [sweep(0.7, 740, 130, 0.6, (t) => 0.7 * bump(t, 0.8)), 0, 1], [thump(120, 40, 0.12), 0.5, 1.2], [notes([294, 220], 0.12, 0.6), 0.5, 0.5]), 0.25), 0.7),
  click: () => finish(layer(0.09, [thump(620, 380, 0.012, 0.08), 0, 1], [bandpass(hiss(0.04, (t) => decay(t, 0.006)), 2400, 1.5), 0, 0.7]), 0.4),
  ready: () => finish(reverb(notes([523, 784], 0.07, 0.4), 0.15), 0.45),
  countdown: () => finish(layer(0.3, [pluck(0.28, 440, 0.8, 0.99), 0, 1], [thump(220, 180, 0.04), 0, 0.5]), 0.5),
  go: () => finish(reverb(layer(0.9, [notes([587, 740, 880, 1175], 0.02, 0.8, 0.9), 0, 1], [thump(160, 60, 0.1), 0, 0.8]), 0.25), 0.7),
};
