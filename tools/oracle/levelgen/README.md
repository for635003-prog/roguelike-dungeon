# Level-generation oracle

The original Shattered Pixel Dungeon v4.0.3, built headless from `../spd-reference`, starts a new
Warrior game for a seed and prints what floors 1 to 5 hold (1 to N with `--floors N`). Ports of
Dungeon, Level, the builders, painters and rooms are checked against what it prints
(`tests/fixtures/levels`). Seeds 1 to 8 and the returning seeds 1 to 3 are dumped with `--floors 10`,
so the prison and Tengu's floor are compared too; a floor that is not a `RegularLevel`
(`PrisonBossLevel`) has no `rooms`, `doors`, `roomEntrance` or `roomExit`, and its placed things lie
in room -1.

```
bash tools/oracle/run-levelgen.sh --seed 1 > tests/fixtures/levels/seed-1.json
bash tools/oracle/run-levelgen.sh --rooms --seed 1 > tests/fixtures/levels/rooms-seed-1.json
```

Options: `--seed N` (a seed number, as `Dungeon.seed`) or `--seed-text TEXT` (typed as a custom
seed, `AAA-BBB-CCC` or any text), `--floors N` (floors 1 to N, default 5), `--unseeded N` (see
"What the seed does not decide", default 0), `--returning` (the profile of a returning player, see
"Profiles"), `--rooms` (the rooms mode below). `--seed` takes only what a new game without a custom
seed can have, `[0, 5429503678976)` (`DungeonSeed.randomSeed`), and refuses anything else with a
message: a negative seed comes from a custom seed (`--seed-text -5`), and daily seeds
(`lastDaily + TOTAL_SEEDS`) need the daily path, which is not replayed. The first run downloads and
compiles for about 30 seconds; after that a seed takes about 4 seconds, 6 in rooms mode.
`LEVELGEN_REBUILD=1` compiles the original again. `LEVELGEN_OUT` names the directory under the
cache that the oracle's own classes are compiled into (default `oracle`), so worktrees sharing one
cache can run it at once.

Every `tools/oracle/run-*.sh` reads the JDK and the compiled original from `ORACLE_CACHE` and the
jars from `ORACLE_LIB` when they are set (by default `tools/oracle/levelgen/.cache` and
`tools/oracle/lib` of the checkout). Point every worktree at one build outside the repository:
compiling the original takes about 1 GB of memory and 322 MB of disk per copy. Each oracle writes
its own classes under the cache (`$ORACLE_CACHE/painters` and so on), so two runs of the same oracle
at once must not share one.

## What runs

- **JDK.** Temurin 17.0.20.1+1, the build the original's desktop release bundles
  (`desktop/build.gradle`), downloaded into `tools/oracle/levelgen/.cache/jdk-17.0.20.1+1` (Windows
  zip or Linux tar.gz). Java 17 matters: JDK 19+ sizes copied HashMaps differently
  (docs/PORTING.md section 9). A `java` on the PATH is not used.
- **The original, unchanged.** `javac --release 11 -g` (11 is the original's
  `appJavaCompatibility`; `-g` keeps local names for the rooms mode) over every source of
  `SPD-classes`, `core` and `services` (1306 files), into `.cache/original`. No Gradle: the build
  includes the Android and iOS modules, which need their SDKs.
- **Jars**, from Maven Central into `tools/oracle/lib`: what `core` and `SPD-classes` declare (gdx
  1.14.2 with its gdx-jnigen-loader 2.5.2, gdx-freetype 1.14.2, gdx-controllers-core 2.2.4, org.json
  20170516), plus gdx-backend-headless 1.14.2 and gdx-platform 1.14.2 natives-desktop.
- **Assets.** `core/src/main/assets` is on the classpath: `ItemSpriteSheet.Icons` decodes
  `item_icons.png` when the class loads (the Warrior's Scroll of Identify loads it). libGDX's native
  decoder reads the PNG into a Pixmap; nothing is drawn.
- **No stubs.** Nothing of the original or of libGDX is replaced. The platform is set up as
  `DesktopLauncher` does it, on the headless backend: a `HeadlessApplication` with an empty
  listener; `Game.version = "4.0.3"` and `Game.versionCode = 932` (`appVersionName`,
  `appVersionCode`); `SPDSettings.set(new HeadlessPreferences(...))` and
  `FileUtils.setDefaultFileProperties(Absolute, ...)` on a temporary profile that is made empty for
  every run and deleted after it. So a run is a first install (no badges, no journal, the intro
  setting on) unless `--returning` fills the profile first.

The scenes are not run. Their game-logic lines are, in order, in `LevelGenOracle.run`:

0. With `--returning` only, the profile is filled (see "Profiles").
1. `TitleScene`, Play with no games in progress: `selectedClass = null`, `curSlot = 1`.
2. `HeroSelectScene.create`: `Dungeon.hero = null`, `Badges.loadGlobal()`, `Journal.loadGlobal()`;
   the Warrior picked: `selectedClass = WARRIOR`, `randomizedClass = false`.
3. The start button: `Dungeon.hero = null`, `daily = dailyReplay = false`, then `Dungeon.initSeed()`
   (with `--seed-text`, after `SPDSettings.customSeed(text)`), or for `--seed N` what `initSeed`
   does without a custom seed, with the seed fixed: `customSeedText = ""`, `seed = N`.
4. `InterlevelScene`'s loader, `DESCEND` with no hero: `Actor.fixTime()`, `Mob.clearHeldAllies()`,
   `Dungeon.init()`, `Dungeon.newLevel()`, `Dungeon.switchLevel(level, -1)`.
5. Each next floor, as if the hero took the exit at once: `Level.activateTransition`'s
   `beforeTransition()`, then the loader's `Actor.fixTime()` and `descend()`: `Mob.holdAllies`,
   `Dungeon.saveAll()` (to the temporary profile), `depth`/`branch` from the exit's transition,
   `newLevel()`, `switchLevel(level, entrance cell)`.

Left out because they only touch the screen: `GameLog.wipe()`, `ActionIndicator.clearAction()`,
`Game.switchScene`, and everything `GameScene` does. `descend()` is private to `InterlevelScene`, so
its lines are repeated rather than called.

A floor is dumped when `Dungeon.newLevel()` returns, before `switchLevel`. `Dungeon.level` is set to
the new level only while the dump runs, because `Blob.storeInBundle` reads it, as it can when the
game saves. Measured on seeds 1 to 10: running the floors without `switchLevel` and `saveAll`
changes no floor (other than the identity-ordered rooms below); only the `flr_expl_*` entries of
`run`, which `saveAll` writes.

## Profiles

Level generation reads the player's profile as well as the seed: `SPDSettings.intro()` (during the
intro, floor 1's unlocked entrance doors are hidden and the guidebook is placed), the adventurer's
guide (until the searching page is found, floor 2's unlocked entrance doors are hidden and that page
is placed; `RegularLevel.createItems` drops one of the pages not yet found, and region lore pages
only once every page is found), the alchemy guide (`LaboratoryRoom` drops a page not yet found) and
`SPDSettings.challenges()`. The builders do not read it: seed 1's rooms dump made with
`--returning` has the same builds as the first-install one.

- **First install** (the default): the profile is empty. The intro is on and no page is found.
- **`--returning`**: what a finished first run leaves behind. Before the scenes run, the oracle calls
  `SPDSettings.intro(false)` and `findPage` and `readPage` for every page of
  `Document.ADVENTURERS_GUIDE`, writes the journal with `Journal.saveGlobal(true)` and unloads it, so
  `HeroSelectScene`'s `Journal.loadGlobal()` reads the pages back from the profile. Nothing else is
  set: the alchemy guide and the lore documents stay unfound, there are no badges or rankings, and
  challenges stay 0.

The dump's header says which profile it is (`profile`) and holds the two settings as the new game
finds them, after `HeroSelectScene` has loaded the journal (`intro`, `guidePages`).

## What the seed does not decide

- **Clock-seeded generators.** The base of the generator stack (`Random.resetGenerators`) and
  `Random.pushGenerator()` without a seed are seeded from the clock. The second one places the
  guidebook on floor 1 and the searching guide page on floor 2 of a first install
  (`EntranceRoom.placeEarlyGuidePages`), and where they land can change the grass around them. Here
  both are `new java.util.Random(U)` with `U` from `--unseeded` (default 0), so a run repeats. A
  spec does the same by making `Random.JRandom.unseeded` return `Random.JRandom.fromLong(hi, lo)`
  of `U`. Every floor's `baseDraws` is 0 for the 44 seeds surveyed: the base generator is never
  drawn while a floor is made.
- **The end of `Dungeon.init`.** `Dungeon.init` calls `Random.resetGenerators()` part way through
  (Dungeon.java:254), and the rest of it (`Statistics.reset()` to `new Hero()`, `hero.live()` and
  `initHero`) runs on the clock-seeded base that call makes. The tracer cannot see or replace that
  base until `Dungeon.init` returns, so `init.baseDraws` does not count its draws. Instead the oracle
  checks the window and stops with an error if anything used it. `java.util.Random`'s seed
  uniquifier, read before and after `Dungeon.init`, tells how many clock-seeded generators were made:
  the base, plus one for each unseeded `pushGenerator()` the tracer saw before the reset, so an
  untraced unseeded push is caught. And a `new java.util.Random()` that was never drawn holds
  `(uniquifier ^ nanoTime ^ 0x5DEECE66D) & (2^48 - 1)`, so the base's state gives back a `nanoTime`
  between the two readings only if nothing drew from it. For the Warrior nothing does. A seeded
  block pushed and popped inside the window would still go unlisted in `init.rng`, but it cannot
  change a later draw unless it drew its seed from the base, which the check catches.
- **`MissileWeapon.setID`** is `new SecureRandom().nextLong()`. Its bundle key `set_id` is written
  `"*"`.
- **Identity-hash order.** `SecretLaboratoryRoom` and `SecretLibraryRoom` pick their potions and
  scrolls with `Random.chances` over a `HashMap` keyed by `Class`, which Java walks in identity-hash
  order. That order is the same for every run of this command on one machine, but the JVM decides
  it, not the seed. Measured on seeds 5 and 10 (2026-11-30, a 16-core Windows machine): JDK 21.0.7
  and `-XX:hashCode=2`, `3` or `4` gave other potions and scrolls there, and nothing else in the
  dump changed; `-Xint`, `-XX:ActiveProcessorCount=2` or `16` and `-XX:+UseSerialGC` gave the
  same dump. The random numbers drawn are the same; only which class each draw names differs. A
  port iterates such maps in insertion order (docs/PORTING.md section 4), so specs compare
  everything in these rooms except the classes of the items in their heaps (docs/PORTING.md
  section 8; `compareFloor` in the spec). The dump lists the two rooms in `identityOrdered`, and
  every heap says which room it is in. Regenerating seeds 5 and 10 elsewhere may write other classes
  in those heaps and nothing else. Of seeds 1 to 40, 14 have one of these rooms on floors 2 to 4.
- **Order of hash sets of objects.** `level.mobs` (a `HashSet` of mobs) and `level.blobs` (keyed by
  `Class`) are written sorted, by cell and by class name. `Statistics.itemTypesDiscovered` (a
  `HashSet<Class>`) is written sorted inside its bundle.

Measured: seeds 1 to 10, each run twice on JDK 17, gave byte-identical dumps; JDK 21 differed only
in the identity-ordered rooms (seeds 5, 7, 10). The rooms mode repeated byte for byte too (seeds 1
and 5), and its last build per floor is the full dump's rooms moved by one offset.

## Format

UTF-8 JSON with `\n` line ends, written by hand so the keys keep their order. Arrays of things have
one thing per line. Class names drop the `com.shatteredpixel.shatteredpixeldungeon.` prefix and
keep `$` for nested classes (`plants.Firebloom$Seed`). Cells are `x + y * width`. A long is a
string when it does not fit a double exactly (past 2^53).

Top level: `format` (`"levelgen-1"`), `mode` (`"full"` or `"rooms"`), `original`, `versionCode`,
`jdk`, `seed` (string), `seedCode` (`DungeonSeed.convertToCode`, or `null` for a negative custom
seed, which has no code), `customSeed`, `heroClass`, `profile` (`"first-install"` or
`"returning"`), `intro` (`SPDSettings.intro()` as the new game starts), `guidePages` (every page of
the adventurer's guide in the document's order, with its state as the new game starts: 0 not found,
1 found, 2 read), `unseeded` (string), `identityOrdered` (room classes, see above), `init` (full
mode), `floors`.

`init`: `rng`, the generator blocks of `Dungeon.init` (its `pushGenerator(seed + 1)` block is ended
by `resetGenerators`, not popped); `baseDraws`; `run`, the run-wide state after `init`.

Each floor, full mode:

- `depth`, `branch`, `level` (class), `levelSeed` (`Dungeon.seedCurDepth()`, string), `feeling`,
  `width`, `height`, `viewDistance`, `locked`, `entrance` and `exit` (cells, from `entrance()` and
  `exit()`).
- `map`: `height` rows of `width` terrain ids (`levels.Terrain`).
- `passable`, `losBlocking`, `flamable`, `secret`, `solid`, `avoid`, `water`, `pit`, `openSpace`,
  `discoverable`: `height` strings of `width` `0`/`1`.
- `visited`, `mapped`: the same rows for what the level saves of the hero's exploring (all `0` when a
  floor is made).
- `levelBundle`: what `Bundle.put(key, level)` stores for the level, without the keys the floor lists
  elsewhere (`map`, `visited`, `mapped`, `transitions`, `heaps`, `plants`, `traps`, `customTiles`,
  `customTerrain`, `customWalls`, `mobs`, `blobs`): `version`, `width`, `height`, `locked`,
  `feeling`, `mobs_to_spawn`, `respawner`, `targeted_cells` and, for a `RegularLevel`, `rooms`.
- `roomEntrance`, `roomExit`: indices into `rooms`.
- `rooms`, in `RegularLevel.rooms` order when `newLevel()` returns (after the painter's shuffle and
  every later `randomRoom` shuffle, so the order also depends on what the items drew): `i`, `class`,
  `left`, `top`, `right`, `bottom`, `sizeCat` (standard rooms), `connected` (`[room, door]` pairs in
  the `LinkedHashMap`'s order; `door` indexes `doors`), `neighbours` (room indices in list order).
- `doors`: every door once, in the order the rooms reach them: `i`, `cell`, `x`, `y`, `type`,
  `rooms` (the two rooms).
- `transitions`, in list order: `type`, `cell`, `left`, `top`, `right`, `bottom`, `destDepth`,
  `destBranch`, `destType`.
- `traps`, `plants`, `heaps`, `mobs`, sorted by cell: `cell`, `room` (the index
  `RegularLevel.room(cell)` finds, or -1), `class` (heaps: `type` and `items`, the item classes in
  heap order; traps: `visible`, `active`), and `bundle`.
- `blobs` (sorted by class: `class`, `volume`, `bundle`), `customTiles`, `customTerrain`,
  `customWalls` (`class`, `tileX`, `tileY`, `tileW`, `tileH`, `bundle`).
- `rng`: the floor's generator blocks (below), `baseDraws`.
- `run`: the run-wide state after the floor, stored as `Dungeon.saveGame` stores it: limited drops,
  quests, special and secret room queues, `Statistics`, `Generator` (the init dump also has the
  scroll, potion and ring labels).

A `bundle` is what `Bundle.put(key, object)` stores for the object, which is what a save holds:
`__className` and its `storeInBundle`, keys sorted. Numbers are org.json's (a float is printed as
the double it widens to).

### Generator blocks

Every `Random.pushGenerator ... popGenerator` block, in the order they were pushed:

- `n` (1-based in its list), `parent` (the enclosing block's `n`, 0 for none), `depth` (stack size
  with the block on it; the base is 1), `at` (who pushed: class, method, line of the original),
  `seeded` (false for `pushGenerator()` without a seed).
- `start`, `end`: the 48-bit state of the block's `java.util.Random` when pushed and when popped,
  as a number. The port's `JRandom` holds it as `shi * 2^24 + slo`.
- `draws`: calls to `next(bits)` the block's generator made (`nextInt`, `nextFloat` once each,
  `nextLong` twice, `nextInt(bound)` once per try). Count them in a port by wrapping
  `JRandom.next`.
- `parentDraws`, `parentState`: where the generator under the block stood when it was popped, the
  same as when it was pushed: its draws since it was pushed (since the oracle started, for the
  base) and its state.
- `closedBy`: `pop`, or `resetGenerators` for `Dungeon.init`'s block.

The tracing does not change a draw. The stack is the original's private static `ArrayDeque`; the
oracle swaps in an `ArrayDeque` subclass that sees each push and pop, and swaps each pushed
generator for a `java.util.Random` subclass in the same state that counts `next(bits)` and calls
the original's. The two `pushGenerator` overloads are told apart by the line of `Random.java` that
pushed, found by calling each once at start. Reading the state needs
`--add-opens java.base/java.util=ALL-UNNAMED`. The one stretch it cannot watch, the end of
`Dungeon.init`, is checked instead (see "What the seed does not decide").

### Rooms mode

`--rooms` prints, per floor, what each builder run handed to the painter, before a room is moved,
for checking builders before painters exist. The floors are made exactly as in full mode;
`LevelGenRooms` runs `LevelGenOracle` in a second JVM through the JDK's debugger interface (JDI) and
stops at the line of `RegularLevel.build()` that reads `return painter().paint(this, rooms);` (found
in the source, so a moved line is still found), where it calls `LevelGenOracle.builtRooms(this,
initRooms)`. A breakpoint reads the original without changing it; no subclass or stub can reach
these rooms, which live only inside the level `Dungeon.newLevel()` creates.

Each floor has `depth`, `branch`, `level`, `levelSeed`, `feeling` and `builds`, one per call of
`build()` that got rooms from the builder (more than one when a painter fails and `create()` builds
again; it did not happen on any floor of seeds 1 to 40): `build` (1-based), `phase` (the `n` of the generator block on top, the floor's
`Level.create` block), `draws` and `state` of that generator at the breakpoint, `input` (the
`initRooms` list after its shuffle: `class`, and `out`, its index in `rooms` or -1), and `rooms` in
the builder's order, in the builder's coordinates (often negative): `i`, `class`, `left`, `top`,
`right`, `bottom`, `sizeCat`, `connected` (`[room, null]`: doors come with the painter),
`neighbours`.

## The mining level

`--mine` (with `--floors 15`) makes the floors of the main path as usual until one has the
Blacksmith's branch exit (`BlacksmithRoom`, floor 12, 13 or 14; floor 14 always has it), then the
hero takes that exit instead of the regular one, as the scenes do (`Level.beforeTransition`,
`Actor.fixTime`, `Mob.holdAllies`, `Dungeon.saveAll`), and the original makes the mining level
(`MiningLevel`, the same depth in branch 1). Only that floor is printed, with `from` holding the
game file saved on the way in (depth, branch 1 and `BRANCH_ENTRANCE`); a port loads it and makes
the one floor. `--quest-type T` writes `Blacksmith.Quest`'s private `type` by reflection just
before the exit is taken, so the saved game and the level both have it: the original rolls 1
(crystal) or 2 (gnoll) and never 3 (fungi), whose rooms and mobs are still in its code.

## The vault

`--vault` (with `--floors 19`, or `--floors 20` when the entrance is on floor 19) is `--mine` for the
Imp's quest: the floors of the main path are made as usual, the Blacksmith's branch exit is passed
by, and the first floor of 16 or deeper with a branch exit (`AmbitiousImpRoom`, floor 17, 18 or 19;
floor 19 always has it) is left through it into the vault (`VaultLevel`, the same depth in branch
1). Only that floor is printed, with `from` holding the game file saved on the way in. The hero takes
the exit as the scenes do; what `CityLevel.activateTransition`'s window does to him on the way in
(his belongings stored in the escape crystal, cloth armour) happens after the vault is made and is
not part of it.

The vault's consumables are shuffled by a bare `java.util.Collections.shuffle(list)`, which draws
from `Collections`' own static generator, made clock-seeded on its first use. The oracle sets that
generator to `new java.util.Random(unseeded)` by reflection before anything runs (run-levelgen.sh
opens `java.util`), and the port's run does the same (`J.Collections.r`), so the dump repeats.

## Fixtures

In `tests/fixtures/levels`, all printed by `run-levelgen.sh` as committed:

- `seed-N.json` (full) and `rooms-seed-N.json`, first install, for seeds 1, 2, 3, 4, 6, 8, 13 and
  5429503678975 (`ZZZ-ZZZ-ZZZ`, the largest), chosen so the floors have every feeling (chasm,
  water, grass, dark, large, traps, secrets), and for seeds 5 (a `SecretLaboratoryRoom` on floor 2)
  and 10 (a `SecretLaboratoryRoom` on floor 2 and a `SecretLibraryRoom` on floor 4).
- `returning-seed-N.json` (full, `--returning`) for seeds 1, 2 and 3.
- Full dumps only, first install: seeds 7 and 9 (a Thief on floor 4), 11, 12, 42 (a HermitCrab),
  1000000000000 (a GnollExile) and 5429503678974 (`ZZZ-ZZZ-ZZY`); and typed custom seeds
  (`seed-text-*.json`): `AAA-BBB-CCC` (a code), `roguelike` (text, hashed) and `-5` (a negative
  seed, which has no code). `returning-seed-text-dungeon.json` is the text `dungeon` for a
  returning player.
- `mine-seed-N.json` (`--mine --floors 15`) for seeds 1 to 8 (crystal: 3, 6, 8; gnoll: the
  others), `mine-returning-seed-N.json` for seeds 1 to 4 (crystal: 3), and `mine-fungi-seed-N.json`
  (`--quest-type 3`) for seeds 9 and 10.
- `city-seed-N.json` (`--from 16 --floors 20`) for seeds 1 to 8 and `city-returning-seed-N.json`
  for seeds 1 and 2: the city and the Dwarf King's arena, each with the Imp's vault entrance
  (`AmbitiousImpRoom`) on one of floors 17 to 19. `--reload` gives the same floors for seeds 1 and
  2.
- `vault-seed-N.json` (`--vault --floors 19`; `--floors 20` for seeds 4 and 7) for seeds 1 to 8
  (entered from floor 17: seeds 2, 3 and 5; 18: seeds 1, 6 and 8; 19: seeds 4 and 7), and
  `vault-returning-seed-N.json` for seeds 1 and 2.

- Dumps made with `--from F` start deeper, with the game file the original saved on the way down
  to F (`from`), which the port loads before going on: `caves-seed-N.json` and
  `caves-returning-seed-N.json` (`--from 11 --floors 15`), and `halls-seed-N.json` for seeds 1 to 8
  and `halls-returning-seed-N.json` for seeds 1 and 2 (`--from 21 --floors 26`: the demon halls,
  Yog-Dzewa's floor and the Amulet's floor). `LEVELGEN_ONLY=halls- lune run tests/run --one
  levelgen.spec.luau` compares only the floors of the fixtures whose name holds the text.

`tests/spec/levelgen.spec.luau` checks:

- that they are there: seeds 1, 2 and 3 as first installs and a few others, seed 1 as a returning
  player, a fixture with each identity-ordered room, and a full dump for every rooms dump; eight
  runs or more into the mining level, one of them a returning player's, covering the three quest
  types; eight runs or more down to the city, one of them a returning player's, with the Imp's
  vault entrance; eight runs or more into the vault, one of them a returning player's, entered
  from floors 17, 18 and 19;
- that the header matches the profile (`intro`, every guide page's state), and that the profile
  shows on the floors: a first install has the guidebook in floor 1's entrance room and the
  searching page in floor 2's, a returning player has no guidebook and no guide page anywhere, and
  `placeEarlyGuidePages`' unseeded block draws only on the floors where it places a page;
- that each floor is whole: maps and flag arrays are width by height; rooms, doors, heaps, mobs,
  traps, plants and transitions point at what exists and lie inside the level; placed things are
  sorted by cell;
- that the generator blocks nest, each one closes, and `baseDraws` is 0 in `init` and on every
  floor;
- against the ported Random: each floor's `levelSeed`; the `seedForDepth` block's start, end and
  draws; the start of `Dungeon.init`'s block (`seed + 1`) and of each `Level.create` block (the
  floor's seed); that every `Generator.random` and `Generator.randomArtifact` block starts where
  `pushGenerator` of one of the run state's category seeds (`*_seed`) starts; that every unseeded
  block starts where `new java.util.Random(unseeded)` does; and, for every block, that `end` is
  `start` stepped by `draws` calls to `next`, and that `parentState` is the parent block's `start`
  stepped by `parentDraws` (the base's state and 0 draws when the parent is the base);
- that `compareFloor`, the comparison a port's spec makes against a fixture, finds a floor equal to
  itself, accepts other item classes in heaps of identity-ordered rooms but not another cell, heap
  type, quantity or number of items there, and does not accept another item class anywhere else;
- that each rooms dump is its full dump's rooms before the painter's shift.

- that the port makes the same floors: for every full dump, `tests/lib/levelgen_port.luau` runs the
  port's new-game path as `LevelGenOracle.run` runs the original's (the same profile, seed or seed
  text and unseeded generator) and dumps each floor the same way, and every floor must equal the
  dump under `compareFloor`: the map, flags, `visited`, `mapped` and `levelBundle`, rooms, doors,
  transitions, every placed thing with its bundle, the run's state, and every generator block
  (its `at` aside, which only the original knows); the header and `init` too. What waits for a
  class not ported yet is listed in the spec's `UNPORTED` (the later quests in the run's `quests`)
  and must be absent from the port's floors; the custom tiles are compared like the rest;
- that a floor's save loads back: each level the port made for seeds 1, 2 and 5, written and read
  back as a save, stores the same bundle again.
