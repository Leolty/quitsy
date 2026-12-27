<p align="center"><img src="previews/Poke.gif" width="360" alt="Pip jumps, hides behind both fuzzy paws, peeks out and reaches back."></p>

<h1 align="center">The Attic</h1>

<p align="center">Remember that app you opened three weeks ago?<br>Pip does.</p>

<p align="center"><b>Private Mac preview · 0.1.0</b></p>

Click the spider in the menu bar. Each app hangs from a strand of silk, with how long it’s been open and when you last had it in front. Poke Pip to tug on the one you’ve left alone longest. On a fresh start, Pip picks a long-running app.

<p align="center"><img src="previews/Attic.png" width="560" alt="Pip on a sunlit attic sill above ten open Mac apps with their times."></p>

The screenshot uses sample times. The app reads your own open apps locally.

## Give it a try

- Move the pointer near Pip. Poke once, then watch which paw comes back down first.
- Hold the pointer over an app to see timestamps down to the second. Click to switch to it. Right-click to request a normal quit, with confirmation.
- Use **Recent first** to sort by time away, time open, or name. Apps launched within moments of one another can drift apart in the recent list as you work.
- Scroll for more apps. The arrow keys move between icons when one has keyboard focus. Escape closes the panel. The three-dot menu has a short guide and **Quit The Attic**.

## Pip grows up

<p align="center"><img src="previews/Growth.png" width="810" alt="Pip after a restart, three days, twelve days and thirty days."></p>

Pip grows with elapsed time since restart, including sleep. The first silk appears after 15 minutes away. More gathers over the next hours and days. Bringing the app to the foreground clears it.

**Open** measures the current running instance. The Attic asks macOS for the launch date, falling back to process start time. The app can have no windows and still be open. We list ordinary Dock apps and omit background helpers.

**In front** means the active app. A player can make music in the background. A document can stay in front while you’re away. Pip doesn't read input or try to decide what had your attention.

**Not seen yet** means Pip hasn’t seen this app in front during the current observation period. **Away ≥ 2h** means it has been away for at least two hours. Only a switch away from an observed foreground app gives an exact last-in-front time.

## Run locally

Requires macOS 14 or later. The local preview is ad-hoc signed for the build Mac’s architecture. It hasn’t been notarized. To make your own copy with the Apple command line tools and Swift 6, run these commands from the repo.

```sh
scripts/build.sh
open "build/The Attic.app"
```

Add `--args --quiet` to the open command for a menu bar launch with the panel closed. Nothing is installed at login. Quitting The Attic clears its in-memory observations. Running apps and their ages are recovered when you open it again.

## How it works

- [Inventory](Sources/Inventory.swift) listens to workspace events and checks what’s running when you open the panel. [Visits](Sources/Visits.swift) keeps one last departure per live session. No activity log, account or network service.
- [The Mac host](Sources/main.swift) owns the menu bar item, nonactivating panel, app actions and the local, nonpersistent WebKit view.
- [Pip](Assets/pip.js) draws the coat with seeded fibres. The eyes, eyelids, articulated legs, palps and head move independently. The character is drawn at runtime. The GIF is just a preview. The renderer pauses when the panel closes and respects Reduce Motion.
- [The attic](Assets/room.js) draws its own beams, skylight and sky. [The scene](Assets/live.js) connects real app icons, silk and the timing model.

## Check a change

`scripts/test.sh` runs the clock tests and checks the WebKit panel using real running apps without printing their names. `scripts/switch-test.sh` briefly puts two temporary test apps in front to check switching and quitting. It targets only those fixtures. These test commands build under `work/`.

The optional scene tests use locally available Node, Playwright and Chromium. Run `node Tests/Scene.cjs` with the Playwright package available and optionally set `CHROME` to a Chromium executable. To reproduce the ten-app fixture on a Mac with those apps installed, run `bash study/icons.sh`, then run the test binary with `--example --verify`. The screenshot goes to `work/Native.png`. Only the app bundle under `build/` is for daily use.

## Before sharing

Keep this preview private. The character study used the supplied spider screenshot as a visual reference. Revisit the design before a public release. The app icons in the preview belong to their respective owners.
