# Map: items (core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items)

Made on 2026-11-30 by reading Shattered Pixel Dungeon v4.0.3. A starting point for porting, not
a substitute for the Java source; where they disagree, the source wins.

Estimated Java lines needed for the sewers (floors 1-5): 27000

## How it works

Every item extends Item (727 lines). It holds quantity, level, levelKnown/cursed/cursedKnown and stackable/unique flags. actions(hero) returns action strings, and execute(hero, action) does the work. collect/detach/split/merge move items between Bags; split and duplicate copy an item by saving and restoring it through a Bundle. Bundle save and restore covers every field. After each collect, the backpack is sorted with Collections.sort by Generator.Category.order. Items on the floor sit in a Heap (LinkedList, newest first). A heap has a Type (HEAP, CHEST, LOCKED_CHEST, CRYSTAL_CHEST, SKELETON, TOMB, REMAINS, FOR_SALE); burn, freeze and explode act on it, and a cursed SKELETON heap is haunted and spawns a Wraith. Generator is the drop engine: an enum Category with mutable static arrays. Each category draws from a weighted deck of class probabilities that counts down and resets; POTION and SCROLL alternate between two decks. Each deck has its own seed and drop counter, so drops come out the same whatever their timing. Above that sit two 35-card category decks. Deck A: weapon 2, armor 2, missile 1, wand 1, ring 1, potion 8, seed 1, scroll 8, stone 1, gold 10. Deck B: weapon 2, armor 1, missile 2, wand 1, artifact 1, potion 8, seed 1, scroll 8, stone 1, gold 10. Weapon, armor and missile tiers come from floorSetTierProbs[depth/5]. On floors 1-4 that is T1 0, T2 75, T3 20, T4 4, T5 1, so random drops are never tier 1. For armor that means Leather 75, Mail 20, Scale 4, Plate 1. Weapon.random() and Armor.random() roll the level: +0 75%, +1 20%, +2 5%. On a separate pushed RNG they then roll 30% cursed (a random curse), else a 10% enchant for weapons or a 15% glyph for armor. Wands and rings roll +0 2/3, +1 4/15, +2 1/15 and 30% cursed; artifacts are +0 and 30% cursed. Potions, scrolls and rings show random appearances through ItemStatusHandler. It assigns LinkedHashMap colours/runes/gems to the Category class arrays in order, with the seed+1 RNG in Dungeon.init, in the order Scroll, Potion, Ring, then Generator.fullReset. Per-type known state is saved by class simple name. RegularLevel.createItems drops 3, 4 or 5 random items (60/30/10%, +2 on a LARGE floor). Container roll: 1/20 skeleton, 4/20 chest, 1/20 mimic (from depth 2; on floor 1 a chest), otherwise a heap. An upgradable item of level L becomes a LOCKED_CHEST with a GoldenKey with chance 1/(4-L), or a GoldenMimic 10% of the time from depth 2; an artifact does so 50% of the time. Level.create adds one FOOD every non-boss floor (Food 4 : Pasty 1 deck). It also adds the limited drops: 2 PotionOfStrength per 5 floors (one in floors 1-2, one in 3-4), 3 ScrollOfUpgrade per 5 floors, 1 Stylus, 1 StoneOfIntuition and 1 TrinketCatalyst (locked chest plus key), all on floors 1-4. Random.Int(0)==0, so the stone and catalyst are certain by floor 4. Floor 5 (SewerBossLevel.createItems) drops only bones. Goo drops a WornKey and 2-4 GooBlob. Sewer mob loot: Gnoll 50% Gold; Crab 16.7% MysteryMeat; Albino rat 100% MysteryMeat; Snake 25% a SEED (randomUsingDefaults); Slime 20%×(1/4)^n a WEP_T2 weapon; Swarm 1/(6(gen+1)) a PotionOfHealing, limited by SWARM_HP. Special rooms (levels subsystem) also call Generator: Armory gives Bomb or weapon/armor/missile; Pool, Traps and Crypt give a tier+1 prize; Library gives scrolls; Storage gives Honeypot plus potion/scroll/food/gold; CrystalVault offers WAND, RING and ARTIFACT. Warrior start (HeroClass.initHero/initWarrior): ClothArmor (identified, BrokenSeal affixed), Food, VelvetPouch, Waterskin, WornShortsword equipped and identified, ThrowingStone x3 identified in quickslot 0. PotionOfHealing, ScrollOfRage and ScrollOfIdentify are marked known.

## Size

items/ total 366 files, 54,870 lines. Per folder (files/lines): root 23/5,803; armor 13/1,639; armor/glyphs 13/1,076; armor/curses 8/616; weapon 2/1,172 (Weapon 667, SpiritBow 505); weapon/melee 33/4,551; weapon/missiles 16/1,967; weapon/missiles/darts 14/1,394; weapon/enchantments 17/1,661; weapon/curses 10/772; potions 13/1,350; potions/exotic 13/1,249; potions/brews 7/626; potions/elixirs 9/794; scrolls 14/2,263; scrolls/exotic 13/1,684; stones 14/1,373; wands 16/5,911 (CursedWand 1,293, Wand 893); rings 13/2,087; artifacts 16/6,653 (DriedRose 1,052); trinkets 19/2,247; food 12/1,340; bags 5/524; keys 5/288; bombs 11/1,447; spells 14/2,315; quest 11/1,320; journal 5/354; remains 7/394. Seeds are not in items: they are Plant.Seed inner classes in plants/ (Plant.java 253 lines plus 13 plant files). Related files outside the folder: actors/hero/Belongings.java 482, QuickSlot.java 159, Bones.java 272, Dungeon.LimitedDrops (Dungeon.java), RegularLevel.createItems / Level.create, SPD-classes com/watabou/utils/Random.java.

## What the sewers need

Needed in stage 1:

(1) Core: Item, Heap (all types except FOR_SALE behaviour; TOMB is not needed in the sewers), Generator (all tables ported as data so later stages only unmask entries), ItemStatusHandler, EquipableItem, KindOfWeapon, KindofMisc, Bag and VelvetPouch, plus the interface to Belongings and QuickSlot in the hero subsystem.

(2) Warrior kit: ClothArmor with BrokenSeal and WarriorShield, WornShortsword, ThrowingStone x3, Food, Waterskin, VelvetPouch. Known at start: PotionOfHealing, ScrollOfRage, ScrollOfIdentify.

(3) Floor 1-4 drops:
- 12 regular potions.
- 12 regular scrolls (Upgrade, Identify, RemoveCurse, MirrorImage, Recharging, Teleportation, Lullaby, MagicMapping, Rage, Retribution, Terror, Transmutation).
- 10 stones, with Intuition guaranteed.
- 11 seeds via Plant.Seed (plants subsystem).
- Gold, Dewdrop, Food, Pasty, MysteryMeat, ChargrilledMeat, FrozenCarpaccio.
- Armor tiers 1-5 (Leather 75 / Mail 20 / Scale 4 / Plate 1 on floors 1-4).
- MeleeWeapon T2-T5, 26 classes, stats only, no Duelist abilities (75/20/4/1). T1 Dagger, Gloves, Rapier and Cudgel only because Transmutation can turn the WornShortsword into them.
- MissileWeapon T2-T5, 12 classes (ThrowingKnife and ThrowingSpike only for Transmutation).
- All 16 enchantments and 10 weapon curses (10% enchanted, 30% cursed). All 13 glyphs and 8 armor curses (15% / 30%).
- Stylus. Keys: Iron, Golden (locked chests), Crystal (CrystalVault/Path rooms if ported), Worn (Goo).
- GooBlob and TrinketCatalyst as inert items.
- Wand base, the 13 wands and CursedWand, because WAND is 1/35 of both category decks and a CrystalVault option.
- Ring base and the 12 rings, because RING is 1/35 of deck A and the artifact fallback.

(4) Stubs that return neutral values and keep their RNG calls: the trinket hooks, the ExoticPotion/ExoticScroll regToExo maps (exotic chance 0, but Random.Float() still called), Talent hooks beyond Warrior tier 1, Badges, Catalog, Statistics.itemTypesDiscovered.

(5) Can wait:
- Artifacts (6,653 lines). Defer by zeroing ARTIFACT.probs: Generator.random already returns randomUsingDefaults(RING) when randomArtifact() gives null. This changes drop odds slightly (deck B artifacts become rings) but no generator code changes.
- Trinkets (except the hook stubs).
- Exotic potions and scrolls, brews, elixirs, spells, ArcaneResin, LiquidMetal, EnergyCrystal, Recipe/alchemy.
- Darts and TippedDart, SpiritBow, MagesStaff, ClassArmor and the 6 class armors.
- ScrollHolder, PotionBandolier, MagicalHolster (shops, depth 6+).
- Ankh, Torch (Darkness challenge and halls only), LostBackpack, Amulet, TengusMask, KingsCrown, quest items other than GooBlob, remains/Bones items.
- Bomb and Honeypot, unless the levels plan includes ArmoryRoom, StorageRoom, MagicalFireRoom or SecretHoneypotRoom.

If budget is tight, the same masking trick can hold back individual wands or rings by zeroing their defaultProbs entries; the deck code handles zero weights, but Transmutation and CrystalVault would then need guards.

## Suggested Luau design (advice; docs/PORTING.md and docs/DECISIONS.md win)

Pure-logic ModuleScripts under shared/spd/items/, with no Instances and no rendering. Each item reports a sprite index (ItemSpriteSheet constants) and optional glowing data, and the software renderer draws it into EditableImage.

Layout:
- items/Class.luau: a tiny class helper with extend(parent, javaName), init chain base to leaf, explicit super, and isA. Every class registers in items/Registry.luau under its Java simple name. The registry provides new(name), isA(obj, cls) and the class list for save/restore.
- items/Item.luau and items/Heap.luau. Heap uses an array: insert at 1 for addFirst, append for dropsDownHeap.
- items/Generator.luau: category records as plain tables in enum order, deck logic, randomWeapon/Armor/Missile/Artifact, store/restore. A StageMask table zeroes not-yet-ported classes.
- items/ItemStatusHandler.luau.
- equip/EquipableItem, KindOfWeapon, KindofMisc.
- weapon/Weapon.luau (Augment, Enchantment base with a rarity table). weapon/melee/MeleeWeapon.luau plus melee/Defs.luau: a data table {tier, ACC, DLY, RCH, maxFn?, damageRollFn?, defenseFactorFn?} for all 33 weapons, since 90% of their code is stats or Duelist abilities. weapon/missiles/MissileWeapon.luau plus Defs.luau. weapon/enchantments/* and weapon/curses/*: one small module each, proc(weapon, attacker, defender, damage).
- armor/Armor.luau (Glyph base), armor/Defs.luau (tiers 1-5), armor/glyphs/*, armor/curses/*, BrokenSeal.luau.
- potions/Potion.luau with one module per potion, scrolls/Scroll.luau and InventoryScroll.luau with one module per scroll, stones/Runestone.luau and InventoryStone.luau with one module per stone.
- food/*, keys/*, bags/Bag.luau and VelvetPouch.luau.
- wands/Wand.luau, CursedWand.luau and one module per wand; rings/Ring.luau with one module per ring.
- stubs/TrinketHooks.luau, stubs/Exotics.luau, stubs/MetaHooks.luau (Badges, Catalog, Statistics, Talent no-ops).

Item code never touches UI directly. Calls like GameScene.show(WndBag/WndOptions/WndGuess), selectCell and MissileSprite callbacks go through an injected Ports interface (ports.ui.selectItem(filter, cb), ports.ui.options(...), ports.ui.selectCell(cb), ports.fx.throw(from, to, item, cb)). The turn engine resumes inside the callback exactly as Java does (spendAndNext after the animation). Logic stays testable headless, and a fake Ports resolves instantly.

Saves: every item serialises to a plain table {__class=javaSimpleName, quantity, level, ...}, mirroring Bundle keys. Generator, the three ItemStatusHandlers and LimitedDrops are saved in the per-floor game bundle, encoded with HttpService:JSONEncode, or a buffer if size matters, for DataStore.

RNG: all randomness goes through the core Random module, an exact java.util.Random emulation with a push/pop generator stack, so a level or item roll can be diffed against the Java build for the same seed. Bag sorting uses a stable sort keyed by Generator.order(item).

## What can be done in parallel

Once Item, Heap, Generator, Weapon, MeleeWeapon, MissileWeapon, Armor, Potion, Scroll, Runestone, Wand and Ring bases are in place, the leaf classes are independent. Each needs only its base, the buff/blob/Char APIs and the Ports interface.
- 12 potions (783 lines)
- 12 scrolls (1,742 lines; Transmutation and Teleportation are the largest)
- 10 stones (1,104 lines)
- 33 melee weapons as a data table plus a few override functions (about 3,400 Java lines, of which about 1,000 are relevant)
- 15 missile weapons (1,063 lines)
- 16 enchantments + 10 weapon curses (2,433 lines)
- 13 glyphs + 8 armor curses (1,692 lines)
- 13 wands (about 3,700 lines without the base; CursedWand 1,293 as its own task)
- 12 rings (about 1,630 lines without the base)
- 6 food classes (604 lines)
- 5 key classes (288 lines)
That is about 150 leaf files, which split naturally into 6-8 parallel agents: potions+stones, scrolls, melee+missile data, enchants+weapon curses, glyphs+armor curses, wands, CursedWand, rings+food+keys. Generator, Item, Heap and the Weapon/Armor bases should be done by one agent first, because every leaf depends on their exact API and RNG call order.

## Suggested port order

- Core RNG dependency check: Random with push/popGenerator, Int/IntRange/Float/Long/chances(array)/chances(map) matching java.util.Random (owned by the core subsystem, but it blocks Generator)
- Class helper + Registry + Bundle-like serializer
- Item base (fields, actions/execute, collect/detach/split/merge, title/info, stable sort hook), Bag + VelvetPouch, Belongings/QuickSlot interface
- Heap (types, drop/pickUp/open, burn/freeze/explode stubs until blobs exist)
- Generator data tables + deck logic + store/restore + StageMask; TrinketHooks/Exotics/MetaHooks stubs
- ItemStatusHandler, then Potion/Scroll/Ring bases with init order Scroll, Potion, Ring
- Gold, Dewdrop, Waterskin, Food, Pasty, MysteryMeat (+ChargrilledMeat, FrozenCarpaccio), Keys (Key, IronKey, GoldenKey, CrystalKey, WornKey)
- EquipableItem, KindOfWeapon, KindofMisc
- Weapon (+Augment, Enchantment base), MeleeWeapon, WornShortsword; Armor (+Glyph base), ClothArmor; BrokenSeal + WarriorShield. At this point the Warrior start kit works end to end
- MissileWeapon + ThrowingStone (durability, throw via Ports.fx callback)
- 12 regular potions, 12 regular scrolls (InventoryScroll first), Runestone/InventoryStone + 10 stones, Stylus
- Melee T1-T5 and missile T1-T5 as data definitions; armor tiers 2-5
- Enchantments (16) + weapon curses (10), glyphs (13) + armor curses (8)
- Wand base + 13 wands + CursedWand; Ring base + 12 rings (RingOfWealth last, it hooks Heap.open and drops)
- GooBlob and TrinketCatalyst as inert items; lore/guide pages with the journal subsystem
- Later stages: artifacts, trinkets, bombs/honeypot (with special rooms), exotics/brews/elixirs/spells, extra bags, Ankh/Torch, class armor, darts/SpiritBow/MagesStaff

## Java constructs that need care

- Generator.Category is an enum with a constructor whose static arrays (classes, probs, defaultProbs, defaultProbs2, seed, dropped, using2ndProbs) change during a run. Port it as a module-level table of category records, reset in fullReset and saved/restored as one table. Enum order (TRINKET, WEAPON, WEP_T1..T5, ARMOR, MISSILE, MIS_T1..T5, WAND, RING, ARTIFACT, FOOD, POTION, SEED, SCROLL, STONE, GOLD) drives Category.order (inventory sorting) and the GENERAL_PROBS array position on save.
- categoryProbs/defaultCatProbs are LinkedHashMaps, so Random.chances(HashMap) iterates in enum insertion order. That HashMap overload does not clamp negatives and has a probs[i+1] edge case; copy it exactly.
- Reflection.newInstance(Class) is used in Generator, split, duplicate and virtual, and Bundle stores the fully-qualified class name. You need a registry from class name to constructor, plus an isA chain for instanceof/isInstance (Category.order, Bag.canHold, regToExo lookups).
- Item.split/duplicate copy through a storeInBundle/restoreFromBundle round trip instead of a copy constructor. Keep that pattern so every subclass field is copied.
- Collections.sort(items, itemComparator) in Item.collect is a stable TimSort. Luau table.sort is not stable, so use a stable insertion sort or items with the same order value will reshuffle in the inventory.
- Instance initializer blocks { image=...; tier=...; stackable=true; } run before the constructor and chain down the inheritance (Item > EquipableItem > KindOfWeapon > Weapon > MeleeWeapon > Sword). Model them as init functions called from base to leaf.
- Inheritance is 4-6 levels deep (Item > EquipableItem > KindOfWeapon > Weapon > MissileWeapon > Dart > TippedDart > PoisonDart), with many super.execute/super.actions calls. A metatable class helper needs explicit Super calls.
- Inner and static nested classes: Weapon.Enchantment, Weapon.Augment (enum with fields), Armor.Glyph, Armor.Augment, Plant.Seed, MeleeWeapon.Charger, BrokenSeal.WarriorShield, MysteryMeat.PlaceHolder, Pasty.FishLeftover, Potion.SeedToPotion, Scroll.ScrollToStone, Wand.Charger, Ring.RingBuff subclasses. Anonymous inner classes: CellSelector.Listener thrower, WndBag.ItemSelector in InventoryScroll/Stylus/stones, Callback in Item.cast.
- Static init blocks build lookup sets and maps (mustThrowPots/canThrowPots HashSet, used only as membership; ExoticPotion.regToExo/exoToReg; AntiMagic.RESISTS; RingOfElements.RESISTS). These are order-independent except where iterated.
- Unidentified-appearance maps (Potion.colors, Scroll.runes, Ring.gems) are LinkedHashMaps, so ItemStatusHandler takes labels in insertion order and draws Random.Int(labelsLeft) per class in Category.classes order. Keep both orders. Save keys use getSimpleName() + '_label'/'_known'.
- Generics: ItemStatusHandler<T>, Class<? extends Item> arrays. They have no runtime effect; ignore them.
- Static globals Item.curUser/curItem are set before UI callbacks; keep them as module-level state.
- Integer division: Dungeon.depth/5 (floor set), depth%5, 4-depth. Random.Int(0) returns 0, so intStoneNeeded/trinketCataNeeded are certain at depth 4. Use // and % on positive ints.
- Java Math.round(float) is floor(x+0.5), not banker's rounding (Gloves max uses Math.round(2.5f*(tier+1))). (int) casts truncate toward zero (Armor/Weapon STRReq: (int)(Math.sqrt(8*lvl+1)-1)/2).
- float vs double: probabilities and durability are float32, Random.Float() is nextFloat (24-bit), and chances() adds float sums. For seed parity, round through buffer.writef32/readf32 or string.pack('f') at the same points; otherwise rare boundary picks differ.
- Seeds are 64-bit longs (Category.seed = Random.Long(), Dungeon.seedCurDepth, Random.pushGenerator(Random.Long()) inside Weapon/Armor/MissileWeapon.random). Luau doubles cannot hold them, so java.util.Random needs exact 48-bit LCG emulation with split hi/lo integers (core RNG subsystem).
- Weapon.random/Armor.random/MissileWeapon.random push a separate generator for the curse/enchant roll. Generator.random(cat) calls Random.Float() for the exotic swap on every regular potion or scroll even when the chance is 0. Keep every RNG call even when stubbed, or level generation drifts.
- LinkedList in Heap (addFirst, removeFirst, add(1, item)), and ArrayList.remove(Object) vs remove(int) overloads in ItemStatusHandler (labelsLeft.remove(index) by int, remove(label) by value).
- Bundle save/restore by class name across nested bags (Bag stores items as a collection). Item.restoreFromBundle re-applies level through upgrade()/degrade(), so subclass upgrade side effects (MissileWeapon resets quantity and durability, Wand charges) run on load.
- Every melee weapon overrides duelistAbility and abilityInfo. Skip those but keep the stat overrides (max, ACC, DLY, RCH, damageRoll, defenseFactor, accuracyFactor, proc).

## Risks

- RNG call order: drops come from seeded decks per category plus pushGenerator(Random.Long()) inside random(). Dropping or adding a single Random call (for example skipping the exotic Random.Float() because the trinket is absent, or the curse roll for a stubbed item) breaks seed parity for the rest of the floor and makes diff-testing against Java impossible.
- 64-bit long seeds and java.util.Random's 48-bit LCG cannot be done with Luau doubles alone. Category.seed/dropped and Generator state must round-trip through saves exactly.
- Unstable table.sort in Luau vs stable Java Collections.sort in Item.collect: items with the same category order would visibly reshuffle in the inventory window.
- float32 vs double: deck sums and Random.Float()*sum boundaries in Random.chances, and MissileWeapon durability (100/usages + 0.001f). A small difference can pick a different item or break a thrown weapon one throw early or late.
- Mutable global static state (Generator categories, three ItemStatusHandlers, Item.curUser/curItem, TippedDart.lostDarts, LimitedDrops) must be fully reset in Dungeon.init and restored on load. A missed reset leaks between runs after death and restart.
- UI is called from inside item logic (GameScene.show(WndBag/WndOptions/WndGuess), selectCell, MissileSprite callbacks deciding when time is spent). Without an async Ports layer the turn system and item code become entangled, and the hero acts twice or freezes.
- Hidden cross-subsystem dependencies: haunted skeleton heaps spawn a Wraith; MirrorImage, Sheep (StoneOfFlock, CursedWand) and Mimic/GoldenMimic are mobs; potions and enchantments need blobs (ToxicGas, Fire, Freezing, ParalyticGas, CorrosiveGas) and many buffs; MagicMapping and Teleportation need Level APIs; RingOfWealth hooks Heap.open and mob drops.
- Scope creep in leaves: every melee weapon carries Duelist ability code, CursedWand has dozens of effects, and Transmutation pulls in every wand, ring and artifact class. Mask or stub deliberately, or stage 1 grows by about 10k lines.
- Deferring artifacts by zeroing the ARTIFACT deck changes deck-B odds (artifacts become rings) and stops CrystalVault offering an artifact. Make that an explicit, documented stage-1 deviation.
- Restoring an item re-applies upgrade()/degrade(), which in Java has side effects (MissileWeapon resets quantity and durability, Wand.curCharges). Port the same order or upgraded thrown stacks and wand charges load wrong.
- Category.order uses isInstance over the class chain and sub-orderings (Waterskin before potions, Bomb after missiles). A wrong isA chain mis-sorts the inventory and breaks the Generator undoDrop matching.

## Key classes

- **Item** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Item.java`, 727 lines, sewers): Base item: quantity/level/identify/curse flags, actions/execute, collect/detach/split/merge, throw (cast with Ballistica and a MissileSprite callback), Bundle save and restore, title/info, itemComparator Needs: Bag, Generator.Category.order, Dungeon.quickslot, Ballistica, Talent/Badges/Catalog/Statistics hooks, GameScene.
- **Heap** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Heap.java`, 467 lines, sewers): Floor item pile with Type (chest, locked chest, skeleton...): open (haunted spawns a Wraith), pickUp, drop with stack merge, burn/freeze/explode turning meat into ChargrilledMeat/FrozenCarpaccio and destroying scrolls/potions, Bundle Needs: Item, Wraith mob, RingOfWealth.tryForBonusDrop, HeapSprite, Level.
- **Generator** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Generator.java`, 974 lines, sewers): Every drop table: Category enum with class arrays, deck probabilities (one deck or two alternating), per-category seed and dropped counter, two 35-card category decks, tier tables by depth/5, randomWeapon/Armor/Missile/Artifact, undoDrop, store/restoreFromBundle Needs: Random (push/popGenerator, chances, Long), Reflection.newInstance, ExoticPotion/ExoticScroll.regToExo, ExoticCrystals hook, all item classes.
- **ItemStatusHandler** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/ItemStatusHandler.java`, 216 lines, sewers): Random unidentified appearance (label to image) per class and the known set; save/restore keyed by class simple name Needs: Random, Bundle.
- **EquipableItem** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/EquipableItem.java`, 161 lines, sewers): Equip/unequip actions, cursed-equip message, pick up and auto-equip, throw while equipped Needs: Item, Hero/Belongings.
- **KindOfWeapon** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/KindOfWeapon.java`, 293 lines, sewers): Weapon slot equip (secondary slot is Duelist only), min/max, damageRoll, accuracy/delay/reach/defense factors Needs: EquipableItem, Hero.
- **KindofMisc** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/KindofMisc.java`, 200 lines, sewers): Ring/artifact slot equip: 2 misc slots plus the swap dialog Needs: EquipableItem, WndOptions.
- **Weapon (with inner Enchantment, Augment)** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/Weapon.java`, 667 lines, sewers): Shared melee/missile logic: proc to enchantment, identify by use (usesLeftToID), STR requirement (8+2*tier minus a sqrt term), augment, random() level/curse/enchant roll, enchantment rarity tables (5 common, 8 uncommon, 4 rare, 10 curses) Needs: KindOfWeapon, enchantments/, curses/, ParchmentScrap hook, Talent.
- **MeleeWeapon** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/MeleeWeapon.java`, 587 lines, sewers): Tier formulas: min=tier+lvl, max=5(tier+1)+lvl(tier+1); STR requirement; info text. About half the file is the Duelist ability Charger, not needed Needs: Weapon, Hero.
- **WornShortsword** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/WornShortsword.java`, 78 lines, sewers): Warrior's starting tier-1 weapon Needs: MeleeWeapon.
- **Melee tiers T1-T5 (32 classes)** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/`, 3403 lines, sewers): Shortsword, HandAxe, Spear, Quarterstaff, Dirk, Sickle (T2); Sword, Mace, Scimitar, RoundShield, Sai, Whip (T3); Longsword, BattleAxe, Flail, RunicBlade, AssassinsBlade, Crossbow, Katana (T4); Greatsword, WarHammer, Glaive, Greataxe, Greatshield, Gauntlet, WarScythe (T5); Dagger, Gloves, Rapier, Cudgel (T1, reached only by transmutation). Stage 1 needs only the stats (tier, ACC, DLY, RCH, max overrides, Dagger/Dirk/AssassinsBlade surprise damage, Flail, shield defenseFactor, Crossbow), not duelistAbility Needs: MeleeWeapon.
- **MissileWeapon** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/MissileWeapon.java`, 904 lines, sewers): Thrown weapons: stacks of 3, durability (MAX 100, baseUses*1.5^lvl), min=2*tier+lvl, max=5*tier+tier*lvl, STR one below tier, break/drop on throw, upgrade of a set Needs: Weapon, Item.cast, UpgradedSetTracker buff.
- **ThrowingStone and missile T2-T5 (13 classes)** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/`, 1063 lines, sewers): ThrowingStone (start, baseUses 5), ThrowingKnife, ThrowingSpike, FishingSpear, ThrowingClub, Shuriken, ThrowingSpear, Kunai, Bolas, Javelin, Tomahawk, HeavyBoomerang, Trident, ThrowingHammer, ForceCube Needs: MissileWeapon.
- **Enchantments and weapon curses (26 classes)** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/ + weapon/curses/`, 2433 lines, sewers): Blazing, Chilling, Kinetic, Shocking, Venomous / Blocking, Blooming, Eldritch, Elastic, Lucky, Projecting, Unstable, Vorpal / Corrupting, Crystal, Grim, Vampiric; curses Annoying, Displacing, Dazzling, Explosive, Friendly, Polarized, Pressurized, Sacrificial, Wayward, Wondrous Needs: Weapon.Enchantment, buffs, blobs (Fire, gas), Char.
- **Armor (with inner Glyph, Augment)** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/Armor.java`, 919 lines, sewers): DR: DRMax=tier*(2+lvl); STR requirement; glyph proc; BrokenSeal attach; identify by use; random() with 15% glyph / 30% curse; glyph tables (4 common, 6 uncommon, 3 rare, 8 curses) Needs: EquipableItem, glyphs/, curses/, BrokenSeal, Talent.
- **ClothArmor, LeatherArmor, MailArmor, ScaleArmor, PlateArmor** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/`, 182 lines, sewers): Armor tiers 1-5 (ClothArmor is the start armor). The class armors (ClassArmor 350 plus 6) wait until later Needs: Armor.
- **Glyphs and armor curses (21 classes)** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/ + armor/curses/`, 1692 lines, sewers): Obfuscation, Swiftness, Viscosity, Potential / Brimstone, Stone, Entanglement, Repulsion, Camouflage, Flow / Affection, AntiMagic, Thorns; curses AntiEntropy, Corrosion, Displacement, Metabolism, Multiplicity, Stench, Overgrowth, Bulk Needs: Armor.Glyph, buffs, blobs, Char.
- **BrokenSeal (with WarriorShield)** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/BrokenSeal.java`, 407 lines, sewers): Warrior seal on the armor: shield buff with maxShield=3+2*armorTier(+IRON_WILL), affix or move to another armor, carries one glyph Needs: Armor, ShieldBuff, Talent.IRON_WILL, ActionIndicator.
- **Potion** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/Potion.java`, 567 lines, sewers): Drink/throw/shatter, mustThrow/canThrow sets, colour handler, harmful-drink confirmation, identify on use; also holds the seed-to-potion recipe (alchemy, later) Needs: Item, ItemStatusHandler, WndOptions, ExoticPotion stubs, Splash.
- **12 regular potions** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/`, 783 lines, sewers): Strength, Healing, MindVision, Frost, LiquidFlame, ToxicGas, Haste, Invisibility, Levitation, ParalyticGas, Purity, Experience Needs: Potion, blobs (ToxicGas, Fire, Freezing, ParalyticGas), buffs, Hero.earnExp.
- **Scroll** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/Scroll.java`, 373 lines, sewers): Read action, rune handler, blind/silence checks, reading spends time, identify on read; ScrollToStone recipe (alchemy, later) Needs: Item, ItemStatusHandler, ExoticScroll stubs.
- **InventoryScroll** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/InventoryScroll.java`, 148 lines, sewers): Scroll that asks for an item through WndBag (Identify, RemoveCurse, Upgrade, Transmutation); a cancel prompt handles an unknown scroll Needs: Scroll, WndBag item selector.
- **12 regular scrolls** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/`, 1742 lines, sewers): Upgrade 173, Identify 87, RemoveCurse 164, MirrorImage 99, Recharging 70, Teleportation 347, Lullaby 67, MagicMapping 96, Rage 66, Retribution 88, Terror 81, Transmutation 404 (wands, rings and artifacts must exist to transmute into) Needs: Scroll/InventoryScroll, MirrorImage NPC, buffs, Level.discover/teleport, Generator.
- **Runestone, InventoryStone** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/`, 233 lines, sewers): Thrown stones that activate where they land; InventoryStone picks an item from the bag Needs: Item, WndBag.
- **10 stones (StoneOfIntuition and others)** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/`, 1104 lines, sewers): Intuition (guaranteed on floors 1-4, WndGuess UI), DetectMagic, Flock, Shock, Blink, DeepSleep, Clairvoyance, Aggression, Blast, Fear. Enchantment (floors 6-19) and Augmentation (shops) come later Needs: Runestone, buffs, Sheep mob (Flock).
- **Food family** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/`, 604 lines, sewers): Food 143 (energy Hunger.HUNGRY=300), Pasty 243 (STARVING=450, holiday variants), MysteryMeat 93 (random bad effect), ChargrilledMeat 44, FrozenCarpaccio 81 (from Heap burn/freeze) Needs: Item, Hunger buff, Talent.onFoodEaten (HEARTY_MEAL).
- **Gold** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Gold.java`, 95 lines, sewers): Picking up adds to Dungeon.gold; quantity IntRange(30+10d, 60+20d) Needs: Item, Dungeon.
- **Dewdrop, Waterskin** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/`, 353 lines, sewers): Dew from trampled high grass heals or fills the Waterskin (20 drops, start item, optional quickslot) Needs: Item, HighGrass, Hero heal.
- **Key, IronKey, GoldenKey, CrystalKey, WornKey** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/keys/`, 288 lines, sewers): Keys tied to a depth; picking one up puts it in journal Notes, not the backpack; WornKey (from Goo) opens the boss exit Needs: Item, journal Notes.
- **Bag, VelvetPouch** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bags/`, 314 lines, sewers): Container with canHold, capacity 20 for the backpack, grabItems, nested-bag Bundle; VelvetPouch (seeds/stones) is a start item. The other bags are shop-only (depth 6+) Needs: Item, Belongings.
- **Stylus** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Stylus.java`, 142 lines, sewers): Arcane stylus, 1 per 5 floors (drops on 1-4): adds a random glyph to an armor Needs: Armor.Glyph, WndBag.
- **Wand** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/Wand.java`, 893 lines, sewers): Charges, Charger buff, zap via Ballistica, identify by use, cursed zap goes to CursedWand. WAND is 1/35 of both category decks plus a CrystalVault choice Needs: Item, Ballistica, MagicMissile VFX, CursedWand, RingOfEnergy.
- **CursedWand** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/CursedWand.java`, 1293 lines, sewers): Random effects of a cursed wand zap (30% of wands drop cursed); many effects pull in other systems Needs: Wand, mobs (Sheep, Mimic), blobs, teleport.
- **Ring** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/Ring.java`, 459 lines, sewers): Gem handler, RingBuff passive pattern, identify after time worn, random(). RING is 1/35 of deck A and the fallback when artifacts run out Needs: KindofMisc, ItemStatusHandler, Buff.
- **RingOfWealth** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfWealth.java`, 339 lines, sewers): Bonus drops from kills and Heap.open; the most coupled of the 12 rings (Accuracy, Arcana, Elements, Energy, Evasion, Force, Furor, Haste, Might, Sharpshooting, Tenacity, Wealth; 2,087 lines in all) Needs: Ring, Generator, Heap.
- **Artifact** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/Artifact.java`, 323 lines): Base for the 13 artifacts (6,653 lines; 11 can drop). ARTIFACT is 1/35 of deck B. Recommended to defer: zero the ARTIFACT deck and Generator's existing code returns a ring instead Needs: KindofMisc.
- **Bomb, Honeypot** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/Bomb.java + items/Honeypot.java`, 706 lines): Spawned only by special/secret rooms (Armory, SecretHoneypot, Storage, MagicalFire); needed only if those rooms are in stage 1 Needs: Item, explosion, Bee mob.
- **TrinketCatalyst and the Trinket static hooks** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/`, 402 lines): The catalyst drops on floors 1-4 but is an alchemy ingredient, so in stage 1 it is an inert item. Generator, Weapon/Armor.random and createItems call static hooks (ParchmentScrap.curseChanceMultiplier, ExoticCrystals.consumableExoticChance, MimicTooth, CrackedSpyglass, ShardOfOblivion, MossyClump, TrapMechanism); with no trinket held (trinketLevel=-1) they return neutral values and stage 1 needs only those stubs Needs: Belongings.getItem.
- **GooBlob** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/quest/GooBlob.java`, 53 lines, sewers): 2-4 drop from Goo; an alchemy ingredient, inert in stage 1 Needs: Item.
