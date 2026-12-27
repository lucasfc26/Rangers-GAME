import { buffer, decay, finish, lowpass, mix, noise, pluck, RATE, render, reverb } from "./synth.mjs";

const TAU = Math.PI * 2;
const BPM = 126;
const BEAT = 60 / BPM;
const BARS = 16;
/** One chord per bar, as MIDI notes; D minor. */
const CHORDS = {
  Dm: [50, 57, 62, 65], C: [48, 55, 60, 64], Bb: [46, 53, 58, 62], F: [53, 57, 60, 65], Gm: [43, 50, 58, 62], A: [45, 52, 57, 61],
};
const PROGRESSION = ["Dm", "C", "Bb", "C", "Dm", "F", "C", "A", "Dm", "C", "Bb", "F", "Gm", "Dm", "A", "A"];
/** [beat, length in beats, MIDI note], beats counted from the start of the loop. */
const MELODY = [
  [0, 1.5, 74], [1.5, 0.5, 76], [2, 1, 77], [3, 1, 74], [4, 2, 72], [6, 1, 67], [7, 1, 72], [8, 1.5, 74], [9.5, 0.5, 72], [10, 1, 70], [11, 1, 65], [12, 3, 67],
  [16, 1.5, 74], [17.5, 0.5, 76], [18, 1, 77], [19, 1, 81], [20, 2, 79], [22, 1, 77], [23, 1, 76], [24, 1.5, 76], [25.5, 0.5, 74], [26, 1, 72], [27, 1, 76], [28, 3, 73],
  [32, 1, 81], [33, 1, 79], [34, 1, 77], [35, 1, 76], [36, 2, 79], [38, 1, 76], [39, 1, 72], [40, 1, 77], [41, 1, 76], [42, 1, 74], [43, 1, 70], [44, 3, 72],
  [48, 1.5, 70], [49.5, 0.5, 72], [50, 1, 74], [51, 1, 79], [52, 2, 77], [54, 2, 74], [56, 1, 76], [57, 1, 73], [58, 1, 69], [59, 1, 73], [60, 3.5, 74],
];

const hz = (midi) => 440 * 2 ** ((midi - 69) / 12);

function flute(note, seconds) {
  let breath = 0;
  return render(seconds + 0.12, (t) => {
    const envelope = Math.min(t / 0.05, 1) * Math.min(Math.max((seconds + 0.12 - t) / 0.12, 0), 1);
    const phase = TAU * hz(note) * t + 0.06 * Math.min(t * 3, 1) * Math.sin(TAU * 5.2 * t) * 4;
    breath += 0.3 * (noise() - breath);
    return (Math.sin(phase) + 0.28 * Math.sin(2 * phase) + 0.1 * Math.sin(3 * phase) + breath * 0.12) * envelope;
  });
}

function brass(note, seconds) {
  const raw = render(seconds + 0.15, (t) => {
    const envelope = Math.min(t / 0.03, 1) * Math.min(Math.max((seconds + 0.15 - t) / 0.15, 0), 1);
    const saw = (f) => ((f * t) % 1) * 2 - 1;
    return (saw(hz(note)) + saw(hz(note) * 1.004) + saw(hz(note) * 0.997)) * envelope * 0.33;
  });
  return lowpass(raw, (t) => 500 + 2200 * Math.min(t / 0.06, 1) * Math.exp(-t * 1.6), 0.9);
}

function tom(from) {
  let phase = 0;
  return render(0.4, (t) => {
    phase += (TAU * from * (0.7 + 0.3 * Math.exp(-t * 14))) / RATE;
    return Math.sin(phase) * decay(t, 0.13) + noise() * decay(t, 0.01) * 0.2;
  });
}

function loop(fill) {
  const track = buffer(BARS * 4 * BEAT);
  const add = (source, beat, gain) => mix(track, source, beat * BEAT, gain, true);
  fill(add);
  return track;
}
const eachBar = (visit) => PROGRESSION.forEach((name, bar) => visit(CHORDS[name], bar * 4));

/** Everything but the fight, which has its own file and tempo: fight.mjs. */
export const MUSIC = {
  /** Lute, soft bass and flute. Menus and the countdown. */
  music_calm: () =>
    finish(reverb(loop((add) => {
      eachBar((chord, at) => {
        [0, 2, 1, 3, 2, 1, 3, 2].forEach((voice, i) => add(pluck(1.1, hz(chord[voice] + 12), 0.45, 0.995), at + i / 2, 0.34));
        add(pluck(1.8, hz(chord[0] - 12 < 36 ? chord[0] : chord[0] - 12), 0.25, 0.998), at, 0.6);
        add(pluck(1.2, hz(chord[1]), 0.25, 0.997), at + 2, 0.4);
      });
      for (const [beat, length, note] of MELODY) add(flute(note, length * BEAT * 0.92), beat, 0.15);
    }), 0.28, true), 0.62),
  music_victory: () => fanfare([[0, 0.3, [62, 66, 69]], [0.33, 0.3, [62, 66, 69]], [0.66, 0.3, [62, 66, 69]], [1, 0.9, [66, 69, 74]], [2, 0.45, [67, 71, 76]], [2.5, 0.45, [69, 73, 78]], [3, 2.6, [66, 69, 74, 81]]], 0.8),
  music_defeat: () => fanfare([[0, 0.9, [62, 65, 69]], [1, 0.9, [60, 64, 67]], [2, 0.9, [58, 62, 65]], [3, 2.6, [50, 57, 61, 64]]], 0.55),
};

function fanfare(chords, gain) {
  const track = buffer(6.2 * BEAT + 1);
  for (const [beat, length, notes] of chords) {
    for (const note of notes) {
      mix(track, brass(note, length * BEAT), beat * BEAT, 0.5);
      mix(track, pluck(1.2, hz(note + 12), 0.6), beat * BEAT, 0.2);
    }
    mix(track, tom(92), beat * BEAT, 0.7);
  }
  return finish(reverb(track, 0.35), gain);
}
