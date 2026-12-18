# Hive Commander Evolved

Leave your engineer behind and direct a biter hive, in Factorio 2.1 with Space Age.

This is a fork of [Hive Commander](https://mods.factorio.com/mod/Hive_Commander) 1.8.1 by Deablo. It adds:

- Factorio 2.1 support.
- Engineers can build normally. In 1.8.1, anything an engineer placed was destroyed and its item lost.
- Fixes for unit orders not being saved, and for receding creep turning all ground to grass.
- A new economy in 2.0: drones gather minerals and gas, in place of pollution income.

The full list is in the [changelog](hive-commander-evolved/changelog.txt), and how to play is in the [guide](hive-commander-evolved/readme.md).

## Install

Put the zip from [Releases](https://github.com/yjmrobert/hive-commander-evolved/releases) in your Factorio `mods` folder without unzipping it. In multiplayer, the server and every player need the same version. It can't be enabled together with the original Hive Commander.

## Development

- `./build.sh` writes the zip to `dist/`.
- `tests/run.sh <factorio dir> <mod> ignored|rejected|hive` plays the mod headless with a test player. It needs Factorio 2.1.24 or later.
- `tests/assets.py <factorio dir> <mod zip>` checks that every image and sound exists and is large enough, which a headless run does not notice.
- `tests/profile.sh <factorio dir> <mod dir> <save.zip> [ticks]` runs a save without graphics and prints which of the mod's functions take the time.
- `tests/server.sh <factorio dir> <mod dir> [extra mods dir]` checks saving and reloading on a private localhost server.

## Releasing a version

1. Set the new version in `hive-commander-evolved/info.json` and add an entry for it at the top of `changelog.txt`.
2. Commit and push to `main`, and wait for the tests to pass.
3. Push a matching tag: `git tag v1.9.1 && git push origin v1.9.1`.

GitHub Actions tests the tagged version again, then uploads it to the mod portal and creates the GitHub release. It also puts `portal-description.md` on the mod's portal page, which needs the key to have the "ModPortal: Edit Mods" usage as well; running the CI workflow by hand on `main` does the same without a release. This needs a repository secret named `FACTORIO_API_KEY`, holding a key from [factorio.com/profile](https://factorio.com/profile) with the "ModPortal: Upload Mods" usage. To check the key without publishing, run the CI workflow by hand from the Actions tab.

## Credits and license

MIT, see [license.txt](hive-commander-evolved/license.txt). Built on Hive Commander by Deablo, Hive Mind Reworked by Stalin, and Unit Control by Klonan. Art and sounds from Space Age belong to Wube Software and are used from the installed game, not included here.
