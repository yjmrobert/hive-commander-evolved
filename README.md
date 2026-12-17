# Hive Commander Evolved

Leave your engineer behind and direct a biter hive, in Factorio 2.1 with Space Age.

This is a fork of [Hive Commander](https://mods.factorio.com/mod/Hive_Commander) 1.8.1 by Deablo. It adds:

- Factorio 2.1 support.
- Engineers can build normally. In 1.8.1, anything an engineer placed was destroyed and its item lost.
- Fixes for unit orders not being saved, and for receding creep turning all ground to grass.

The full list is in the [changelog](hive-commander-evolved/changelog.txt), and how to play is in the [guide](hive-commander-evolved/readme.md).

## Install

Put the zip from [Releases](https://github.com/yjmrobert/hive-commander-evolved/releases) in your Factorio `mods` folder without unzipping it. In multiplayer, the server and every player need the same version. It can't be enabled together with the original Hive Commander.

## Development

- `./build.sh` writes the zip to `dist/`.
- `tests/run.sh <factorio dir> <mod> ignored|rejected|hive` plays the mod headless with a test player. It needs Factorio 2.1.24 or later.
- `tests/server.sh <factorio dir> <mod dir> [extra mods dir]` checks saving and reloading on a private localhost server.

## Credits and license

MIT, see [license.txt](hive-commander-evolved/license.txt). Built on Hive Commander by Deablo, Hive Mind Reworked by Stalin, and Unit Control by Klonan. Art and sounds from Space Age belong to Wube Software and are used from the installed game, not included here.
