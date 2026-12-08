# QuattroNoid

A retro neon brick-breaker plugin for `omarchy-shell` (Quickshell / Qt 6) with 12 original rounds, deterministic physics, and local top-10 high scores.

## Install

```bash
omarchy plugin add <repo-url> --enable
```

## Keybinding

You can bind a key to toggle the panel:

```bash
omarchy-shell shell toggle io.github.advocu.quattronoid
```

Note: `omarchy plugin enable` only writes the bar layout entry for a `panel` +
`bar-widget` plugin (upstream Omarchy PR #6510, still open), so this toggle
command may do nothing if you remove the bar icon.

## Controls

- `Mouse`: Move paddle horizontally; left-click to launch or resume
- `Left` / `Right` or `A` / `D`: Move paddle
- `Space`: Launch ball or resume from pause
- `P`: Pause / resume game in progress
- `F2`: New game
- `Esc`: Cancel initials entry, toggle pause mid-game, or close from start / game over

## High scores

Top-10 high scores (with 3-character initials) are stored locally at:

`~/.local/state/omarchy-quattronoid/scores.json`

## Offline note

QuattroNoid runs completely offline with zero network calls or external processes. Optional audio hooks remain inactive unless you supply a local `audio/sounds.json` manifest alongside sound files.

## Credits

Panel chrome follows Quattrolitaire by Gavin Nugent (https://github.com/28allday/Quattrolitaire), MIT

## License

MIT — see [LICENSE](LICENSE).
