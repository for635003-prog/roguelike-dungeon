# Plan

How the port is built, stage by stage. Each stage has a test that says it is done. It rests on a
map of the original made by reading the v4.0.3 source on 2026-11-30, one file per subsystem in
docs/map (how it works, what the sewers need, Java constructs to watch, risks). Numbers are Java
lines.

A full sewers run (floors 1-5 with Goo) needs about 106k lines of the original: items 27k,
scenes/UI/windows/tiles 19.7k, levels 17.5k, sprites and effects 12.3k, mobs 7.1k, engine 5.6k,
core 5.2k, buffs and blobs 4.7k, utilities 4.3k, hero 2.8k. That is why stage 2 is one floor and
stage 3 the rest of the sewers.

## Stage 0 — foundations (#1, done)

Java emulation, class loader, seeded Random, porting rules (docs/PORTING.md).
Done when: Random and the collections match the compiled original. They do.

## Stage 1 — engine and tools

Everything the game code stands on, each piece with its specs.

| Package | Java | Notes |
| ------- | ---- | ----- |
| Geometry and helpers: Point, PointF, Rect, RectF, GameMath, ColorMath, BArray, Signal | ~1.1k | Rect.center draws from Random |
| PathFinder, Graph | ~0.5k | hot path: buffers, `--!native`; distances checked against Java |
| ShadowCaster, Ballistica, ConeAOE | ~0.45k | against a level interface; checked against Java |
| Bundle, Bundlable, Reflection as the class registry, FileUtils over a store | ~0.9k | longs as strings; round trips |
| Messages: the original's 9 English .properties as data, get/format/capitalize/titleCase, Languages (English) | ~0.6k + data | modules under 180k characters |
| Fonts: the original's FreeType text baked per size and zoom by a Java tool on libGDX's own FreeType; BitmapText's pixel font | tool + data | exact glyphs, loaded per zoom |
| Level-generation oracle: the original built headless, dumping a seed's floors 1-5 | tool | the check for stage 2 and 3 levels |
| noosa core on the GPU (A3): Game loop, Gizmo, Group, Scene, Visual, Image, Camera, the Roblox presenter, textures from the baked PNGs | ~1.8k | done by the lead, it sets the API |
| noosa leaves: TextureFilm, MovieClip, Tilemap, NinePatch, SkinnedBlock, ColorBlock, PseudoPixel, BitmapText, RenderedText, Component | ~2.3k | over the core |
| Input: PointerEvent, KeyEvent, ScrollEvent, KeyBindings, GameAction, PointerArea, ScrollArea, from UserInputService | ~1.1k | newest listener first |
| Tweeners, Emitter, PixelParticle; Sample and Music over Roblox Sound | ~1.1k | sounds need uploading (owner's account) |

Done when: in Studio, a test scene shows a sewer tilemap scrolled by the camera, an animated rat,
a window with the original's chrome and text, and a button that reacts to a click; the specs pass.

## Stage 2 — the first floor

A Warrior plays floor 1, generated from a seed exactly as the original generates it.

- Core: Dungeon (init, newLevel, switchLevel, observe), Actor (the turn loop as a frame step), Char,
  Buff and FlavourBuff, Statistics, Challenges, QuickSlot, LimitedDrops; Badges, Bones, Catalog,
  Bestiary as stubs with the same API.
- Levels: Terrain, Level, RegularLevel, SewerLevel, Builder, RegularBuilder, LoopBuilder,
  FigureEightBuilder, Painter, RegularPainter, SewerPainter, Patch, Room, StandardRoom,
  ConnectionRoom, TunnelRoom, EmptyRoom, the floor-1 rooms (SewerPipe, Ring, WaterBridge,
  RegionDecoPatch, CircleBasin, Plants, Platform, Fissure, Striped, Study), entrance and exit
  variants, Door, HighGrass, LevelTransition, Chasm, Maze, Trap, WornDartTrap.
- Hero: Hero, HeroClass (Warrior), HeroAction, Belongings, Talent (Warrior tier 1), BrokenSeal.
- Mobs: Mob, MobSpawner, Rat, Albino, Snake, the CharSprite/MobSprite stack.
- Items: Item, Heap, Generator (all tables as data), ItemStatusHandler, EquipableItem, Weapon,
  MeleeWeapon, MissileWeapon, Armor, the kit, floor-1 drops; Potion, Scroll, Runestone bases.
- Scenes and UI: PixelScene, TitleScene, HeroSelectScene, InterlevelScene, GameScene, the tiles
  (DungeonTilemap and friends, FogOfWar), StatusPane, Toolbar, GameLog, QuickSlotButton, Window,
  WndBag, WndInfoItem, WndUseItem, WndGame.

Done when: on Roblox, title to game, a Warrior walks floor 1 of seed X, which matches the oracle's
floor 1 of seed X cell for cell, fights rats and snakes, picks up and uses items, and goes down.

## Stage 3 — the sewers

Floors 2-5 and Goo. Every room, special room, secret room and trap of floors 1-5, plants,
all floor 1-5 mobs, all items that drop there (wands and rings included; artifacts later),
buffs and blobs, hunger, searching, saves between floors on a DataStore, death, rankings, restart.

Done when: a full run from floor 1 to Goo's death plays on Roblox, floors match the oracle, a
save survives leaving and rejoining.

## Later stages

Ordered by the original's own progression; each is one stage with the same kind of test.

- Prison (6-10) with Tengu, the Ghost and Wandmaker quests, shops.
- Caves (11-15) with DM-300; City (16-20) with the Dwarf King; Halls (21-25) with Yog; the Amulet.
- The other classes (Mage, Rogue, Huntress, Duelist, Cleric), subclasses, talents to tier 4,
  armor abilities.
- Artifacts, alchemy, exotics, trinkets, challenges, badges, the journal, daily runs.
- Other languages: the original's 23 translations and its language choice ship with issue #143
  (docs/DECISIONS.md A9), with this game's own texts translated into all 23
  (tools/messages/own-strings.md).
- Co-op for 2-4 players (D4).

## How the work is split

The lead (the agent that owns this plan) writes what sets an API other code depends on: the
foundations, the noosa core, Actor and Char, Level and Room, Item and Generator, Hero, Mob. Leaf
classes over a finished base go to agents in parallel, one package per issue, each on its own
branch and pull request, each with specs against the original. A package lists the files it owns;
two agents never write the same file.
