# QuattroNoid

A retro neon brick-breaker plugin for `omarchy-shell` (Quickshell / Qt 6) with 12 original rounds, 7 power-up capsules, combo scoring, mid-game resume, and local top-10 high scores.

## Install

```bash
omarchy plugin add https://github.com/advocu/omarchy-quattronoid --enable
```

## Remove

```bash
omarchy plugin remove io.github.advocu.quattronoid
```

Note: `omarchy plugin remove` leaves your local state file (`~/.local/state/omarchy-quattronoid/scores.json`, which stores high scores, settings, and mid-game resume state) behind on disk.

## Keybinding

You can bind a key to toggle the panel:

```bash
omarchy-shell shell toggle io.github.advocu.quattronoid
```

Note: `omarchy plugin enable` only writes the bar layout entry for a `panel` +
`bar-widget` plugin (upstream Omarchy PR #6510, still open), so this toggle
command may do nothing if you remove the bar icon.

## Controls

- `Mouse`: Move paddle horizontally; left-click to launch, fire laser, or pause/resume
- `Left` / `Right` or `A` / `D`: Move paddle
- `Space`: Start from title, launch ball, fire laser, or resume from pause
- `R`: Resume saved mid-game run from title screen
- `P`: Pause / resume game in progress
- `F2`: New game
- `Esc`: Cancel initials entry, toggle pause mid-game, or close from start / game over

## High scores

Top-10 high scores (with 3-character initials), settings, and mid-game resume state are stored locally at:

`~/.local/state/omarchy-quattronoid/scores.json`

## Offline note

QuattroNoid runs completely offline with zero network calls or external processes. Audio playback uses Qt 6 QtMultimedia directly with the bundled local files and stops immediately when paused, muted, or closed.

## Audio & Credits

Includes an original D-minor synthwave soundtrack (4 seamless OGG Vorbis loops + 23 16-bit PCM WAV sound effects, MIT) — see [audio/CREDITS.md](audio/CREDITS.md).

Panel chrome follows Quattrolitaire by Gavin Nugent (https://github.com/28allday/Quattrolitaire), MIT

## License

MIT — see [LICENSE](LICENSE).
