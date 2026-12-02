-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/HeroClass.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `subClasses` shares its name with the method subClasses(), so it is `_subClasses`
-- (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local HeroClass = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass", {
	{ "WARRIOR", "BERSERKER", "GLADIATOR" },
	{ "MAGE", "BATTLEMAGE", "WARLOCK" },
	{ "ROGUE", "ASSASSIN", "FREERUNNER" },
	{ "HUNTRESS", "SNIPER", "WARDEN" },
	{ "DUELIST", "CHAMPION", "MONK" },
	{ "CLERIC", "PRIEST", "PALADIN" },
}, function(self: any, ...: string)
	-- HeroClass( HeroSubClass...subClasses ): the names, made into constants on first use, as
	-- HeroSubClass is its own module
	self._subClassNames = { ... }
	self._subClasses = nil
end)

function HeroClass:initHero(hero: any)
	local Dungeon = J.Dungeon
	local Challenges = J.Challenges

	hero.heroClass = self
	J.Talent.initClassTalents(hero)

	local i = Class.make(J.ClothArmor):identify()
	if not Challenges.isItemBlocked(i) then
		hero.belongings._armor = i
	end

	i = Class.make(J.Food)
	if not Challenges.isItemBlocked(i) then
		i:collect()
	end

	Class.make(J.VelvetPouch):collect()
	Dungeon.LimitedDrops.VELVET_POUCH:drop()

	local waterskin = Class.make(J.Waterskin)
	waterskin:collect()

	Class.make(J.ScrollOfIdentify):identify()

	if self == HeroClass.WARRIOR then
		HeroClass.initWarrior(hero)
	elseif self == HeroClass.MAGE then
		HeroClass.initMage(hero)
	elseif self == HeroClass.ROGUE then
		HeroClass.initRogue(hero)
	elseif self == HeroClass.HUNTRESS then
		HeroClass.initHuntress(hero)
	elseif self == HeroClass.DUELIST then
		HeroClass.initDuelist(hero)
	elseif self == HeroClass.CLERIC then
		HeroClass.initCleric(hero)
	end

	if J.SPDSettings.quickslotWaterskin() then
		local QuickSlot = J.QuickSlot
		for s = 0, QuickSlot.SIZE - 1 do
			if Dungeon.quickslot:getItem(s) == nil then
				Dungeon.quickslot:setSlot(s, waterskin)
				break
			end
		end
	end
end

function HeroClass:masteryBadge(): any
	local Badge = J.Badges.Badge
	if self == HeroClass.WARRIOR then
		return Badge.MASTERY_WARRIOR
	elseif self == HeroClass.MAGE then
		return Badge.MASTERY_MAGE
	elseif self == HeroClass.ROGUE then
		return Badge.MASTERY_ROGUE
	elseif self == HeroClass.HUNTRESS then
		return Badge.MASTERY_HUNTRESS
	elseif self == HeroClass.DUELIST then
		return Badge.MASTERY_DUELIST
	elseif self == HeroClass.CLERIC then
		return Badge.MASTERY_CLERIC
	end
	return nil
end

function HeroClass.initWarrior(hero: any)
	local Dungeon = J.Dungeon
	hero.belongings._weapon = Class.make(J.WornShortsword)
	hero.belongings._weapon:identify()
	local stones = Class.make(J.ThrowingStone)
	stones:identify():collect()

	Dungeon.quickslot:setSlot(0, stones)

	if hero.belongings._armor ~= nil then
		hero.belongings._armor:affixSeal(Class.make(J.BrokenSeal))
		J.Catalog.setSeen(J.BrokenSeal) --as it's not added to the inventory
	end

	Class.make(J.PotionOfHealing):identify()
	Class.make(J.ScrollOfRage):identify()
end

function HeroClass.initMage(hero: any)
	local Dungeon = J.Dungeon
	local staff

	staff = Class.make(J.MagesStaff, Class.make(J.WandOfMagicMissile))

	hero.belongings._weapon = staff
	staff:identify()
	hero.belongings._weapon:activate(hero)

	Dungeon.quickslot:setSlot(0, staff)

	Class.make(J.ScrollOfUpgrade):identify()
	Class.make(J.PotionOfLiquidFlame):identify()
end

function HeroClass.initRogue(hero: any)
	local Dungeon = J.Dungeon
	hero.belongings._weapon = Class.make(J.Dagger)
	hero.belongings._weapon:identify()

	local cloak = Class.make(J.CloakOfShadows)
	hero.belongings._artifact = cloak
	cloak:identify()
	hero.belongings._artifact:activate(hero)

	local knives = Class.make(J.ThrowingKnife)
	knives:identify():collect()

	Dungeon.quickslot:setSlot(0, cloak)
	Dungeon.quickslot:setSlot(1, knives)

	Class.make(J.ScrollOfMagicMapping):identify()
	Class.make(J.PotionOfInvisibility):identify()
end

function HeroClass.initHuntress(hero: any)
	local Dungeon = J.Dungeon
	hero.belongings._weapon = Class.make(J.Gloves)
	hero.belongings._weapon:identify()
	local bow = Class.make(J.SpiritBow)
	bow:identify():collect()

	Dungeon.quickslot:setSlot(0, bow)

	Class.make(J.PotionOfMindVision):identify()
	Class.make(J.ScrollOfLullaby):identify()
end

function HeroClass.initDuelist(hero: any)
	local Dungeon = J.Dungeon
	hero.belongings._weapon = Class.make(J.Rapier)
	hero.belongings._weapon:identify()
	hero.belongings._weapon:activate(hero)

	local spikes = Class.make(J.ThrowingSpike)
	spikes:quantity(2):identify():collect() --set quantity is 3, but Duelist starts with 2

	Dungeon.quickslot:setSlot(0, hero.belongings._weapon)
	Dungeon.quickslot:setSlot(1, spikes)

	Class.make(J.PotionOfStrength):identify()
	Class.make(J.ScrollOfMirrorImage):identify()
end

function HeroClass.initCleric(hero: any)
	local Dungeon = J.Dungeon
	hero.belongings._weapon = Class.make(J.Cudgel)
	hero.belongings._weapon:identify()
	hero.belongings._weapon:activate(hero)

	local tome = Class.make(J.HolyTome)
	hero.belongings._artifact = tome
	tome:identify()
	hero.belongings._artifact:activate(hero)

	Dungeon.quickslot:setSlot(0, tome)

	Class.make(J.PotionOfPurity):identify()
	Class.make(J.ScrollOfRemoveCurse):identify()
end

function HeroClass:title(): string
	return J.Messages.get(HeroClass, self:name())
end

function HeroClass:desc(): string
	return J.Messages.get(HeroClass, self:name() .. "_desc")
end

function HeroClass:shortDesc(): string
	return J.Messages.get(HeroClass, self:name() .. "_desc_short")
end

function HeroClass:subClasses(): any
	if self._subClasses == nil then
		local HeroSubClass = J.HeroSubClass
		local names = self._subClassNames
		local arr = J.JArray.new(#names)
		for k, n in names do
			arr[k - 1] = HeroSubClass.valueOf(n)
		end
		self._subClasses = arr
	end
	return self._subClasses
end

-- new ArmorAbility[]{new A(), new B(), new C()}
local function abilities(a: any, b: any, c: any): any
	return J.JArray.of(Class.make(a), Class.make(b), Class.make(c))
end

function HeroClass:armorAbilities(): any
	if self == HeroClass.MAGE then
		return abilities(J.ElementalBlast, J.WildMagic, J.WarpBeacon)
	elseif self == HeroClass.ROGUE then
		return abilities(J.get("spd/actors/hero/abilities/rogue/SmokeBomb"), J.DeathMark, J.ShadowClone)
	elseif self == HeroClass.HUNTRESS then
		return abilities(J.SpectralBlades, J.NaturesPower, J.SpiritHawk)
	elseif self == HeroClass.DUELIST then
		return abilities(J.Challenge, J.ElementalStrike, J.Feint)
	elseif self == HeroClass.CLERIC then
		return abilities(J.AscendedForm, J.Trinity, J.PowerOfMany)
	end
	-- case WARRIOR: default:
	return abilities(J.HeroicLeap, J.Shockwave, J.Endure)
end

function HeroClass:spritesheet(): string
	local Sprites = J.Assets.Sprites
	if self == HeroClass.MAGE then
		return Sprites.MAGE
	elseif self == HeroClass.ROGUE then
		return Sprites.ROGUE
	elseif self == HeroClass.HUNTRESS then
		return Sprites.HUNTRESS
	elseif self == HeroClass.DUELIST then
		return Sprites.DUELIST
	elseif self == HeroClass.CLERIC then
		return Sprites.CLERIC
	end
	return Sprites.WARRIOR
end

function HeroClass:splashArt(): string
	local Splashes = J.Assets.Splashes
	if self == HeroClass.MAGE then
		return Splashes.MAGE
	elseif self == HeroClass.ROGUE then
		return Splashes.ROGUE
	elseif self == HeroClass.HUNTRESS then
		return Splashes.HUNTRESS
	elseif self == HeroClass.DUELIST then
		return Splashes.DUELIST
	elseif self == HeroClass.CLERIC then
		return Splashes.CLERIC
	end
	return Splashes.WARRIOR
end

function HeroClass:isUnlocked(): boolean
	--always unlock on debug builds
	if J.DeviceCompat.isDebug() then
		return true
	end

	-- Roguelike Dungeon: a hero is unlocked by its game pass or the all-heroes pass as well
	-- (src/shared/HeroPasses)
	if J.HeroPasses.unlocks(self:name()) then
		return true
	end

	local Badges = J.Badges
	local Badge = Badges.Badge
	if self == HeroClass.MAGE then
		return Badges.isUnlocked(Badge.UNLOCK_MAGE)
	elseif self == HeroClass.ROGUE then
		return Badges.isUnlocked(Badge.UNLOCK_ROGUE)
	elseif self == HeroClass.HUNTRESS then
		return Badges.isUnlocked(Badge.UNLOCK_HUNTRESS)
	elseif self == HeroClass.DUELIST then
		return Badges.isUnlocked(Badge.UNLOCK_DUELIST)
	elseif self == HeroClass.CLERIC then
		return Badges.isUnlocked(Badge.UNLOCK_CLERIC)
	end
	return true
end

function HeroClass:unlockMsg(): string
	return self:shortDesc() .. "\n\n" .. J.Messages.get(HeroClass, self:name() .. "_unlock")
end

return HeroClass
