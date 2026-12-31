# Silksong Mods

[Polski](README.pl.md)

One installer for PikselYT mods for Hollow Knight: Silksong. Tick what you want in the game and press one button.

![Installer window](docs/img/okno-en.png)

- **Install:** tick the mods. The installer finds the game and downloads only what you choose.
- **Update:** open the same file again. It shows which mods have a newer version. Your settings stay.
- **Remove:** untick a mod. It is removed together with its settings. After the last one BepInEx is removed too, if this installer added it and no other mods use it.

Works on Windows. The mods do not replace game files, and their options are in the game, in the "Mods" tab. The installer is in English and Polish.

## Mods

| Mod | What it does | Repo |
|---|---|---|
| Stats | enemy and boss health, weapon and skill damage; in every language of the game and in Polish | [silksong-statystyki](https://github.com/PikselYT/silksong-statystyki) |
| Polish Translation | the whole game and Sea of Sorrow in Polish | [silksong-po-polsku](https://github.com/PikselYT/silksong-po-polsku) |

## For developers

- `docs/mody.json`: the mod catalogue, the only source of the list for the page and the installer.
- `instalator/`: `menedzer.ps1` downloads, checks SHA-256 sums, installs and removes; `okno.ps1` is the window; `Instalator.cs` packs it all into an `.exe`.
- `strona/szablon.html`: page template with `[[Polish||English]]` texts. The build makes `docs/index.html` (English) and `docs/pl/index.html` (Polish) from it.
- `build.ps1`: builds the page and `release/SilksongMody.exe`.
- `testy/menedzer.ps1`: install, update and remove on a dummy game.

A fan project, not affiliated with Team Cherry.
