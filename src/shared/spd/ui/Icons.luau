-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/Icons.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The enum's frames in interfaces/icons.png. The instance `get()` and the static `get(Icons)`,
-- `get(HeroClass)` and `get(Level.Feeling)` are one `Icons.get(x)`, told apart by what x is (a
-- constant called as `Icons.EXIT:get()` passes itself). The frames are a table by name, written
-- out from the original's switch, in its order.

local J = require(script.Parent.Parent.Parent.J)

local Icons = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.ui.Icons", {
	"ENTER",
	"GOLD",
	"RANKINGS",
	"BADGES",
	"NEWS",
	"CHANGES",
	"PREFS",
	"SHPX",
	"JOURNAL",
	"EXIT",
	"DISPLAY",
	"DISPLAY_LAND",
	"DISPLAY_PORT",
	"DATA",
	"AUDIO",
	"LANGS",
	"CONTROLLER",
	"KEYBOARD",
	"STATS",
	"CHALLENGE_GREY",
	"SCROLL_GREY",
	"SEED",
	"LEFTARROW",
	"RIGHTARROW",
	"CALENDAR",
	"CHEVRON",
	"SHUFFLE",
	"TARGET",
	"INFO",
	"WARNING",
	"UNCHECKED",
	"CHECKED",
	"CLOSE",
	"PLUS",
	"REPEAT",
	"ARROW",
	"CHALLENGE_COLOR",
	"SCROLL_COLOR",
	"COPY",
	"PASTE",
	"BACKPACK_LRG",
	"TALENT",
	"MAGNIFY",
	"SNAKE",
	"BUFFS",
	"CATALOG",
	"ALCHEMY",
	"GRASS",
	"STAIRS",
	"STAIRS_CHASM",
	"STAIRS_WATER",
	"STAIRS_GRASS",
	"STAIRS_DARK",
	"STAIRS_LARGE",
	"STAIRS_TRAPS",
	"STAIRS_SECRETS",
	"WELL_HEALTH",
	"WELL_AWARENESS",
	"SACRIFICE_ALTAR",
	"DISTANT_WELL",
	"SKULL",
	"BUSY",
	"COMPASS",
	"SLEEP",
	"ALERT",
	"LOST",
	"INVESTIGATE",
	"DEPTH",
	"DEPTH_CHASM",
	"DEPTH_WATER",
	"DEPTH_GRASS",
	"DEPTH_DARK",
	"DEPTH_LARGE",
	"DEPTH_TRAPS",
	"DEPTH_SECRETS",
	"CHAL_COUNT",
	"COIN_SML",
	"ENERGY_SML",
	"BACKPACK",
	"SEED_POUCH",
	"SCROLL_HOLDER",
	"WAND_HOLSTER",
	"POTION_BANDOLIER",
	"LIBGDX",
	"ALEKS",
	"WATA",
	"PUMPKINVOLT",
	"CELESTI",
	"LUMINE",
	"CUBE_CODE",
	"PURIGRO",
	"ARCNOR",
	"ALASTAIR",
})

local function runTypeOfsX(): number
	return if J.Dungeon.daily then 64 else 0
end

local function runTypeOfsY(): number
	local Dungeon = J.Dungeon
	if (Dungeon.daily and Dungeon.dailyReplay) or (not Dungeon.daily and Dungeon.customSeedText ~= "") then
		return 8
	else
		return 0
	end
end

-- name -> { x, y, w, h[, depth offsets][, scaled] }
local FRAMES: { [string]: { any } } = {
	ENTER = { 0, 0, 16, 16, false, false },
	GOLD = { 17, 0, 17, 16, false, false },
	RANKINGS = { 34, 0, 17, 16, false, false },
	BADGES = { 51, 0, 16, 16, false, false },
	NEWS = { 68, 0, 16, 15, false, false },
	CHANGES = { 85, 0, 15, 15, false, false },
	PREFS = { 102, 0, 14, 14, false, false },
	SHPX = { 119, 0, 16, 16, false, false },
	JOURNAL = { 136, 0, 17, 15, false, false },
	EXIT = { 0, 16, 15, 11, false, false },
	DISPLAY_PORT = { 16, 16, 12, 16, false, false },
	DISPLAY_LAND = { 32, 16, 16, 12, false, false },
	DATA = { 48, 16, 14, 15, false, false },
	AUDIO = { 64, 16, 14, 14, false, false },
	LANGS = { 80, 16, 14, 11, false, false },
	CONTROLLER = { 96, 16, 16, 12, false, false },
	KEYBOARD = { 112, 16, 15, 12, false, false },
	STATS = { 128, 16, 16, 13, false, false },
	CHALLENGE_GREY = { 144, 16, 15, 12, false, false },
	SCROLL_GREY = { 160, 16, 15, 14, false, false },
	SEED = { 176, 16, 15, 10, false, false },
	LEFTARROW = { 192, 16, 14, 9, false, false },
	RIGHTARROW = { 208, 16, 14, 9, false, false },
	CALENDAR = { 224, 16, 15, 12, false, false },
	CHEVRON = { 240, 16, 13, 10, false, false },
	SHUFFLE = { 240, 32, 15, 12, false, false },
	TARGET = { 0, 32, 16, 16, false, false },
	INFO = { 16, 32, 14, 14, false, false },
	WARNING = { 32, 32, 14, 14, false, false },
	UNCHECKED = { 48, 32, 12, 12, false, false },
	CHECKED = { 64, 32, 12, 12, false, false },
	CLOSE = { 80, 32, 11, 11, false, false },
	PLUS = { 96, 32, 11, 11, false, false },
	REPEAT = { 112, 32, 11, 11, false, false },
	ARROW = { 128, 32, 11, 11, false, false },
	CHALLENGE_COLOR = { 144, 32, 15, 12, false, false },
	SCROLL_COLOR = { 160, 32, 15, 14, false, false },
	COPY = { 176, 32, 13, 13, false, false },
	PASTE = { 192, 32, 13, 13, false, false },
	BACKPACK_LRG = { 0, 48, 16, 16, false, false },
	TALENT = { 16, 48, 13, 13, false, false },
	MAGNIFY = { 32, 48, 14, 14, false, false },
	SNAKE = { 48, 48, 9, 13, false, false },
	BUFFS = { 64, 48, 16, 15, false, false },
	CATALOG = { 80, 48, 13, 16, false, false },
	ALCHEMY = { 96, 48, 16, 16, false, false },
	GRASS = { 112, 48, 16, 16, false, false },
	STAIRS = { 0, 64, 15, 16, false, false },
	STAIRS_CHASM = { 16, 64, 15, 16, false, false },
	STAIRS_WATER = { 32, 64, 15, 16, false, false },
	STAIRS_GRASS = { 48, 64, 15, 16, false, false },
	STAIRS_DARK = { 64, 64, 15, 16, false, false },
	STAIRS_LARGE = { 80, 64, 15, 16, false, false },
	STAIRS_TRAPS = { 96, 64, 15, 16, false, false },
	STAIRS_SECRETS = { 112, 64, 15, 16, false, false },
	WELL_HEALTH = { 128, 64, 16, 16, false, false },
	WELL_AWARENESS = { 144, 64, 16, 16, false, false },
	SACRIFICE_ALTAR = { 160, 64, 16, 16, false, false },
	DISTANT_WELL = { 176, 64, 16, 16, false, false },
	SKULL = { 0, 80, 8, 8, false, false },
	BUSY = { 8, 80, 8, 8, false, false },
	COMPASS = { 0, 88, 7, 5, false, false },
	SLEEP = { 7, 88, 9, 8, false, false },
	ALERT = { 16, 80, 8, 8, false, false },
	LOST = { 24, 80, 8, 8, false, false },
	INVESTIGATE = { 16, 88, 8, 8, false, false },
	DEPTH = { 32, 80, 6, 7, true, false },
	DEPTH_CHASM = { 40, 80, 7, 7, true, false },
	DEPTH_WATER = { 48, 80, 7, 7, true, false },
	DEPTH_GRASS = { 56, 80, 7, 7, true, false },
	DEPTH_DARK = { 64, 80, 7, 7, true, false },
	DEPTH_LARGE = { 72, 80, 7, 7, true, false },
	DEPTH_TRAPS = { 80, 80, 7, 7, true, false },
	DEPTH_SECRETS = { 88, 80, 7, 7, true, false },
	CHAL_COUNT = { 160, 80, 7, 7, false, false },
	COIN_SML = { 168, 80, 7, 7, false, false },
	ENERGY_SML = { 168, 88, 8, 7, false, false },
	BACKPACK = { 176, 80, 10, 10, false, false },
	SCROLL_HOLDER = { 186, 80, 10, 10, false, false },
	SEED_POUCH = { 196, 80, 10, 10, false, false },
	WAND_HOLSTER = { 206, 80, 10, 10, false, false },
	POTION_BANDOLIER = { 216, 80, 10, 10, false, false },
	LIBGDX = { 0, 96, 16, 13, false, false },
	ALEKS = { 16, 96, 16, 13, false, false },
	WATA = { 0, 112, 17, 12, false, false },
	PUMPKINVOLT = { 17, 112, 14, 15, false, false },
	CELESTI = { 32, 96, 32, 32, false, true },
	LUMINE = { 64, 96, 32, 32, false, true },
	ARCNOR = { 96, 96, 32, 32, false, true },
	PURIGRO = { 128, 96, 32, 32, false, true },
	CUBE_CODE = { 160, 96, 27, 30, false, true },
	ALASTAIR = { 192, 96, 32, 32, false, true },
}

-- get() of a constant, get(Icons), get(HeroClass), get(Level.Feeling)
function Icons.get(x: any): any
	local Class = J.Class
	if Class.isA(x, J.HeroClass) then
		return Icons.getHeroClass(x)
	elseif Class.isA(x, J.Level.Feeling) then
		return Icons.getFeeling(x)
	end
	local type = x
	local name = type:name()
	if name == "DISPLAY" then
		if not J.PixelScene.landscape() then
			return Icons.get(Icons.DISPLAY_PORT)
		else
			return Icons.get(Icons.DISPLAY_LAND)
		end
	end
	local icon = Class.make(J.Image, J.Assets.Interfaces.ICONS)
	local f = FRAMES[name]
	if f ~= nil then
		local fx, fy = f[1], f[2]
		if f[5] then
			fx += runTypeOfsX()
			fy += runTypeOfsY()
		end
		icon:frame(icon._texture:uvRectBySize(fx, fy, f[3], f[4]))
		-- large icons are scaled down to match game's size
		if f[6] then
			icon.scale:set(J.PixelScene.align(J.Jm.f32(0.49)))
		end
	end
	return icon
end

function Icons.getHeroClass(cl: any): any
	local Class, ItemSprite = J.Class, J.ItemSprite
	local ItemSpriteSheet = J.ItemSpriteSheet
	local name = cl:name()
	if name == "WARRIOR" then
		return Class.make(ItemSprite, ItemSpriteSheet.SEAL)
	elseif name == "MAGE" then
		-- mage's staff normally has 2 pixels extra at the top for particle effects, we chop that off here
		local result = Class.make(ItemSprite, ItemSpriteSheet.MAGES_STAFF)
		local frame = result:frame()
		frame.top += frame:height() / 8
		result:frame(frame)
		return result
	elseif name == "ROGUE" then
		return Class.make(ItemSprite, ItemSpriteSheet.ARTIFACT_CLOAK)
	elseif name == "HUNTRESS" then
		return Class.make(ItemSprite, ItemSpriteSheet.SPIRIT_BOW)
	elseif name == "DUELIST" then
		return Class.make(ItemSprite, ItemSpriteSheet.RAPIER)
	elseif name == "CLERIC" then
		return Class.make(ItemSprite, ItemSpriteSheet.ARTIFACT_TOME)
	end
	return nil
end

local FEELING_DEPTH = {
	CHASM = "DEPTH_CHASM",
	WATER = "DEPTH_WATER",
	GRASS = "DEPTH_GRASS",
	DARK = "DEPTH_DARK",
	LARGE = "DEPTH_LARGE",
	TRAPS = "DEPTH_TRAPS",
	SECRETS = "DEPTH_SECRETS",
}

function Icons.getFeeling(feeling: any): any
	return Icons.get(Icons[FEELING_DEPTH[feeling:name()] or "DEPTH"])
end

local FEELING_STAIRS = {
	CHASM = "STAIRS_CHASM",
	WATER = "STAIRS_WATER",
	GRASS = "STAIRS_GRASS",
	DARK = "STAIRS_DARK",
	LARGE = "STAIRS_LARGE",
	TRAPS = "STAIRS_TRAPS",
	SECRETS = "STAIRS_SECRETS",
}

function Icons.getLarge(feeling: any): any
	return Icons.get(Icons[FEELING_STAIRS[feeling:name()] or "STAIRS"])
end

return Icons
