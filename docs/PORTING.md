# Porting rules

Binding for every agent that ports a Java class. The goal is a port that reads like the original:
someone holding the Java file and the Luau file side by side can follow them line by line. When
this file and your instinct disagree, this file wins; when this file says nothing, port the Java
literally and add the case here in the same pull request.

## 1. Where things go

- One Java top-level class is one Luau module, at the same path under `src/shared`:
  `com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Rat.java` becomes
  `src/shared/spd/actors/mobs/Rat.luau`; `com/watabou/noosa/Image.java` becomes
  `src/shared/watabou/noosa/Image.luau`.
- Static nested classes live in their outer class's module, as fields of it: `Room.Door`.
- The Java library emulation lives in `src/shared/java` (§4). Roblox-only code lives in
  `src/client/Platform` and is the only code that touches Instances or services.

## 2. Header

Every ported module starts with the original's notice, then one line saying it is a port:

```lua
-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Rat.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
```

Watabou-only files (SPD-classes) keep the copyright lines their Java header has.

## 3. Classes and the J loader

Every class is reached through `J`, never through `require` directly:

```lua
local J = require(script.Parent...J)   -- the one require a ported module needs, besides Class
local Class = J.Class

local Mob = J.Mob                       -- the superclass: allowed at the top level
local Rat = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat", Mob)

function Rat:init()
	Mob.init(self)                      -- super(): always first
	-- field initializers and instance initializer blocks, in Java source order
	self.spriteClass = J.RatSprite
	self.HP, self.HT = 8, 8
	self.defenseSkill = 2
	self.maxLvl = 5
end

function Rat:damageRoll()
	return J.Random.NormalIntRange(1, 4)
end

return Rat
```

- `J.Name` loads the class whose simple name is `Name` on first use and caches it. At the top
  level of a module, touch `J` only for the superclass and implemented interfaces. Every other
  class is looked up inside functions. That is what keeps the hundreds of mutual references in
  the original from becoming require cycles.
- Two classes share a simple name (`Corrosion`, `SmokeBomb`): reach them as
  `J.get("spd/actors/buffs/Corrosion")`.
- `Class.new(fullName, super)` takes the Java qualified name (with `$` for nested classes). Saves
  and string lookup both use it.
- `init` is the constructor and the field initializers together. Java runs super's constructor,
  then field initializers and `{ }` blocks in source order, then the constructor body; do the
  same inside `init`. Overloaded constructors become one `init` with optional arguments.
- `Class.make(Rat, ...)` is `new Rat(...)`. `Class.isA(obj, Mob)` is `obj instanceof Mob`.
  `Class.of(obj) == Rat` is `obj.getClass() == Rat.class` (exact class, used by recycle and
  buffs).
- A super call is `Mob.act(self)`. Never `self.super`.
- Static fields are fields of the class table (`Rat.FOO`). Statics with plain values are set at
  the top level. A static initializer that needs other classes (class lists, chance tables)
  goes in `function Rat.__clinit()`. J runs it once: after the outermost load has finished (so a
  superclass's initializer may list its subclasses, whichever was asked for first), or at once
  when running code is the first to use the class, as Java initializes a class on first use.
- Every class of the original is ported, and is reached as above. `J.opt(name)` (the class, or a
  stand-in no object is an instance of), `J.view(name)`, `J.has(name)` and `J.isStandIn(v)` stay
  in J for the specs, which fake or hide classes; game code does not use them.
- Interfaces: `Class.interface(fullName)` and `Class.implements(cls, iface)`.
- Anonymous classes: a `Callback` or other one-method listener becomes a plain function. An
  anonymous subclass (`new Buff(){...}`, `new Actor(){...}`) becomes an instance of the
  superclass with its overridden methods assigned on the instance:
  `local a = Class.make(J.Actor); a.act = function(self) ... end`. Non-static inner and anonymous
  classes are never saved (Java skips them too).
- A non-static inner class that is a named class (a Buff an item keeps, a Wand's Charger) is
  marked right after it is made: `Class.inner(Wand.Charger)`. Bundle skips such objects on store,
  as Java does.
- A name that is a Luau keyword (`and`, `or`, `not`, `end`, `repeat`, `until`, `then`, `local`,
  `function`, `nil`, `in`, ...) gets a trailing underscore: `BArray.and_`, `BArray.not_`.
- A field that shares its name with a method of the same class keeps the method's name; the
  field gets a leading underscore: Gizmo's field `camera` is `_camera`, Visual's `width` is
  `_width`. Note it in the class's header comment.
- Enums: `J.JEnum.new(fullName, { "NAME", ... })` gives constants with `name()`, `ordinal()`,
  `compareTo`, plus `values()` and `valueOf(name)`. An enum with fields or methods passes a
  constructor and per-constant arguments; see `src/shared/java/JEnum.luau`.
- Overloads: keep the Java name for the overload with the most call sites. A second overload that
  does the same thing with other argument types dispatches on `type()`/`select("#")` in the same
  function. One that does something else gets a suffixed name (`Random.shuffleList`,
  `Random.shuffle`), documented on the definition and in §9.

## 4. The Java library

Under `src/shared/java`, reached as `J.ArrayList` and so on.

- **Arrays** are 0-based: `JArray.new(n, fill)` makes a table with `[0]..[n-1]` and a `length`
  field. `arr[i]`, `arr.length`, `arr[i] = v` port unchanged. Literals: `JArray.of(1, 2, 3)`.
  `new int[w][h]` is `JArray.new2(w, h, 0)`.
- **Collections** have Java's API: `list:add(x)`, `list:get(i)`, `list:size()`,
  `list:remove(x)`, `list:removeAt(i)` (Java's `remove(int)` on a `List<Integer>` is the only case
  that needs care: decide by the Java static type), `map:put(k, v)`, `map:get(k)`,
  `map:containsKey(k)`, `set:contains(x)`.
- **Iteration**: `for (T x : c)` is `for _, x in c do` for arrays and every collection; maps are
  `for k, v in map do` (Java's entrySet order). Never iterate a Java collection with `pairs`.
- **Order** is Java's: `HashMap`/`HashSet` with integer or string keys iterate in Java's bucket
  order; with object keys (identity hash in Java, so random there) in insertion order.
  `LinkedHashMap`/`LinkedHashSet` keep insertion order. `SparseArray` reproduces libGDX `IntMap`.
- watabou's `Random.shuffle(list)` is `Random.shuffleList(list)` (the generator on top of the
  stack). A bare `java.util.Collections.shuffle(list)` (CursingTrap, Mob, Hero, VaultLevel...) is
  `J.Collections.shuffle(list)`: it draws from Collections' own static generator, made unseeded,
  never from the SPD generators. `Collections.sort` and `Arrays.sort` are stable, as Java's are;
  never use `table.sort` for something Java sorts.
- `null` is `nil`. A Java method that returns null returns nil. HashMap and HashSet hold a null
  key or element as Java's do (it hashes as 0); `for k, v in map do` gives a null key as
  `HashMap.NULL` (a nil would end the loop), keySet and entrySet give it as nil.
- Boxed longs (`Long.box`) are interned, so `==` compares them by value, and HashMap keys them
  as Java's HashMap<Long, ...> does (Long.hashCode order).

## 5. Numbers

Luau has one number type, a double. Java has int, long, float and double, and the original
leans on each one's rules. `J.Jm` (Java maths) has the helpers.

- `(int) x` is `Jm.toInt(x)` (toward zero). `Math.round(x)` is `Jm.round(x)` (`floor(x + 0.5)`;
  never `math.round`). `Math.floor`, `Math.ceil`, `Math.abs`, `Math.min`, `Math.max` are `math.*`.
- Integer `a / b` is `a // b` only when both are certainly non-negative; otherwise
  `Jm.idiv(a, b)`. Integer `a % b` is `a % b` only when `a` is certainly non-negative; otherwise
  `math.fmod(a, b)`.
- float arithmetic: wrap in `Jm.f32(...)` wherever the result feeds the random generator or a
  comparison during level generation and anything else run under a pushed generator. Elsewhere
  plain doubles are fine.
- A `long` that stays below 2^53 (Dungeon.seed, turn counts, gold, times) is a plain number.
  A `long` that can hold any 64-bit value (`Random.Long()` with no bound, Generator category
  seeds, `MissileWeapon` set ids) is one boxed value, `Long.box(hi, lo)`, a frozen table of two
  unsigned 32-bit halves; arithmetic on it goes through `J.Long`, and `Random.pushGenerator`,
  `Bundle.put` and `Bundle.getLong...` take it as it is.
- `Integer.MAX_VALUE` is `Jm.INT_MAX`, `Float.MAX_VALUE` is `Jm.FLOAT_MAX`.
- Bit operations use `bit32`, which works on unsigned 32-bit values; `Jm.i32(x)` turns a result
  back into a signed int.

## 6. Strings and text

- Strings are Luau strings. `s.equals(t)` is `s == t`. `String.format` and `Messages.format` are
  `Jm.format`, which understands Java's `%s %d %f %.2f %1$s` forms.
- A float or double in string concatenation is `Jm.fstr(f)` (Float.toString) or `Jm.dstr(d)`
  (Double.toString): the text JDK 17 prints, E notation outside 10^-3..10^7 included
  (`5.222559E-4`, `1.0E7`). `Jm.str(v)` (and `%s`) cannot tell the types apart: it prints a whole
  number as an int and anything else as a float.
- Text shown to the player always comes from the original's `.properties` files through
  `Messages.get(cls, key, ...)`, exactly as the Java code asks for it. Never type game text into
  Luau. Every language the original ships comes with it (issue #143); text of this game's own
  goes into its own bundle, `assets/messages/own/own.properties` (English, translated beside it),
  and is listed in `tools/messages/own-strings.md`.

## 7. Threads, time and the view

- The actor loop runs in a coroutine. Where Java waits (`sprite.wait()`, the actor thread waiting
  for input), the coroutine yields; where Java notifies, the waiter is resumed. `synchronized`
  disappears. `Game.runOnRenderThread(fn)` queues `fn` for the next frame.
- Exceptions: `throw new IOException("msg")` is `Jm.throw("IOException", "msg")`, an error
  whose text starts with the Java class name. `try { ... } catch (IOException e) { ... }` is
  `local ok, err = pcall(fn); if not ok then if Jm.catches(err, "IOException") then ... else
  error(err, 0) end end`; list every class the Java catch covers (a catch of a superclass lists
  the subclasses that can occur). `catch (Exception e)` is `Jm.catches(err)`.
- Game logic never draws. It calls the same sprite, scene and effect methods as the original;
  those are the noosa port and run headless in tests (§8).

## 8. Tests

- Pure logic runs in Lune: `lune run tests/run`. Every ported subsystem comes with specs.
- Where the original's numbers matter (random sequences, level generation, combat formulas,
  saves), the spec compares against output from the Java original printed by a program in
  `tools/oracle` (Java 21, run with `java tools/oracle/Name.java` or against the built SPD jar).
- Rendering has golden images: the same scene from the Java desktop build and from the port.
- Unseeded generators (`Random.pushGenerator()` with no seed, the base generator) are seeded
  from the clock in the original. Oracles that need them seed them as `new java.util.Random(U)`
  with a fixed U and say so; the spec then overrides `Random.JRandom.unseeded` to return the
  same generator.
  Collections' static generator (`Collections.shuffle(list)`) is set the same way: the oracle
  writes `java.util.Collections.r` by reflection (`--add-opens java.base/java.util=ALL-UNNAMED`),
  the spec sets `J.Collections.r` (see tools/oracle/TrapsOracle.java).
- An oracle prints doubles as text (`Double.toString` or the raw bits), never as JSON numbers
  for Lune's JSON decoder to read: it is not correctly rounded and was one ulp off once.
- Level oracles (tools/oracle/levelgen) list the rooms whose contents Java decides in
  identity-hash order (`identityOrdered`: SecretLaboratoryRoom and SecretLibraryRoom pick item
  classes from a HashMap keyed by Class). The draws and their number match; which class each
  draw names cannot, because no JVM gives the same order twice. Specs compare everything else
  in those rooms and skip the item classes.

## 9. Recorded splits and stubs

Overloads with their own names, and parts of the original left out on purpose, are listed here.

| Java | Luau | Why |
| ---- | ---- | --- |
| `Random.shuffle(List)` | `Random.shuffleList(list)` | Collections.shuffle walks backwards |
| the actor thread (`GameScene.actorThread`, a `Thread` running `Actor.process`) | a coroutine (`Actor.newThread`) that `update()` starts and resumes (`Actor.threadNotify`) where the original starts and notifies it; one waiting for a sprite is resumed (`Actor.threadPoll`) after the notify check, as the original's, woken in the members' update, is still busy there; `waitForActorThread` interrupts it and returns at once | section 7 |
| GameScene's static `add(Blob)`, `add(Heap)`, `add(Mob[, delay])`, `add(EmoIcon)`, `add(CharHealthIndicator)`, `add(CustomTilemap, wall)` beside Group's `add(Gizmo)` | one `GameScene.add(a, b)`: a GameScene as `a` is the instance's `add(Gizmo)`, anything else the static, told apart by its class | the same name |
| GameScene's fields `status` (StatusPane) and `prompt` (Toast) | `_status`, `_prompt` | the field rule: the static `status()` and the method `prompt(text)` |
| GameScene's private statics `cellSelector`, `actorThread`, `defaultCellListener` | read through `GameScene.cellSelector()`, `actorThread()`, `defaultCellListener()`; `setCellSelector(c)` sets the selector (specs set one made without its constructor, as the oracles do) | private statics the specs reach as the oracles reach them by reflection |
| `GameScene.updateMap()`/`updateMap(cell)`, `updateFog()`/`updateFog(x, y, w, h)`/`updateFog(cell, radius)`, `targetedCell(pos, delay)`/`(pos, color, delay)`, `flash(color)`/`flash(color, light)` | one function each, told apart by the number of arguments | overloads |
| `Messages.get(StartScene.class, "new")`, `Messages.get(WndKeyBindings.class, "menu")` in `GameScene.gameOver` | the full keys (`scenes.startscene.new`, `windows.wndkeybindings.menu`) | the classes are other packages' |
| InterlevelScene's loader `Thread` | a coroutine started where the original starts the thread; nothing in it yields, so it has finished when `create()` returns, as the original's has when it is faster than the fade; the ten-second levelgen report has no stack trace; `WndError`, `StartScene`, `TitleBackground.reset` once ported | section 7 |
| the splash screens (`splashes/*.jpg`) | baked by `tools/assets/bake.py` as lossless PNG of Pillow's decode, under their `.jpg` path | the game has no JPEG decoder |
| `Random.shuffle(T[])`, `shuffle(U[], V[])` | `Random.shuffle(u, v?)` | the original's forward shuffle |
| `Random.chances(HashMap<K,Float>)` | `Random.chancesMap(map)` | different algorithm from the array one |
| `Random.Long()` | `Random.Long()` returning two halves | a long does not fit a double |
| field `Gizmo.camera` | `_camera` (the method stays `camera()`) | a field and a method cannot share a name in Luau |
| a field named like a method (any class) | `_name` for the field | same reason; note it on the class |
| instance `Game.switchScene()` | `Game:switchScene_()` | the static `switchScene(c)` keeps the name |
| field `SmartTexture.bitmap` | `_bitmap` | the method `bitmap(Pixmap)` keeps the name |
| static `Actor.init()` | `Actor.init_()` | `init` is the constructor in Luau |
| `Visual.width()`/`height()` fields `width`/`height` | fields `_width`/`_height` | the field rule; also Image `_texture`/`_frame`, Camera `_zoom`/`_screenWidth`/`_screenHeight`/`_followTarget`, Game `_scene` |
| an enum's field `name` (`Languages.name`) | `_nativeName`, after its getter `nativeName()` | §3 would make it `_name`, where JEnum keeps the constant's own name for `name()` |
| `Bundle.getLong(String)` | `getLong(key)` a number (exact to 2^53), `getBoxedLong(key)` a `Long.box`, `getLongHalves(key)` two halves | a long does not fit a double (§5) |
| `Bundle.getLongArray(String)` | `getLongArray(key)` numbers, `getBoxedLongArray(key)` boxes | the same, for `long[]` (MissileWeapon set ids) |
| `Bundle.put(String, long)`, `put(String, long[])` | `put(key, n)`, `put(key, box)`, `put(key, hi, lo)`, a JArray of numbers and boxes | every long is written as digits, as the original writes it (beyond 2^53 from a Long box); the decimal string earlier saves hold for one beyond 2^53 still reads |
| `Bundle.read(InputStream)` | `Bundle.read(text)` | no streams: takes the file's text (gzip or plain) |
| `Bundle.write(Bundle, OutputStream[, compressed])` | `Bundle.write(bundle, compressed?)` returning the text | no streams |
| `Bundle.compressByDefault = true` | `false`: `write` gives plain JSON unless asked | our saves stay text; `write(b, true)` gives gzip in stored blocks |
| `Bundle.put(key, null)` | `put(key, nil)` removes the key | Java's null String or Class put removes it; a null Bundlable or Enum put stores nothing |
| `PathFinder.buildDistanceMap(int, int, boolean[])`, `(int, boolean[], boolean[])`, both private | locals `buildDistanceMapFromTo`, `buildDistanceMapToGoals` | private, with as many arguments as the public `(to, passable, limit)`, which shares `buildDistanceMap` with `(to, passable)` |
| `ColorMath.interpolate(float, int...)` | `ColorMath.interpolateColors(p, ...)`, colours as arguments or one JArray | `interpolate(int, int, float)` also takes three numbers |
| libGDX's `Input.Keys`, `Input.Buttons`, `InputAdapter`, `InputMultiplexer` | `J.GdxInput.Keys`, `.Buttons`, `.InputAdapter`, `.InputMultiplexer` (`watabou/input/GdxInput.luau`, from libGDX 1.14.2, Apache-2.0) | the input package and its saves use libGDX's key codes and names; there is no libGDX folder yet |
| `Gdx.input` (InputHandler's constructor argument, ControllerHandler's cursor calls) | `Game.platform.input`: `src/client/Platform/Input.luau` on Roblox | Game makes the InputHandler with no argument; without a platform input (tests) the chain is reached through `inputHandler.multiplexer` |
| `ControllerHandler.controllersSupported()` and what needs gdx-controllers | `false`; vibration does nothing; the listener methods take a controller with `getName()` and `getMapping()` | no gamepad library on Roblox; nothing feeds them until a gamepad adapter exists |
| `Game.platform.setOnscreenKeyboardVisible(false, false)` in `PointerEvent` | skipped when the platform has no such method | Roblox has no on-screen keyboard to hide; Java would throw without a platform |
| `TextureFilm.frames` keys: `Integer`, `Character`, `null` | a number, a one-character string, `TextureFilm.NULL_KEY` | Java tells `'A'` from `65` by type; a Luau table cannot hold a nil key |
| `BitmapText.Font.get(char)` beside `TextureFilm.get(Object)` | one `Font:get(key)`: a string key is a char and falls back to `'?'` | an overload on the argument's type |
| `SkinnedBlock.scale(float, float)` | `SkinnedBlock:scale_(x, y)` | the method shares its name with Visual's field `scale`, which keeps it |
| a field named `end` (PosTweener, ScaleTweener, CameraScrollTweener) | `end_` | a Luau keyword (section 3) |
| Tilemap, NinePatch, BitmapText and RenderedText drawing their quads every frame | the quads built as Java builds them, painted into the shape's own texture when they change (`noosa/QuadTexture.luau`) and drawn as one quad per texture tile | hundreds of quads would be hundreds of GUI labels (docs/DECISIONS.md A3) |
| SkinnedBlock's REPEAT wrap | its texture repeated into a texture of its own, the quad a window into it | Roblox GUI has no REPEAT |
| `SPDSettings.zoom(int)` and `zoom()` (every setting) | one function: `zoom(3)` sets, `zoom()` reads | a setter and a getter of one name |
| `Dungeon.seedForDepth`, `seedCurDepth` returning `long` | a `Long.box` | the Random.Long() it draws can be any long (§5) |
| field `Hero.STR` beside `STR()` | `_STR` (GamesInProgress.set reads it) | the field rule |
| Hero's fields `attackSkill`, `defenseSkill`, `ready`, `visibleEnemies`, `canSelfTrample`, `attackTarget` | `_attackSkill`, `_defenseSkill`, `_ready`, `_visibleEnemies`, `_canSelfTrample`, `_attackTarget` | the field rule: each shares its name with a method of Hero or Char |
| `Hero.maxExp()` and static `Hero.maxExp(int lvl)` | one `Hero.maxExp(selfOrLvl)`: a number is the level | the same name |
| `new DarkGold()` in `Hero.actMine` | made once DarkGold is ported; the wall is still mined | no item can exist before its class |
| `Catalog.useCount` / `Bestiary.encounterCount` fields beside the static methods | `_useCount`, `_encounterCount` | the field rule |
| Badges' static `LinkedHashMap`s of class and subclass badges (`firstBossClassBadges`, `victoryClassBadges`, `thirdBossSubclassBadges`) | made on first use by the validators that read them (`classBadges()`) | loading Badges early (boot, saves) would otherwise load the hero's classes; nothing reads them sooner |
| `Document(int sprite, ...)`, `Document(Icons icon, ...)` | the constant's name, looked up in ItemSpriteSheet or Icons when the sprite is asked for | the enum loads before the sprite and interface packages |
| `Locale.getDefault()` in `SPDSettings.language()` | `Game.platform:locale()`, `"en"` without a platform | Roblox gives the locale through the client |
| Item's fields `image`, `quantity`, `level`, `defaultAction`; KindOfWeapon's `hitSound`; ItemStatusHandler's `known` | `_image`, `_quantity`, `_level`, `_defaultAction`, `_hitSound`, `_known` | the field rule; item code reads Belongings' `weapon`, `armor`, `artifact`, `misc`, `ring`, `secondWep` as `_weapon` and so on, by the same rule |
| `Item.level()`/`level(int)`, `quantity()`/`quantity(int)` | one method each: no argument reads, one sets | the same name, the original's overloads |
| `Item.upgrade()`/`upgrade(int n)`, `Weapon.upgrade(boolean)`, `Armor.upgrade(boolean)`; `degrade()`/`degrade(int)` | one method, told apart by the argument's type (nil, number, boolean) | an override takes all three as the original's overloads do |
| `identify()`/`identify(boolean)`, `collect()`/`collect(Bag)`, `doPickUp(Hero)`/`doPickUp(Hero, int)`, `execute(Hero)`/`execute(Hero, String)`, `doUnequip(h, c)`/`doUnequip(h, c, single)` | one method: the missing argument is the original's default (true, the backpack, the hero's cell, the default action, true) | the final overloads only pass a default on |
| `KindOfWeapon.min()`/`min(int)`, `max()`/`max(int)`, `Weapon.STRReq()`/`STRReq(int)`, `Armor.DRMax()`/`DRMax(int)`, `DRMin`, `STRReq`, `MissileWeapon.durabilityPerUse()`/`(int)`, `RoundShield`/`Greatshield.DRMax()`/`DRMax(int)`, `Crossbow.dartMin()`/`dartMin(int)`, `dartMax()`/`dartMax(int)`, `MagesStaff.gainCharge(float)`/`(float, boolean)` | one method: no level is the no-argument method's level | the same |
| static `Weapon.STRReq(int tier, int lvl)`, `Armor.STRReq(int, int)` | `Weapon.STRReq_`, `Armor.STRReq_` | the instance `STRReq(lvl)` keeps the name |
| `Weapon.enchant()`/`enchant(Enchantment)`, `Armor.inscribe()`/`inscribe(Glyph)` | told apart by the number of arguments: `enchant(nil)` removes | no argument draws a random one |
| `Weapon.Augment.damageFactor(float)` | `damageFactorFloat` | `damageFactor(int)` rounds |
| `Generator.random()`/`(Category)`/`(Class)`, `randomUsingDefaults()`/`(Category)`, `randomArmor`, `randomWeapon`, `randomMissile` (with or without floorSet, useDefaults), `undoDrop(Item)`/`(Class)` | one function each, told apart by the arguments | the same name |
| `Reflection.newInstance(Class)` and class literals | `Item.newInstance(cls)` (nil, reported, when it cannot be made, as watabou's Reflection); `Item.classFor(javaName)` (the class, its module loaded by its path) | Generator's and the enchantment tables name every item class by its Java name |
| static tables that name subclasses: Category's classes, `Enchantment.common`..., `Glyph.common`..., `Potion.mustThrowPots`/`canThrowPots`, `Potion.colors`, `Scroll.runes`, `Unstable.randomEnchants` | `Generator.initTables()` (run by `__clinit`), `Enchantment.tables()`, `Glyph.tables()`, `Potion.throwSets()`, `Potion.colors()`, `Scroll.runes()`, Unstable's local `enchants()`, filled on first use | loading the subclasses from their base's static initializer would be a require cycle |
| the static maps `Potion.SeedToPotion.types`, `Scroll.ScrollToStone.stones`, `Bomb.EnhanceBomb.validIngredients` and its private `bombCosts` | `SeedToPotion.types()`, `ScrollToStone.stones()`, `EnhanceBomb.validIngredients()` and a local `bombCosts()`, made on first use | they name item classes of other packages, as the tables in the row above do |
| the anonymous `WndBag.Placeholder` of `Potion.SeedToPotion.sampleOutput` | an instance of `WndBag.Placeholder` with `name` and `info` assigned once the windows package is ported; until then an Item with the Placeholder's image and its `isIdentified`/`isEquipped`, with `name` and `info` assigned | the class is the windows package's; only the alchemy window shows it |
| `TippedDart.types` (static LinkedHashMap from seed class to tipped dart class) | `TippedDart.types()`, filled on first use | it names the twelve subclasses, as the tables in the row above do |
| `Tomahawk.minBleed()`/`minBleed(int)`, `maxBleed()`/`maxBleed(int)` | one method each: no level is the no-argument method's level | the `min`/`max` rule |
| `MissileWeapon.setID` (`new SecureRandom().nextLong()`) | a Long.box from a clock-seeded java.util.Random, interned by `MissileWeapon.setIdOf` | one box per value, so the HashMaps of UpgradedSetTracker (identity-keyed for tables) find it; they iterate in insertion order, not Long's hash order |
| `Char.attack(enemy)` (final) and `attack(enemy, dmgMulti, dmgBonus, accMulti)` | one `attack`: called with the enemy alone it returns `self:attack(enemy, 1, 0, 1)` | an override of the four-argument form gets the call first, so it starts with the same line |
| `Char.move(step)` (final) and `move(step, travelling)` | one `move`: with the step alone it calls `self:move(step, true)` | the same, for overrides of `move(step, travelling)` |
| `Char.hit(a, d, magic)` and `hit(a, d, accMulti, magic)` | one `Char.hit`: a boolean third argument is the first form | |
| `Char.buffs()` and `buffs(Class)`; `remove(Buff)` and `remove(Class)` | one function each: `buffs(nil)` is the copy of all, `remove` of a class (`rawget(x, "__fullName")`) removes that class | |
| fields `Char.buffs`, `Char.properties`, `Char.Property.resistances`/`immunities` | `_buffs`, `_properties`, `_resistances`/`_immunities` | the field rule |
| `Level` fields `width`, `height`, `length`, `entrance`, `exit` | `_width`, `_height`, `_length`, `_entrance`, `_exit`; the methods keep their names | the field rule; Ballistica, ConeAOE, PathFinder's callers and rooms call `level:width()` and friends |
| `Blob.seed(int cell, int amount, Class type[, Level level])` (static) and `seed(Level level, int cell, int amount)` (instance, overridden by GooWarn, Web, VaultFlameTraps and later blobs) | static `Blob.seed(cell, amount, type, level?)`; instance `blob:seed_(level, cell, amount)` | one name cannot be both; the static one has the call sites |
| `Imp.Quest.hazardFreebies` (VaultFlameTraps) | the static, since the Imp is ported (#110) | was 0 while it was not: the static's value with no quest given |
| `Room.canConnect(int direction)`, `Room.canConnect(Room r)` | `canConnectDirection(direction)`, `canConnectRoom(r)`; `canConnect(p)` stays the `Point` one | three overloads that do different things, and subclasses override one at a time (SewerPipeRoom the point, RatKingRoom the room) |
| `Room` fields `distance`, `price`; `SpecialRoom` field `entrance`; `RegularLevel` fields `rooms`, `builder` | `_distance`, `_price`, `_entrance`, `_rooms`, `_builder`; the methods keep their names (`distance()`/`distance(v)` and `price()`/`price(v)` as Graph calls them) | the field rule |
| the static class lists that name subclasses: `StandardRoom`, `EntranceRoom`, `ExitRoom`, `ConnectionRoom` (for createRoom), `SpecialRoom`'s four lists, `SecretRoom.ALL_SECRETS` | filled on first use by the class's static methods, not in `__clinit` | a subclass loaded first loads its superclass while it is itself loading, and J cannot hand it out to the superclass's `__clinit` (Java's class literals load nothing); chance tables are plain numbers and stay at the top level |
| static `ScrollOfUpgrade.upgrade(Hero)` | `ScrollOfUpgrade.upgrade_(hero)` | a scroll is an Item, whose instance `upgrade()` keeps the name |
| `ScrollOfMirrorImage.spawnImages(hero, n)`/`(hero, pos, n)`, `ScrollOfTeleportation.teleportChar(ch)`/`(ch, source)`, `StoneOfAugmentation.apply(Weapon, Weapon.Augment)`/`apply(Armor, Armor.Augment)` | one function each: the missing position is the hero's, the missing source is ScrollOfTeleportation; `apply(item, augment)` | the first overloads only pass a default on; the two `apply` bodies are the same |
| `ScrollOfRemoveCurse.uncurse(Hero, Item...)` | `uncurse(hero, ...)` | varargs |
| the anonymous `WndBag.ItemSelector` of InventoryScroll and InventoryStone | an instance of `WndBag.ItemSelector` with the methods assigned once the windows package is ported; a plain table with the same methods until then | the original's field initializer makes one per item; GameScene.selectItem shows it once WndBag is ported |
| Talent's `onPotionUsed`, `onScrollUsed`, `onRunestoneUsed`, `Invisibility.dispel()` in Potion, Scroll, Runestone and InventoryStone | called once the class is ported | no talent or invisibility exists before its class |
| `Shadows.prolong()` beside Buff's static `prolong(target, class, duration)` | one `Shadows.prolong(self, buffClass?, duration?)`: given a class it is Buff's static one | a Luau class has one field per name, and Shadows inherits the static |
| `Invisibility.dispel()` and `dispel(Char)`; `Hunger.affectHunger(float)` and `(float, boolean)` | one function each: no character dispels the hero's; overrideLimits defaults to false | the original's overloads only pass a default on |
| `PrismaticGuard.set(int)` and `set(PrismaticImage)`; instance `maxHP()` and static `maxHP(Hero)` | one function each, told apart by the argument (a number or an image; this buff or a hero) | the same name |
| field `MonkEnergy.cooldown` | `_cooldown` | the field rule: Actor's method `cooldown()` |
| `Preparation.attack`, the anonymous `CellSelector.Listener` made with every Preparation | an instance with onSelect and prompt assigned | only GameScene.selectCell uses it |
| `SuperNovaTracker.NovaVFX`, a non-static inner class of Halo; Halo's fields `radius`, `brightness` | made on first use (Halo and DungeonTilemap are ported); read as `_radius`, `_brightness` | a nested class of another package's superclass; the field rule |
| `Mob.sprite()` (and its overrides in Mimic, ArmoredStatue) | `Mob:sprite_()` | Char's field `sprite`, read everywhere, would otherwise fall through to the method while it is nil |
| fields `Mob.defenseSkill`, `lootChance`; `Mimic.stealthy`; `Statue.weapon`; `ArmoredStatue.armor`; `Bee.potPos` | `_defenseSkill`, `_lootChance`, `_stealthy`, `_weapon`, `_armor`, `_potPos` | the field rule |
| Mob's AI states, non-static inner classes (`Sleeping`, `Hunting`, ...), and the private ones of Piranha, CrystalMimic, Ghost, FetidRat, GnollTrickster, GreatCrab | classes nested in their mob (`Mob.Sleeping`, `Piranha.Hunting`) marked `Class.inner`, whose objects hold the mob as `mob`; made in the mob's init, compared by identity, saved by TAG | Java's `Mob.this`; each mob has its own state objects, as in the original |
| `Mob.surprisedBy(enemy)`/`(enemy, attacking)`, `holdAllies(level)`/`(level, pos)`, `restoreAllies(level, pos)`/`(level, pos, gravitatePos)`, `Statue.random()`/`(useDecks)`, `Wraith.spawnAt`/`spawnAround` (the private `spawnAt(pos, cls, allowAdjacent)` included), the four `Mimic.spawnAt(pos, [Class], [useDecks], Item...)` | one function each; the missing argument is the original's default (true, the hero's position, -1, true, null, true, Mimic) | the overloads only pass a default on |
| `new TormentedSpirit()` in Wraith.spawnAt, `new PhantomPiranha()` (both ported) | made as the original makes them (TormentedSpirit since #148); before, a Wraith with the roll still drawn | as the subsystem map advised; no draw was lost |
| `new GooBlob()`, `new WornKey(depth)` (Goo, CausticSlime); the Ghost quest's `new LeatherArmor()`...`PlateArmor()` | not made until ported: nothing dropped, `Quest.armor` nil; their cells and tier are still drawn | the quest and key items come with later packages |
| the interface halves of action buffs (Momentum, Preparation, MonkEnergy, SnipersMark): `secondaryVisual`, `primaryVisual`, `doAction` and the monk abilities' `doAbility` | name the interface, scene and item classes they build or call directly (PixelScene, CharSprite, HeroIcon, HeroAction, WndMonkAbilities, WandOfBlastWave, QuickSlotButton) | only the interface calls them, so the classes exist whenever they run |
| the same for Berserk and Combo: `secondaryVisual`, Combo's `doAction` (`GameScene.show(new WndCombo(this))`); Combo's private `listener`, an anonymous `CellSelector.Listener` | named directly (PixelScene, CharSprite, GameScene, WndCombo); the listener an instance of it, as Preparation's `attack` | only the interface calls them |
| `CounterBuff.count()` beside Buff's static `count(target, class, count)` | one `CounterBuff.count(self, buffclass?, count?)`: given a class it is Buff's static one | as `Shadows.prolong`: CounterBuff inherits the static |
| fields `ShieldBuff.shielding`, `Bleeding.level`, `Barkskin.level`, `ArcaneArmor.level`, `AdrenalineSurge.boost`, `ArtifactRecharge.left`, `CounterBuff.count` | `_shielding`, `_level`, `_boost`, `_left`, `_count` | the field rule: each has a method of that name |
| `ShieldBuff.incShield()`/`incShield(int)`, `decShield()`/`decShield(int)`; `Burning.reignite(ch)`/`(ch, duration)`; `Bleeding.set(level)`/`(level, source)`; `Corrosion.set(d, dmg)`/`(d, dmg, source)`; `Healing.setHeal(a, p, f)`/`(a, p, f, applyVialEffect)` | one method each: the missing argument is the original's default (1, DURATION, null, false) | the shorter overloads only pass a default on; Barrier overrides incShield(int) alone, and the port's one method keeps that |
| `WandOfBlastWave.throwChar` in GravityChaosTracker, Combo's clobber and GeyserTrap | called once the wand is ported; until then the push moves no one, and everything around it runs | wands are a later wave; no character can be thrown before the wand that throws exists |
| `ch.sprite.wait()` while a sprite is moving (GravityChaosTracker) | `CharSprite:wait()`: `Actor.waitForSprite(self)`, which yields the actor thread until `isMoving` is false (the motion's end, the original's `notifyAll()`) | section 7 |
| `AscensionChallenge.modifiers`, a static `HashMap<Class<? extends Mob>, Float>` filled in a static block | the local `modifiers()`, made each time it is asked for, in put order | no key extends another, so Java's identity-hash order decides nothing |
| the enchantments' and curses' static `ItemSprite.Glowing` constants (`ORANGE`, Crystal's `FLAW`...) | module locals made by `glowing()` the first time it is called | only the view asks for a glowing; made at load they would load the sprites with every enchantment |
| `Explosive.ExplosiveCurseBomb extends Bomb.ConjuredBomb` | `Explosive.curseBomb()` makes the class the first time it is asked for | the bombs are another package: made at load, the curse could not load before them |
| `MagesStaff()` and `MagesStaff(Wand)` | one `init(wand?)` | the second calls the first |
| a non-static inner class made from its outer's code (`MagesStaff.StaffParticle`) | `Class.inner`, the outer object passed as the constructor's argument (`Class.make(StaffParticle, staff)`) | Java passes the outer instance implicitly |
| headless proc checks (tests/spec/melee.spec.luau): `Emitter.start` draws `Random.Float(interval)` | the test sprites return real, unattached Emitters on both sides | an effect started on a real emitter takes a draw from the generator, as in the game |
| `Level.drop(null)`'s dummy `new ItemSprite()` | made and linked as in the original | RingRoom and the prize rooms drop `findPrizeItem()`, null when nothing is left to spawn |
| a `for` loop whose body moves its own counter (`y += height-1` in SegmentedLibraryRoom) | a `while` loop with the counter stepped at its end | a Luau numeric `for` ignores writes to its counter |
| private static `CursingTrap.curse(Item)` beside public `curse(Hero)` | the local `curseItem(item)`; `CursingTrap.curse(hero)` keeps the name | an overload that does something else (section 3) |
| `GuardianTrap.GuardianSprite` (extends StatueSprite) | nested in GuardianTrap.luau, made as it loads | ported with the sprites package |
| static `ClassArmor.upgrade(Hero, Armor)` | `ClassArmor.upgrade_` | Item's instance `upgrade()` keeps the name |
| `DocumentPage` field `page` beside `page()`/`page(String)` | `_page`; `page()` reads, `page(p)` sets | the field rule; the original's overloads |
| the glyphs' and armor curses' static `ItemSprite.Glowing` colours | module locals made by `glowing()` the first time, as the enchantments' | the same |
| Multiplicity's `new MirrorImage()` | made since MirrorImage is ported (#110) | the mobs package made it; nothing else of the curse changed |
| `Class.byName` of a class whose simple name another module shares (the curse `Corrosion`) | the loader gets the Java name and loads the module at its path | J's simple-name index has no single module for such a name |
| an `int` compound-assigned a float or double (`charge += damage*(0.5+lvl*0.05)`, `exp += Math.min(tiles, 2*dist)`, `acc *= factor`) | `x = Jm.toInt(f32(x + y))` (or `* y`), one cast per statement | Java's compound assignment casts the result back to the left side's type |
| Artifact's fields `charge`, `passiveBuff`, `activeBuff` | `_charge`, `_passiveBuff`, `_activeBuff` | the field rule: each shares its name with a method of Artifact |
| `Artifact.ArtifactBuff` and every artifact's buff (non-static inner classes) | `Class.inner` classes whose objects hold the artifact as `_artifact` (Java's `Artifact.this`) | an artifact's buff reaches its outer artifact; Bundle skips them in collections, as Java's does, and the cloak and the hourglass save their active buff themselves |
| `SandalsOfNature.Naturalism.charge()`, `TalismanOfForesight.Foresight.charge(int)` beside `ArtifactBuff.charge(Hero, float)` | one `charge` each, told apart by the arguments | a Luau class has one field per name |
| `HornOfPlenty.level(int)` | `HornOfPlenty:level(value?)`: no argument reads, as Item's | the original's overloads |
| static `HornOfPlenty.itemSelector`; the artifacts' listener fields (`EtherealChains.caster`, `LloydsBeacon.zapper`, `MasterThievesArmband.targeter`, `SkeletonKey.targeter`, `TalismanOfForesight.scry`, `SandalsOfNature.cellSelector`, `DriedRose.ghostDirector`) and selectors | `HornOfPlenty.getItemSelector()` made on first use; the listeners a `CellSelector.Listener`, the selectors a `WndBag.ItemSelector` (`Artifact.newItemSelector`), with their methods assigned; the listener bodies are methods (`onCasterSelect`, `onZapperSelect`...) | anonymous classes (section 3); SkeletonKey passes its targeter as the `cause` of throwChar, the listener's `this` |
| `SandalsOfNature.seedColors`, `seedChargeReqs` (static `HashMap<Class, Integer>`) | tables keyed by the seed class, made on first use; `SandalsOfNature.seedChargeReq(cls)` | only looked up, never iterated, so their identity-hash order decides nothing |
| an artifact's use that waits for an animation: the Chains effect (EtherealChains), the MagicMissile bolt (LloydsBeacon), the hero sprite's `attack`/`operate` callbacks (MasterThievesArmband, SkeletonKey) | the effect's own callback (Chains and MagicMissile are made directly, placed at a cell by DungeonTilemap) | what the animation does when it ends; the oracle cannot reach these headless |
| the anonymous `WndOptions` of AlchemistsToolkit (energize), ChaliceOfBlood (prick), TimekeepersHourglass (stasis or freeze), UnstableSpellbook (empowered read) | `Artifact.showOptions(methods, ...)`: made with `Class.makeWith(WndOptions, methods, ...)` and handed to GameScene's show; the hourglass' branches are `startStasis`/`startFreeze`, the chalice's `prick` | the constructor of an anonymous WndOptions reaches its overrides |
| `Stasis.getStasisAlly()`, `BossHealthBar.isAssigned()` (DriedRose), `ClericSpell.getAllSpells()` (HolyTome's saved quick spell), `GuidingLight.INSTANCE` | nil, false, nothing found, no match until ported (BossHealthBar is, #101; the cleric's spells are, #128, and HolyTome calls them directly) | no ally, boss or spell can exist before its class |
| `Emitter.freezeEmitters` (timeFreeze.fx) | set once Emitter is ported | view state |
| `DirectableAlly`'s private Wandering and Hunting | `DirectableAlly.Wandering`, `.Hunting`, extending Mob's, made in init as Piranha's | Mob's states (row above) |
| `DamageWand.min()`/`min(int)`, `max()`/`max(int)`, `damageRoll()`/`damageRoll(int)` | one method each, no level is `buffedLvl()`; a wand defines the abstract `min(int)`/`max(int)` as `minAt(lvl)`/`maxAt(lvl)` | KindOfWeapon's rule, with the abstract half named apart so `min()` stays the base's |
| static `Wand.wandProc(Char, int, int)` beside the instance `wandProc(Char, int)` | `Wand.wandProcStatic(target, wandLevel, chargesUsed)` | an instance and a static method of one name |
| `Wand.charge(owner)`/`charge(owner, scale)`, `gainCharge(amt)`/`gainCharge(amt, overcharge)`, `Ward.wandHeal(lvl)`/`(lvl, factor)`, `WandOfRegrowth.chargeLimit(heroLvl)`/`(heroLvl, wndLvl)`, `BlastWave.blast(pos[, radius[, hardLight]])` | one method: the missing argument is the original's default | the final overloads only pass a default on |
| field `Wand.collisionProperties` beside `collisionProperties(int)` | `_collisionProperties` | the field rule |
| the static `Wand.zapper` (a CellSelector.Listener) | `Wand.getZapper()`, made on first use: a `CellSelector.Listener` (#100) | the listener class is the scenes package's |
| `Pushing` in `WandOfBlastWave.throwChar` | the real Pushing now that the effects are ported (`WandOfBlastWave.pushActor`); headless, a push whose char has no sprite in a group removes itself and never calls back, as the original's; the wands spec runs the pushes a zap left as its oracle does, calling their callbacks in the order of their chars' ids | the move happens in the callback, which the effect calls when its animation ends |
| `WandOfBlastWave.BlastWave.blast` | the original's (Effects and DungeonTilemap are ported): it recycles a BlastWave in the hero sprite's parent | the gate that waited for both is gone (#97) |
| `WandOfCorruption.MINOR_DEBUFFS`, `MAJOR_DEBUFFS` | `WandOfCorruption.debuffTables()`, filled on first use, in insertion order | static tables that name buff classes; Java iterates these Class-keyed HashMaps in identity-hash order, which no run repeats |
| the rings' static overloads `X(int bonus)` and `X(Char target)` (`accuracyMultiplier`, `HTMultiplier`, `strengthBonus`, `effectiveDamageMultiplier(int, float)`/`(Char)`, ...) | one function each, told apart by `type()` of the first argument | the same name |
| `Ring.buff` field beside `buff()`; `RingOfForce`'s private statics `tier(int)`, `min(int, float)`, `max(int, float)` | `_buff`; locals `tierOf`, `forceMin`, `forceMax` | the field rule; their parameters are named `tier`, and Luau keeps `math.min`/`math.max` |
| `Ring.gems` (static LinkedHashMap of ItemSpriteSheet values) | `Ring.gems()`, made on first use | as `Potion.colors()` |
| `GregorianCalendar.getInstance()` and the `Calendar` fields in `utils.Holiday` | `java/GregorianCalendar.luau`: the proleptic Gregorian date with `get(YEAR, MONTH, DAY_OF_MONTH, DAY_OF_YEAR)` and `getActualMaximum(DAY_OF_YEAR)`; `getInstance()` is the local date of `os.date` on the clock `GregorianCalendar.now()` (`os.time()`), which tests/run.luau pins to a day with no holiday; Holiday's private static `cached` is the field `Holiday.cached`, set by specs as the oracles set it by reflection | the only calendar the original reads; no spec may depend on the day it runs |
| every trinket hook pair `x()` / `x(int level)` (`CrackedSpyglass.extraLootChance`, `SaltCube.hungerGainMultiplier`, `VialOfBlood.maxHealPerTurn`, ...) | one function `x(level?)`: no level is `trinketLevel` of the held trinket; `WondrousResin.positiveCurseEffectChance()` asks `forcePositive` only when given no level, as only the no-argument one does | the second overload only passes the held trinket's level on |
| `Recipe`'s static tables `oneIngredientRecipes`, `twoIngredientRecipes`, `threeIngredientRecipes` | `Recipe.tables()`, made on first use in the original's order | they name recipe classes nested in about thirty items, which load Recipe first |
| field `Recipe.SimpleRecipe.cost` beside `cost(ingredients)` | `_cost` | the field rule |
| the static `ShardOfOblivion.identifySelector`; the per-item selectors of ArcaneResin, LiquidMetal and Stylus (the field `itemSelector`) | `ShardOfOblivion.getIdentifySelector()`, made on first use; the item fields as InventoryScroll's: a `WndBag.ItemSelector` once the windows package is ported, a plain table with the same methods until then | as the row on InventoryScroll's selector |
| `ChaoticCenser`'s Class-keyed `COMMON_GASSES`, `UNCOMMON_GASSES`, `RARE_GASSES`, `MISSILE_VFX` | made on first use, in insertion order | Java iterates them in identity-hash order, which no run repeats; the specs compare the gas cell and draws, not the gas class |
| `Honeypot.shatter`'s `new Pushing(...)` and the bee's fade-in, `Wraith.spawnAt`'s fade-in for CorpseDust's wraiths, `heap.sprite.view(h).place(...)` in CeremonialCandle | Pushing added once ported; the fades and the heap's sprite touched only when the sprite exists | headless Java throws there after the mob is placed; in the game a scene makes the sprites |
| `GregorianCalendar.getInstance().get(HOUR_OF_DAY)` in DimensionalSundial | `DimensionalSundial.hourOfDay()`: `os.date("*t").hour` | the device's local hour, as the original reads it |
| `bundle.put(STORED_ITEMS, storedItems)` with `storedItems` null (EscapeCrystal) | throws NullPointerException, as `Bundle.put(String, Bundle)` does | Bundle.put of a nil removes the key in the port; the original reads `bundle.data` |
| `items.spells.Spell` | ported with VaultBeacon, which extends it; the other spells since #120 | a base class the quest item cannot work without |
| `SewerLevel.addSewerVisuals`' `new Sink(i)` (placed by `DungeonTilemap.tileCenterToWorld`), `SewerBossLevel.addVisuals`' `new PrisonLevel.Torch(...)` | the drips are made (DungeonTilemap is ported, #90); the torches once PrisonLevel is ported, none until then | view objects; the classes they need belong to the tiles and prison packages |
| `SewerLevel.activateTransition` on the surface: `Game.switchScene(SurfaceScene.class, new Game.SceneChangeCallback(){...})`, `GameScene.show(new WndMessage(...))` | the WndMessage made and handed to GameScene's show (#97); the callback is a table with `beforeCreate` and `afterCreate`, as Game.switchScene takes it; `Statistics.ascended` is set and the result returned as in the original | interface only |
| `Bandit.item`, a public field that hides Thief's `item` | one field, Thief's | nothing reads Bandit's own: Thief's methods and its bundle use Thief's |
| `Item.thrower` (a CellSelector.Listener) | made on first use: a `CellSelector.Listener` (#100) | as `Wand.zapper` |
| the anonymous `WndOptions` of KindOfWeapon (which hand), KindofMisc (which slot), Armor (seal transfer), ClassArmor (transfer), MissileWeapon (break warning), TippedDart (clean), Potion (harmful drink, beneficial throw), Chasm.heroJump, Hero (vault warning), RatKing, BrokenSeal, WandOfWarding, MagesStaff; `WndUseItem` (Potion), `WndQuickBag` (Bag) | WndOptions made (with `Class.makeWith` where the constructor reaches an override: KindofMisc's `enabled`) and handed to GameScene's show; KindofMisc still returns false | as BrokenSeal's window: interface only |
| `ShopRoom.ChooseBag`'s `HashMap<Bag, Integer>` | insertion order (section 4) | the original's identity-hash order only decides a tie of counts, which no run repeats |
| `items.spells.Alchemize` | ported with ShopRoom, which sells it; its static `itemSelector` is `Alchemize.getItemSelector()`, made on first use as InventoryScroll's; `WndAlchemizeItem` is made by Alchemize's static initializer since #120; WndEnergizeItem is called directly since #131; `Shopkeeper.canSell` is called directly since Shopkeeper is ported (#110) | the shop's stock is shuffled as a whole, so every item the original adds must exist |
| `sentry.room.set((Rect)this)` (SentryRoom) | `J.Rect.set(sentry.room, self)` | the cast picks Rect's `set(Rect)`; the port's one `Room:set` would take the room's neighbours and connections |
| `new DemonSpawner()` in `DemonSpawnerRoom.paint`, with its `Statistics.spawnersAlive++` and `spawnRecorded` | made directly since DemonSpawner is ported (#147); while it was not, no spawner was made and the count was left alone | no spawner could exist before its class; making one draws nothing |
| a static nested class extending a class of another package (`DemonSpawnerRoom.CustomFloor`, `WeakFloorRoom.HiddenWell`, both CustomTilemap) | `DemonSpawnerRoom.customFloor()`, `WeakFloorRoom.hiddenWell()`: the class made as its outer module loads (so `Class.byName` revives a saved tile); CustomTilemap is ported (#90), so the rooms add their tiles to `customTiles`; the accessors still answer nil without CustomTilemap, and `Notes` then asks `Messages.get("levels.rooms.special.WeakFloorRoom$HiddenWell.desc")` | a subclass cannot be made before its superclass exists, and loading the superclass from the room's top level would tie the levels package to the view's load order; making one draws nothing |
| `MagicWellRoom.WATERS` (a private static `Class[]` of blobs) | the local `waters()`, made on first use | it names blob classes, as the static tables above |
| a local named like the private static method it is in (`Item prize` in the rooms' `prize(Level)`) | kept, the line marked `-- selene: allow(shadowing)` | Java keeps a method and a local apart; the port keeps the original's names |
| the static Class-keyed chance maps `SecretLaboratoryRoom.potionChances`, `SecretLibraryRoom.scrollChances`; `SecretWellRoom.WATERS` | the locals `potionChances()`, `scrollChances()`, `waters()`, made on first use in the original's put order; `regToExo` the ExoticPotion and ExoticScroll maps | they name item and blob classes, as the tables above; Java walks the chance maps in identity-hash order, which no run repeats (section 8), so the room specs mask the potion and scroll classes and compare the rest |
| CharSprite's fields `idle`, `attack`, `operate`, `zap`, `die` (Animations), `aura`; HeroSprite's `read`; GooSprite's `pumpAttack`, `spray` | `_idle`, `_attack`, `_operate`, `_zap`, `_die`, `_aura`, `_read`, `_pumpAttack`, `_spray`; `run`, `fly`, `pump`, `cast`, `hiding`, `charging`... keep their names | the field rule: each shares its name with a method; every sprite subclass sets them by these names |
| `CharSprite.attack(cell)`/`attack(cell, callback)`, `operate`, `zap`; `MovieClip.play(anim)`/`play(anim, force)` | one method each, told apart by the number of arguments (`select("#", ...)`): the one-argument form calls `self:attack(cell, nil)`, which reaches the two-argument form; a subclass that overrides only the one-argument form (GnollTricksterSprite.attack, SentrySprite.zap, GooSprite/MimicSprite/SentrySprite.play) hands two arguments on to its superclass | Java dispatches the two overloads separately; a `nil` callback must still be the two-argument form |
| `CharSprite.onComplete(Tweener)` and `onComplete(Animation)` | one `onComplete(x)`: a Tweener (`Class.isA`) is the motion or the jump, anything else an animation | both are `listener.onComplete` calls; the subclasses' overrides compare `x` with their animations, which a tweener never is, and call their superclass first, as the original's do |
| `CharSprite.remove(State)` beside Gizmo's `remove()`; `CharSprite.jump(from, to, callback)` and `jump(from, to, height, duration, callback)`; `MirrorSprite.updateArmor()`/`(int)`; `HeroSprite.avatar(Hero)`/`(HeroClass, int)` | one method each, told apart by the arguments | the original's overloads |
| `ItemSprite.visible(boolean)` beside Gizmo's field `visible` | `ItemSprite:visible_(value)` | the field keeps the name, as for `SkinnedBlock.scale_` |
| ItemSprite's constructors, `link()`/`link(Heap)`, `drop()`/`drop(int from)`, `view(Item)`/`view(Heap)`/`view(int, Glowing)`, `frame(int image)` beside Image's `frame(RectF)` and `frame(l, t, w, h)`; `Glowing(color)`/`(color, period)`; MissileSprite's five `reset` overloads | one method each, told apart by the arguments' types (a number is an image or a cell; `Class.isA` a Heap or a Visual) | the original's overloads |
| `MissileSprite.ANGULAR_SPEEDS` (static `HashMap<Class, Integer>`, walked with `isAssignableFrom`) | a list of `{class, speed}` in put order, made on first use | no key extends another, so Java's identity-hash order decides nothing |
| CharSprite's `HashSet<State>` stateAdditions and stateRemovals | `J.HashSet`, iterated in insertion order (section 4) | Java walks enum keys in identity-hash order, which no run repeats; each state is processed on its own, so only effect draws could depend on it |
| `DungeonTilemap.SIZE`, `worldToTile(x, y, width)`, `raisedTileCenterToWorld(cell)`; `PixelScene.align(Camera, float)` (CharSprite, ItemSprite, MobSprite, MissileSprite, SentrySprite) | `CharSprite.tileSize()`, `CharSprite.align(camera, pos)`, `CharSprite.raisedTileCenterToWorld(cell)` and a local worldToTile, each the original's static call (DungeonTilemap since #90, PixelScene since #97) | the other sprites call these names |
| CharSprite.draw and ItemSprite.draw: `(!dirty && buffer == null)` | only the texture is checked | the port's Image keeps no vertex buffer (A3) |
| visual draws from the game's generator: `CharSprite.link`'s `turnTo(pos, Random.Int(level.length()))`, `SheepSprite`'s first frame, `MobSprite.fall`'s spin, `GooParticle.reset`, ItemSprite's landing and gold pitches (`Random.Float` passed to Sample) | drawn as the original draws them, the sound's arguments too; the effects' own draws (Emitter.start, EmoIcon's scale, Splash) are made where the original makes them | they are the original's draws on the original's generator; a headless run of the game with sprites shifts the generator by them, as the original does with a scene up |
| the static nested CustomTilemap classes of the secret and sewer boss rooms (`RatKingRoom.RatKingRoomDeco`, `RatKingStatues`, `StatueOverhang`, `GooBossRoom.GooNest`, `SewerBossExitRoom.SewerExit`, `SewerExitOverhang`) and RatKingRoom's `new Carpet()` | `RatKingRoom.ratKingRoomDeco()`, `ratKingStatues()`, `statueOverhang()`, `GooBossRoom.gooNest()`, `SewerBossExitRoom.sewerExit()`, `sewerExitOverhang()`: made as their module loads; with CustomTilemap and Carpet ported (#90) paint() adds every tile to `customTiles`, `customTerrain` and `customWalls` as the original does; SewerExit's private static layouts are module locals | as `DemonSpawnerRoom.customFloor()`: a subclass cannot be made before its superclass exists, and making one draws nothing |
| field `DungeonTilemap.map` (the level's terrain) beside `map(int[], int)` | `_map` | the field rule |
| static `DungeonTileSheet.waterStitcheable` (a HashSet) beside `waterStitcheable(int)`; the private statics `wallStitcheable`, `doorTiles` (int arrays) and `tileAltVisuals` | `_waterStitcheable`; module locals filled in `__clinit` with the public tables | the field rule; the private arrays share their names with public methods |
| `DungeonTileSheet.getVisualWithAlts(directFlatVisuals.get(tile), pos)` of a terrain with no flat visual (null unboxed) | throws NullPointerException | what Java's unboxing does; tiles.spec compares which terrains throw |
| `DungeonTilemap.screenToTile(x, y)` and `(x, y, wallAssist)`; `WallBlockingTilemap.updateArea(cell, radius)` and `(x, y, w, h)`; `CustomTilemap.pos(int)`, `pos(int, Level)`, `pos(tileX, tileY)` and `setRect(topLeft, bottomRight)`, `setRect(x, y, w, h)`; `Carpet.overrideTile(x, y, o)`, `(Level, x, y, o)`, `(tile, Level, o)`; `FogOfWar.updateFog()`, `(Rect)`, `(cell, radius)` | one method each, told apart by the number of arguments or where a level (a table) stands | the same name |
| `FogOfWar`'s varargs `getCellFog(int... cells)` beside `getCellFog(int cell)` | one `getCellFog(...)`: one cell is the one-cell method | a single argument would match both in Java's sense of the call |
| `FogOfWar`'s private field `visible` (the seen cells), which hides Gizmo's `visible` | `visible_` | one table holds both fields; Gizmo's flag keeps its name |
| `FogOfWar`'s ARGB colour ints (`0xFF000000` is negative in Java) | unsigned numbers, turned into the pixmap's RGBA with `bit32` as Java's `(c << 8) \| (c >>> 24)` | they are only compared for equality and shifted, so the sign changes nothing |
| `FogOfWar.destroy()`'s `TextureCache.remove(FogOfWar.class)` | `TextureCache.remove(FogOfWar)`: removes nothing, as in Java (the texture's key is `"FogOfWar<w>x<h>"`), so the next fog of the same size reuses it | the original's own behaviour |
| sprite fields named like a method: `GhoulSprite`/`CrystalGuardianSprite.crumple`, `DM300Sprite.charge`/`slam`, `GolemSprite.teleParticles`, `BlacksmithSprite.emitter` (CharSprite's `emitter()`) | `_crumple`, `_charge`, `_slam`, `_teleParticles`, `_emitter` | the field rule |
| a sprite's private field that hides CharSprite's: `CrystalWispSprite.light` (its own TorchHalo; CharSprite's `light` is the ILLUMINATED halo), `WandmakerSprite.shield` (never set) | the wisp's is `light_`, as FogOfWar's `visible_`; Wandmaker's is left out, so SHIELDED works on CharSprite's field as in the original | one table holds one field per name |
| `GolemSprite.play(Animation, boolean force)` overridden alone | one `play(anim, ...)`: with one argument it runs CharSprite's dying check and calls `self:play(anim, false)`; with two it turns the particles off and hands on to MobSprite | Java's `play(anim)` is CharSprite's, whose `super.play(anim)` is MovieClip's `play(anim, false)`, the overridden one |
| `VaultBossElemental.ElementalForm` in VaultBossElementalSprite (`values()[Random.Int(3)]`, `form.ordinal()`, the `switch (form)`s) | the enum (VaultBossElemental is ported since #148); the switches compare the constants' names | before #148 a form was its constant's name, with the same draw |
| visual draws from the game's generator in the other sprites: `RipperSprite`'s field initialiser `alt = Random.Int(2) == 0` (one Int per sprite made), `MonkSprite.attack`'s `Random.Float() < 0.5f` and `SeniorSprite.attack`'s `Random.Float() < 0.3f` (one Float per attack), VaultBossElementalSprite's `Random.Int(3)` (row above) | drawn as the original draws them, on the shared generator, at the same moment | as row "visual draws from the game's generator" for CharSprite and the sewer sprites: a headless run of the game with sprites shifts the generator by them, as the original does with a scene up; sprites_rest.spec compares the generator after each part with the original's |
| `((RegularLevel) Dungeon.level).room(pos)` and `instanceof VaultFinalRoom` (VaultBossElementalSprite) | `Dungeon.level:room(pos)`; VaultFinalRoom directly since #148, so the door emitters are made | the cast is the level's own room() |
| the casts to mobs in the sprites (`((Warlock) ch).onZapComplete()`, `((Necromancer) ch).summoningPos`, `((Eye) ch).beamCharged`...) | the char's method or field, called or read as it is; an `instanceof` beside them is `Class.isA` | a cast changes nothing in Luau; sprites_rest.spec fakes those classes (rawset into J, so a direct reference meets the fake too) to reach both branches with the oracle's recording mobs |
| fields that hide a superclass's: `WindParticle`'s statics `angle`, `speed`; `MagicMissile.time` | `WindParticle._angle`, `_speed`; `MagicMissile._time` | a Luau object has one field per name; Java's hide Visual's `angle`/`speed` and Emitter's `time` |
| fields named like methods in the effects: `CheckedCell.alpha`, `TargetedCell.alpha`, `Enchanting.color`, `FlowParticle.Flow.pos`, `WindParticle.Wind.pos` | `_alpha`, `_color`, `_pos` | the field rule (Visual's `alpha()`, `color()`, Emitter's `pos()`) |
| `Speck.factory(type)`/`factory(type, lightMode)`; `Splash.at(cell, ...)`/`at(PointF, ...)` (four forms); `Wound`/`Surprise.hit(Char or int[, angle])` and `reset(int or Visual)`; the `Lightning`, `Lightning.Arc`, `Chains` and `MagicMissile.reset` forms with cells, PointFs and Visuals; `Flare`/`CircleArc.show(Visual, d)`/`show(Group, PointF, d)`; `Transmuting(Item, Item)`/`(Talent, Talent)`; `FloatingText.show` (three forms); `Pushing(ch, from, to[, callback])`; `Halo.point(x, y)` beside Visual's `point`; `Fireball()`/`Fireball(boolean)` | one function each, told apart by the arguments' types and count | the original's overloads |
| `Flare.color(int, boolean)`, `CircleArc.color(int, boolean)` beside Visual's `color(int)`/`color(r, g, b)` | one `color`: a boolean second argument is the effect's | the same name |
| `ShamanParticle.reset(x, y, endColor)` beside EarthParticle's `reset(x, y)`; `WhiteParticle.reset(x, y[, r, g, b])`; `ForceParticle.reset(int index, x, y)` beside PixelParticle's `reset(x, y, color, size, lifespan)` | one `reset` each, told apart by the count; ForceParticle's calls PixelParticle's by name | overloads; ForceParticle's is only reached from its factory |
| `NoosaScript.drawElements` of Flare's rays and CircleArc's sweep (triangle fans over a gradient or a solid texture) | the fans built as the original builds them (`vertices`, `indices`), rasterised by `noosa/FanTexture.luau` into a texture of their own and drawn as one quad under the visual's matrix and colour; CircleArc's is painted again when its sweep changes | Roblox GUI draws quads, not triangles (docs/DECISIONS.md A3) |
| `PixelScene.align` in Speck's BUBBLE scale; `Icons.get` in EmoIcon and TargetedCell; `PixelScene.landscape()` in Fireball; `PixelScene`/`Camera.main` alignment in EmoIcon and FloatingText | the original's calls (PixelScene and Icons are ported, #97); with no scene made PixelScene's zoom is 0 and BUBBLE's aligned scale is NaN, as in Java | the effects spec skips BUBBLE's scale |
| `FloatingText extends RenderedTextBlock`, `Enchanting extends ItemSprite`; Transmuting's `ItemSprite`/`TalentIcon` images | the original's: every one is ported (#97); FloatingText's `show` takes its text from GameScene.status(), which is null with no scene up, so it shows nothing then | the scenes package hands texts out |
| `GameScene.emitter()`, `floorEmitter()`, `spellSprite()`, `status()` with no scene up | null, as the original's: CellEmitter, SpellSprite and EmoIcon throw where the original's do (headless specs catch it, or put up a GameScene made without create(), or the quiet CellEmitter stub, as their oracles do: `tests/lib/no_scene.luau`); FloatingText shows nothing | the original's behaviour with no scene |
| `ColorMath.interpolate(0xd0bca3, 0xa38d81)` in SpectralWallParticle (two ints) | `ColorMath.interpolateColors(0xd0bca3, 0xa38d81)` | Java resolves it to `interpolate(float p, int... colors)`, the first int widened to p: always the last colour |
| `EarthParticle` inside MagicMissile.java | MagicMissile's nested `EarthParticle` for the EARTH and EARTH_CONE bolts | the nested class hides the particles package's within the outer class |
| `Identification.Speck`, `Degradation.Speck`, `MagicMissile.EarthParticle` | nested classes whose simple names are shared (`Class.byName("Speck")` finds none) | J finds effects.Speck by its file; nothing saves these |
| libGDX `Pixmap.fillCircle` and Pixmap's blending (Halo's texture) | `Pixmap:fillCircle` in gdx2d's row order; blending in gdx2d's integer arithmetic | Halo's 64 overlapping rings show both; checked against the original's texture |
| visual draws from the game's generator that a headless run of the port and of the original take differently (the draws are the original's, Random shared as section 4 has it): Lightning.Arc's jitter (two `Random.Float` per arc per update) | taken as the original's: every Arc is made where the original makes one, and effects.spec checks WandOfLightning's arcs and their four draws before its callback | the wands and bombs oracles replace Lightning with doubles that draw nothing (tools/oracle/stubs-wands, tools/oracle/rfb), so wands.spec and tests/lib/rfb_world.luau put the same doubles in J |
| `PlatformSupport` (abstract), DesktopPlatformSupport's `splitforTextBlock` | `watabou/utils/PlatformSupport.luau`, a class the Roblox platform is meant to extend: `splitforTextBlock` is the desktop's two regular expressions written as the boundaries they split at; `getSafeInsets` gives the desktop backend's zero insets; `getFont`, `setupFontGenerators`, `resetGenerators` are Gfx/Fonts'; vibrate, openURI, the keyboard and the external folders do nothing | there is no libGDX on Roblox; the splitter decides every word of RenderedTextBlock, so it is the platform the oracle copies |
| `PixelScene.defaultZoom` | the original's rules, then clamped to 8 | the fonts are baked for zooms 2 to 8 (Gfx/Fonts.luau) |
| `PixelScene.align(float)`, `align(Camera, float)`, `align(Visual)`, `align(Component)`; `fadeIn()`/`fadeIn(color, light)`; `renderTextBlock(size)`/`(text, size)` | one function each, told apart by the arguments (a Component is checked before a Visual: it is not one) | the original's overloads |
| fields named like methods in the interface: RenderedTextBlock's `text`, `tokens`, `maxWidth`, `zoom`; StyledButton's and IconButton's `text`, `icon`; CheckBox's `checked`; Toast's `text`; ItemSlot's `item`; IconTitle's `health`; ScrollPane's `content`; ItemButton's `slot`; TalentsPane.TalentTierPane's `random` (Group's `random()`) | `_text`, `_tokens`, `_maxWidth`, `_zoom`, `_icon`, `_checked`, `_item`, `_health`, `_content`, `_slot`, `_random` | the field rule |
| `Tooltip`'s private field `parent` (the component it describes), which hides Gizmo's `parent` | `parent_` | one table holds both, as FogOfWar's `visible_` |
| an anonymous subclass whose overrides its superclass's constructor calls (`new WndOptions(...){ enabled, hasIcon, getIcon, hasInfo }`) | `Class.makeWith(cls, methods, ...)`: the methods are on the object before `init` runs | assigning them after `Class.make` would miss the constructor's calls, which Java dispatches to the subclass |
| `Icons.get()` of a constant and the static `get(Icons)`, `get(HeroClass)`, `get(Level.Feeling)`; `HeroIcon(HeroSubClass)`, `(ArmorAbility)`, `(Action)`, `(ClericSpell)`; `TalentIcon(Talent)`/`(int)`; `IconTitle()`, `(Item)`, `(Heap)`, `(Image, String)`; `WndOptions(Image, title, message, options...)`/`(title, message, options...)`; `Window()`, `(w, h)`, `(w, h, chrome)`; `Window.offset(Point)`/`(x, y)` | one function or init each, told apart by the arguments (a WndOptions whose first argument is a string or nil is the second form) | the original's overloads |
| `RenderedTextBlock.text(String)`, `text(String, int)`, `text()`; `maxWidth(int)`/`maxWidth()`; `setHightlighting(enabled[, color])`; StyledButton's `text`, `icon`, `alpha`; CheckBox's `checked`; IconTitle's `alpha`, `label`; InventorySlot's `item`; `ActionIndicator.clearAction()`/`(Action)` | one method each, told apart by the number of arguments | the original's overloads |
| RenderedTextBlock's layout arithmetic (`x += 1.667f`, the word overlap, the 0.001 wrap margin) | in `Jm.f32` | Java's floats decide where lines break |
| Java's UTF-16 `String` in `messages.ArabicUtils` | the text read as its UTF-16 code units and written back as UTF-8 (a surrogate left unpaired by reversing a word is U+FFFD); the regular expression of `containsARChars` is the two Unicode blocks it names; `Character.isWhitespace` is Java's rule | Luau strings are UTF-8 |
| `ActionIndicator.Action`'s default methods (`actionIcon`, `primaryVisual`, `secondaryVisual`) | functions of the interface `ActionIndicator.Action`, copied onto implementing classes by `Class.implements` | Java's default methods |
| `PixelScene.restoreWindows` through `Reflection.newInstanceUnhandled(w)`, which libGDX can do only for a class with a public zero-arg constructor | a window class whose original has `public Wnd()` sets `__publicNoArgInit = true` on itself (Window does; a subclass does not inherit it); an anonymous window (an object carrying its own override of a class method, section 3) is saved as unmakeable; neither is made again, as the original eats the exception | the port's classes have one `init` with optional arguments, so `Class.make(WndMessage)` would succeed where Java throws and leave an empty window |
| varargs called with an array (`RenderedTextBlock.tokens(String...)` given WndSettings' `String[]`) | the method takes its arguments or one `JArray` (`JArray.isArray`), as WndOptions' `layoutBody` | Java passes the array itself as the varargs |
| `new ItemSlot()` beside `new ItemSlot(Item)` given null (WndBag's empty cells, every `InventorySlot`) | one `init(...)` told apart by the argument count: an explicit nil still runs `item(nil)` | the second constructor hides the texts and resets InventorySlot's background even for null |
| `BuffIcon(Buff, boolean)`/`(int, boolean)`, `refresh(Buff)`/`refresh(int)`; `ScrollingListPane.addItem(Image, String, String)`/`addItem(ListItem)`, `ListItem(icon, text)`/`(icon, iconText, text)`; `TalentsPane(mode)`/`(mode, talents)` | one function each: a number is an icon, a ListItem is added as it is, the argument count tells the constructors apart | the original's overloads |
| non-static inner classes of the windows that read their window: WndTabbed's `Tab`, `LabeledTab`, `IconTab`, WndBag's `BagTab`, WndKeyBindings' `BindingItem` and `WndChangeBinding` | the window is the first argument of the constructor and the field `outer` (`Class.make(WndTabbed.LabeledTab, wnd, label)`) | Java passes `Outer.this`; inner classes that never read their window (WndHero's, WndHeroInfo's, WndSettings' tabs) take no such argument |
| `WndTabbed.add(Tab)` beside Group's `add(Gizmo)` | one `add`: a Tab is added the WndTabbed way, anything else Group's way | an overload on the static type; every Tab is added through a Tab-typed expression in the original |
| the anonymous IconTabs, CheckBoxes, OptionSliders and RedButtons of WndSettings, WndHero and WndHeroInfo | `Class.makeWith(cls, methods, ...)` or an object with its overrides assigned; the languages tab, whose `createChildren` its constructor calls, through `makeWith` | section 3 |
| `NoosaScript.brightness(float)` (WndSettings' brightness slider) | `NoosaScript.brightnessMulti = ...`, as PixelScene sets it | the port's NoosaScript keeps the multiplier as a field |
| `Locale.getDefault()` in WndSettings' languages tab | the platform's `locale()`, `"en"` without one, as SPDSettings reads it | there is no JVM locale |
| WndInfoMob's MobTitle, WndInfoBuff and WndHero's buff slots over HealthBar, BuffIndicator; WndBadge over BadgeBanner | the classes are used directly, as the original's are; windows_a.spec runs those cases (fixture labels starting `hud`) once the HUD package has ported them | they are the HUD package's; a window cannot be laid out without them |
| float layout arithmetic in the windows (`x + (w - tw) / 2`, a `bottom()` kept as a height) | in `Jm.f32` wherever it feeds PixelScene.align or a float field | doubles rounded tab labels, WndUpgrade's sprites and WndSettings' height to another device pixel at zoom 3 (windows_a.spec) |
| `GameScene.cancel()` read by the HUD's buttons (Toolbar, QuickSlotButton, InventoryPane) | the real GameScene's since #100, as its other statics the HUD calls (`show`, `selectCell`, `selectItem`, `handleCell`, `centerNextWndOnInvPane`, `nextWndOffset`, `toggleInvPane`, `examineCell`, `add(CharHealthIndicator)`, `endIntro`) | hud.spec puts a GameScene in J's place during its cases that does what the original's statics do with HudOracle's bare scene: its fake windows are no Gizmos the real `show` could add |
| fields named like methods in the HUD: `CharHealthIndicator.target`, `TargetHealthIndicator.target`, `Banner.color`, `Toolbar.Tool.icon`, `InventoryPane.BagButton.bag`; AttackIndicator's private `visible(boolean)` beside Gizmo's field `visible` | `_target`, `_color`, `_icon`, `_bag`; `AttackIndicator:visible_(value)` | the field rule, and as `ItemSprite:visible_` |
| `HealthBar.level(float)`, `(health, shield, DOT)` and `(Char)`; `CharHealthIndicator`/`TargetHealthIndicator.target(ch)` and `target()`; `Banner(Image)` and `Banner(Object)`, `show(color, fade)` and `show(color, fade, show)`; `QuickSlotButton.set(item)` and `set(slot, item)`, `autoAim(target)` and `autoAim(target, item)`; `BossHealthBar.assignBoss(boss)` and `(boss, force)`; `RightClickMenu(Item)` and `(Image, String, String...)` | one function each, told apart by the arguments | the original's overloads |
| QuickSlotButton's static `useTargeting(int)` beside its private `useTargeting()` | `QuickSlotButton.useTargeting(idx)` and `self:useTargetingSlot()` | a static and an instance method cannot share a name in one class table |
| `KeyDisplay`'s quad set (`Quad.createSet`, drawn with `drawQuadSet`) | built as the original builds it (`quads`, `quadCount`) and painted into a texture of its own when it changes, as NinePatch's and BitmapText's (`noosa/QuadTexture.luau`); `keyMap` made on first use | the row on Tilemap, NinePatch and the texts above |
| `Toolbar`'s static `informer` (a CellSelector.Listener); the field initializer's `WndBag.ItemSelector` of QuickSlotButton and Toolbar's anonymous selectors | `Toolbar.getInformer()`, made on first use: a Listener once the scenes package is ported, a table with `onSelect` and `prompt` until then; the selectors as InventoryScroll's | as `Wand.zapper` and InventoryScroll's selector |
| `new WndBag.Placeholder(image)` in InventoryPane's empty equipment slots and its `instanceof WndBag.Placeholder` | the class once WndBag is ported; until then an Item with the Placeholder's image, `name()` null, `isIdentified()` and `isEquipped()` true, which InventoryPane's `isPlaceholder` tells apart as the instanceof does | as Potion.SeedToPotion's placeholder; an equipment slot holding one is disabled |
| noosa's `Cursor`: libGDX's `Gdx.input.setCursorCatched`, `getDeltaX/Y` and `Gdx.graphics.newCursor`/`setCursor` | `Game.platform.input` (`setCursorCatched`, `getDeltaX`, `getDeltaY`; on Roblox `UserInputService.MouseBehavior` LockCenter and `GetMouseDelta`), skipped with no platform input (nothing caught, a delta of (0, 0)); the custom cursor's image is `Game.platform.graphics:newCursor(file, zoom)` and `setCursor`, which no platform has yet, so the system cursor stays; `gdx/` is baked with the other image folders for the controller pointer's image | Roblox's `Mouse.Icon` takes only an uploaded image; the capture and the delta are the RadialMenu's (the mouse turns it while captured) |
| InventoryPane's inner classes `InventoryPaneSlot` and `BagButton` (non-static), and its private `bagIcon(Bag)` | `Class.inner` classes whose objects hold the pane as `_pane` (Java's `InventoryPane.this`); `pane:bagIcon(bag)` | as the artifacts' buffs |
| `StyledButton.layout`'s text and icon positions | computed in Java's float arithmetic (`f32` per operation) | in doubles, align() rounded a RightClickMenu button's label at zoom 3 (47.5 device pixels) to the other pixel; found by hud.spec (#101) |
| GameLog's unused private `PUNCTUATION` pattern | left out | nothing reads it |
| `Visual.width()`, `height()` (`width * scale.x`) | `f32(self._width * self.scale.x)`: the float product | as doubles, a text block's height was one float step short and `(int) bottom()` cut WndVictoryCongrats one device pixel short at zoom 3 (windows_b.spec, #106) |
| `NumberFormat.getInstance(Messages.locale()).format(n)` (WndScoreBreakdown, WndRanking) | `WndScoreBreakdown.numberFormat(n)`: `Messages.decimalFormat("#,##0.###", n)`, an English NumberFormat's pattern | the port has only English text; another locale's separators come with its language |
| `Messages.get(SupporterScene.class, key)` in WndSupportPrompt | `Messages.get("scenes.supporterscene." .. key)` | the menu scenes package's class; that key is the one the class lookup finds first |
| Wandmaker, Imp, Blacksmith and Shopkeeper in WndWandmaker, WndImpOld, WndBlacksmith (WndReforge, WndSmith, the selectors) and WndTradeItem | the classes themselves since #110; windows_b.spec no longer stands in for their statics | they were mobs of a later package |
| WndMonkAbilities' field `listener`, an anonymous `CellSelector.Listener` | a Listener once CellSelector is ported, until then a table with `onSelect` and `prompt` | as Item's thrower |
| private inner classes that read their window: the RewardWindows of WndSadGhost, WndWandmaker and WndBlacksmith.WndSmith, WndBlacksmith's HardenSelector and UpgradeSelector, WndRanking's tabs, WndVaultItems, ItemButton and QuickSlotButton | fields of the window's module whose constructor takes the window first (`outer`), as WndTabbed's tabs | Java passes `Outer.this` |
| WndRanking's inner QuickSlotButton's private field `item` | ItemSlot's `_item`, which holds the same item | the field rule; both are set from the constructor's item |

Known differences from Java in the emulation, accepted because they are rare:

- A HashMap bucket that reaches 9 keys in a table of 64 or more slots becomes a tree in Java,
  which reorders that bucket. The emulation keeps the bucket in insertion order. Integer cells
  only collide like that in sets of 9+ cells that share their low bits.
- `new HashMap(map)`, `putAll` and `new HashSet(collection)` size the table as JDK 17 (and
  Android) do. JDK 19+ sizes some copies differently, so an oracle on Java 21 can iterate a copied
  set in another order; run order-sensitive oracles on JDK 17.
| `java.util.Date` (`NewsArticle.date`, `News.unreadArticles(Date)`, `new Date()` in News and Updates) | its time in milliseconds, a plain number; `after` is `>`, `new Date()` is `os.time() * 1000`; `News.parseArticleDate` reads it in UTC | a long below 2^53 (section 5); Roblox has no time zone to ask for |
| `News.service`, `Updates.service` (set by the Android and desktop launchers) | nil: no news is fetched and no update is offered, the original's path for a platform without them | Roblox has no news feed or store to ask; the services module's classes (NewsArticle, NewsService, UpdateService, AvailableUpdateData) are ported for a platform that may set one |
| `UUID.randomUUID().toString()` (Rankings' record ids) | a version 4 UUID from `math.random` (`Rankings.randomUUID`) | never drawn from the game's generators, as Java's SecureRandom is not; only its String.hashCode is read, to order equal scores |
| `new SimpleDateFormat("yyyy-MM-dd"/"HH:mm:ss")` of a `Date` (Rankings' record date, HeroSelectScene's daily countdown) | `os.date("!...")` and arithmetic on the milliseconds, in UTC | Roblox has no time zone to ask for |
| `Random.oneOf(HeroClass.values())` (HeroSelectScene), `Random.oneOf(Generator.Category.SCROLL.classes)` (Succubus.createLoot) | `Random.element(values)` | Java passes the array as the varargs; the port's `oneOf` takes its arguments, so it would return the array |
| `HeroClass.splashArt()` loaded by HeroSelectScene | fails, and the original's own catch path runs: a solid 0xFF2d2f31 texture framed 800x450 | the splash JPGs are not baked (tools/assets/bake.py takes PNGs only); every splash is 800x450, so the layout is the same |
| `TimeUtils.millis()` (`System.currentTimeMillis()`), Game's `realTime` | the wall clock in epoch milliseconds: `os.time() * 1000` when Game loads, plus `os.clock()`'s milliseconds since | `os.time()` counts whole seconds; the daily run, the rankings' dates and the saves' "last played" compare `realTime` with dates since 1970, so `os.clock()` alone (time since start) is not it |
| `Long.MAX_VALUE` as HeroSelectScene's daily `timeToUpdate` | `math.huge` | only compared with `Game.realTime` |
| HeroSelectScene's portrait hero row at `insets.top + h - HeroBtn.HEIGHT + 3`, its frames 3 px past the bottom edge, the title, start and options buttons placed from it | raised by `HeroBtn.BOTTOM_LIFT` (5) when the device has no bottom inset, the buttons above it with it (#190) | on a phone the cut frames read as a cut screen (owner, 2026-12-02); with a bottom inset the original's bar under the row stays |
| the changelog classes `ui/changelist/v*_Changes`, `Pixel_Dungeon_Changes` | generated by `tools/changelist/convert.py` from the original, statement for statement | they are the original's changelog text written as code (about 9,000 lines); a converter keeps every word |
| `ChangeButton(ChangeIcons, title, String...)` beside `(Image, title, String...)`; `ChangesScene.showChangeInfo(icon, title, String...)` | one init and one function, told apart by the icon's type; the messages as arguments or one JArray | the original's overloads and varargs |
| a quest's private statics (`Imp.Quest`, `Wandmaker.Quest`, `Blacksmith.Quest`, as Ghost's) | locals of the module; public ones are fields of `X.Quest`; `Imp.Quest.rewardOptions`'s `new ArrayList<>()` is made by Imp's `__clinit`, which J runs (it runs a module's own, not its nested class's); Blacksmith's method `Type()` and private field `type` keep their names | a static nested class is a field of its outer module |
| `InventoryScroll.WndConfirmCancel`, a non-static inner class extending WndOptions | `InventoryScroll.WndConfirmCancel`, marked `Class.inner`, made by InventoryScroll's `__clinit` with its scroll first | WndOptions is not InventoryScroll's superclass, so the class cannot be made at the top level |
| `Gdx.audio` (libGDX's `Audio`, `Sound`, `Music`) used by Sample and Music | `GdxAudio.get()` (watabou/noosa/audio/GdxAudio): the platform's audio (`Game.platform.audio`), libGDX's headless `MockAudio` without one; `Gdx.files.internal(asset)` is the asset's path | the port has no libGDX; on Roblox `src/client/Platform/Audio.luau` plays a Sound for the ids in `Assets/Sounds` (empty until the sounds are uploaded) |
| `Sample.load(String)` / `load(String[])`, `play(id[, volume[, pitch]])` / `play(id, left, right, pitch)`, the four `playDelayed` | one function each, told apart by the argument's type and the number of arguments | overloads |
| Sample's private statics `loadingQueue`, `delayedSFX` | read through `Sample.loadingQueue()`, `Sample.delayedSFX()` | the specs read them as the oracle reads them by reflection |
| Music's fields `volume`, `paused`; `end()`; the private `play(String, OnCompletionListener)` | `_volume`, `_paused`; `end_()`; `playTrack(track, listener)` | the field rule, a Luau keyword, an overload that does something else |
| TextInput's libGDX `Stage`, `Container`, `TextField`/`TextArea` and skin | one text field from the platform (`Game.platform:newTextField(multiline, size)`: a TextBox over the game on Roblox), `TextInput.MemoryField` without one; the stage's input processor is not added (a focused TextBox keeps its keys from the game) | scene2d is libGDX's; no headless run of the original can build it, so text_input.spec checks the port by itself |
| `Gdx.app.getClipboard()` (TextInput, WndTextInput) | `TextInput.clipboard()`: the platform's (`Game.platform.clipboard`, in memory on Roblox) or one in memory | Roblox gives a game no clipboard access; a focused TextBox copies and pastes on its own |
| DesktopLauncher, DesktopPlatformSupport, libGDX's backend | `src/client/init.client.luau` and `src/client/Platform/RobloxPlatform.luau`: version `Rebrand.VERSION` shown (0.1.0), the original's version code 932, settings and files over the server's store, density 1 on touch screens and 0.6 elsewhere (libGDX's desktop at ~96 dpi), touch-only screens play as the mobile builds, no vibration, links not opened, quit does nothing, the pauses and the autosave in the row above | the platform the original runs on |
| the launchers' pause: Android pauses the app when it goes to the background, libGDX's desktop backend when the window is minimised or closed (`Game.pause()` -> `scene.onPause()`, GameScene's saving the run) | `src/client/Platform/Lifecycle.luau`: `Game:pause()` when the window loses focus (`WindowFocusReleased`) and when the Roblox menu opens (`MenuOpened`, which holds Leave), once until both are gone; in the middle of the hero's turn it waits for the turn to end, at most 0.5 s (GameScene.onPause's `waitForActorThread(500)`); and an autosave, GameScene's `onPause()` every 30 s of play once the hero has waited for orders for 0.25 s, skipped when no game time passed since the last save | Roblox has no pause call, and a closed tab or a crash gives no signal at all (docs/DECISIONS.md A8, issue #144) |
| FileUtils' file type and base path; `Lwjgl3Preferences` over `settings.xml` | the client's `SaveStore` (files in memory, mirrored to the server's DataStore by `SaveService`, `src/shared/Platform/SaveFormat.luau`), and `Preferences.luau` (the same `settings.xml`, in java.util.Properties' XML form) | docs/DECISIONS.md A1, A7 |
| `ElixirOfMight.HTBoost`'s static `boost(int HT)` beside the instance `boost()` | `HTBoost.boostHT(HT)`; the instance method keeps `boost` | an overload that does something else (Hero.updateHT calls the instance one) |
| `UnstableBrew.potionChances`, a static `HashMap<Class, Float>` | made by the static initializer in put order, read with `Random.chancesMap`; `UnstableBrew.potionChances()` hands it to specs | Java walks it in identity-hash order, which no run repeats, so the class a draw names is not the original's; `apply` and `shatter` draw again while the class drawn is the wrong kind, so the number of draws, and with it the shared generator after the brew, can differ from a Java run too (section 8); the spec's oracle walks the map in put order to compare |
| the anonymous listeners and selectors held in fields (`PotionOfDragonsBreath.targeter`, `PotionOfMastery.itemSelector`, `SpiritBow.shooter`) | made per object in `init`, as the field initializer makes them: an instance of `CellSelector.Listener` or `WndBag.ItemSelector` with its methods assigned; the listener's own fields (`showingWindow`, `potionAlreadyUsed`) are fields of that instance | anonymous classes (section 3) |
| the original's 23 translations, read by I18NBundle from the game's assets (issue #143) | converted with English by `tools/messages/convert.py`: English in `src/shared/spd/messages/properties` (every client), each other language in `src/lang/<code>` (ServerStorage.Lang), 0.65-1.14 MB of modules each, 19 MB in all; `src/server/MessageService` hands a client the index and the parts (one module, under 180,000 characters, per answer) of the language it reads, through the Messages RemoteFunction, and `src/client/Platform/MessageLoader` fetches all parts at once and adds them (`Messages.addFiles`) | every client fetching every language would add 19 MB to the 20 MB it already downloads; a player reads one |
| `Messages.setup(lang)` in `WndSettings.LangsTab`'s language buttons | run through `Messages.whenAvailable(lang, ...)`: at once when the language's text is here (English, a language fetched before, Lune), else once `Messages.loader` has fetched it, and only if it is still the latest pick (a language that arrives after a newer pick does nothing; until it arrives its button is lit in the current language's colour); a fetch that fails leaves the language reading the English base, as a language without files does in the original | the text comes from the server; the change cannot wait inside a click |
| the language at startup (`SPDSettings.language()` in Messages' static initializer) | the client fetches it before the game starts and calls `Messages.setup` with it, so the first scene is already in it | the same reason |
| `Locale.getDefault()` (SPDSettings.language on a first run, LangsTab's native language first) | `RobloxPlatform:locale()`: the player's `Player.LocaleId` as an Android device reports the same setting (`src/shared/Platform/Locale`): `pt_BR`, Chinese with its script (Taiwan, Hong Kong, Macau Traditional `zh_TW_#Hant`, the rest Simplified), Indonesian with its old code `in_ID` | Roblox gives "pt-br", "zh-tw"; matchLocale reads Java's Locale.toString(); a JDK 17 would say "id", which matches no language |
| `String.toUpperCase(locale)`, `toLowerCase(locale)` in Messages | the case mappings of every character the bundles use (`properties/case.luau`, made by the converter from Unicode's full mappings), the Turkish dotted and dotless i, the final sigma | Luau's string.upper is ASCII only; checked against the JDK on every short string of every language |
| `String.format(locale, ...)`, `new DecimalFormat(pattern, DecimalFormatSymbols.getInstance(locale))` | `Messages.LOCALES`: the JDK 21 grouping and decimal separators and minus sign of the locales the languages give; `%f`, `%e` and `%,d` are rendered and their separators replaced, DecimalFormat writes them | Jm.format is English; checked against the JDK |
| FreeType's pixel font with every glyph pixel_font.ttf has | the glyphs every language's bundles use, 495, baked for every size (`tools/fonts/FontBaker.java`, 2.5 MB of modules, up from 1.3 MB); a font holds only the glyphs of the chosen language (`Index.base`, what English and every language's name need, plus `Index.extra[code]`; `Fonts.setLanguage`, called by `Messages.setup`): every size of zoom 8 is 13.0 MB (decimal) of page buffers in English, 15.9 MB in Russian, 22.9 MB in Vietnamese, instead of 36.6 MB for all; five characters the bundles use that pixel_font.ttf lacks and droid_sans is not given (`Index.missing`: U+0307, U+0308, U+200D, U+2030, an emoji) show the missing glyph, as in the original | memory per language; translations.spec fails if any other character of any shipped text has no glyph |
| droid_sans (DesktopPlatformSupport's smooth font: CJK, Hangul, kana, Arabic, and all text with `SPDSettings.systemFont`, on by default for zh, zh-hant, ja, ko and ar) | Roblox's own text renderer: `Fonts.getFont` gives a smooth font (a size), RenderedText measures a word with `Fonts.measureText` (TextService:GetTextSize with SourceSans on Roblox; in Lune a fixed estimate, one size per full-width character and half a size for the rest) and draws it through `NoosaScript.drawText`, which the presenter shows as one TextLabel (white times the colour multiplier plus the colour-add term, a black stroke for the border); Arabic, shaped and put in display order by ArabicUtils as in the original, is wrapped in a left-to-right override; RenderedText's overlay pass for Arabic is not needed | Roblox cannot load a TTF, and the CJK languages use 1,000 to 2,300 ideographs each: baking them at one zoom's ten sizes would be tens of megabytes of glyph pixels per language |
| Roblox's automatic translation of GUI text | off: `AutoLocalize = false` on the game's ScreenGui and the presenter's root (descendants follow it), and on every TextLabel the presenter makes | it would rewrite the original's text word by word, without context, over the original's own translations, and translate text that is already translated |

### The revive for Robux (docs/DECISIONS.md D9, A10)

The original sells nothing. This game offers one revive for Robux when the hero dies with no ankh
(`src/shared/Revive.luau`; the products in `src/shared/Products.luau`, the purchase in
`src/client/Platform/RobuxRevive.luau`, the credits in `src/server/ReviveService.luau`). The revive
itself is the original's blessed ankh in `Hero.die`, at full health; declined, the death is the
original's to the record. Every change below calls into `J.Revive` and does nothing while no revive
can be offered (no product made, no price read, Lune without a store), so the original's paths stay
as they were. tests/spec/robux_revive.spec.luau checks a declined death against the same death with
no revive sold.

| The original | This game | Why |
| ------------ | --------- | --- |
| `Hero.die` with no ankh: `Actor.fixTime(); super.die(cause); reallyDie(cause)` at once | first `Revive.offer(hero, cause)`: when a price is known for the run's next revive the hero is interrupted, the death waits (`Revive.pending`, the cause and every `Dungeon.fail` call held) and `GameScene.gameOver()` with the death sound is queued as reallyDie queues it; declined (`Revive.settle`), the three lines run then | D9: the run must not end before the player has declined |
| `Hero.reallyDie`'s queued `GameScene.gameOver()` and `Sample.play(DEATH)` | skipped while `Revive.finishing` (a waiting death whose screen and sound already came) | the screen is not made twice |
| `Dungeon.fail(cause)`, held while `WndResurrect.instance` is set | also held while a death waits; the held calls run in their order after reallyDie when the death ends | the rankings are written once, as the original writes them |
| `Dungeon.saveAll()` saves a dead hero only while `WndResurrect.instance` is set | also while a death waits | leaving at the game over screen keeps the run with its death, as the original keeps a run waiting in WndResurrect; it cannot be used to escape death |
| `Dungeon.init`, `saveGame`, `loadGame` | `Revive.reset`, `storeInBundle`, `restoreFromBundle` beside Statistics': `roguelike_revives` (revives bought in the run, the price step), `roguelike_death` and `roguelike_death_fails` (a waiting death's cause and held causes, class names; a Hero.Doom is made again as an object so its `onDeath` runs), each written only when it is not empty | the step survives leaving and loading; a run that never waited saves exactly the original's game.dat |
| `GameScene.create` re-showing WndResurrect, else `gameOver()` | a waiting death whose revive is no longer sold ends there (`Revive.settleIfGone`, and reallyDie shows the game over); otherwise `gameOver()` | the offer comes back after a reload only while it is sold |
| `GameScene.gameOver()`: the banner, New game, Menu | a fixed button first, above them, while a death waits, "Revive - <price> R$" (own bundle `roguelike.revive.button`) with the ankh's sprite, a golden Halo pulsing behind it and its face tinted gold in the same pulse (the owner, 12-02: first and glowing); New game and Menu move down under it and back to the original's places while it is hidden (no price known) or gone; New game and Menu end the waiting death first (`Revive.settle`) and do nothing while a purchase is open | the owner's rule: a revive is a fixed button, never a pop-up |
| `WndGame`'s new game, rankings and main menu buttons | end a waiting death first | the in-game menu is a way out of a dead run too |
| the blessed ankh in `Hero.die`: `HP = HT / 4`, cure, Invulnerability, the ankh sprite, flash, sound, `revive` message, `ankhsUsed++`, `Catalog.countUse(Ankh)`, the ankh detached | `Revive.revive()`: `HP = HT`, the same cure, Invulnerability, sprite, flash and sound, the own bundle's `roguelike.revive.revived`; no ankh counted or detached; the game over screen removed and the run saved at once | D9: full health and every item; no ankh was used. The original's rankings and badges never look at `ankhsUsed` or a resurrection, so nothing else changes |

### The heroes sold as game passes (docs/DECISIONS.md D10, A11)

The original unlocks a hero only by its badge. This game also sells each locked hero, and all of
them at once, as game passes (`src/shared/HeroPasses.luau`; the store in
`src/client/Platform/HeroPassStore.luau`). Both changes call into `J.HeroPasses` and do nothing
while no pass is made, owned or priced, so the original's paths stay as they were.
tests/spec/hero_passes.spec.luau checks them.

| The original | This game | Why |
| ------------ | --------- | --- |
| `HeroClass.isUnlocked()`: debug, else the hero's `UNLOCK_*` badge | also true when its pass or the all-heroes pass is owned (`HeroPasses.unlocks`); owning a pass earns no badge | D10: a bought hero is unlocked for good, and its badge is still earned the original's way |
| `HeroBtn.onClick` on a locked hero: `WndMessage(cl.unlockMsg())` | when a pass can be bought for it, a `WndOptions` with the hero's title, the same text and one button per offer, "Unlock - <price> R$" and "All heroes - <price> R$" (own bundle `roguelike.heroes.unlock`, `roguelike.heroes.all`); bought, the hero is selected. Nothing to offer: the original's message | the original's own unlock text stays the window's body |

### The black box (docs/DECISIONS.md A12)

No ported file changes for the black box. `src/client/Platform/BlackBoxTap.luau` wraps these functions
at run time, once the game has loaded their modules, and only reads after they return: `Window.init`,
`Item.collect`, `Item.execute`, `Hero.die`, `Dungeon.init`, `Dungeon.win`, `Revive.offer`, `buy`,
`revive`, `settle`, `settleIfGone`, `HeroPasses.offers`, `buy`, `GameSettings.MemoryPreferences`'
setters, `Messages.setup` and `Game.reportException`; it also reads `Game.instance._scene`,
`InterlevelScene.mode`, `Dungeon`, `Statistics`, `GamesInProgress.curSlot`, `Actor.now()` and the
level's `locked`, `mobs` and `heroFOV`. Renaming or splitting any of these means changing the tap with
it; tests/spec/black_box.spec.luau fails when the tap stops seeing a run, a death or a window.

### This game's own name (issue #115, docs/DECISIONS.md D8)

What presents the port as Shattered Pixel Dungeon is changed as the original's
`docs/recommended-changes.md` advises; every original credit stays. Each change is in
`src/shared/Rebrand.luau` or reads `Rebrand.ON` there. The specs that compare these screens and
texts with the original's output (messages, scenes_menu, windows_b, food) set `Rebrand.ON = false` for
that comparison, so it still covers every line, and then check each difference below with it on:
the dump with it on must be the original's with exactly these changes. armor_misc checks WornKey.
scenes_menu also lays out the title under more screens and checks that the logo's pixels are
the override sheet's.

| The original | This game | Why |
| ------------ | --------- | --- |
| texts that name the game Shattered Pixel Dungeon: the changes button and update window descriptions, WelcomeScene's update, patch, future-version and save-warning texts, WndVictoryCongrats' thanks, WndRanking's seed note, the birthday cake's description | this game's own bundle (`assets/messages/own/own.properties`, converted with the original's; `Rebrand.TEXTS` lists its English), read by `Messages` before the original's bundles, in the chosen language over English (issue #143; what each key is: `tools/messages/own-strings.md`): "Roguelike Dungeon", or the original named as the game this one is based on where the text is its history; the converted bundles stay the original's | the game's name (D6, D8), translated as the original's texts are |
| `WndSettings.WndArabicWarn`'s Arabic and English texts, written in the class | the own bundle's `roguelike.wndarabicwarn.*`, which name this game, shown in every language as the original's are | the game's name |
| the translations' gaps: keys a language's bundle lacks (the Android backup window in 7 languages) or keeps in English (811 texts in Belarusian, most of the Cleric and the vault quest; up to 232 in the others) | filled in each language's own bundle (`own_<code>.properties`, 1,393 texts, issue #188; `tools/messages/own-strings.md`) with the language's own terms; a text the language writes the same as English is listed in `tests/fixtures/translations_same_as_english.txt` | the owner: the window said "translation incomplete" for Russian; every language now reads in full |
| `Languages`' statuses (`X_UNFINISH`, `__UNREVIEW`, `O_COMPLETE`) and `status()` | the original's statuses kept in the list; `status()` returns `O_COMPLETE` for every language while `Rebrand.ON` is set, so the language window and the settings show no "incomplete" or "unreviewed" note and no coloured names; the translators' credits are the original's, unchanged; windows_a compares the settings window with it off | the statuses describe the community bundles alone; with the own bundle every language is 100% |
| TitleScene's supporter button (`add(btnSupport)`) and news button (`add(btnNews)`) | made, not added; SupporterScene and NewsScene are reached from nowhere | the guide's own way to disable both; no link to a payment page |
| TitleScene's button rows | the rows close up without those two: Play takes its row alone; in landscape Rankings and Journal share theirs in halves (Settings, Changes, About keep the original's thirds), in portrait Changes takes the row it shared with News (Rankings and Journal, Settings and About keep theirs); the original's first row, gap, height and 2-pixel spacing, at every screen size | no empty slots where the two buttons were |
| the title logo in `interfaces/banners.png` (TITLE_PORT, TITLE_GLOW_PORT, TITLE_LAND, TITLE_GLOW_LAND) | `assets/overrides/interfaces/banners.png`: the original's sheet with only those four rects redrawn as "Roguelike Dungeon" in green carved stone (logo A), by `tools/art/logo/make.py` from hand-built pixel letters; `tools/assets/bake.py` bakes a file under `assets/overrides` in place of the original's at the same path, refuses one the original lacks, and marks the module as changed; with `Rebrand.ON` off the frames and every dump line stay the original's, only those pixels differ | the game's name (D8); the logo named the original |
| WornKey's one-time `WndSupportPrompt` after Goo (and the save before it) | never shown | the guide: disable it in WornKey |
| WndVictoryCongrats' support prompt and Support button | the thanks alone; Close takes the whole row | no link to a payment page |
| the news feed (`ShatteredNews`) and the GitHub update check (`GitHubUpdates`) | no service (`News.service`, `Updates.service` nil): nothing is fetched, no update is offered | the guide's debug services; no network calls |
| `appVersionName` 4.0.3 on the title and in the game menu | `Rebrand.VERSION` (0.1.0), set by the client; the version code stays 932 | the guide: keep the code, which compatibility code reads |
| AboutScene's credits | the port's entry first ("Roguelike Dungeon", "Roblox port", the source public under GPL-3, from the own bundle's `roguelike.aboutscene.*`; a link once `Rebrand.SOURCE_URL` is set), a line, then every original credit, all moved down by the same amount | GPL-3: credits stay, ours are added |
| ChangesScene's list | a notice first that the history below is Shattered Pixel Dungeon's (`roguelike.changesscene.intro`), as the original adds its language warning | the history stays the original's, introduced as such |
| `smoke.pour(CityLevel.Smoke.factory, 0.2f)` in `ShadowClone.ShadowSprite.link` | the pour once CityLevel is ported; until then no emitter is started, but pour's start delay (`Random.Float(0.2f)`) is still drawn | a view effect only; no draw is lost, so the random stream stays the original's |
| AboutScene's credits | the port's entry first ("Roguelike Dungeon", "Roblox port", the source public under GPL-3; a link once `Rebrand.SOURCE_URL` is set), a line, then every original credit, all moved down by the same amount | GPL-3: credits stay, ours are added |
| ChangesScene's list | a notice first that the history below is Shattered Pixel Dungeon's, as the original adds its language warning | the history stays the original's, introduced as such |
| `Weapon.Enchantment.rare`, `Armor.Glyph.rare` read in `Trinity` | read after `Enchantment.tables()` and `Glyph.tables()` | the class tables are filled on first use |
| `ReclaimTrap.COLORS`, `BeaconOfReturning.WHITE` (static `ItemSprite.Glowing`s) | made on first use | ItemSprite is the view's, not the spell's superclass |
| `TargetedSpell.targeter` (a private static CellSelector.Listener), the field initializers' anonymous `WndBag.ItemSelector` of InventorySpell and SummonElemental | `TargetedSpell.getTargeter()`, made on first use as Wand's zapper; the selectors made per spell in `init`, as InventoryScroll's | listeners of other packages' classes |
| WndClericSpells' private int arithmetic (`left`, `top`, the mobile offset) and its inner `SpellButton` | `Jm.idiv`/`Jm.toInt` as Java's ints; SpellButton takes its window as the first argument (Class.inner) | a non-static inner class holds its outer instance |
| AlchemyScene's field `repeat` (the repeat button) | `repeat_` | `repeat` is a Luau keyword (section 3) |
| `windows/WndAndroidLocalBackupRestore`: `Game.platform.readExternalDataFile` (an InputStream) and `writeExternalDataFile` (an OutputStream), `Bundle.read(in)`, `Bundle.write(backup, out)` | ported since #148: the platform gives the file's text or nil, and an object with `write(text)` and `close()` or nil; `Bundle.read(text)`, `out:write(Bundle.write(backup))`; a nil stream fails inside the same try as the original's null one | streams are text in the port (`Bundle.read`, `Bundle.write`); only WndSettings' data tab opens the window, and only when `DeviceCompat.isAndroid()`, which RobloxPlatform answers false, so the base PlatformSupport answers nil for both |
| `MiningLevel.randomDropCell()` overriding the no-argument overload beside RegularLevel's `randomDropCell(Class)` | one `randomDropCell(roomType?)`: with no class it is MiningLevel's (MineSmallRoom), with a class it passes it to RegularLevel's | the two overloads are one function in RegularLevel |
| `abilityCooldown -= dmg/10f` on an int field (GnollSapper, GnollGeomancer) | `Jm.toInt(f32(cooldown - f32(dmg / f32(10))))` | Java's compound assignment works in float and casts back to int |
| `VaultLevel`'s private `mobsToSpawn`, which hides Level's | `mobsToSpawn_` | one table holds both, as FogOfWar's `visible_`; Level's keeps its name and stays empty in the vault, as the original's does |
| a bare `Collections.shuffle(list)` while a level is made (VaultLevel.setupConsumables) in tools/oracle/levelgen | the oracle sets `java.util.Collections.r` to `new java.util.Random(unseeded)` by reflection, the port's run sets `J.Collections.r` the same way | Collections' static generator is clock-seeded in the original, so a dump would not repeat |
| the `HashSet<Char>` of chars Yog-Dzewa's beams cross (`YogDzewa.act`) | an insertion-ordered HashSet (section 4): the hit and damage draws follow the order the beams reach the chars | Java walks it in identity-hash order, which no run repeats; it decides something only when a beam crosses more than one char |
| `Collections.addAll(list, bundle.getClassArray(...))` (YogDzewa) | each element of the array added in order | the varargs given an array, as Java passes it |
| `Potion.getUnknown()`, `Scroll.getUnknown()`, `Ring.getUnknown()` (HashSets of classes) walked by `StoneOfIntuition.WndGuess` and `ScrollOfDivination` | insertion order (section 4): the guess buttons come in the handler's order | the original walks them in identity-hash order, which no run repeats; ui_rest.spec checks WndGuess with one unknown ring, where the order cannot show |
