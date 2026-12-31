# Silksong Mods

[Polski](README.pl.md) | [Website](https://pikselyt.github.io/silksong-mods-hub/)

One installer for PikselYT mods for Hollow Knight: Silksong. [Download it](https://github.com/PikselYT/silksong-mods-hub/releases/latest/download/SilksongModsHub.exe), tick what you want in the game and press one button.

![Installer window](docs/img/okno-en.png)

- **Install:** tick the mods. The installer finds the game and downloads only what you choose.
- **Update:** open the same file again. It shows which mods have a newer version. Your settings stay.
- **Remove:** untick a mod. It is removed together with its settings. After the last one BepInEx is removed too, if this installer added it and no other mods use it.

Works on Windows. The mods do not replace game files, and their options are in the game, in the "Mods" tab. The installer is in English and Polish.

## Mods

| Mod | What it does | Repo |
|---|---|---|
| [Stats](https://pikselyt.github.io/silksong-stats/) | enemy and boss health, weapon and skill damage | [silksong-stats](https://github.com/PikselYT/silksong-stats) |
| [Quality of Life](https://pikselyt.github.io/silksong-qol/) | Return to Bench, tool loadouts, fast dialogue, a quicker beginning, map marks | [silksong-qol](https://github.com/PikselYT/silksong-qol) |
| [Polish Translation](https://pikselyt.github.io/silksong-po-polsku/) | the whole game and Sea of Sorrow in Polish | [silksong-po-polsku](https://github.com/PikselYT/silksong-po-polsku) |
| [Boss Rematch](https://pikselyt.github.io/silksong-boss-rematch/) (coming soon) | fight a beaten boss again, with a timer, a no-hit check, and boss health and damage to choose | [silksong-boss-rematch](https://github.com/PikselYT/silksong-boss-rematch) |

Stats, Quality of Life and Boss Rematch follow the language of the game. The mods are tested on the GOG version 1.1.33502. The installer also looks for the Steam version, but that has not been tested yet.

## For developers

- `docs/mody.json`: the mod catalogue, the only source of the list for the page and the installer.
- `instalator/`: `menedzer.ps1` downloads, checks SHA-256 sums, installs and removes; `okno.ps1` is the window; `Instalator.cs` packs it all into an `.exe`.
- `strona/szablon.html`: page template with `[[Polish||English]]` texts. The build makes `docs/index.html` (English) and `docs/pl/index.html` (Polish) from it.
- `build.ps1`: builds the page and `release/SilksongModsHub.exe`.
- `testy/menedzer.ps1`: install, update, remove and failures (no internet, a broken download, the game running, no game found) on a dummy game.

## Authors

* **PikselYT:** the idea, decisions about how it looks and works, testing in the game.
* **Claude (AI by Anthropic):** installer, website and automated tests, and the code of the mods.

A fan project, not affiliated with Team Cherry.
