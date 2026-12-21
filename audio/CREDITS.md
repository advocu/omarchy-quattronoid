# Audio credits

All audio in this folder is original work, composed and synthesised for QuattroNoid (`io.github.advocu.quattronoid`). It is covered by the MIT License in the repository's `LICENSE` file.

No third-party audio is included: no samples, no sample packs, no CC0 or other licensed recordings, and no AI music services. Nothing is derived from any game soundtrack. No `LICENSES/` folder is needed for audio unless a CC0 fallback is added later.

## How it was made

Generated on 21 Dec 2026 by `/workspace/quattronoid/audio-src/render_audio.py` using Python, numpy, and scipy (band-limited oscillators, envelopes, filters, tempo-synced circular delay, and circular FFT reverb), encoded with FFmpeg (`libvorbis` for music; Python `wave` for canonical 44-byte PCM WAV SFX). Music loops are rendered as circular buffers in D minor, so note tails, delay, and reverb wrap from the end of each loop into its start.

## Music

Ogg Vorbis, 44.1 kHz stereo. Each file is a seamless loop. `play_calm.ogg` plays during Rounds 1–6 and switches to `play_drive.ogg` at Round 7 (Rounds 7–12+); on last life during calm rounds, playback crossfades (400 ms) to `play_drive.ogg`.

| File | Use | Tempo | Length | Provenance | Licence |
| --- | --- | --- | --- | --- | --- |
| `music/title.ogg` | Opening / title | 105 BPM, 16 bars | 36.571 s | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `music/play_calm.ogg` | Rounds 1–6 | 100 BPM, 24 bars | 57.600 s | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `music/play_drive.ogg` | Rounds 7–12+ and last-life crossfade | 112 BPM, 24 bars | 51.429 s | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `music/game_over.ogg` | Game over and score entry | 100 BPM, 8 bars | 19.200 s | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |

## Sound effects

WAV, PCM 16-bit, 44.1 kHz, mono, canonical 44-byte header. Loaded by Qt `SoundEffect`.

| File | Event | Provenance | Licence |
| --- | --- | --- | --- |
| `sfx/paddle_hit.wav` | Ball hits paddle | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/wall_tick.wav` | Ball hits wall | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_hit_01.wav` | Brick destroyed, combo step 1 (D5) | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_hit_02.wav` | Brick destroyed, combo step 2 (F5) | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_hit_03.wav` | Brick destroyed, combo step 3 (G5) | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_hit_04.wav` | Brick destroyed, combo step 4 (A5) | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_hit_05.wav` | Brick destroyed, combo step 5 (C6) | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_hit_06.wav` | Brick destroyed, combo step 6 (D6) | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_hit_07.wav` | Brick destroyed, combo step 7 (F6) | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_hit_08.wav` | Brick destroyed, combo step 8 (G6) | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_tough.wav` | Tough brick hit, survives | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_armored.wav` | Armored brick hit, survives | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_steel.wav` | Steel brick deflect | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/brick_explode.wav` | Explosive brick chain blast | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/powerup_drop.wav` | Power-up capsule appears | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/powerup_catch.wav` | Power-up capsule caught | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/powerup_activate.wav` | Power-up takes effect | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/laser_pulse.wav` | Laser fired | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/shield_bounce.wav` | Ball bounces off shield | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/life_lost.wav` | Life lost | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/round_clear.wav` | Round cleared (~1.5 s fanfare) | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/game_over_sfx.wav` | Game over sting | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |
| `sfx/ui_click.wav` | Menu / pause / button click | Original synthesis for QuattroNoid using Python/numpy/scipy and FFmpeg | MIT |

## CC0 fallback (only if used)

| File | Source URL | Author | Licence | Date retrieved | Licence text |
| --- | --- | --- | --- | --- | --- |
| none | | | | | |
