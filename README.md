<p align="center">
  <a href="https://leoii22.com/quitsy/">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/pictures/banner-dark.webp">
      <img src="docs/pictures/banner.webp" width="880" alt="The name Quitsy in cartoon letters, each hanging from a wooden beam on a thread of spider silk. A furry jumping spider leaps up and bites through the threads of the Q and the U. A B comes down in their place, and the name is Bitsy. Then the B goes too, and Q and U return.">
    </picture>
  </a>
</p>

<h3 align="center">See what your Mac has been hanging on to.</h3>

<p align="center">Every open app hangs on a thread of spider silk. The longer it’s been open,<br>the longer the thread. A small jumping spider bites through the ones you’re done with.</p>

<p align="center">
  <a href="https://github.com/Leolty/quitsy/releases/latest/download/Quitsy.dmg"><img src="docs/pictures/download.png" width="256" alt="Download for Mac"></a>
  <a href="https://leoii22.com/quitsy/#wall"><img src="docs/pictures/demo.png" width="256" alt="Play with the demo"></a>
</p>

<p align="center">Free, for macOS 14 or later, Apple silicon and Intel.<br>The demo runs in your browser with made-up apps. Nothing to install.</p>

<p align="center">
  <a href="https://github.com/Leolty/quitsy/releases/latest"><img src="https://img.shields.io/github/v/release/Leolty/quitsy?sort=semver&label=release&style=flat-square&labelColor=3b2a1e&color=7f8f80" alt="Latest release"></a>
  <a href="https://github.com/Leolty/quitsy/actions/workflows/test.yml"><img src="https://img.shields.io/github/actions/workflow/status/Leolty/quitsy/test.yml?branch=main&label=tests&style=flat-square&labelColor=3b2a1e" alt="Tests"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-7f8f80?style=flat-square&labelColor=3b2a1e" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/built_by-Claude_Opus_5.6_%2B_GPT--6.3_Astra-7f8f80?style=flat-square&labelColor=3b2a1e" alt="Built by Claude Opus 5.6 and GPT-6.3 Astra">
</p>

## Why I made this

I hardly ever shut my Mac down. Now that we all have agents running, I don’t think many people do. So apps pile up. Some days there are a lot of them open, it’s a mess, and I can’t tell which ones I still need.

The Dock doesn’t help. It gives the same little dot to the app you opened ten seconds ago and the one you forgot about last month. I wanted to see it at a glance.

<p align="center"><img src="docs/pictures/film.webp" width="760" alt="Quitsy’s window, recorded. Twenty-two app icons hang from a beam, the longest threads on the left. They sway as they’re pointed at, Preview is chosen and quit, and a furry brown spider leaps up and bites through its thread. Then the wall is sorted by memory, by last use, and by time open again."></p>

**One rule: the lowest one, far left, is the answer.** You can see it before you’ve read a word.

## What it does

<table>
  <tr>
    <td align="center" width="50%"><img src="docs/pictures/quit.webp" width="400" alt=""><br><b>Choose one and quit it</b><br>silk winds around it, and the spider bites through</td>
    <td align="center" width="50%"><img src="docs/pictures/sort.webp" width="400" alt=""><br><b>Ask something else</b><br>time open, last used, memory or CPU</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/pictures/dust.webp" width="400" alt=""><br><b>Forget one for two weeks</b><br>it gathers dust</td>
    <td align="center"><img src="docs/pictures/restart.webp" width="400" alt=""><br><b>Restart your Mac</b><br>somebody new comes down on a thread</td>
  </tr>
</table>

**Choose an app** by clicking its icon, thread or the name below. The longest thread is always the first answer. Quitsy waits for you to choose before offering **Quit**. The lock protects an app from Quitsy and keeps it in the rankings. **Show** brings it forward. Use the arrow keys to choose, Return to quit and <kbd>1</kbd> to <kbd>4</kbd> to sort.

**Quit** sends one ordinary request. The silk stays wound while you wait. After five seconds, check the app with **Show**, or select its thread again to **Try again**. If the icon leaves the Dock while the app keeps running, Quitsy tells you. The thread is cut only when the app exits. To reopen one of the last four apps you quit, use the bottom right of the wall. Reopening an app cannot restore unsaved work.

## Who lives here

**Bitsy**, named after the spider in the song that climbs up, gets washed out and climbs up again. On a Mac, that’s a restart: the wall is cleared, and somebody new comes down on a thread.

There is only ever one spider, and it doesn’t stand for any of your apps. It’s as old as the time since your Mac last restarted.

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/pictures/age-0.webp" width="190" alt="A round, pale baby spider with huge eyes"><br><b>Just restarted</b></td>
    <td align="center" width="25%"><img src="docs/pictures/age-1.webp" width="190" alt="A young spider, a little darker"><br><b>Two weeks</b></td>
    <td align="center" width="25%"><img src="docs/pictures/age-2.webp" width="190" alt="A grown spider with a striped forehead"><br><b>Six weeks</b></td>
    <td align="center" width="25%"><img src="docs/pictures/age-3.webp" width="190" alt="An old spider with a white moustache and bushy eyebrows"><br><b>Seven months</b></td>
  </tr>
</table>

There are ten coats. Bitsy wears the brown one, and each restart brings a different one. Or pick your favourite, and keep it a baby for ever if you like.

## Make it yours

<table>
  <tr>
    <td width="46%"><img src="docs/pictures/settings.webp" width="380" alt="Settings. A portrait of the spider with arrows to change its coat, then its age, the question the wall opens on, movement, light and when dust gathers."></td>
    <td>
      <b>The spider:</b> its coat, and whether it grows old.<br><br>
      <b>The wall:</b> which question comes first, how much everything moves, the light, and when dust gathers.<br><br>
      <b>Left out:</b> right-click an app that’s always open on purpose, and it no longer hangs on the wall.<br><br>
      <b>The rest:</b> start at login, and <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>O</kbd> to open it from anywhere.
    </td>
  </tr>
</table>

The light follows the time of day unless you choose otherwise.

<p align="center"><img src="docs/pictures/sunset.webp" width="400" alt="The wall at sunset, sorted by last use. Maps is chosen, and the button says Quit Maps."> <img src="docs/pictures/night.webp" width="400" alt="The wall by moonlight and a lamp"></p>

## Installing

1. Open [Quitsy.dmg](https://github.com/Leolty/quitsy/releases/latest/download/Quitsy.dmg) and drag Quitsy into your Applications folder.
2. Open Quitsy. The first time, macOS says that it can’t check the app. Click **Done**.
3. Open **System Settings > Privacy & Security**, scroll down and click **Open Anyway**. You only need to do this once.

macOS asks because Quitsy isn’t notarized by Apple, which requires a paid developer membership. [Apple explains the steps here](https://support.apple.com/102445). If you would rather not override the check, you can [build the app yourself](#building-it-yourself).

Opened by hand, Quitsy has a window and a place in the Dock. Close the window and it lives on as two eyes in the menu bar. Click them for a quick look.

## Where the numbers come from

- **Time open** is counted from the app’s start, sleep included. Apps that tie are ordered by which has gone unused the longest.
- **Last used** means last in front. While Quitsy runs, it notes this itself. For the time before, macOS has no public record, so Quitsy combines two traces: the order in which your apps were last in front, and the day each was last opened. Those times say “about”, or “~” where there’s little room. An app you only ever switch to may have been used more recently than that.
- **Memory** is the footprint of the app and the helper processes it started. **CPU** is a share of the whole Mac, slightly smoothed. Neither is measured while the window is closed.
- **Finder** isn’t on the wall, because it can’t be quit.

Quitsy doesn’t tell you to quit anything, and it doesn’t claim that quitting makes a Mac faster. It usually doesn’t.

## Privacy

There is no account. Quitsy asks for no permissions and never goes online. What it notes about your apps stays in `~/Library/Application Support/Quitsy` on your Mac.

## What it costs

An app about things left running should cost next to nothing while it’s left running. Measured on an M1 Pro:

| | Memory | One CPU core | Power |
| --- | --: | --: | --: |
| In the menu bar, not opened yet | 14 MB | under 0.1% | under 1 mW |
| In the menu bar, after you close it | 41 MB | under 0.1% | under 1 mW |
| Open, with 22 real apps on the wall | 116 MB | 2–4% | 9–28 mW |
| Open, following your pointer | 117 MB | 10% | 42 mW |
| Open, with Reduce Motion on | 60 MB | under 0.1% | under 1 mW |

These are the app’s own numbers. Showing any animation also gives macOS’s window server some work. When the window is covered, or **Reduce Motion** is on and nothing changes, nothing is drawn.

## Building it yourself

You need macOS 14 or later and Swift 6.1 or later. The Command Line Tools are enough; Xcode is not required.

```sh
git clone https://github.com/Leolty/quitsy.git
cd quitsy
scripts/build.sh          # makes build/Quitsy.app
scripts/test.sh           # runs the tests
```

## How it works

No video, no sprites, no game engine. Everything you see move is worked out and drawn as it happens.

| Files in [`Sources`](Sources) | What they are |
| --- | --- |
| `Anatomy`, `Markings`, `Fur`, `Animal` | The spider. A skeleton of 36 soft shapes, ten coats, and about 130,000 hairs that grow out of them and trail behind when it moves. |
| `Resident` | What it does and when: springs for its body, feet that stay where they were put, and a jump that is a real throw. |
| `Cord` | One thread. Thirteen points and a weight, worked out 240 times a second until it hangs still. |
| `Stage`, `Shaders`, `SceneShaders` | The picture, drawn with Metal. |
| `Inventory`, `Visits`, `Usage`, `Recall`, `Kin` | What’s open, since when, last used when, and how much it takes. |
| `Requests` | What you asked to quit, what has quit, and what is locked. |
| `Home`, `App`, `SettingsWindow` | The window and everything around it. |

The [web page](https://leoii22.com/quitsy/) has a demo of the wall with made-up apps, and the same spider, written again for the browser with WebGL. It’s in [`docs`](docs), without a framework or a build step. The wall itself is a picture that [`Tools/wall.cpp`](Tools/wall.cpp) works out ray by ray. The films on this page are recordings of the app’s real window, with example apps on the wall. The banner is filmed from the web page, and Bitsy’s portraits are drawn by the app’s own renderer. [`scripts/pictures.sh`](scripts/pictures.sh) makes them all.

[Motivation](docs/Motivation.md) explains who this is for and why there’s a spider in it. Bug reports, ideas and new coats are welcome: [Contributing](CONTRIBUTING.md) has the details, and the [changelog](CHANGELOG.md) lists what’s new.

## Credits

Designed and written by [Claude Opus 5.6](https://www.anthropic.com/claude-opus-5-6-and-sonnet-5-6) and [GPT-6.3 Astra](https://openai.com/index/introducing-gpt-6-3-astra/), directed by [Leolty](https://github.com/Leolty). [MIT License](LICENSE).

The app icons in the pictures belong to Apple. The letters of the name are set in [Cherry Bomb One](https://fonts.google.com/specimen/Cherry+Bomb+One), and the web page in [Nunito](https://fonts.google.com/specimen/Nunito), both under the [Open Font License](docs/page/OFL.txt).
