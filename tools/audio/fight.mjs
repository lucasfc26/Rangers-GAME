import { bandpass, buffer, decay, finish, lowpass, mix, noise, RATE, render, reverb } from "./synth.mjs";

/** The music of a fight: a medieval feast played far too fast. Two layers of the same 32 bars. */
const TAU = Math.PI * 2;
const BPM = 176;
const BEAT = 60 / BPM;
const hz = (midi) => 440 * 2 ** ((midi - 69) / 12);

/** Bass note first, then the voices of the off-beat chords. */
const CHORDS = {
  Dm: [38, 62, 65, 69], Gm: [43, 62, 67, 70], A: [45, 61, 64, 69], Bb: [46, 62, 65, 70], F: [41, 60, 65, 69], C: [48, 60, 64, 67],
};
/**
 * [chords, melody] per bar. A bar has eight eighths: a note, "-" to hold it, "." for silence, or two
 * sixteenths joined by "+". Two chords share a bar in halves.
 */
const TUNE = [
  ["Dm", "D5 A4 D5 E5 F5 E5 D5 F5"], ["Dm", "A5 - F5 A5 G5 F5 E5 D5"], ["Gm", "Bb5 - G5 Bb5 A5 G5 F5 G5"], ["A", "A5 G#5 A5 Bb5 A5 G5 F5 E5"],
  ["Dm", "D5 A4 D5 E5 F5 E5 D5 F5"], ["Bb", "D6 - Bb5 D6 C6 Bb5 A5 G5"], ["Gm A", "A5 Bb5 A5 G5 F5 E5 C#5 E5"], ["Dm", "D5 - D5+D5 D5 D5 . A5 ."],
];
const FEAST = [
  ["F", "C6 - A5 . F5 G5 A5 C6"], ["C", "Bb5 A5 G5 . E5 F5 G5 Bb5"], ["Dm", "A5 - F5 . D5 E5 F5 A5"], ["Bb", "G5 F5 D5 . F5 G5 A5 Bb5"],
  ["F", "C6 - A5 . C6+D6 C6 A5 F5"], ["C", "G5 A5 Bb5 C6 D6 C6 Bb5 G5"], ["Bb", "F5 D5 F5 Bb5 D6 Bb5 F5 Bb5"], ["A", "C#6 . A5 . E5 . C#5 ."],
];
const CHASE = [
  ["Dm", "D5 . . D5 . . F5 ."], ["Dm", "A5+G#5 A5+G#5 A5 F5 D5 . . ."], ["Gm", "G5 . . G5 . . Bb5 ."], ["Gm", "D6+C#6 D6+C#6 D6 Bb5 G5 . . ."],
  ["Bb", "D5 F5 Bb5 F5 D5 F5 Bb5 D6"], ["A", "C#5 E5 A5 E5 C#5 E5 A5 C#6"], ["A", "A4 Bb4 B4 C5 C#5 D5 D#5 E5"], ["A", "F5+F#5 G5+G#5 A5 A5 A5 . A5 ."],
];
const SONG = [...TUNE, ...TUNE, ...FEAST, ...CHASE];
const [REPEAT, PARTY, HUNT] = [8, 16, 24];

const midi = (name) => {
  const [, letter, sharp, octave] = /^([A-G])([#b]?)(\d)$/.exec(name);
  return { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 }[letter] + (sharp === "#" ? 1 : sharp === "b" ? -1 : 0) + (Number(octave) + 1) * 12;
};

/** [beat, length in beats, MIDI note] of the whole song. */
const MELODY = SONG.flatMap(([, line], bar) => {
  const notes = [];
  line.split(" ").forEach((slot, i) => {
    if (slot === "-") notes.at(-1)[1] += 0.5;
    else if (slot !== ".") slot.split("+").forEach((name, half, all) => notes.push([bar * 4 + i / 2 + half / 4, 0.5 / all.length, midi(name)]));
  });
  return notes;
});

/** Sawtooth without the harsh mirror tones a plain one has at high notes. */
function saw(phase, step) {
  const at = phase - Math.floor(phase);
  let value = at * 2 - 1;
  if (at < step) value -= 2 * (at / step) - (at / step) ** 2 - 1;
  else if (at > 1 - step) value -= ((at - 1) / step) ** 2 + 2 * ((at - 1) / step) + 1;
  return value;
}
const gate = (t, seconds, attack, release) => Math.min(t / attack, 1) * Math.min(Math.max((seconds - t) / release, 0), 1);

/** Two slightly different fiddles, a hollow and a bright one. */
function fiddle(note, seconds) {
  const step = hz(note) / RATE;
  return lowpass(render(seconds, (t, i) => {
    const phase = i * step + 0.012 * Math.sin(TAU * 6.5 * t) * Math.min(t * 6, 1) * (hz(note) / 440);
    const hollow = saw(phase, step) - saw(phase + 0.36, step);
    return (hollow * 0.6 + saw(phase * 1.005, step) * 0.5) * gate(t, seconds, 0.006, 0.03) * (0.75 + 0.25 * Math.exp(-t * 14));
  }), 4200);
}
function xylophone(note) {
  const f = hz(note);
  return render(0.28, (t) => Math.sin(TAU * f * t) * decay(t, 0.07, 0.001) + 0.4 * Math.sin(TAU * f * 3.93 * t) * decay(t, 0.018, 0.001));
}
/** Short and round, with a knock at the start. */
function bass(note, seconds) {
  const step = hz(note) / RATE;
  return lowpass(render(seconds, (t, i) => (saw(i * step, step) + 0.8 * Math.sin(TAU * i * step)) * gate(t, seconds, 0.003, 0.03)), (t) => 260 + 1500 * Math.exp(-t * 22), 1.1);
}
function horns(notes, seconds) {
  const raw = render(seconds, (t, i) => {
    let sum = 0;
    for (const note of notes) for (const tuning of [1, 1.006]) sum += saw((i * hz(note) * tuning) / RATE, hz(note) / RATE);
    return (sum / notes.length) * gate(t, seconds, 0.008, 0.04);
  });
  return lowpass(raw, (t) => 900 + 2600 * Math.exp(-t * 9), 0.9);
}
function kick() {
  let phase = 0;
  return render(0.22, (t) => {
    phase += (TAU * (50 + 170 * Math.exp(-t * 45))) / RATE;
    return Math.sin(phase) * decay(t, 0.075) + noise() * decay(t, 0.003) * 0.3;
  });
}
function snare() {
  const rattle = bandpass(render(0.18, (t) => noise() * decay(t, 0.045)), 2600, 0.7);
  return rattle.map((x, i) => x * 1.1 + Math.sin(TAU * 205 * (i / RATE)) * decay(i / RATE, 0.035) * 0.7);
}
const hat = () => bandpass(render(0.06, (t) => noise() * decay(t, 0.012, 0.001)), 4800, 1, "high");
const crash = () => bandpass(render(1.4, (t) => noise() * decay(t, 0.4, 0.002)), 4300, 0.7, "high");
function tom(from) {
  let phase = 0;
  return render(0.25, (t) => {
    phase += (TAU * from * (0.65 + 0.35 * Math.exp(-t * 18))) / RATE;
    return Math.sin(phase) * decay(t, 0.09);
  });
}
function whistle(from, to, seconds) {
  let phase = 0;
  return render(seconds, (t) => {
    phase += (TAU * from * (to / from) ** (t / seconds)) / RATE;
    return Math.sin(phase + 0.25 * Math.sin(TAU * 9 * t)) * gate(t, seconds, 0.02, 0.05);
  });
}

function song(fill) {
  const track = buffer(SONG.length * 4 * BEAT);
  fill((source, beat, gain) => mix(track, source, beat * BEAT, gain, true));
  return track;
}
/** Calls back twice per bar, with the chord of that half. */
const eachHalf = (visit) => SONG.forEach(([names], bar) => {
  const chords = names.split(" ");
  for (const half of [0, 1]) visit(CHORDS[chords[half] ?? chords[0]], bar * 4 + half * 2, bar, half);
});

export const FIGHT = {
  /** Starts with the fight. */
  music_combat: () =>
    finish(reverb(song((add) => {
      for (const [beat, length, note] of MELODY) {
        const bar = Math.floor(beat / 4);
        add(fiddle(note, length * BEAT * 0.94), beat, 0.46);
        if (bar >= REPEAT) add(xylophone(note + 12), beat, 0.36);
      }
      eachHalf(([root, ...voices], at, bar) => {
        const stops = bar >= HUNT && bar < HUNT + 4;
        const low = root > 45 ? root - 12 : root;
        [0, 7, 12, 7].forEach((step, i) => {
          if (!stops || i % 2 === 0) add(bass(low + step, BEAT * 0.42), at + i / 2, 0.5);
        });
        for (const beat of stops ? [0, 1.5] : [0.5, 1.5]) add(horns(voices, BEAT * (bar >= PARTY && bar < HUNT ? 0.42 : 0.28)), at + beat, 0.4);
      });
      const [k, s, h, c] = [kick(), snare(), hat(), crash()];
      SONG.forEach((_, bar) => {
        const at = bar * 4;
        const last = bar % 8 === 7;
        if (bar % 8 === 0) add(c, at, 0.16);
        if (bar >= HUNT + 6) {
          // A roll that grows into the first bar again.
          for (let i = 0; i < 16; i++) add(s, at + i / 4, 0.18 + 0.014 * (i + (bar - HUNT - 6) * 16));
          for (let i = 0; i < 4; i++) add(k, at + i, 0.8);
          return;
        }
        for (const beat of bar >= PARTY ? [0, 1, 2, 3] : [0, 1.5, 2, 2.5]) add(k, at + beat, 0.75);
        for (const beat of last ? [1, 2.5, 3, 3.25, 3.5, 3.75] : [1, 3]) add(s, at + beat, 0.55);
        for (const beat of last ? [] : [1.75, 3.75]) add(s, at + beat, 0.15);
        for (let i = 0; i < 16; i++) add(h, at + i / 4, i % 4 === 2 ? 0.2 : i % 2 === 0 ? 0.12 : 0.06);
        if (last) [190, 165, 140, 115].forEach((from, i) => add(tom(from), at + 3 + i / 4, 0.6));
      });
      add(whistle(500, 1700, BEAT * 1.4), HUNT * 4 + 6.5, 0.16);
      add(whistle(1700, 450, BEAT * 1.4), HUNT * 4 + 14.5, 0.16);
      add(whistle(400, 2000, BEAT * 3), HUNT * 4 + 28, 0.1);
    }), 0.1, true), 0.62, 1.15),
  /** Added for the last two standing, while SoundDirector also speeds everything up. */
  music_drama: () =>
    finish(reverb(song((add) => {
      for (const [beat, length, note] of MELODY) add(horns([note - 12], length * BEAT * 0.9), beat, 0.4);
      eachHalf(([root, ...voices], at) => {
        for (let i = 0; i < 8; i++) add(xylophone(voices[[2, 1, 0, 1][i % 4]] + 24), at + i / 4, 0.2);
        for (const beat of [0, 0.75, 1.5]) add(horns([root, root + 12], BEAT * 0.35), at + beat, 0.4);
      });
      const [low, high, h] = [tom(88), tom(120), hat()];
      for (let i = 0; i < SONG.length * 16; i++) {
        if (i % 8 !== 7) add(i % 8 === 3 || i % 8 === 6 ? high : low, i / 4, i % 4 === 0 ? 0.55 : 0.24);
        if (i % 4 === 2) add(h, i / 4, 0.18);
      }
    }), 0.14, true), 0.38, 1.1),
};
