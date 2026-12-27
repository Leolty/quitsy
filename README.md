<p align="center"><img src="previews/Meet-Pip.gif" width="842" alt="Blueberry peeks, Apricot sends up little hearts, and Cocoa adjusts tiny glasses."></p>
<h1 align="center">The Attic</h1>
<p align="center">The longer you leave an app alone, the more web it collects.<br>Give Pip a poke to find the one you forgot.</p>
<p align="center"><b>Private Mac preview · 0.2.0</b></p>

<p align="center"><img src="previews/Tour.gif" width="510" alt="Pip plucks Calculator’s thread. The memory view ranks running apps and filters out recently used ones."></p>

The walkthrough and screenshots use sample activity, resource figures and folder names. The Mac app reads your own running apps locally.

## Three things to try

1. **Poke Pip.** Watch a paw pull a thread to a forgotten app. Before Pip has enough observations, a poke finds a long-running app. Hold the pointer over an icon to part its web and see exact timestamps.
2. **Find a heavy app you’ve left behind.** Click **Memory** or **CPU**, then **Away 15m+**. Poke Pip to highlight the largest reading among those apps. Click an app to visit it. Its **•••** menu can show it in Finder or request a normal quit after confirmation.
3. **Rub Pip’s head** back and forth. Try the same poke on a sprout and an elder. **Dress Pip** previews all four ages and lets you choose an Apricot, Blueberry or Cocoa coat.

<p align="center"><img src="previews/Attic.png" width="490" alt="An elderly Pip wearing glasses guards ten real Mac icons."></p>

## How a web grows

Pip ages with time since your Mac last restarted, including sleep. A tiny sprout grows in stages at one day, seven days and thirty days. The wardrobe previews other ages without changing the clock.

<p align="center"><img src="previews/Growth.png" width="790" alt="Pip in three coats at four ages, from a sprout to an elder wearing glasses."></p>

The **Open** label measures this running instance of the app. The line below measures time since it left the foreground. Background music can be playing even when the player has a web. The first corner appears after 15 minutes. It spreads after an hour, six hours, a day and a week. Bringing the app forward clears it.

**Not seen yet** means Pip hasn’t seen the app in front. After a minute, **Away ≥ 1m** gives the lower bound. We only know the exact departure after observing a switch. Closing the panel keeps observing. Quitting The Attic clears the observations.

## What’s using resources?

<table><tr>
<td width="50%"><img src="previews/Memory.png" alt="Estimated physical footprint for each app, with its helper count and time away."></td>
<td width="50%"><img src="previews/CPU.png" alt="Live CPU ranking with a short activity trace for each app."></td>
</tr></table>

- **Memory** estimates physical footprint, including readable child processes. Bars compare the apps in the current list. Memory released after quitting can differ from that figure.
- **CPU** compares consecutive samples every 2.5 seconds. One busy core reads 100%. A multi-core workload can go higher. The trace shows up to about 55 seconds. The order stays still while you point at a row.
- **N/A** means there’s no usable reading. An asterisk flags partial coverage. Helpers running as independent system services may be missed. The list covers ordinary Dock apps, so the numbers don't add up to a whole-system total.
- **Storage** counts allocated file blocks under a folder you choose, or under Applications. It lists up to 120 entries, largest first. Click a folder to go inside, or use ↗ to reveal an item in Finder. The scan skips symbolic links, inaccessible items, other volumes and dataless placeholders. Hard links are counted once. Shared blocks and APFS clones can affect totals. The scan is read-only. Removing files is a separate decision in Finder.

<table><tr>
<td width="50%"><img src="previews/Storage.png" alt="Example storage scan with a ranked list of folders."></td>
<td width="50%"><img src="previews/Wardrobe.png" alt="Previewing Blueberry Pip in bloom."></td>
</tr></table>

## Run on your Mac

The preview targets macOS 14 or later. Build for your Mac’s architecture with the Apple Command Line Tools and Swift 6. The local app is ad-hoc signed and hasn’t been notarized.

```sh
scripts/build.sh
open "build/The Attic.app"
```

Use `--args --quiet` after the open command for a menu bar launch with the panel closed. Click the hanging spider to open it again. Escape dismisses the panel. Right-click an app for actions. The three dots in the attic open the guide and **Quit The Attic**.

No account, network service or activity database. The app listens to workspace events and reads app icons and launch dates. It samples resources only in the Memory and CPU views. The renderer pauses when the panel closes. No login item is installed. The local checkout remembers just the coat number in the ignored build directory. Standalone copies keep the coat in memory.

## How it's made

[AppKit](Sources/main.swift) manages a nonactivating panel with local WebKit content. [Inventory](Sources/Inventory.swift) checks Launch Services, then process birth time as needed. [Visits](Sources/Visits.swift) keeps each live app’s last observed departure. [Usage](Sources/Usage.swift) groups child processes and compares Mach time counters. [Storage](Sources/Storage.swift) walks directory metadata without opening files for reading.

[Pip](Assets/pip.js) is drawn in code. The [fibre painter](study/coats.cjs) caches the fur materials. The head, eyelids, limbs, sprout and paws are animated in real time. The [room](Assets/room.js), [webs](Assets/ui.js) and [gestures](Assets/live.js) use the same local scene for the app and the screen studies. Reduce Motion is supported.

## Checks and previews

- `scripts/test.sh` runs the clock, CPU, memory, storage and native panel checks. Only aggregate counts are printed.
- `scripts/switch-test.sh` briefly opens two temporary apps inside the project and uses them to check switching and normal termination.
- `node Tests/Scene.cjs` exercises the scene with 0, 1, 5 and 40 apps, filters, folder controls and wardrobe actions. This optional test uses Playwright with Chromium. Set `CHROME` for a custom executable.
- The scripts in `study/` use synthetic observations for screenshots. Run `bash study/icons.sh` to obtain the icons from installed apps. The ten-app fixture uses Safari, Terminal, Notes, Slack, Music, Mail, Messages, Photos, Preview and Calculator. `node study/tour.cjs` and `python3 study/tour.py` make the walkthrough with Playwright and Pillow.
- `scripts/package.sh` stages a fresh signed bundle and ZIP under the project. Test builds and temporary files stay under `work/`.

Keep this preview private. The original character study used a supplied screenshot as a visual reference. Revisit the character design before any public release. App icons belong to their respective owners.
