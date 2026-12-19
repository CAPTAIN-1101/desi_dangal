#!/usr/bin/env python3
"""DESI DANGAL — original sound synthesis.

Generates every .wav in assets/audio/ from scratch using only the Python
standard library (wave, math, random, struct, os). No samples, no external
audio: every sound is synthesized math (oscillators + filtered noise).

Format: 22050 Hz, mono, 16-bit PCM.
Deterministic: fixed random seed, so re-running produces identical files.

Usage:  python3 tool/generate_audio.py
"""

import math
import os
import random
import struct
import wave

SR = 22050  # sample rate (Hz)
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "..", "assets", "audio")

rng = random.Random(20261219)  # deterministic seed


# --------------------------------------------------------------------------
# Small DSP helpers
# --------------------------------------------------------------------------

def n_samples(seconds):
    return int(round(seconds * SR))


def silence(seconds):
    return [0.0] * n_samples(seconds)


def env_decay(t, attack=0.003, decay=0.15):
    """Fast attack, exponential decay envelope at time t (seconds)."""
    if t < attack:
        return t / attack if attack > 0 else 1.0
    return math.exp(-(t - attack) / decay)


def env_adsr(t, dur, attack=0.01, release=0.08):
    """Trapezoid-ish envelope: attack, sustain, release at the tail."""
    if t < attack:
        return t / attack
    if t > dur - release:
        return max(0.0, (dur - t) / release)
    return 1.0


class OnePole:
    """Simple one-pole low-pass filter."""

    def __init__(self, cutoff_hz):
        self.a = 1.0 - math.exp(-2.0 * math.pi * cutoff_hz / SR)
        self.y = 0.0

    def process(self, x):
        self.y += self.a * (x - self.y)
        return self.y


def lowpass(samples, cutoff_hz):
    f = OnePole(cutoff_hz)
    return [f.process(s) for s in samples]


def highpass(samples, cutoff_hz):
    lp = lowpass(samples, cutoff_hz)
    return [s - l for s, l in zip(samples, lp)]


def bandpass(samples, lo_hz, hi_hz):
    return lowpass(highpass(samples, lo_hz), hi_hz)


def noise(seconds):
    return [rng.uniform(-1.0, 1.0) for _ in range(n_samples(seconds))]


def sine_sweep(seconds, f0, f1, curve=1.0):
    """Sine whose frequency glides f0 -> f1 (curve>1 = slower start)."""
    out = []
    phase = 0.0
    total = n_samples(seconds)
    for i in range(total):
        p = i / max(1, total - 1)
        freq = f0 + (f1 - f0) * (p ** curve)
        phase += 2.0 * math.pi * freq / SR
        out.append(math.sin(phase))
    return out


def tone(seconds, freq, harmonics=((1, 1.0),), glide_to=None):
    """Harmonic tone; harmonics = ((multiple, amplitude), ...)."""
    out = []
    phase = 0.0
    total = n_samples(seconds)
    for i in range(total):
        p = i / max(1, total - 1)
        f = freq if glide_to is None else freq + (glide_to - freq) * p
        phase += 2.0 * math.pi * f / SR
        out.append(sum(amp * math.sin(phase * mult)
                       for mult, amp in harmonics))
    return out


def mix(*tracks):
    """Sum tracks (zero-padded to the longest)."""
    length = max(len(t) for t in tracks)
    out = [0.0] * length
    for track in tracks:
        for i, s in enumerate(track):
            out[i] += s
    return out


def place(buffer, clip, start_seconds):
    """Add clip into buffer at start_seconds, wrapping around the end.

    Wrap-around placement is what makes the music loop seamless: reverb /
    decay tails that run past the end re-enter at the start.
    """
    start = n_samples(start_seconds)
    for i, s in enumerate(clip):
        buffer[(start + i) % len(buffer)] += s


def scale(samples, gain):
    return [s * gain for s in samples]


def apply_env(samples, fn):
    return [s * fn(i / SR) for i, s in enumerate(samples)]


def fade_edges(samples, fade_ms=4.0):
    """Tiny fades at both ends to avoid clicks (not used for the loop)."""
    n = min(n_samples(fade_ms / 1000.0), len(samples) // 2)
    out = list(samples)
    for i in range(n):
        g = i / n
        out[i] *= g
        out[-1 - i] *= g
    return out


def normalize(samples, peak=0.85):
    m = max((abs(s) for s in samples), default=0.0)
    if m <= 0:
        return samples
    g = peak / m
    return [s * g for s in samples]


def soft_clip(samples, drive=1.4):
    return [math.tanh(s * drive) / math.tanh(drive) for s in samples]


# --------------------------------------------------------------------------
# Individual sound effects (all original, synthesized)
# --------------------------------------------------------------------------

def sfx_punch():
    dur = 0.20
    thump = apply_env(sine_sweep(dur, 160, 55, curve=0.6),
                      lambda t: env_decay(t, 0.002, 0.045))
    smack = apply_env(lowpass(noise(dur), 1800),
                      lambda t: env_decay(t, 0.001, 0.018))
    body = apply_env(tone(dur, 320, ((1, 0.5), (2, 0.25))),
                     lambda t: env_decay(t, 0.002, 0.03))
    return fade_edges(normalize(mix(scale(thump, 1.0), scale(smack, 0.55),
                                    scale(body, 0.35)), 0.9))


def sfx_kick():
    dur = 0.28
    thump = apply_env(sine_sweep(dur, 120, 42, curve=0.6),
                      lambda t: env_decay(t, 0.002, 0.07))
    smack = apply_env(lowpass(noise(dur), 1200),
                      lambda t: env_decay(t, 0.001, 0.025))
    sub = apply_env(sine_sweep(dur, 70, 38),
                    lambda t: env_decay(t, 0.004, 0.09))
    return fade_edges(normalize(mix(thump, scale(smack, 0.5),
                                    scale(sub, 0.7)), 0.92))


def sfx_whiff():
    dur = 0.24
    # Band-passed noise whose centre sweeps down: a classic "swing" whoosh.
    raw = noise(dur)
    out = []
    lp = OnePole(3000)
    hp_lp = OnePole(400)
    for i, s in enumerate(raw):
        p = i / len(raw)
        lp.a = 1.0 - math.exp(-2.0 * math.pi * (3200 - 2400 * p) / SR)
        hp_lp.a = 1.0 - math.exp(-2.0 * math.pi * (900 - 600 * p) / SR)
        band = lp.process(s) - hp_lp.process(s)
        out.append(band * math.sin(math.pi * p) ** 1.5)
    return fade_edges(normalize(out, 0.55))


def sfx_block():
    dur = 0.18
    # Bright metallic "tink": inharmonic partials, fast decay.
    partials = ((1, 1.0), (2.76, 0.55), (5.4, 0.3), (8.9, 0.15))
    ring = apply_env(tone(dur, 740, partials),
                     lambda t: env_decay(t, 0.001, 0.045))
    tick = apply_env(highpass(noise(dur), 3000),
                     lambda t: env_decay(t, 0.001, 0.008))
    thud = apply_env(sine_sweep(dur, 200, 90),
                     lambda t: env_decay(t, 0.002, 0.03))
    return fade_edges(normalize(mix(ring, scale(tick, 0.4),
                                    scale(thud, 0.5)), 0.8))


def sfx_jump():
    dur = 0.26
    # Springy rising "boing"-lite: sine sweep up with a soft harmonic.
    body = sine_sweep(dur, 280, 720, curve=0.7)
    harm = sine_sweep(dur, 560, 1440, curve=0.7)
    out = apply_env(mix(body, scale(harm, 0.25)),
                    lambda t: env_adsr(t, dur, 0.015, 0.09))
    air = apply_env(bandpass(noise(dur), 600, 2400),
                    lambda t: math.sin(math.pi * t / dur) * 0.25)
    return fade_edges(normalize(mix(out, air), 0.6))


def sfx_land():
    dur = 0.20
    thud = apply_env(sine_sweep(dur, 110, 45, curve=0.6),
                     lambda t: env_decay(t, 0.002, 0.05))
    dust = apply_env(lowpass(noise(dur), 700),
                     lambda t: env_decay(t, 0.003, 0.04))
    return fade_edges(normalize(mix(thud, scale(dust, 0.6)), 0.85))


def sfx_grab():
    dur = 0.22
    # Cloth rustle + two short grip thumps.
    rustle = apply_env(bandpass(noise(dur), 500, 2600),
                       lambda t: env_adsr(t, dur, 0.02, 0.08) * 0.7)
    buf = mix(rustle)
    for start, freq in ((0.02, 170), (0.11, 140)):
        thump = apply_env(sine_sweep(0.1, freq, freq * 0.55),
                          lambda t: env_decay(t, 0.002, 0.03))
        place(buf, scale(thump, 0.8), start)
    return fade_edges(normalize(buf, 0.75))


def sfx_throw():
    dur = 0.50
    # Long descending whoosh, then the landing thud near the end.
    raw = noise(dur)
    out = []
    lp = OnePole(2600)
    hp_lp = OnePole(500)
    for i, s in enumerate(raw):
        p = i / len(raw)
        sweep = math.sin(math.pi * min(1.0, p / 0.78))
        lp.a = 1.0 - math.exp(-2.0 * math.pi * (900 + 2200 * sweep) / SR)
        hp_lp.a = 1.0 - math.exp(-2.0 * math.pi * (300 + 700 * sweep) / SR)
        out.append((lp.process(s) - hp_lp.process(s)) * sweep)
    thud = apply_env(sine_sweep(0.16, 130, 45, curve=0.6),
                     lambda t: env_decay(t, 0.002, 0.055))
    dust = apply_env(lowpass(noise(0.16), 800),
                     lambda t: env_decay(t, 0.003, 0.045))
    place(out, mix(thud, scale(dust, 0.6)), 0.33)
    return fade_edges(normalize(out, 0.9))


def sfx_hurt():
    dur = 0.24
    # Pitched buzz burst (synth "grunt", not a voice): saw-ish harmonics
    # gliding down through a low-pass, with a rough amplitude wobble.
    buzz = tone(dur, 190, ((1, 1.0), (2, 0.6), (3, 0.4), (4, 0.25),
                           (5, 0.15)), glide_to=115)
    buzz = lowpass(buzz, 900)
    out = []
    for i, s in enumerate(buzz):
        t = i / SR
        wobble = 0.75 + 0.25 * math.sin(2.0 * math.pi * 55 * t)
        out.append(s * wobble * env_adsr(t, dur, 0.012, 0.09))
    smack = apply_env(lowpass(noise(dur), 1500),
                      lambda t: env_decay(t, 0.001, 0.02))
    return fade_edges(normalize(mix(out, scale(smack, 0.35)), 0.8))


def sfx_super_charge():
    dur = 0.95
    rise = sine_sweep(dur, 180, 1250, curve=1.6)
    shimmer = sine_sweep(dur, 360, 2500, curve=1.6)
    fifth = sine_sweep(dur, 270, 1875, curve=1.6)
    out = []
    for i in range(len(rise)):
        t = i / SR
        p = t / dur
        tremolo = 0.8 + 0.2 * math.sin(2.0 * math.pi * (6 + 26 * p) * t)
        gain = (p ** 1.5) * tremolo
        out.append((rise[i] + 0.45 * shimmer[i] + 0.35 * fifth[i]) * gain)
    air = apply_env(bandpass(noise(dur), 900, 4200),
                    lambda t: (t / dur) ** 2 * 0.35)
    return fade_edges(normalize(mix(out, air), 0.8), fade_ms=10)


def sfx_super_blast():
    dur = 0.85
    boom = apply_env(sine_sweep(dur, 110, 32, curve=0.5),
                     lambda t: env_decay(t, 0.003, 0.22))
    raw = noise(dur)
    blast = []
    lp = OnePole(6000)
    for i, s in enumerate(raw):
        p = i / len(raw)
        lp.a = 1.0 - math.exp(-2.0 * math.pi * (6500 - 5800 * p) / SR)
        blast.append(lp.process(s) * env_decay(i / SR, 0.002, 0.16))
    crackle = apply_env(highpass(noise(dur), 2500),
                        lambda t: env_decay(t, 0.001, 0.05) * 0.5)
    zap = apply_env(sine_sweep(0.3, 1600, 220, curve=0.6),
                    lambda t: env_decay(t, 0.002, 0.07))
    out = mix(scale(boom, 1.0), scale(blast, 0.9), crackle,
              scale(zap, 0.35))
    return fade_edges(normalize(soft_clip(out, 1.6), 0.95))


def _bell_strike(dur=1.1, base=587.33):
    partials = ((1, 1.0), (2.02, 0.6), (2.74, 0.4), (3.76, 0.25),
                (5.43, 0.12))
    return apply_env(tone(dur, base, partials),
                     lambda t: env_decay(t, 0.001, 0.32))


def sfx_ko_bell():
    dur = 1.9
    buf = silence(dur)
    for start in (0.0, 0.38, 0.76):  # ding... ding... ding!
        place(buf, _bell_strike(), start)
    return fade_edges(normalize(buf, 0.85), fade_ms=12)


def _dhol_hit(low=True):
    """Dhol-like drum: pitched membrane thump + skin slap."""
    if low:  # bass side ("dha")
        dur = 0.34
        body = apply_env(sine_sweep(dur, 150, 68, curve=0.55),
                         lambda t: env_decay(t, 0.002, 0.085))
        ring = apply_env(tone(dur, 196, ((1, 0.5), (1.5, 0.28),
                                         (2.2, 0.15))),
                         lambda t: env_decay(t, 0.002, 0.06))
        slap = apply_env(bandpass(noise(dur), 700, 3200),
                         lambda t: env_decay(t, 0.001, 0.02))
        return mix(body, ring, scale(slap, 0.5))
    # treble side ("na / tin"): bright, short, pitched slap
    dur = 0.18
    body = apply_env(sine_sweep(dur, 420, 300, curve=0.6),
                     lambda t: env_decay(t, 0.001, 0.035))
    ring = apply_env(tone(dur, 630, ((1, 0.45), (1.47, 0.25))),
                     lambda t: env_decay(t, 0.001, 0.028))
    slap = apply_env(bandpass(noise(dur), 1500, 5200),
                     lambda t: env_decay(t, 0.001, 0.012))
    return mix(scale(body, 0.8), ring, scale(slap, 0.55))


def sfx_round_sting():
    dur = 1.0
    buf = silence(dur)
    # Two dhol hits + a bright synth-brass chord stab (A minor: A C E A).
    place(buf, scale(_dhol_hit(low=True), 0.95), 0.0)
    place(buf, scale(_dhol_hit(low=False), 0.7), 0.16)
    place(buf, scale(_dhol_hit(low=True), 1.0), 0.32)
    chord = silence(0.62)
    for freq in (220.0, 261.63, 329.63, 440.0):
        note = tone(0.62, freq, ((1, 1.0), (2, 0.45), (3, 0.22),
                                 (4, 0.1)))
        note = apply_env(lowpass(note, 2400),
                         lambda t: env_adsr(t, 0.62, 0.012, 0.28))
        chord = mix(chord, scale(note, 0.32))
    place(buf, chord, 0.32)
    return fade_edges(normalize(soft_clip(buf, 1.3), 0.88), fade_ms=10)


def sfx_ui_click():
    dur = 0.06
    tick = apply_env(tone(dur, 950, ((1, 1.0), (2, 0.3))),
                     lambda t: env_decay(t, 0.001, 0.012))
    return fade_edges(normalize(tick, 0.5))


def sfx_ui_select():
    dur = 0.22
    buf = silence(dur)
    for start, freq in ((0.0, 659.25), (0.085, 987.77)):  # E5 -> B5 ding
        note = apply_env(tone(0.14, freq, ((1, 1.0), (2, 0.35),
                                           (3, 0.12))),
                         lambda t: env_decay(t, 0.002, 0.045))
        place(buf, note, start)
    return fade_edges(normalize(buf, 0.6))


def _clap():
    dur = 0.14
    raw = bandpass(noise(dur), 1100, 3800)
    out = []
    for i, s in enumerate(raw):
        t = i / SR
        # three quick bursts = hands clapping
        g = sum(env_decay(t - off, 0.001, 0.016) if t >= off else 0.0
                for off in (0.0, 0.018, 0.04))
        out.append(s * min(1.0, g))
    return out


def sfx_cheer():
    dur = 2.5
    # Crowd swell: band-passed noise with slow random swells, plus a
    # scatter of individual claps and a few whistle-ish chirps.
    crowd = bandpass(noise(dur), 450, 2600)
    swells = []
    level = 0.4
    for i in range(len(crowd)):
        if i % n_samples(0.09) == 0:
            level = max(0.25, min(1.0, level + rng.uniform(-0.22, 0.3)))
        swells.append(level)
    # smooth the swell curve
    smooth = []
    acc = swells[0]
    for v in swells:
        acc += 0.002 * (v - acc)
        smooth.append(acc)
    out = []
    for i, s in enumerate(crowd):
        t = i / SR
        overall = env_adsr(t, dur, 0.45, 0.8)
        out.append(s * smooth[i] * overall)
    for _ in range(46):
        place(out, scale(_clap(), rng.uniform(0.25, 0.7)),
              rng.uniform(0.15, dur - 0.35))
    for _ in range(5):  # faint whistles
        f0 = rng.uniform(2100, 2600)
        chirp = apply_env(sine_sweep(0.32, f0, f0 * rng.uniform(1.1, 1.3)),
                          lambda t: env_adsr(t, 0.32, 0.05, 0.12))
        place(out, scale(chirp, 0.10), rng.uniform(0.3, dur - 0.6))
    return fade_edges(normalize(out, 0.8), fade_ms=15)


# --------------------------------------------------------------------------
# Music loop: ~16 s seamless. 120 BPM => beat = 0.5 s, 32 beats = 16.0 s.
# Dhol-like pattern + claps + shaker + bass synth line in A minor.
# Every clip is placed with wrap-around so tails cross the loop point and
# the loop is click-free by construction.
# --------------------------------------------------------------------------

def _bass_note(freq, dur=0.46):
    body = tone(dur, freq, ((1, 1.0), (2, 0.42), (3, 0.16)))
    body = lowpass(body, 750)
    return apply_env(body, lambda t: env_adsr(t, dur, 0.008, 0.14))


def _shaker(accent=False):
    dur = 0.09
    raw = highpass(noise(dur), 5200)
    gain = 0.55 if accent else 0.30
    return scale(apply_env(raw, lambda t: env_decay(t, 0.004, 0.028)),
                 gain)


def _pluck(freq, dur=0.34):
    """Sparse tumbi-like pluck for a little melodic sparkle."""
    body = tone(dur, freq, ((1, 1.0), (2, 0.5), (3, 0.28), (4.2, 0.12)))
    body = lowpass(body, 3200)
    return apply_env(body, lambda t: env_decay(t, 0.002, 0.09))


def music_loop():
    bpm = 120.0
    beat = 60.0 / bpm          # 0.5 s
    bars = 8
    dur = beat * 4 * bars      # exactly 16.0 s
    buf = silence(dur)

    # A natural minor roots per bar: Am Am F G | Am Am F E (E = dominant pull)
    roots = [55.00, 55.00, 43.65, 49.00, 55.00, 55.00, 43.65, 41.20]
    # bass rhythm within a bar (in beats) and semitone offsets from root
    bass_steps = [(0.0, 12), (0.75, 12), (1.5, 19), (2.0, 12),
                  (2.75, 12), (3.5, 22)]
    # dhol pattern within a bar: (beat, low?) — driving bhangra-ish groove
    dhol_steps = [(0.0, True), (0.75, False), (1.0, True), (1.5, False),
                  (2.0, True), (2.5, False), (2.75, False), (3.0, True),
                  (3.5, False), (3.75, False)]
    # pluck riff (A minor pentatonic-ish), only on bars 2,4,6,8 (1-indexed
    # even bars) so the groove breathes: (beat, freq)
    riff = [(0.0, 440.00), (0.5, 523.25), (1.0, 659.25), (1.75, 587.33),
            (2.5, 523.25), (3.0, 440.00), (3.5, 392.00)]

    for bar in range(bars):
        bar_start = bar * 4 * beat
        root = roots[bar]
        for step_beat, semis in bass_steps:
            freq = root * (2.0 ** (semis / 12.0))
            place(buf, scale(_bass_note(freq), 0.62),
                  bar_start + step_beat * beat)
        for step_beat, low in dhol_steps:
            gain = 0.85 if low else 0.5
            place(buf, scale(_dhol_hit(low=low), gain),
                  bar_start + step_beat * beat)
        # claps on beats 2 and 4
        for step_beat in (1.0, 3.0):
            place(buf, scale(_clap(), 0.5), bar_start + step_beat * beat)
        # shaker on every 8th note, accents on the off-beats
        for eighth in range(8):
            place(buf, _shaker(accent=(eighth % 2 == 1)),
                  bar_start + eighth * beat / 2.0)
        # fill: extra dhol roll at the end of every 4th bar
        if bar % 4 == 3:
            for j in range(4):
                place(buf, scale(_dhol_hit(low=(j % 2 == 0)), 0.55),
                      bar_start + (3.0 + j * 0.25) * beat)
        if bar % 2 == 1:
            for step_beat, freq in riff:
                place(buf, scale(_pluck(freq), 0.30),
                      bar_start + step_beat * beat)

    # Gentle glue + modest level, peak-normalized to ~0.85 (no clipping).
    return normalize(soft_clip(buf, 1.25), 0.85)


# --------------------------------------------------------------------------
# Writing
# --------------------------------------------------------------------------

SOUNDS = [
    ("punch.wav", sfx_punch),
    ("kick.wav", sfx_kick),
    ("whiff.wav", sfx_whiff),
    ("block.wav", sfx_block),
    ("jump.wav", sfx_jump),
    ("land.wav", sfx_land),
    ("grab.wav", sfx_grab),
    ("throw.wav", sfx_throw),
    ("hurt.wav", sfx_hurt),
    ("super_charge.wav", sfx_super_charge),
    ("super_blast.wav", sfx_super_blast),
    ("ko_bell.wav", sfx_ko_bell),
    ("round_sting.wav", sfx_round_sting),
    ("ui_click.wav", sfx_ui_click),
    ("ui_select.wav", sfx_ui_select),
    ("cheer.wav", sfx_cheer),
    ("music_loop.wav", music_loop),
]


def write_wav(path, samples):
    frames = b"".join(
        struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767))
        for s in samples)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)       # mono
        wf.setsampwidth(2)       # 16-bit
        wf.setframerate(SR)      # 22050 Hz
        wf.writeframes(frames)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    total = 0
    print(f"Generating {len(SOUNDS)} sounds -> {os.path.normpath(OUT_DIR)}")
    for name, fn in SOUNDS:
        samples = fn()
        path = os.path.join(OUT_DIR, name)
        write_wav(path, samples)
        size = os.path.getsize(path)
        total += size
        print(f"  {name:<18} {len(samples) / SR:6.2f}s  {size:>8,} bytes")
    print(f"TOTAL: {total:,} bytes ({total / 1024 / 1024:.2f} MB)")


if __name__ == "__main__":
    main()
