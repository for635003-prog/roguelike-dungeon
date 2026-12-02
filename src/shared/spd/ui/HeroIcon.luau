-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/HeroIcon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- icons for hero subclasses and abilities atm, maybe add classes?
-- The four constructors (HeroSubClass, ArmorAbility, ActionIndicator.Action, ClericSpell) are one
-- init: an action gives its `actionIcon()`, the others their `icon()`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Image = J.Image
local HeroIcon = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.HeroIcon", Image)

local film: any = nil
local SIZE = 16

-- transparent icon
HeroIcon.NONE = 127

-- subclasses
HeroIcon.BERSERKER = 0
HeroIcon.GLADIATOR = 1
HeroIcon.BATTLEMAGE = 2
HeroIcon.WARLOCK = 3
HeroIcon.ASSASSIN = 4
HeroIcon.FREERUNNER = 5
HeroIcon.SNIPER = 6
HeroIcon.WARDEN = 7
HeroIcon.CHAMPION = 8
HeroIcon.MONK = 9
HeroIcon.PRIEST = 10
HeroIcon.PALADIN = 11

-- abilities
HeroIcon.HEROIC_LEAP = 16
HeroIcon.SHOCKWAVE = 17
HeroIcon.ENDURE = 18
HeroIcon.ELEMENTAL_BLAST = 19
HeroIcon.WILD_MAGIC = 20
HeroIcon.WARP_BEACON = 21
HeroIcon.SMOKE_BOMB = 22
HeroIcon.DEATH_MARK = 23
HeroIcon.SHADOW_CLONE = 24
HeroIcon.SPECTRAL_BLADES = 25
HeroIcon.NATURES_POWER = 26
HeroIcon.SPIRIT_HAWK = 27
HeroIcon.CHALLENGE = 28
HeroIcon.ELEMENTAL_STRIKE = 29
HeroIcon.FEINT = 30
HeroIcon.ASCENDED_FORM = 31
HeroIcon.TRINITY = 32
HeroIcon.POWER_OF_MANY = 33
HeroIcon.RATMOGRIFY = 34

-- cleric spells
HeroIcon.GUIDING_LIGHT = 40
HeroIcon.HOLY_WEAPON = 41
HeroIcon.HOLY_WARD = 42
HeroIcon.HOLY_INTUITION = 43
HeroIcon.SHIELD_OF_LIGHT = 44
HeroIcon.RECALL_GLYPH = 45
HeroIcon.SUNRAY = 46
HeroIcon.DIVINE_SENSE = 47
HeroIcon.BLESS = 48
HeroIcon.CLEANSE = 49
HeroIcon.RADIANCE = 50
HeroIcon.HOLY_LANCE = 51
HeroIcon.HALLOWED_GROUND = 52
HeroIcon.MNEMONIC_PRAYER = 53
HeroIcon.SMITE = 54
HeroIcon.LAY_ON_HANDS = 55
HeroIcon.AURA_OF_PROTECTION = 56
HeroIcon.WALL_OF_LIGHT = 57
HeroIcon.DIVINE_INTERVENTION = 58
HeroIcon.JUDGEMENT = 59
HeroIcon.FLASH = 60
HeroIcon.BODY_FORM = 61
HeroIcon.MIND_FORM = 62
HeroIcon.SPIRIT_FORM = 63
HeroIcon.BEAMING_RAY = 64
HeroIcon.LIFE_LINK = 65
HeroIcon.STASIS = 66

-- all cleric spells have a separate icon with no background for the action indicator
HeroIcon.SPELL_ACTION_OFFSET = 32

-- action indicator visuals
HeroIcon.BERSERK = 104
HeroIcon.COMBO = 105
HeroIcon.PREPARATION = 106
HeroIcon.MOMENTUM = 107
HeroIcon.SNIPERS_MARK = 108
HeroIcon.WEAPON_SWAP = 109
HeroIcon.MONK_ABILITIES = 110

function HeroIcon:init(source: any)
	Image.init(self, J.Assets.Interfaces.HERO_ICONS)
	if film == nil then
		film = Class.make(J.TextureFilm, self._texture, SIZE, SIZE)
	end
	local icon
	if Class.isA(source, J.ActionIndicator.Action) then
		icon = source:actionIcon()
	else
		icon = source:icon()
	end
	self:frame(film:get(icon))
end

return HeroIcon
