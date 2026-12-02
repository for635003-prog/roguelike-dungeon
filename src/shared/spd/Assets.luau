-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/Assets.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The original's asset paths. Its static nested classes are tables of the same names.

local JArray = require(script.Parent.Parent.java.JArray)

local Assets = {}

Assets.Effects = {}
Assets.Effects.EFFECTS = "effects/effects.png"
Assets.Effects.FIREBALL = "effects/fireball.png"
Assets.Effects.SPECKS = "effects/specks.png"
Assets.Effects.SPELL_ICONS = "effects/spell_icons.png"
Assets.Effects.TEXT_ICONS = "effects/text_icons.png"

Assets.Environment = {}
Assets.Environment.TERRAIN_FEATURES = "environment/terrain_features.png"
Assets.Environment.RAISED_TERRAIN = "environment/raised_terrain.png"

Assets.Environment.VISUAL_GRID = "environment/visual_grid.png"
Assets.Environment.WALL_BLOCKING = "environment/wall_blocking.png"
Assets.Environment.OCCLUSION_SHADOWS = "environment/occlusion_shadows.png"

Assets.Environment.TILES_SEWERS = "environment/tiles_sewers.png"
Assets.Environment.TILES_PRISON = "environment/tiles_prison.png"
Assets.Environment.TILES_CAVES = "environment/tiles_caves.png"
Assets.Environment.TILES_CITY = "environment/tiles_city.png"
Assets.Environment.TILES_HALLS = "environment/tiles_halls.png"

Assets.Environment.TILES_CAVES_CRYSTAL = "environment/tiles_caves_crystal.png"
Assets.Environment.TILES_CAVES_GNOLL = "environment/tiles_caves_gnoll.png"

Assets.Environment.WATER_SEWERS = "environment/water0.png"
Assets.Environment.WATER_PRISON = "environment/water1.png"
Assets.Environment.WATER_CAVES = "environment/water2.png"
Assets.Environment.WATER_CITY = "environment/water3.png"
Assets.Environment.WATER_HALLS = "environment/water4.png"

Assets.Environment.CARPET = "environment/custom_tiles/carpet.png"
Assets.Environment.RAT_KING_ROOM = "environment/custom_tiles/rat_king_room.png"
Assets.Environment.WEAK_FLOOR = "environment/custom_tiles/weak_floor.png"
Assets.Environment.SEWER_BOSS = "environment/custom_tiles/sewer_boss.png"
Assets.Environment.PRISON_QUEST = "environment/custom_tiles/prison_quest.png"
Assets.Environment.PRISON_EXIT = "environment/custom_tiles/prison_exit.png"
Assets.Environment.CAVES_QUEST = "environment/custom_tiles/caves_quest.png"
Assets.Environment.CAVES_BOSS = "environment/custom_tiles/caves_boss.png"
Assets.Environment.CITY_QUEST = "environment/custom_tiles/city_quest.png"
Assets.Environment.CITY_BOSS = "environment/custom_tiles/city_boss.png"
Assets.Environment.HALLS_SP = "environment/custom_tiles/halls_special.png"

-- TODO include other font assets here? Some are platform specific though...
Assets.Fonts = {}
Assets.Fonts.PIXELFONT = "fonts/pixel_font.png"

Assets.Interfaces = {}
Assets.Interfaces.ARCS_BG = "interfaces/arcs1.png"
Assets.Interfaces.ARCS_FG = "interfaces/arcs2.png"

Assets.Interfaces.BANNERS = "interfaces/banners.png"
Assets.Interfaces.BADGES = "interfaces/badges.png"
Assets.Interfaces.LOCKED = "interfaces/locked_badge.png"

Assets.Interfaces.CHROME = "interfaces/chrome.png"
Assets.Interfaces.ICONS = "interfaces/icons.png"
Assets.Interfaces.STATUS = "interfaces/status_pane.png"
Assets.Interfaces.MENU = "interfaces/menu_pane.png"
Assets.Interfaces.MENU_BTN = "interfaces/menu_button.png"
Assets.Interfaces.TOOLBAR = "interfaces/toolbar.png"
Assets.Interfaces.SHADOW = "interfaces/shadow.png"
Assets.Interfaces.BOSSHP = "interfaces/boss_hp.png"

Assets.Interfaces.SURFACE = "interfaces/surface.png"

Assets.Interfaces.BUFFS_SMALL = "interfaces/buffs.png"
Assets.Interfaces.BUFFS_LARGE = "interfaces/large_buffs.png"

Assets.Interfaces.TALENT_ICONS = "interfaces/talent_icons.png"
Assets.Interfaces.TALENT_BUTTON = "interfaces/talent_button.png"

Assets.Interfaces.HERO_ICONS = "interfaces/hero_icons.png"

Assets.Interfaces.RADIAL_MENU = "interfaces/radial_menu.png"

Assets.Interfaces.CHANGE_ICONS = "interfaces/change_icons.png"

-- these points to resource bundles, not raw asset files
Assets.Messages = {}
Assets.Messages.ACTORS = "messages/actors/actors"
Assets.Messages.ITEMS = "messages/items/items"
Assets.Messages.JOURNAL = "messages/journal/journal"
Assets.Messages.LEVELS = "messages/levels/levels"
Assets.Messages.MISC = "messages/misc/misc"
Assets.Messages.PLANTS = "messages/plants/plants"
Assets.Messages.SCENES = "messages/scenes/scenes"
Assets.Messages.UI = "messages/ui/ui"
Assets.Messages.WINDOWS = "messages/windows/windows"

Assets.Music = {}
Assets.Music.THEME_1 = "music/theme_1.ogg"
Assets.Music.THEME_2 = "music/theme_2.ogg"
Assets.Music.THEME_FINALE = "music/theme_finale.ogg"

Assets.Music.SEWERS_1 = "music/sewers_1.ogg"
Assets.Music.SEWERS_2 = "music/sewers_2.ogg"
Assets.Music.SEWERS_3 = "music/sewers_3.ogg"
Assets.Music.SEWERS_TENSE = "music/sewers_tense.ogg"
Assets.Music.SEWERS_BOSS = "music/sewers_boss.ogg"

Assets.Music.PRISON_1 = "music/prison_1.ogg"
Assets.Music.PRISON_2 = "music/prison_2.ogg"
Assets.Music.PRISON_3 = "music/prison_3.ogg"
Assets.Music.PRISON_TENSE = "music/prison_tense.ogg"
Assets.Music.PRISON_BOSS = "music/prison_boss.ogg"

Assets.Music.CAVES_1 = "music/caves_1.ogg"
Assets.Music.CAVES_2 = "music/caves_2.ogg"
Assets.Music.CAVES_3 = "music/caves_3.ogg"
Assets.Music.CAVES_TENSE = "music/caves_tense.ogg"
Assets.Music.CAVES_BOSS = "music/caves_boss.ogg"
Assets.Music.CAVES_BOSS_FINALE = "music/caves_boss_finale.ogg"

Assets.Music.CITY_1 = "music/city_1.ogg"
Assets.Music.CITY_2 = "music/city_2.ogg"
Assets.Music.CITY_3 = "music/city_3.ogg"
Assets.Music.CITY_TENSE = "music/city_tense.ogg"
Assets.Music.CITY_BOSS = "music/city_boss.ogg"
Assets.Music.CITY_BOSS_FINALE = "music/city_boss_finale.ogg"

Assets.Music.HALLS_1 = "music/halls_1.ogg"
Assets.Music.HALLS_2 = "music/halls_2.ogg"
Assets.Music.HALLS_3 = "music/halls_3.ogg"
Assets.Music.HALLS_TENSE = "music/halls_tense.ogg"
Assets.Music.HALLS_BOSS = "music/halls_boss.ogg"
Assets.Music.HALLS_BOSS_FINALE = "music/halls_boss_finale.ogg"

Assets.Sounds = {}
Assets.Sounds.CLICK = "sounds/click.mp3"
Assets.Sounds.BADGE = "sounds/badge.mp3"
Assets.Sounds.GOLD = "sounds/gold.mp3"

Assets.Sounds.OPEN = "sounds/door_open.mp3"
Assets.Sounds.UNLOCK = "sounds/unlock.mp3"
Assets.Sounds.ITEM = "sounds/item.mp3"
Assets.Sounds.DEWDROP = "sounds/dewdrop.mp3"
Assets.Sounds.STEP = "sounds/step.mp3"
Assets.Sounds.WATER = "sounds/water.mp3"
Assets.Sounds.GRASS = "sounds/grass.mp3"
Assets.Sounds.TRAMPLE = "sounds/trample.mp3"
Assets.Sounds.STURDY = "sounds/sturdy.mp3"

Assets.Sounds.HIT = "sounds/hit.mp3"
Assets.Sounds.MISS = "sounds/miss.mp3"
Assets.Sounds.HIT_SLASH = "sounds/hit_slash.mp3"
Assets.Sounds.HIT_STAB = "sounds/hit_stab.mp3"
Assets.Sounds.HIT_CRUSH = "sounds/hit_crush.mp3"
Assets.Sounds.HIT_MAGIC = "sounds/hit_magic.mp3"
Assets.Sounds.HIT_STRONG = "sounds/hit_strong.mp3"
Assets.Sounds.HIT_PARRY = "sounds/hit_parry.mp3"
Assets.Sounds.HIT_ARROW = "sounds/hit_arrow.mp3"
Assets.Sounds.ATK_SPIRITBOW = "sounds/atk_spiritbow.mp3"
Assets.Sounds.ATK_CROSSBOW = "sounds/atk_crossbow.mp3"
Assets.Sounds.HEALTH_WARN = "sounds/health_warn.mp3"
Assets.Sounds.HEALTH_CRITICAL = "sounds/health_critical.mp3"

Assets.Sounds.DESCEND = "sounds/descend.mp3"
Assets.Sounds.EAT = "sounds/eat.mp3"
Assets.Sounds.READ = "sounds/read.mp3"
Assets.Sounds.LULLABY = "sounds/lullaby.mp3"
Assets.Sounds.DRINK = "sounds/drink.mp3"
Assets.Sounds.SHATTER = "sounds/shatter.mp3"
Assets.Sounds.ZAP = "sounds/zap.mp3"
Assets.Sounds.LIGHTNING = "sounds/lightning.mp3"
Assets.Sounds.LEVELUP = "sounds/levelup.mp3"
Assets.Sounds.DEATH = "sounds/death.mp3"
Assets.Sounds.CHALLENGE = "sounds/challenge.mp3"
Assets.Sounds.CURSED = "sounds/cursed.mp3"
Assets.Sounds.TRAP = "sounds/trap.mp3"
Assets.Sounds.EVOKE = "sounds/evoke.mp3"
Assets.Sounds.TOMB = "sounds/tomb.mp3"
Assets.Sounds.ALERT = "sounds/alert.mp3"
Assets.Sounds.MELD = "sounds/meld.mp3"
Assets.Sounds.BOSS = "sounds/boss.mp3"
Assets.Sounds.BLAST = "sounds/blast.mp3"
Assets.Sounds.PLANT = "sounds/plant.mp3"
Assets.Sounds.RAY = "sounds/ray.mp3"
Assets.Sounds.BEACON = "sounds/beacon.mp3"
Assets.Sounds.TELEPORT = "sounds/teleport.mp3"
Assets.Sounds.CHARMS = "sounds/charms.mp3"
Assets.Sounds.MASTERY = "sounds/mastery.mp3"
Assets.Sounds.PUFF = "sounds/puff.mp3"
Assets.Sounds.ROCKS = "sounds/rocks.mp3"
Assets.Sounds.BURNING = "sounds/burning.mp3"
Assets.Sounds.FALLING = "sounds/falling.mp3"
Assets.Sounds.GHOST = "sounds/ghost.mp3"
Assets.Sounds.SECRET = "sounds/secret.mp3"
Assets.Sounds.BONES = "sounds/bones.mp3"
Assets.Sounds.BEE = "sounds/bee.mp3"
Assets.Sounds.DEGRADE = "sounds/degrade.mp3"
Assets.Sounds.MIMIC = "sounds/mimic.mp3"
Assets.Sounds.DEBUFF = "sounds/debuff.mp3"
Assets.Sounds.CHARGEUP = "sounds/chargeup.mp3"
Assets.Sounds.GAS = "sounds/gas.mp3"
Assets.Sounds.CHAINS = "sounds/chains.mp3"
Assets.Sounds.SCAN = "sounds/scan.mp3"
Assets.Sounds.SHEEP = "sounds/sheep.mp3"
Assets.Sounds.MINE = "sounds/mine.mp3"

Assets.Sounds.all = JArray.of(
	Assets.Sounds.CLICK,
	Assets.Sounds.BADGE,
	Assets.Sounds.GOLD,

	Assets.Sounds.OPEN,
	Assets.Sounds.UNLOCK,
	Assets.Sounds.ITEM,
	Assets.Sounds.DEWDROP,
	Assets.Sounds.STEP,
	Assets.Sounds.WATER,
	Assets.Sounds.GRASS,
	Assets.Sounds.TRAMPLE,
	Assets.Sounds.STURDY,

	Assets.Sounds.HIT,
	Assets.Sounds.MISS,
	Assets.Sounds.HIT_SLASH,
	Assets.Sounds.HIT_STAB,
	Assets.Sounds.HIT_CRUSH,
	Assets.Sounds.HIT_MAGIC,
	Assets.Sounds.HIT_STRONG,
	Assets.Sounds.HIT_PARRY,
	Assets.Sounds.HIT_ARROW,
	Assets.Sounds.ATK_SPIRITBOW,
	Assets.Sounds.ATK_CROSSBOW,
	Assets.Sounds.HEALTH_WARN,
	Assets.Sounds.HEALTH_CRITICAL,

	Assets.Sounds.DESCEND,
	Assets.Sounds.EAT,
	Assets.Sounds.READ,
	Assets.Sounds.LULLABY,
	Assets.Sounds.DRINK,
	Assets.Sounds.SHATTER,
	Assets.Sounds.ZAP,
	Assets.Sounds.LIGHTNING,
	Assets.Sounds.LEVELUP,
	Assets.Sounds.DEATH,
	Assets.Sounds.CHALLENGE,
	Assets.Sounds.CURSED,
	Assets.Sounds.TRAP,
	Assets.Sounds.EVOKE,
	Assets.Sounds.TOMB,
	Assets.Sounds.ALERT,
	Assets.Sounds.MELD,
	Assets.Sounds.BOSS,
	Assets.Sounds.BLAST,
	Assets.Sounds.PLANT,
	Assets.Sounds.RAY,
	Assets.Sounds.BEACON,
	Assets.Sounds.TELEPORT,
	Assets.Sounds.CHARMS,
	Assets.Sounds.MASTERY,
	Assets.Sounds.PUFF,
	Assets.Sounds.ROCKS,
	Assets.Sounds.BURNING,
	Assets.Sounds.FALLING,
	Assets.Sounds.GHOST,
	Assets.Sounds.SECRET,
	Assets.Sounds.BONES,
	Assets.Sounds.BEE,
	Assets.Sounds.DEGRADE,
	Assets.Sounds.MIMIC,
	Assets.Sounds.DEBUFF,
	Assets.Sounds.CHARGEUP,
	Assets.Sounds.GAS,
	Assets.Sounds.CHAINS,
	Assets.Sounds.SCAN,
	Assets.Sounds.SHEEP,
	Assets.Sounds.MINE
)

Assets.Splashes = {}
Assets.Splashes.WARRIOR = "splashes/warrior.jpg"
Assets.Splashes.MAGE = "splashes/mage.jpg"
Assets.Splashes.ROGUE = "splashes/rogue.jpg"
Assets.Splashes.HUNTRESS = "splashes/huntress.jpg"
Assets.Splashes.DUELIST = "splashes/duelist.jpg"
Assets.Splashes.CLERIC = "splashes/cleric.jpg"

Assets.Splashes.SEWERS = "splashes/sewers.jpg"
Assets.Splashes.PRISON = "splashes/prison.jpg"
Assets.Splashes.CAVES = "splashes/caves.jpg"
Assets.Splashes.CITY = "splashes/city.jpg"
Assets.Splashes.HALLS = "splashes/halls.jpg"

Assets.Splashes.Title = {}
Assets.Splashes.Title.ARCHS = "splashes/title/archs.png"
Assets.Splashes.Title.BACK_CLUSTERS = "splashes/title/back_clusters.png"
Assets.Splashes.Title.MID_MIXED = "splashes/title/mid_mixed.png"
Assets.Splashes.Title.FRONT_SMALL = "splashes/title/front_small.png"

Assets.Sprites = {}
Assets.Sprites.ITEMS = "sprites/items.png"
Assets.Sprites.ITEM_ICONS = "sprites/item_icons.png"

Assets.Sprites.WARRIOR = "sprites/warrior.png"
Assets.Sprites.MAGE = "sprites/mage.png"
Assets.Sprites.ROGUE = "sprites/rogue.png"
Assets.Sprites.HUNTRESS = "sprites/huntress.png"
Assets.Sprites.DUELIST = "sprites/duelist.png"
Assets.Sprites.CLERIC = "sprites/cleric.png"
Assets.Sprites.AVATARS = "sprites/avatars.png"
Assets.Sprites.PET = "sprites/pet.png"
Assets.Sprites.AMULET = "sprites/amulet.png"

Assets.Sprites.RAT = "sprites/rat.png"
Assets.Sprites.BRUTE = "sprites/brute.png"
Assets.Sprites.SPINNER = "sprites/spinner.png"
Assets.Sprites.DM300 = "sprites/dm300.png"
Assets.Sprites.WRAITH = "sprites/wraith.png"
Assets.Sprites.UNDEAD = "sprites/undead.png"
Assets.Sprites.KING = "sprites/king.png"
Assets.Sprites.PIRANHA = "sprites/piranha.png"
Assets.Sprites.EYE = "sprites/eye.png"
Assets.Sprites.GNOLL = "sprites/gnoll.png"
Assets.Sprites.CRAB = "sprites/crab.png"
Assets.Sprites.GOO = "sprites/goo.png"
Assets.Sprites.SWARM = "sprites/swarm.png"
Assets.Sprites.SKELETON = "sprites/skeleton.png"
Assets.Sprites.SHAMAN = "sprites/shaman.png"
Assets.Sprites.THIEF = "sprites/thief.png"
Assets.Sprites.TENGU = "sprites/tengu.png"
Assets.Sprites.SHEEP = "sprites/sheep.png"
Assets.Sprites.KEEPER = "sprites/shopkeeper.png"
Assets.Sprites.BAT = "sprites/bat.png"
Assets.Sprites.ELEMENTAL = "sprites/elemental.png"
Assets.Sprites.MONK = "sprites/monk.png"
Assets.Sprites.WARLOCK = "sprites/warlock.png"
Assets.Sprites.GOLEM = "sprites/golem.png"
Assets.Sprites.STATUE = "sprites/statue.png"
Assets.Sprites.SUCCUBUS = "sprites/succubus.png"
Assets.Sprites.SCORPIO = "sprites/scorpio.png"
Assets.Sprites.FISTS = "sprites/yog_fists.png"
Assets.Sprites.YOG = "sprites/yog.png"
Assets.Sprites.LARVA = "sprites/larva.png"
Assets.Sprites.GHOST = "sprites/ghost.png"
Assets.Sprites.MAKER = "sprites/wandmaker.png"
Assets.Sprites.TROLL = "sprites/blacksmith.png"
Assets.Sprites.IMP = "sprites/imp.png"
Assets.Sprites.RATKING = "sprites/ratking.png"
Assets.Sprites.BEE = "sprites/bee.png"
Assets.Sprites.MIMIC = "sprites/mimic.png"
Assets.Sprites.ROT_LASH = "sprites/rot_lasher.png"
Assets.Sprites.ROT_HEART = "sprites/rot_heart.png"
Assets.Sprites.GUARD = "sprites/guard.png"
Assets.Sprites.WARDS = "sprites/wards.png"
Assets.Sprites.GUARDIAN = "sprites/guardian.png"
Assets.Sprites.SLIME = "sprites/slime.png"
Assets.Sprites.SNAKE = "sprites/snake.png"
Assets.Sprites.NECRO = "sprites/necromancer.png"
Assets.Sprites.GHOUL = "sprites/ghoul.png"
Assets.Sprites.RIPPER = "sprites/ripper.png"
Assets.Sprites.SPAWNER = "sprites/spawner.png"
Assets.Sprites.DM100 = "sprites/dm100.png"
Assets.Sprites.PYLON = "sprites/pylon.png"
Assets.Sprites.DM200 = "sprites/dm200.png"
Assets.Sprites.LOTUS = "sprites/lotus.png"
Assets.Sprites.NINJA_LOG = "sprites/ninja_log.png"
Assets.Sprites.SPIRIT_HAWK = "sprites/spirit_hawk.png"
Assets.Sprites.SENTRY = "sprites/sentry.png"
Assets.Sprites.CRYSTAL_WISP = "sprites/crystal_wisp.png"
Assets.Sprites.CRYSTAL_GUARDIAN = "sprites/crystal_guardian.png"
Assets.Sprites.CRYSTAL_SPIRE = "sprites/crystal_spire.png"
Assets.Sprites.GNOLL_GUARD = "sprites/gnoll_guard.png"
Assets.Sprites.GNOLL_SAPPER = "sprites/gnoll_sapper.png"
Assets.Sprites.GNOLL_GEOMANCER = "sprites/gnoll_geomancer.png"
Assets.Sprites.FUNGAL_SPINNER = "sprites/fungal_spinner.png"
Assets.Sprites.FUNGAL_SENTRY = "sprites/fungal_sentry.png"
Assets.Sprites.FUNGAL_CORE = "sprites/fungal_core.png"
Assets.Sprites.VAULT_TOKENS_DOOR = "sprites/vault_tokens_door.png"
Assets.Sprites.VAULT_MIRROR = "sprites/vault_mirror.png"
Assets.Sprites.VAULT_BOSS_ELEMENTAL = "sprites/vault_boss_elemental.png"

return Assets
