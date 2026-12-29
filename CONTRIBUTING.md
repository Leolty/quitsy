# Contributing

Bug reports, ideas, new coats and pull requests are all welcome. [Motivation](docs/Motivation.md) says what the app is for and what it shouldn't become.

## Reporting a bug

[Open an issue](https://github.com/Leolty/quitsy/issues/new/choose) and say what you did, what you saw and what you expected. A screen recording helps most. It shows which apps you have open, so check that you're happy to share it.

## Trying it out

You need macOS 14 or later and Swift 6.1 or later. The Command Line Tools are enough, and there are no dependencies. It should stay that way.

```sh
scripts/build.sh          # makes build/Quitsy.app
scripts/test.sh           # everything that can be checked without a window
scripts/check.sh          # that, and the real window. Needs a screen, takes about a minute
```

The window tests can't quit any of your apps. They open small fixtures of their own and quit those. `scripts/test-intent.sh` checks by itself that only an app you chose can be quit.

## Seeing a change

`scripts/look.sh` plays a scene in a test build and saves pictures of the real window in `work/measure`:

```sh
scripts/look.sh look           # every light, every question, 40 apps
scripts/look.sh idle real      # memory, CPU and energy, for 20 seconds each
```

`scripts/pictures.sh` makes the pictures in the README. Give it a name, such as `quit` or `banner`, to make only that one. The films are recordings of the real window, so it opens on your screen while they run. The banner is filmed from the web page and needs Google Chrome and Node 22. After a change to the page, `node Tools/clicks.mjs` clicks about on it faster than anybody would and checks that nothing gets stuck.

## Adding a coat

A coat is a row of three colours in [`Markings.swift`](Sources/Markings.swift), a name, and a few lines in `natural` that say where the light fur goes. Keep to colours an animal could have. No spots or rings, and nothing that makes many small dark dots: some people can't look at those.

## Releasing

1. Put the new number into `VERSION`, and what is new into `CHANGELOG.md`.
2. Push a tag such as `v1.1.0`. GitHub runs the tests, builds the disk image and publishes the release with that part of the changelog.
