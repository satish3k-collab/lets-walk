# Let's Walk

Japanese interval walking timer: 30 minutes, alternating 3 minutes slow and 3 minutes fast.
The first pace is chosen on first use and can be changed in Settings.
A static, installable web app with no build step and no dependencies.

- Run locally: `python3 -m http.server 8000`, then open http://localhost:8000
- `privacy.html` and `support.html` are the public pages the App Store listing links to.
- Host: serve this folder from any static HTTPS host. All paths are relative, so a sub-path works.
- Releasing: bump `CACHE` in `sw.js` when you change files. Installed copies fetch the new set in the background and switch on a later open.

The walk is one generated audio track (silence plus cues) whose position is the clock,
because phones suspend page timers when the screen locks but keep playing audio.
Walk history stays in the browser's localStorage.

Fonts: Manrope and Zen Kaku Gothic New, subset, under the SIL Open Font License (see `fonts/`).
