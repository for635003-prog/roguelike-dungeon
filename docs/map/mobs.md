# Map: Mobs and NPCs (actors/mobs, actors/mobs/npcs) with their sprites (sprites/), scoped to the sewers (floors 1-5) and Goo

Made on 2026-11-30 by reading Shattered Pixel Dungeon v4.0.3. A starting point for porting, not
a substitute for the Java source; where they disagree, the source wins.

Estimated Java lines needed for the sewers (floors 1-5): 7100

## How it works

Every monster and NPC subclasses Mob (actors/mobs/Mob.java, 1831 lines), which extends Char and then Actor. Mob.act runs Char.act first, which recomputes fieldOfView. Then chooseEnemy picks a target (the closest reachable hostile; the hero wins ties and an AfterImage beats the hero). After that the current AiState object decides the turn:
- SLEEPING wakes with chance 1/(distance+stealth) per turn, or at once on any negative buff.
- WANDERING walks to Level.randomDestination and notices the hero with chance 1/(distance/2+stealth).
- HUNTING attacks when canAttack is true (adjacent by default). Otherwise it calls getCloser along a cached PathFinder path, and when the target is lost it drops back to wandering with a '?' emote.
- FLEEING steps away with Dungeon.flee and turns to fight when cornered.
- PASSIVE does nothing. INVESTIGATING is used only in the dwarven vault.
These states are non-static inner-class instances kept in public fields. Subclasses replace them in their initializer blocks (Thief, GnollExile, Piranha, Ghost). Attacks are asynchronous: doAttack plays sprite.attack(cell) and returns false when the fight is visible. The actor loop stays parked until the attack animation completes and CharSprite.onComplete calls Mob.onAttackComplete, which runs attack, spend(attackDelay) and next. Mob.damage wakes sleepers and aggroes the mob onto the hero for wand hits. Mob.defenseProc retargets the mob and counts surprise attacks (surprisedBy is true when the hero is unseen, invisible or outside the mob's FOV). On death, die() halves EXP for chasm falls and calls rollToDropLoot. That uses lootChance multiplied by the RingOfWealth and ShardOfOblivion factors, and loot can be a Generator.Category, a Class or an Item. destroy() grants EXP only when hero.lvl <= maxLvl, and bumps Statistics.enemiesSlain and the Bestiary. Spawning works like this:
- MobSpawner.standardMobRotation(depth) returns a fixed list per floor. addRareMobs and swapMobAlts mutate it (each entry has a 2% RARE_ALTS swap), then it is shuffled and Level.createMob pops it one at a time.
- RegularLevel.createMobs places the initial mobs asleep (Mob's default state).
- The MobSpawner actor respawns WANDERING mobs every 50 turns while mobCount < mobLimit, always at least 12 path steps from the hero.
Goo is placed at the centre of one of four GooBossRoom subclasses on floor 5. SewerBossLevel has no regular mobs and no respawner. Goo seals the level, heals 1 HP per turn in water, and on each attack chance it may begin a pump-up (1 in 5, or 1 in 2 below half HP). The pump-up lasts two turns and ends in a triple-damage range-2 slam that is checked with Ballistica both ways. Mob sprites are MobSprite to CharSprite subclasses. Most only slice a PNG sheet with TextureFilm(w,h) and define idle/run/attack/die Animations (fps, loop flag, frame indices). GooSprite (pump and particle emitters) and MimicSprite (hiding animations) add custom behaviour.

## Size

actors/mobs/*.java: 71 files, 18,301 lines. Mob is 1,831 of them. Later-region bosses dominate the rest: Tengu 1,142, GnollGeomancer 917, DwarfKing 811, DM300 707, YogDzewa 693, YogFist 645, Elemental 619, CrystalSpire 542. actors/mobs/npcs: 16 files, 4,045 lines: Blacksmith 479, Wandmaker 462, Ghost 409, Imp 401, Shopkeeper 349, VaultSentry 310, PrismaticImage 263, VaultLaser 234, MirrorImage 232, VaultMirror 207, RatKing 182, DirectableAlly 173, VaultTokenDoor 138, Sheep 105, ImpShopkeeper 51, NPC 50. actors/mobs/quest/vault: 9 files, 2,040 lines (dwarven vault, later). The whole mob tree is 96 files and 24,386 lines. sprites/: 90 files, 10,714 lines. CharSprite is 892; ItemSpriteSheet 988 and ItemSprite 418 belong to the items subsystem; HeroSprite is 195, MissileSprite 187; mob sprites are mostly 49-60 lines each. Sewer-relevant code is about 25 logic files (about 5,000 lines), about 20 mob sprite classes (about 1,435 lines) and CharSprite. Mob classes also live outside this package: SentryRoom.Sentry, GuardianTrap.Guardian (extends Statue), Feint.AfterImage, Ratmogrify.TransmogRat, SmokeBomb.NinjaLog, WandOfLivingEarth.EarthGuardian, WandOfRegrowth.Lotus, WandOfWarding.Ward. Related files in other subsystems: Char 1,468, Actor 416, Bestiary 418, ChampionEnemy 307, AscensionChallenge 412, BossHealthBar 296, LockedFloor 79, GooBlob 53, WornKey 70, WndSadGhost 159, WndQuest 32, GooBossRoom and its 4 variants plus the SewerBoss entrance and exit rooms (603 lines), RatKingRoom 258. Sheet sizes: rat 256x64, snake 256x16, gnoll 256x64, crab 256x64, swarm 256x16, slime 128x32, thief 256x32, goo 256x16, mimic 256x64, statue 256x64, piranha 256x32, wraith 128x32, ghost 128x16, ratking 128x128, bee 256x16, sheep 64x16.

## What the sewers need

STAGE 1 NEEDS
- Mob.java: all of it except the stealth-gameplay block (activateSteathGameplayBehaviour, StealthGameplayInvestigating/Wandering/Sleeping, wander positions; lines 1554-1730), the movement-shadow part of move(), swarm intelligence (challenge only), and the talent and ability branches: SoulMark, Lethal Momentum/Haste, Monk energy, Bounty Hunter, Feint, PowerOfMany, Stasis, cleric GuidingLight. These become stubs that return false or 1.
- AscensionChallenge.statModifier/enemySpeedModifier are stubs returning 1. ChampionEnemy.rollForChampion is a stub that still calls Random.Int(6). Bestiary.setSeen/countEncounter are no-op stubs.
- Keep holdAllies/restoreAllies only if allies cross floors.
- Classes: NPC, MobSpawner (all depths may stay in the table, only 1-5 used), Rat, Albino, Snake, Gnoll, GnollExile, Crab, HermitCrab, Swarm, Slime, CausticSlime, Thief, Bandit, Goo, Mimic, GoldenMimic, Piranha (Piranha.random returns a plain Piranha until PhantomPiranha exists, but still makes the roll), Wraith (TormentedSpirit roll stubbed the same way), Sheep, MirrorImage (only if the Scroll of Mirror Image ships), RatKing (sleep/yell/interact only).
- Sprites: CharSprite, MobSprite, RatSprite, AlbinoSprite, SnakeSprite, GnollSprite, GnollExileSprite, CrabSprite, HermitCrabSprite, SwarmSprite, SlimeSprite, CausticSlimeSprite, ThiefSprite, BanditSprite, GooSprite, MimicSprite (+Golden), PiranhaSprite, WraithSprite, SheepSprite, MirrorSprite, RatKingSprite.
- Dependencies to coordinate with other agents: Level.createMob/mobLimit/mobCount/spawnMob/respawnCooldown/addRespawner, RegularLevel.createMobs/randomRespawnCell/randomDestination, SewerBossLevel.seal/unseal, LockedFloor, BossHealthBar, GooBlob, WornKey, Dungeon.LimitedDrops.

SPAWN TABLE (MobSpawner.standardMobRotation plus Level and RegularLevel)
- Floor 1: [Rat, Rat, Rat, Snake]. RegularLevel.createMobs places exactly 8 mobs. They start asleep (Mob's default state), one per standard room (weighted by mobSpawnWeight), never inside the entrance's 8-tile FOV or within an 8-step walk of it. mobLimit() is 0 on depth 1, so there are no respawns until the amulet is taken. Traps: WornDartTrap only. No chest mimics (they need depth > 1). No Ghost.
- Floor 2: [Rat, Rat, Snake, Gnoll, Gnoll]. mobLimit = 3 + depth%5 + Random.Int(3) = 5-7, multiplied by 1.33 and rounded up on a LARGE feeling. Each placement has a 25% chance that the next mob goes into the same room.
- Floor 3: [Rat, Snake, Gnoll, Gnoll, Gnoll, Swarm, Crab]. Limit 6-8.
- Floor 4: [Gnoll, Swarm, Crab, Crab, Slime, Slime], plus Thief with chance 0.025. Limit 7-9.
- Floor 5 (SewerBossLevel): createMobs() is empty and addRespawner() returns null. The only creatures are Goo, placed at the centre of a random GooBossRoom (Diamond, Walled, ThinPillars or ThickPillars), and the RatKing in the RatKingRoom secret room. MobSpawner's 'case 4: case 5' list goes unused there.
- All floors:
  - Each rotation entry has a 1/50 (times RatSkull) chance to swap: Rat to Albino, Gnoll to GnollExile, Crab to HermitCrab, Slime to CausticSlime, Thief to Bandit.
  - The list is shuffled and popped one mob per spawn, then regenerated when empty. It is persisted as 'mobs_to_spawn'.
  - Respawn every 50 turns (33.3 on a DARK feeling) while mobCount < mobLimit. The spawn cell must be at least 12 path steps from the hero, and the mob spawns WANDERING. MINIBOSS mobs and mobs with spawningWeight 0 (Mimic, Piranha, Wraith) do not count toward the limit.
- Other mob sources on sewer floors:
  - Mimic: in createItems each item rolls Random.Int(20); a 5 on depth > 1 makes it a Mimic.
  - SuspiciousChestRoom (a standard room on floors 2-4) holds a Mimic with chance 1/3.
  - GoldenMimic: 10% of locked-chest items on depth > 1.
  - Wraith: a skeleton heap (roll 0 of 20) that holds a cursed item is haunted.
  - Piranha: 1-3 in AquariumRoom (a standard room with weight 1 on floors 2-4).
  - Sheep: from FlockTrap.
  - SummoningTrap: pulls mobs from the rotation.
  - Floor-5 Bones remains can be haunted.
- Special and secret rooms (later unless the levels agent ships them):
  - Statue or ArmoredStatue (StatueRoom), Piranha (PoolRoom), CrystalMimic (CrystalVaultRoom), 4 Wraiths (CryptRoom tomb), Mimic (TreasuryRoom), Sentry (SentryRoom), Bee (StorageRoom, MagicalFireRoom and SecretHoneypotRoom honeypots).
  - Secret rooms appear only from floor 2 on (secretsForFloor(1) = 0).

SPRITE DATA (sheet, frame size, then fps:[frames] for idle, run, attack, die)
- rat.png 16x15: Rat 2:[0,0,0,1] / 10:[6-10] / 15:[2,3,4,5,0] / 10:[11-14]. Albino uses frames 16-30. FetidRat +32.
- snake.png 12x11: 10:[0 x15, 1 x10, 2, 3, 2, 1, 1] / 8:[4-7] / 15:[8,9,10,9,0] / 10:[11-13].
- gnoll.png 12x15 (21 columns): 2:[0,0,0,1,0,0,1,1] / 12:[4-7] / 12:[2,3,0] / 12:[8-10]. Exile +21, Trickster +42.
- crab.png 16x16: 5:[0,1,0,2] / 15:[3-6] / 12:[7-9] / 12:[10-13]. Hermit +16 with run at 10fps. GreatCrab +32.
- swarm.png 16x16: idle and run 15:[0-5] / attack 20:[6-9] / die 15:[10-14].
- slime.png 14x12 (9 columns): 3:[0,1,1,0] / 10:[0,2,3,3,2,0] / 15:[2,3,4,6,5] / 10:[0,5,6,7]. Caustic +9.
- thief.png 12x13: 1:[0,0,0,1,0,0,0,0,1] / 15:[0,0,2,3,3,4] / 12:[10,11,12,0] / 10:[5-9]. Bandit: idle [21,21,21,22,21,21,21,21,22], run [21,21,23,24,24,25], attack [31-33], die [25,27-30].
- goo.png 20x14: 10:[2,1,0,0,1] / 15:[3,2,1,2] / 10:[8-10] / 10:[5-7], plus pump 20:[4,3,2,1,0] looping and pumpAttack 20:[4,3,2,1,0,7].
- mimic.png 16x16: advancedHiding [0], hiding 1:[1,1,1,1,1,2], idle 5:[3,3,3,4,4], run 10:[3,4,5,6,6,5,4], attack 10:[3,7,8,9], die 5:[10-12]. Golden +16.
- piranha.png 12x16: 8:[0,1,2,1] / 20:[0,1,2,1] / 20:[3-11] / 4:[12-14].
- wraith.png and ghost.png 14x15: 5:[0,1] / 10:[0,1] / 10:[0,2,3] / 8:[0,4-7].
- sheep.png 16x15: idle 8:[0 x12, 1, 2, 3, 0].
- Frame index maps to column idx % (sheetWidth // frameWidth) and row idx // columns, exactly as TextureFilm does. An Animation's per-frame delay is 1/fps.

LATER
- Ghost and the quest (Ghost, FetidRat, GnollTrickster, GreatCrab, WndSadGhost, quest music). The stub must still consume Ghost.Quest.spawn's RNG if seed parity matters.
- Statue, ArmoredStatue, CrystalMimic, EbonyMimic, Bee, PhantomPiranha, TormentedSpirit, champion buffs.
- RatKing's crown and Ratmogrify.
- Every mob from depth 6 on, and all vault mobs.

## Suggested Luau design (advice; docs/PORTING.md and docs/DECISIONS.md win)

Pure-logic modules sit under something like ReplicatedStorage/SPD/actors/mobs and use no Instances.

Classes:
- Mob.luau is a class table chained by metatables to Char and Actor.
- new() runs a list of per-class init functions from base to subclass. That reproduces Java's initializer order, so a subclass overrides base stats and loot.
- Each mob gets its own module (Rat.luau, Goo.luau ...) that sets data fields and overrides only the hooks it changes: damageRoll, attackSkill, drRoll, attackProc, defenseProc, damage, canAttack, doAttack, die, rollToDropLoot, createLoot, lootChance, spawningWeight, reset.

AI states:
- MobAI.luau defines the states as plain tables: {tag='HUNTING', act=function(mob, enemyInFOV, justAlerted) ... end}.
- A mob keeps mob.state as a slot-name string ('SLEEPING', 'WANDERING', 'HUNTING', 'INVESTIGATING', 'FLEEING', 'PASSIVE'). It resolves the behaviour through cls.states[slot], so Thief, GnollExile, Piranha and Ghost override a slot by putting their own table in their class's states map.
- That turns Java's identity compares into string compares, and save/restore just writes the slot name. GnollExile's 'PASSIVE behaves like wandering' quirk is kept because the slot name, not the behaviour, is what gets saved.

Registry:
- MobRegistry.luau maps Java simple class names to constructors and sprite definitions.
- Level.createMob, Mimic.spawnAt, Wraith.spawnAt and bundle restore use it, so there is no reflection.
- MobSpawner.luau is data: depth to an ordered list of names, plus the RARE_ALTS map. Its respawn actor uses BUFF_PRIO.
- Loot is a tagged union {kind='category'|'class'|'item', value=...}.

Presentation boundary:
- Logic never touches pixels. It calls a SpriteBridge interface: attack(cell), move(from,to), place, turnTo, idle, die, showAlert/hideAlert, showLost, showSleep, showStatus(color,text), burst, flash, emitter calls, add/remove State, plus custom calls (gooPumpUp(n), gooPumpAttack, gooSpray(on), mimicHide).
- Async completion stays explicit. doAttack returns false when visible; the bridge later calls mob:onAttackComplete(), which spends time and calls next().
- A HeadlessBridge completes everything synchronously for unit tests and invisible fights.
- The Actor scheduler (core subsystem) must be a resumable step loop that pauses while a char's sprite is moving or attacking, not a blocking thread.
- Pick a deterministic tie-break (lowest actor id) for actors due at the same time.

Rendering:
- SpriteDefs.luau holds one record per sprite, transcribed from each XxxSprite constructor: {sheet='rat', fw=16, fh=15, anims={idle={fps=2, loop=true, frames={0,0,0,1}}, run=..., attack=..., die=...}}.
- Sheets are decoded once into buffers, and frames are sliced exactly as TextureFilm does (cols = sheetW // fw).
- CharSpriteRenderer.luau implements MobSprite and CharSprite behaviour into the EditableImage canvas: frame timing, horizontal flip, move tween, 3 s fade after die, fall, emote icons, floating status text, health bar, state tints and particles.
- GooSpriteFx and MimicSpriteFx are small add-ons.

Math:
- Random is a bit-exact port of java.util.Random's 48-bit LCG. Do the 48-bit multiply as split 24-bit halves in doubles (or u32 buffer math) and keep the push/pop generator stack.
- Port NormalIntRange, IntRange, chances and shuffle verbatim.
- An f32() helper (buffer.writef32/readf32) rounds float literals and float products wherever Java compares floats.
- Integer division uses a truncating idiv helper, not a bare //.
- PathFinder and Ballistica work over flat buffers per level, because mobs call buildDistanceMap and findPath every turn.

## What can be done in parallel

The core comes first: Mob.luau, MobAI, MobRegistry, the SpriteBridge and the Random/PathFinder prerequisites. That is about 1,900 Java lines of tightly coupled logic, best done by one agent. After that most of the work is independent leaf work:
(a) Stat-only mobs Rat, Albino, Snake, Gnoll, Crab, HermitCrab, Slime, CausticSlime: 8 files, about 525 lines, one agent.
(b) Mechanic mobs Swarm, GnollExile, Thief, Bandit: 4 files, about 650 lines, one agent, which needs the items agent's belongings and quickslot stubs.
(c) Mimic, GoldenMimic, Wraith, Piranha: 4 files, about 860 lines, one agent, which needs Heap and Generator stubs.
(d) Goo: 350 lines plus GooSprite 223, one agent, which needs Ballistica, LockedFloor, BossHealthBar and SewerBossLevel.seal.
(e) NPCs Sheep, MirrorImage, RatKing: 3 files, about 520 lines.
(f) Sprite definitions: 18 simple XxxSprite constructors of about 50 lines each (about 950 lines) that are pure data transcription, one agent or a script that parses them.
(g) The CharSprite/MobSprite renderer: 976 lines, one agent, shared with the hero sprite work.
MobSpawner (278 lines) is a small standalone data module.
Later work splits the same way per region: the Ghost quest is 4 files (about 830 lines plus WndSadGhost 159), special-room mobs Statue, ArmoredStatue, CrystalMimic and Bee are about 800 lines, and each later region adds about 10-15 mob files and matching sprites.

## Suggested port order

- Core prerequisites shared with the actors and core agents: bit-exact Random (java.util.Random LCG plus generator stack), f32 and idiv helpers, Bundle-style save tables, Char/Actor base with a resumable scheduler, PathFinder/Ballistica over buffers
- Mob.luau core: fields, save/restore by state slot, act(), chooseEnemy, canAttack, cellIsPathable, getCloser (path cache rules), getFurther, doAttack/onAttackComplete, defenseSkill/defenseProc/surprisedBy, damage, aggro/beckon/notice/yell, die/destroy (EXP, Statistics), lootChance/rollToDropLoot/createLoot
- MobAI.luau states: Sleeping, Wandering, Hunting (handleRecentAttackers, handleUnreachableTarget), Fleeing (escaped/nowhereToRun), Passive; leave out the vault stealth variants
- SpriteBridge interface plus HeadlessBridge so the logic can be unit-tested before the renderer exists
- NPC base, MobRegistry, MobSpawner rotation tables and respawn actor, then hook up Level.createMob/mobLimit/spawnMob/respawnCooldown and RegularLevel.createMobs placement with the levels agent (floor 1 with 8 sleeping Rats and Snakes is the first playable milestone)
- Basic sewer mobs: Rat, Snake, Gnoll, Crab (floors 1-3), then Slime and Swarm (floors 3-4; splitting, damage compression, LimitedDrops counters)
- Thief and Bandit (steal, flee, escape teleport; needs belongings and quickslot APIs from the items agent)
- Rare alts: Albino, GnollExile, HermitCrab, CausticSlime (mostly stat overrides; GnollExile needs its PASSIVE override and reach-2 check)
- Item- and room-driven mobs: Mimic and GoldenMimic (with Heap and Generator), Wraith (haunted heaps), Piranha (AquariumRoom water pathing), Sheep (FlockTrap), MirrorImage (Scroll of Mirror Image)
- Goo boss plus SewerBossLevel seal/unseal, LockedFloor, BossHealthBar, WornKey/GooBlob drops; RatKing minimal NPC for floor 5
- Rendering: CharSprite/MobSprite renderer, SpriteDefs for all sewer sheets, GooSprite pump and spray effects, MimicSprite hiding states, emotes, status text and health bars
- Later: Ghost quest (Ghost, FetidRat, GnollTrickster, GreatCrab, WndSadGhost), Statue/ArmoredStatue, CrystalMimic, Bee, PhantomPiranha, TormentedSpirit, EbonyMimic, champion enemies, then each later region's rotation and mobs

## Java constructs that need care

- AI states are non-static inner classes of Mob (Sleeping, Wandering, Hunting, Investigating, Fleeing, Passive implement the AiState interface). Each mob instance creates its own copies, which capture Mob.this. Subclasses swap them in instance-initializer blocks with private inner subclasses: Thief.Wandering/Fleeing, GnollExile.Passive (which extends Mob.Wandering) and Wandering, Piranha.Sleeping/Wandering/Hunting, Ghost.Wandering. States are compared by object identity (state == HUNTING) and saved as TAG strings by checking identity in field order.
- Instance initializer blocks set all stats (HP = HT, defenseSkill, EXP, maxLvl, loot, lootChance, baseSpeed, flying, spriteClass, properties.add) and run base-first. Statue and Piranha also have constructors that read Dungeon.depth. Goo's initializer reads Dungeon.isChallenged(STRONGER_BOSSES).
- Inheritance goes up to 5 levels: Actor > Char > Mob > Rat > Albino/FetidRat. Other chains: Mob > Mimic > Golden/Crystal/EbonyMimic; Mob > NPC > Ghost/RatKing/Sheep/MirrorImage; Thief > Bandit; Slime > CausticSlime; Crab > HermitCrab/GreatCrab; Gnoll > GnollExile/GnollTrickster; Statue > ArmoredStatue/GuardianTrap.Guardian. Sprites: CharSprite > MobSprite > XxxSprite, with MimicSprite.Golden/Crystal/Ebony as static nested subclasses.
- Reflection: Mob.sprite() calls Reflection.newInstance(spriteClass); Level.createMob calls Reflection.newInstance on the Class popped from the rotation. Bundle stores level mobs by class name and 'mobs_to_spawn' as a class array. Shaman.random() and Elemental.random() return Class objects.
- The loot field is typed Object: a Generator.Category enum, a Class<?> or an Item instance, dispatched with instanceof in createLoot. ExoticPotion.regToExo and ExoticScroll.regToExo maps can upgrade class loot to exotics.
- Static mutable state saved in the run: Ghost.Quest fields (spawned, type, given, processed, depth, weapon, armor, enchant, glyph) under a 'sadGhost' node, and the Dungeon.LimitedDrops counters (SWARM_HP, SLIME_WEP, THEIF_MISC). Not saved: the Snake.dodges static counter and Mob.heldAllies. MobSpawner.RARE_ALTS is a HashMap filled in a static block.
- Field shadowing: Bandit redeclares 'public Item item', hiding Thief.item; only Thief's field is ever used.
- Iteration-order dependencies: Actor.process picks the next actor by scanning HashSet<Actor> 'all'. Ties at equal time and priority are broken by identity-hash order, so it is effectively nondeterministic. Level.mobs is a HashSet<Mob>, chooseEnemy builds a HashSet<Char> of candidates (its tie-break depends on order), and Actor.chars() is a HashSet copy. The rotation is an ArrayList shuffled with Random.shuffle. PathFinder.Path is a LinkedList mutated with addFirst/removeFirst/removeLast.
- Integer division and casts: Mimic 2+level/2 and 0..1+level/2, Wraith 1+level/2, Swarm clone HP (HP-damage)/2, chasm death EXP /= 2 after a random round-up, Slime (int)(scaledDmg*mod), Goo (int)(defenseSkill*1.5), GoldenMimic Math.round(level*1.33f), Random.NormalIntRange's (int) truncation of a float.
- Float arithmetic: Actor time is a float; spend(1/speed()) gives 0.5 for crabs; detection chances 1/(distance+stealth) use Float.POSITIVE_INFINITY sentinels; timeSeenAt uses Float.MAX_VALUE; probabilities are float literals (0.1667f, 0.167f, 0.025f, 1/50f) compared with Random.Float(), which comes from 24-bit nextFloat.
- Random: com.watabou.utils.Random wraps a Deque of java.util.Random (a 48-bit LCG seeded through scrambleSeed), with pushGenerator/popGenerator around level generation. NormalIntRange = min + (int)((Float()+Float())*(max-min+1)/2); NormalFloat is triangular; chances(float[]) is a weighted pick. ChampionEnemy.rollForChampion always consumes Random.Int(6), even without the challenge, to keep level generation stable.
- Varargs and overloads: Mimic.spawnAt(int, Item...), (int, Class, Item...), (int, boolean, Item...) and (int, Class, boolean, Item...); Wraith.spawnAt/spawnAround overloads; Char.attack(enemy, dmgMulti, dmgBonus, accMulti) overridden in Goo.
- Anonymous classes and callbacks: Game.runOnRenderThread(new Callback(){...}) to open WndQuest/WndSadGhost/WndOptions; an anonymous WndQuest overriding hide(); anonymous AlphaTweener/ScaleTweener subclasses in Mob.move (stealth shadow) and MobSprite (fade, fall); Emitter.Factory anonymous classes for GooParticle.
- Threading: Actor.process runs on its own thread and blocks with sprite.wait() while sprite.isMoving; CharSprite.onComplete(Tweener) calls notifyAll; sprite methods are synchronized. doAttack returning false parks the actor loop until the animation callback.
- Enums and bitflags: Char.Property (BOSS, MINIBOSS, DEMONIC, ACIDIC, UNDEAD, INORGANIC, LARGE...), Char.Alignment (ENEMY/NEUTRAL/ALLY), Buff.buffType, CharSprite.State (14 values), Generator.Category, Heap.Type; Ballistica flags STOP_TARGET | STOP_SOLID | IGNORE_SOFT_SOLID.

## Risks

- The asynchronous animation handshake can freeze the game: Mob.doAttack returns false while the sprite animates, and Actor.process blocks on sprite.isMoving. If the renderer misses one onAttackComplete or onMotionComplete callback, the game stops. The scheduler must be resumable, and a headless bridge must complete instantly for tests and for fights out of view.
- Turn-order nondeterminism in Java: actors due at the same time are ordered by HashSet identity-hash iteration, and so are chooseEnemy candidates and Level.mobs. Same-seed replays of the Java game cannot be matched exactly, so pick and document a deterministic tie-break.
- RNG stream parity: java.util.Random must be ported bit-exactly (48-bit LCG without 64-bit integers in Luau). Every stub must keep its RNG calls: rollForChampion's Random.Int(6); Ghost.Quest.spawn's Random.Int(5-depth) and its reward rolls on floors 2-4; Piranha.random and Wraith.spawnAt alt rolls; the RARE_ALTS and addRareMobs rolls. Skipping any of them shifts level generation compared to Java.
- Float32 vs double: Actor time, spend(1/speed()), loot-chance products, Random.Float() thresholds against float literals (0.1667f, 0.025f), Slime's sqrt compression and Goo's (int)(def*1.5) can differ at the edges. Use an f32 rounding helper where values are compared, and a truncating idiv because Java's / truncates toward zero.
- State identity semantics: states are replaced per subclass and compared by identity, and GnollExile's PASSIVE is really a Wandering subclass that saves as 'PASSIVE'. A naive port of the TAG save/restore breaks GnollExile, Thief, Piranha and Ghost after loading a save.
- Mob.java is entangled with about 40 imports from hero classes, talents and armor abilities (Ratmogrify, Feint, PowerOfMany, Stasis, SoulMark, Preparation, MonkEnergy, Lethal Momentum, DriedRose, TimekeepersHourglass, Swiftthistle, ShardOfOblivion, RingOfWealth). Stubbing them risks dropping logic the Warrior needs: surprise attacks, sneakAttacks stats, EXP by maxLvl, chasm EXP halving.
- Per-turn cost: chooseEnemy builds a full distance map, hunting getCloser can run Dungeon.findPath twice, Sleeping scans all chars, and GooSprite runs two Ballisticas per cell in range on every move while pumped. With about 10 mobs this must stay within a Roblox frame, so use buffer-based pathfinding and avoid per-turn table churn.
- Cross-subsystem coupling: loot needs Generator categories and decks; Swarm, Slime and Thief use the Dungeon.LimitedDrops counters, which must be saved; Thief touches quickslot placeholders and Honeypot; Mimic needs Heap names and descriptions. Goo needs Level.seal/unseal (the entrance turns into water), the LockedFloor timer, the BossHealthBar UI, Statistics.bossScores and badge flags all to agree.
- Sprite slicing quirks: TextureFilm uses cols = sheetWidth // frameWidth (gnoll 256/12 gives 21 columns, slime 128/14 gives 9, thief 256/12 gives 21). The alt offsets (+21, +42, +9) rely on that, and RatKingSprite uses a variable frame height. Transcription mistakes give the wrong creature on screen.
- Strings: names, descriptions, yells and log lines come from Messages.get(class, key) in assets/messages/actors/actors.properties, keyed by Java class name. A string-table port keyed the same way is needed before the logic is testable in English.

## Key classes

- **Mob** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Mob.java`, 1831 lines, sewers): Abstract base for every enemy and NPC. Holds the AiState fields (Sleeping/Wandering/Hunting/Investigating/Fleeing/Passive), enemy selection (chooseEnemy), path following (getCloser with a cached path and re-path rules, getFurther), async attack (doAttack/onAttackComplete), surprise logic, aggro and target switching (defenseProc, recentlyAttackedBy), damage/die/destroy (EXP, Statistics, Bestiary), loot (lootChance, rollToDropLoot, createLoot), beckon/notice/yell and bundle save by state TAG. Stage 1 leaves out the stealth-gameplay states (lines 1554-1730) and stubs the talent and armor-ability branches. Needs: Char, Actor, Dungeon, Level, PathFinder, Buff (Terror, Dread, Amok, Charm, Sleep, Corruption, SoulMark), Generator, Hero.earnExp, Statistics, Bestiary (stub), AscensionChallenge (stub returns 1), CharSprite, GLog/Messages.
- **NPC** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/NPC.java`, 50 lines, sewers): Base for neutral PASSIVE characters: HP 1, EXP 0, ignores beckon, marks the Bestiary as seen. Needs: Mob, Bestiary.
- **MobSpawner** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/MobSpawner.java`, 278 lines, sewers): Per-depth spawn rotation tables (standardMobRotation), rare additions (2.5% Thief on floor 4), the RARE_ALTS swap map (1/50 per entry) and the respawn actor (BUFF_PRIO, spawns when mobCount < mobLimit, at least 12 tiles away). Needs: Level.mobLimit/mobCount/spawnMob/respawnCooldown, RatSkull trinket (stub 1x), Challenge.DuelParticipant (stub), Random.
- **Rat** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Rat.java`, 82 lines, sewers): Marsupial rat: HP 8, def 2, accuracy 8, damage NormalIntRange 1-4, DR 0-1, EXP 1, maxLvl 5, no loot. The Ratmogrify neutral or ally branch is later. Needs: Mob, RatSprite.
- **Albino** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Albino.java`, 52 lines, sewers): 2% alt of Rat: HP 12, EXP 2, MysteryMeat 100%, 50% chance of Bleeding 2-3 on a damaging hit. Needs: Rat, Bleeding, MysteryMeat, AlbinoSprite.
- **Snake** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Snake.java`, 72 lines, sewers): Sewer snake: HP 4, def 25, accuracy 10, damage 1-4, EXP 2, maxLvl 7, seed loot 25%. A static dodge counter flashes the Adventurer's Guide surprise-attack page. Needs: Mob, Generator.Category.SEED, Document/GameScene.flashForDocument (stub), Badges.isUnlocked, SnakeSprite.
- **Gnoll** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Gnoll.java`, 58 lines, sewers): Gnoll scout: HP 12, def 4, accuracy 10, damage 1-6, DR 0-2, EXP 2, maxLvl 8, Gold 50%. Needs: Mob, Gold, GnollSprite.
- **GnollExile** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/GnollExile.java`, 206 lines, sewers): 2% alt of Gnoll: HP 24, def 6, accuracy 15, damage 1-10, DR 0-3, reach 2 checked with a 2-step distance map over non-solid cells. Starts PASSIVE through a private Wandering subclass and turns hostile only when debuffed or alerted, with log warnings. Drops 2-3 random items. Needs: Gnoll, BArray, PathFinder, Generator.randomUsingDefaults, GLog, GnollExileSprite.
- **Crab** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Crab.java`, 59 lines, sewers): Sewer crab: HP 15, def 5, baseSpeed 2, accuracy 12, damage 1-7, DR 0-4, EXP 4, maxLvl 9, MysteryMeat 16.7%. Needs: Mob, MysteryMeat, CrabSprite.
- **HermitCrab** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/HermitCrab.java`, 54 lines, sewers): 2% alt of Crab: HP 25, speed 1, meat 50%, a guaranteed Generator.randomArmor drop, DR 2-6. Needs: Crab, Generator.randomArmor, HermitCrabSprite.
- **Swarm** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Swarm.java`, 156 lines, sewers): Swarm of flies: HP 50, def 5, flying, accuracy 10, damage 1-4, EXP 3 (0 for clones). When hit and HP >= dmg+2, defenseProc splits off a clone into a free 4-neighbour cell with (HP-dmg)/2 HP; the clone is added with a 1-turn delay and copies Burning and Poison. Drops a Potion of Healing with chance 1/(6*(generation+1)) times (5-SWARM_HP)/5. Needs: Mob, Pushing effect, GameScene.add, Burning, Poison, PotionOfHealing, Dungeon.LimitedDrops.SWARM_HP, SwarmSprite.
- **Slime** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Slime.java`, 84 lines, sewers): Sewer slime: HP 20, def 5, accuracy 12, damage 2-5, EXP 4, maxLvl 9. Incoming damage of 5 or more is compressed to 4+(sqrt(8(d-4)+1)-1)/2. Drops a +0 tier-2 melee weapon with chance 1/5*(1/4)^SLIME_WEP. Needs: Mob, Generator.Category.WEP_T2, MeleeWeapon, Dungeon.LimitedDrops.SLIME_WEP, AscensionChallenge.statModifier (stub 1), SlimeSprite.
- **CausticSlime** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/CausticSlime.java`, 63 lines, sewers): 2% alt of Slime: ACIDIC, 50% chance of Ooze on attack, always drops a GooBlob in a neighbour cell. Needs: Slime, Ooze, GooBlob, CausticSlimeSprite.
- **Thief** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Thief.java`, 230 lines, sewers): Crazy thief, a 2.5% rare addition on floor 4: HP 20, def 12, accuracy 12, damage 1-10, attackDelay 0.5, DR 0-3, EXP 5, UNDEAD. Steals a random unequipped non-unique +0 item and then flees; its custom Fleeing.escaped teleports it away with the item. Drops gold when hit while fleeing. Ring or artifact loot at 3%*(1/3)^THEIF_MISC. Needs: Mob, Hero.belongings.randomUnequipped, QuickSlot placeholders, Honeypot, Gold, Level.randomRespawnCell, Dungeon.LimitedDrops.THEIF_MISC, ThiefSprite.
- **Bandit** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Bandit.java`, 61 lines, sewers): 2% alt of Thief: a successful steal also applies Blindness, Poison 6-7 and Cripple; its first loot drop is guaranteed. It redeclares an unused field, item, that shadows Thief.item. Needs: Thief, Blindness, Poison, Cripple, BanditSprite.
- **Goo** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Goo.java`, 350 lines, sewers): Floor-5 boss. HP 100, def 8 (x1.5 at or below half HP), accuracy 10 (15 at or below half, x2 when pumped), damage 1-8 (1-12 enraged, x3 when pumped), DR 0-2, EXP 10, 33% Ooze on hit. Heals 1 per turn in water and seals the level once awake. doAttack starts a pump-up with chance 4/5 to attack normally (1/2 when enraged); pumpedUp 1 then 2 gives a range-2 slam with two-way Ballistica. Moving cancels the pump. At half HP it shows the enrage spray and yell. On death it unseals, drops a WornKey and 2-4 GooBlobs and updates boss scores and badges. Needs: Mob, Ballistica, Ooze, LockedFloor, BossHealthBar, SewerBossLevel.seal/unseal, WornKey, GooBlob, Statistics.bossScores, Badges, PixelScene.shake, GooSprite, DriedRose.GhostHero (later).
- **Mimic** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Mimic.java`, 361 lines, sewers): Chest mimic, NEUTRAL and PASSIVE while disguised; it is named and described as a chest. Stats come from level = scalingDepth: HP (1+L)*6, def 2+L/2, accuracy 6+L (infinite while hidden), damage 1+L..2+2L (fixed 2+2L on its ambush hit), DR 0..1+L/2. Revealed by interact (ambush attack), damage or a debuff. Drops the items it holds plus a generatePrize item (gold, missile, armor, weapon or ring). spawningWeight is 0. The spawnAt overloads choose the subclass. Needs: Mob, Heap names, Generator, MimicTooth (stub), Hero.busy/spendAndNext, Swiftthistle/TimekeepersHourglass checks, MimicSprite.
- **GoldenMimic** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/GoldenMimic.java`, 109 lines, sewers): Locked-chest mimic (10% of locked-chest drops on depth > 1): level x1.33; prize items are uncursed and +0 items have a 50% chance of +1. Needs: Mimic, EquipableItem/Weapon/Armor curse APIs, MimicSprite.Golden.
- **Piranha** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Piranha.java`, 214 lines, sewers): Water-only fish from AquariumRoom (a standard room on floors 2-4) and PoolRoom. HP 10+5d, def 10+2d, speed 2, accuracy 20+2d, damage d..4+2d, DR 0..d, EXP 0, MysteryMeat 100%. Has its own Sleeping/Wandering/Hunting, a findStep restricted to water, and dies on land. random() has a 2% PhantomPiranha alt, which is later. Needs: Mob, Level.water, Dungeon.findStep, BArray, MysteryMeat, Statistics.piranhasKilled, PiranhaSprite.
- **Wraith** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Wraith.java`, 175 lines, sewers): Spawned by haunted heaps (a skeleton heap holding a cursed item; 1 in 20 floor items are skeleton heaps) and by tomb heaps (spawnAround). HP 1, flying, level-based accuracy 10+L, def = accuracy*5, damage 1+L/2..2+L. A 1% TormentedSpirit alt is later. Needs: Mob, Heap.open, PathFinder, RatSkull (stub), WraithSprite.
- **Sheep** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/Sheep.java`, 105 lines, sewers): Neutral blocking sheep with a lifespan, from FlockTrap (sewer trap on floors 2-4), StoneOfFlock and WoollyBomb. Needs: NPC, FlockTrap, SheepSprite.
- **MirrorImage** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/MirrorImage.java`, 232 lines, sewers): Ally made by the Scroll of Mirror Image: HP 1, copies the hero's weapon damage and accuracy (9+lvl) and averages evasion; invisibility interplay. Needed only if the items port includes that scroll. Needs: NPC, Hero.belongings, RingOfAccuracy/RingOfEvasion, Invisibility, MirrorSprite (hero armor tiers).
- **RatKing** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/RatKing.java`, 182 lines, sewers): NPC in the RatKingRoom secret room that SewerBossLevel always adds on floor 5. Sleeps, has infinite evasion and yells when woken or talked to. The KingsCrown/Ratmogrify dialog and the distortion-trap wandering are later. Needs: NPC, RatKingRoom, Notes.Landmark, KingsCrown/Ratmogrify (later), WndOptions (later), RatKingSprite.
- **Statue** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Statue.java`, 224 lines): Animated statue in StatueRoom (a special room that can roll on any sewer floor): HP 15+5d, def 4+d, wields a random enchanted melee weapon, PASSIVE until hurt. random() has a 10% ArmoredStatue alt (133 lines). Needs: Mob, Weapon/MeleeWeapon/Enchantment, Generator, StatueSprite.
- **Ghost** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/Ghost.java`, 409 lines): Sad Ghost quest NPC with a static Quest class (saved under 'sadGhost'). On floors 2-4 it spawns in the exit room with chance 1/(5-depth) and pre-rolls a reward weapon and armor. Talking to it spawns a FetidRat, GnollTrickster or GreatCrab; Quest.process runs on their death; the reward goes through WndSadGhost. Needs: NPC, WndQuest, WndSadGhost, Generator.wepTiers, LeatherArmor/MailArmor/ScaleArmor/PlateArmor, Notes, Music.
- **FetidRat** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/FetidRat.java`, 110 lines): Ghost quest boss on floor 2: HP 20, MINIBOSS, leaves StenchGas, starts WANDERING. Needs: Rat, StenchGas, Ghost.Quest, FetidRatSprite.
- **GnollTrickster** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/GnollTrickster.java`, 176 lines): Ghost quest boss on floor 3: ranged darts with a combo counter; poison, then burning at combo 6 or more; keeps its distance. Needs: Gnoll, Ballistica, Poison, Burning, Ghost.Quest, GnollTricksterSprite (MissileSprite).
- **GreatCrab** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/GreatCrab.java`, 135 lines): Ghost quest boss on floor 4: HP 25, blocks all melee and wand damage from a target it can see, moves at half speed. Needs: Crab, Ghost.Quest, GreatCrabSprite.
- **Bee** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Bee.java`, 235 lines): Golden bee released from a shattered Honeypot (honeypots in StorageRoom, MagicalFireRoom and SecretHoneypotRoom); guards its pot. Needs: Mob, Honeypot, BeeSprite.
- **CrystalMimic** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/CrystalMimic.java`, 206 lines): Crystal-chest mimic from the CrystalVaultRoom special room: steals and flees. Needs: Mimic, CrystalVaultRoom, MimicSprite.Crystal.
- **CharSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/CharSprite.java`, 892 lines, sewers): Base of all character sprites, shared with HeroSprite. Covers the idle/run/attack/operate/zap/die animations, move (a PosTweener at the move interval), jump, place/turnTo flip, emotes (sleep Z, alert !, lost ?, investigate), status text, health bar, the 14 visual States (BURNING, PARALYSED, INVISIBLE and others), burst and blood, flash, and onComplete callbacks into Char (onAttackComplete, onOperateComplete, onMotionComplete). Needs: noosa MovieClip/Animation, TextureFilm, Tweeners, Emitter/particles, EmoIcon, FloatingText, DungeonTilemap, GameScene.
- **MobSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/MobSprite.java`, 84 lines, sewers): Base of mob sprites: shows the sleep emote while the mob is SLEEPING, fades out over 3 s after the die animation, and has a fall() spin-and-shrink for chasms. Needs: CharSprite, AlphaTweener, ScaleTweener.
- **RatSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/RatSprite.java`, 50 lines, sewers): Template for the 18 simple sprite classes, all pure data. rat.png 256x64 in 16x15 frames: idle 2fps [0,0,0,1] looping, run 10fps [6-10], attack 15fps [2,3,4,5,0], die 10fps [11-14]. AlbinoSprite and FetidRatSprite use the same sheet at +16 and +32. Needs: MobSprite, Assets.Sprites.RAT.
- **GooSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/GooSprite.java`, 223 lines, sewers): goo.png 256x16 in 20x14 frames, with extra pump (20fps loop [4,3,2,1,0]) and pumpAttack ([4,3,2,1,0,7]) animations. A black GooParticle spray when enraged; while pumping, cell emitters mark every tile within the warning distance that passes the two-way Ballistica check. triggerEmitters fires on the slam, and the end of pumpAttack calls ch.onAttackComplete. Needs: MobSprite, Ballistica, CellEmitter, ElmoParticle, PixelParticle.Shrinking, Sample CHARGEUP/BURNING.
- **MimicSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/MimicSprite.java`, 154 lines, sewers): mimic.png 256x64 in 16x16 frames: advancedHiding [0], hiding 1fps [1,1,1,1,1,2], idle, run, attack [3,7,8,9], die [10-12]. Inner classes Golden (+16), Crystal (+32) and Ebony (+48, alpha 0.2 while hidden). Hides the sleep emote while disguised; perspectiveRaise and shadow tweaks. Needs: MobSprite, Mimic.stealthy.
