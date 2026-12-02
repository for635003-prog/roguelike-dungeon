-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/AscensionChallenge.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static `modifiers` (HashMap<Class, Float>) is the local modifiers() below, made when
-- asked for, so a mob class that lands later is in it (docs/PORTING.md section 9). No key of the
-- map is a subclass of another, so Java's identity-hash order of its keys decides nothing. The
-- nested AscensionBuffBlocker is a field of this class.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local AscensionChallenge = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.AscensionChallenge", Buff)

local MODIFIERS = {
	{ "Rat", 10 },
	{ "Snake", 9 },
	{ "Gnoll", 9 },
	{ "Swarm", 8.5 },
	{ "Crab", 8 },
	{ "Slime", 8 },

	{ "Skeleton", 5 },
	{ "Thief", 5 },
	{ "DM100", 4.5 },
	{ "Guard", 4 },
	{ "Necromancer", 4 },

	{ "Bat", 2.5 },
	{ "Brute", 2.25 },
	{ "Shaman", 2.25 },
	{ "Spinner", 2 },
	{ "DM200", 2 },

	{ "Ghoul", 1.67 },
	{ "Elemental", 1.67 },
	{ "Warlock", 1.5 },
	{ "Monk", 1.5 },
	{ "Golem", 1.33 },

	{ "RipperDemon", 1.2 },
	{ "Succubus", 1.2 },
	{ "Eye", 1.1 },
	{ "Scorpio", 1.1 },
}

-- the original's static map, as (class, modifier) pairs in its put order
local function modifiers(): { { any } }
	local out = {}
	for i, m in MODIFIERS do
		out[i] = { J[m[1]], f32(m[2]) }
	end
	return out
end

-- the modifier of the first class of the map ch is an instance of, or nil
local function modifierOf(ch: any): number?
	for _, m in modifiers() do
		if Class.isA(ch, m[1]) then
			return m[2]
		end
	end
	return nil
end

local function chal(): any
	return J.Dungeon.hero:buff(AscensionChallenge)
end

function AscensionChallenge.statModifier(ch: any): number
	local Dungeon = J.Dungeon
	if Dungeon.hero == nil or Dungeon.hero:buff(AscensionChallenge) == nil then
		return 1
	end

	if Class.isA(ch, J.Ratmogrify.TransmogRat) then
		ch = ch:getOriginal()
	end

	if ch:buff(AscensionChallenge.AscensionBuffBlocker) ~= nil then
		return 1
	end

	local m = modifierOf(ch)
	if m ~= nil then
		return m
	end

	return 1
end

--distant mobs get constantly beckoned to the hero at 2+ stacks
function AscensionChallenge.beckonEnemies()
	local Dungeon = J.Dungeon
	if chal() ~= nil and chal().stacks >= 2 then
		for _, m in Dungeon.level.mobs do
			if m.alignment == J.Char.Alignment.ENEMY and m:distance(Dungeon.hero) > 8 then
				m:beckon(Dungeon.hero.pos)
			end
		end
	end
end

--mobs move at 2x speed when not hunting/fleeing at 4 stacks or higher
function AscensionChallenge.enemySpeedModifier(m: any): number
	if
		chal() ~= nil
		and m.alignment == J.Char.Alignment.ENEMY
		and chal().stacks >= 4
		and m.state ~= m.HUNTING
		and m.state ~= m.FLEEING
	then
		return 2
	end

	return 1
end

--hero speed is halved and capped at 1x at 6+ stacks
function AscensionChallenge.modifyHeroSpeed(speed: number): number
	if chal() ~= nil and chal().stacks >= 6 then
		return math.min(f32(speed / 2), 1)
	end
	return speed
end

function AscensionChallenge.qualifiedForPacifist(): boolean
	if chal() ~= nil then
		return not chal().stacksLowered
	end
	return false
end

function AscensionChallenge.processEnemyKill(enemy: any)
	local Dungeon = J.Dungeon
	local c = chal()
	if c == nil then
		return
	end

	if Class.isA(enemy, J.Ratmogrify.TransmogRat) then
		enemy = enemy:getOriginal()
		if enemy == nil then
			return
		end
	end

	--only enemies that are boosted count
	if enemy:buff(AscensionChallenge.AscensionBuffBlocker) ~= nil then
		return
	end

	if modifierOf(enemy) == nil then
		return
	end

	local oldStacks = c.stacks
	if Class.isA(enemy, J.Ghoul) or Class.isA(enemy, J.RipperDemon) then
		c.stacks = f32(c.stacks - f32(0.5))
	else
		c.stacks = f32(c.stacks - 1)
	end
	c.stacks = math.max(0, c.stacks)
	if not c.stacksLowered then
		c.stacksLowered = true
		J.GLog.p(J.Messages.get(AscensionChallenge, "weaken"))
	elseif c.stacks < 8 and Jm.toInt(f32(c.stacks / 2)) ~= Jm.toInt(f32(oldStacks / 2)) then
		J.GLog.p(J.Messages.get(AscensionChallenge, "weaken"))
	end

	--if the hero is at the max level, grant them 10 effective xp per stack cleared
	-- for the purposes of on-xp gain effects
	if oldStacks > c.stacks and Dungeon.hero.lvl == J.Hero.MAX_LEVEL then
		Dungeon.hero:earnExp(Jm.round(f32(10 * f32(oldStacks - c.stacks))), Class.of(c))
	end

	J.BuffIndicator.refreshHero()
end

function AscensionChallenge.AscensionCorruptResist(m: any): number
	--default to just using their EXP value if no ascent challenge is happening
	if chal() == nil then
		return m.EXP
	end

	if Class.isA(m, J.Ratmogrify.TransmogRat) then
		m = m:getOriginal()
	end

	if m:buff(AscensionChallenge.AscensionBuffBlocker) ~= nil then
		return m.EXP
	end

	if Class.isA(m, J.RipperDemon) then
		return 10 --reduced due to their numbers
	elseif Class.isA(m, J.Ghoul) then
		return 7 --half of 13, rounded up
	else
		if modifierOf(m) ~= nil then
			return math.max(13, m.EXP) --same exp as an eye
		end
	end

	return m.EXP
end

function AscensionChallenge:init()
	Buff.init(self)
	self.revivePersists = true

	self.stacks = 0
	self.damageInc = 0

	self.stacksLowered = false

	--messages at boss levels only trigger on first ascent
	self.justAscended = false
end

function AscensionChallenge:onLevelSwitch()
	local Dungeon = J.Dungeon
	local Statistics = J.Statistics
	if Dungeon.depth < Statistics.highestAscent then
		Statistics.highestAscent = Dungeon.depth
		self.justAscended = true
		if Dungeon.bossLevel() then
			Dungeon.hero:buff(J.Hunger):satisfy(J.Hunger.STARVING)
			Buff.affect(Dungeon.hero, J.Healing):setHeal(Dungeon.hero.HT, 0, 20)
		else
			self.stacks = f32(self.stacks + 2)

			--doors locked by the hero are reset, to prevent blocking out enemies
			local Terrain = J.Terrain
			for i = 0, Dungeon.level:length() - 1 do
				if Dungeon.level.map[i] == Terrain.HERO_LKD_DR then
					J.Level.set(i, Terrain.DOOR, Dungeon.level)
				end
			end

			--clears any existing mobs from the level and adds one initial one
			--this helps balance difficulty between levels with lots of mobs left, and ones with few
			for _, mob in Dungeon.level.mobs:toArray() do
				if not mob:reset() then
					Dungeon.level.mobs:remove(mob)
				end
			end
			Dungeon.level:spawnMob(12)
		end
	end

	if Statistics.highestAscent < 20 then
		local Shopkeeper = J.Shopkeeper
		for _, m in Dungeon.level.mobs:toArray() do
			if Class.isA(m, Shopkeeper) then
				m:flee()
			end
		end
	end
end

function AscensionChallenge:saySwitch()
	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	if Dungeon.bossLevel() then
		if self.justAscended then
			GLog.p(Messages.get(self, "break"))
			local GhostHero = J.DriedRose.GhostHero
			for _, ch in J.Actor.chars() do
				if Class.isA(ch, GhostHero) then
					ch:sayAppeared()
				end
			end
		end
	else
		if Dungeon.depth == 1 then
			GLog.n(Messages.get(self, "almost"))
		elseif self.stacks >= 8 then
			GLog.n(Messages.get(self, "damage"))
		elseif self.stacks >= 6 then
			GLog.n(Messages.get(self, "slow"))
		elseif self.stacks >= 4 then
			GLog.n(Messages.get(self, "haste"))
		elseif self.stacks >= 2 then
			GLog.n(Messages.get(self, "beckon"))
		end

		if self.stacks > 4 and not self.stacksLowered then
			GLog.h(Messages.get(self, "weaken_info_no_kills"))
		elseif self.stacks > 8 then
			GLog.h(Messages.get(self, "weaken_info"))
		end
	end

	self.justAscended = false
end

function AscensionChallenge:act(): boolean
	local Dungeon = J.Dungeon
	AscensionChallenge.beckonEnemies()

	--hero starts progressively taking damage over time at 8+ stacks
	if self.stacks >= 8 and not Dungeon.bossLevel() then
		self.damageInc = f32(self.damageInc + f32(f32(self.stacks - 4) / 4))
		if self.damageInc >= 1 then
			self.target:damage(Jm.toInt(self.damageInc), self)
			self.damageInc = f32(self.damageInc - Jm.toInt(self.damageInc))

			if self.target == Dungeon.hero and not self.target:isAlive() then
				J.Badges.validateDeathFromFriendlyMagic()
				J.GLog.n(J.Messages.get(self, "on_kill"))
				Dungeon.fail(J.Amulet)
			end
		end
	else
		self.damageInc = 0
	end

	self:spend(J.Actor.TICK)
	return true
end

function AscensionChallenge:icon(): number
	return J.BuffIndicator.AMULET
end

function AscensionChallenge:tintIcon(icon: any)
	if self.stacks < 2 then
		icon:hardlight(0.5, 1, 0)
	elseif self.stacks < 4 then
		icon:hardlight(1, 1, 0)
	elseif self.stacks < 6 then
		icon:hardlight(1, 0.67, 0)
	elseif self.stacks < 8 then
		icon:hardlight(1, 0.33, 0)
	else
		icon:hardlight(1, 0, 0)
	end
end

function AscensionChallenge:desc(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc")

	desc ..= "\n"

	if self.stacks < 2 then
		desc ..= "\n" .. Messages.get(self, "desc_clear")
	else
		if self.stacks >= 2 then
			desc ..= "\n" .. Messages.get(self, "desc_beckon")
		end
		if self.stacks >= 4 then
			desc ..= "\n" .. Messages.get(self, "desc_haste")
		end
		if self.stacks >= 6 then
			desc ..= "\n" .. Messages.get(self, "desc_slow")
		end
		if self.stacks >= 8 then
			desc ..= "\n" .. Messages.get(self, "desc_damage")
		end
	end

	return desc
end

AscensionChallenge.STACKS = "enemy_stacks"
AscensionChallenge.DAMAGE = "damage_inc"
AscensionChallenge.STACKS_LOWERED = "stacks_lowered"

function AscensionChallenge:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(AscensionChallenge.STACKS, self.stacks)
	bundle:put(AscensionChallenge.DAMAGE, self.damageInc)
	bundle:put(AscensionChallenge.STACKS_LOWERED, self.stacksLowered)
end

function AscensionChallenge:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.stacks = bundle:getFloat(AscensionChallenge.STACKS)
	self.damageInc = bundle:getFloat(AscensionChallenge.DAMAGE)
	self.stacksLowered = bundle:getBoolean(AscensionChallenge.STACKS_LOWERED)
end

--chars with this buff are not boosted by the ascension challenge
AscensionChallenge.AscensionBuffBlocker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.AscensionChallenge$AscensionBuffBlocker", Buff)

return AscensionChallenge
