# Working in this repository

Uchii is a controller-first game launcher for handheld PCs, made with Godot 4.8 in GDScript. Read [NOTES.md](NOTES.md) before a larger change: it holds the decisions and how the trickier parts work.

## Where things are

- `app/src`: the app. `app/tests/run_tests.gd`: the tests.
- `packaging`: what goes into a download, and the installer.
- `scripts`: test, build, run on a handheld, release.
- `design`: logo and art. `docs`: development, research, images for the README.

## Before you commit

- `scripts/test.sh` must pass. Give a fix or a new rule its own check there. While you work, name the files to run: `scripts/test.sh romm setup`.
- A new or changed feature has to work on Linux and Windows. Where Windows needs something of its own, try it there and give it its own check: CI runs the tests only on Linux.
- Look at a change to the screen yourself, in light and dark, at 16:10 and 16:9. How to get a demo library: [docs/development.md](docs/development.md#screenshots).
- Anything a player would notice gets a line in `CHANGELOG.md`, in the same commit.
- Commit messages are one plain sentence that says what changed.

## Style

- Small files and typed GDScript. Comments say why, in plain words.
- Words on screen are short and friendly: sentence case, no jargon.
- Everything works with a controller alone, and by touch.
- Colours come from `Look.c` and `Themes`, never written into a screen.
- Saved settings from older versions keep working.

## Never

- Commit art, names or screenshots of real games, or keys, addresses and paths from someone's own computer.
- Write to Steam's or Heroic's files, except Uchii's own cover, banner and logo (`steam_shelf.gd`).
- Log a web address that can hold a key.
- Link to ROMs, BIOS files or Switch emulators.
- Add code or art without checking that its licence fits GPL-3.0, which Uchii is under. Ship the licence text (`packaging`, `scripts/build.sh`).

## Changelog and releases

### Writing the changelog

Add to `## Unreleased` at the top of `CHANGELOG.md`, under `### Added`, `### Changed`, `### Fixed` or `### Removed`. These lines become the release notes, so write for a player:

- Say what they can do now, or what no longer goes wrong. Not how it was done.
- One line for each change, in a full sentence. Name the setting or button if there is one.
- Leave out refactoring, tests and tools.

> Good: `- Continue playing now keeps your accent colour.`
> Not: `- Refactor PocketWidget._badge() to use a dynamic stylebox.`

A release worth talking about can start with one or two sentences before the first heading.

### Choosing the version

The version is `major.minor.patch`, in `app/project.godot`. Only the release script changes it.

| | When |
|---|---|
| `patch` | Only fixes |
| `minor` | Something new or changed |
| `major` | Settings or the home screen of an older version are lost, or a system is no longer supported. Also 1.0.0, when the owner says it is ready |

Before 1.0.0, a change that would be `major` is `minor`, and the notes say clearly what is lost.

### Releasing

Release only when the owner asks for it.

1. Check that CI is green on `main`.
2. `scripts/release.sh minor --dry-run` shows the new version and the notes. Read them as a player would, and fix `CHANGELOG.md` if needed.
3. `scripts/release.sh minor` runs the tests, sets the version, dates the notes, commits and tags. It pushes nothing.
4. Push with the command it prints. The tag starts `.github/workflows/release.yml`, which builds both downloads and publishes the release with those notes.
5. Check the [release page](https://github.com/spicybackend/uchii/releases): two downloads, `SHA256SUMS.txt` and the right notes.

If the workflow fails, nothing is published. For a passing problem, run it again. If the code has to change, fix it on `main` and release the next patch version. Never move or reuse a tag that was pushed.

Keep the names of the downloads: the README and `releases/latest/download/...` links depend on them.
