# Roguelike Dungeon

A port of [Shattered Pixel Dungeon](https://github.com/00-Evan/shattered-pixel-dungeon) to Roblox,
rewritten in Luau. The game plays as the original does: the same dungeon from the same seed, the
same rules, the same art.

Play it on Roblox: https://www.roblox.com/games/70530732635618

## Credits

- **Shattered Pixel Dungeon** by Evan Debenham (Shattered Pixel), © 2014-2026, GPL-3.0.
  This port follows v4.0.3 (commit `0fbf411`).
- **Pixel Dungeon** by Oleg Dolya (Watabou), © 2012-2015, GPL-3.0, which Shattered Pixel Dungeon
  is built on.
- The game's art, music, sounds and translations come from Shattered Pixel Dungeon and its
  translators, and keep its licence.
- The Roblox port: AstrosApp.

This is not an official version of Shattered Pixel Dungeon and is not endorsed by its authors.

## Licence

GPL-3.0, the same as the original: see [LICENSE](LICENSE). The complete source of the game as it
runs on Roblox is this repository.

Every file ported from the original was modified: translated from Java to Luau for Roblox between
2026-11-29 and 2026-12-02 (see each file's header). The Roblox-only parts (the revive and hero
passes sold for Robux, the save service, the store prompts, the black box that records play) are
new files and are marked as not part of the original.

## Layout

```
src/shared/      the game in Luau: engine, utilities, game logic, assets as data
src/client/      the Roblox client: input, the canvas, the start-up
src/server/      the Roblox server: saves, purchases, play records
src/lang/        the original's translations, converted
tests/           Lune tests, including golden masters against the Java original
tools/oracle/    Java programs that print the original's results for the tests
tools/assets/    turns the original's PNG files into Luau modules
tools/audio/     packs the original's sounds and music for upload
tools/messages/  converts the original's translations
docs/            the porting rules, the plan and a map of the original
```

The original's source is expected next to this repository, at `../spd-reference` (a clone of
the repository above at the commit named in Credits). It is read by the asset baker and the
oracles; it is never copied in whole. Some comments refer to `docs/DECISIONS.md`, the
maintainers' design notes, which are not published.

## Building and checks

Tools are pinned in `rokit.toml` (Rojo, StyLua, Selene, Lune, luau-lsp).

```
scripts/check.sh               # format, lint, Lune tests, types, Rojo build
rojo build -o game.rbxl        # the place
```
