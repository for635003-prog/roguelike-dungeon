-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Rat.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Mob = J.Mob
local Rat = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat", Mob)

local RAT_ALLY = "rat_ally"

function Rat:init()
	Mob.init(self)
	self.spriteClass = J.RatSprite

	self.HT = 8
	self.HP = self.HT
	self._defenseSkill = 2

	self.maxLvl = 5
end

function Rat:act(): boolean
	local Dungeon = J.Dungeon
	local Alignment = J.Char.Alignment
	if
		self.alignment ~= Alignment.ALLY
		and Dungeon.level.heroFOV[self.pos]
		and Class.isA(Dungeon.hero.armorAbility, J.Ratmogrify)
	then
		self.alignment = Alignment.NEUTRAL
		if self.enemy == Dungeon.hero then
			self.enemy = nil
		end
		if self.state == self.SLEEPING then
			self.state = self.WANDERING
		end
	end
	return Mob.act(self)
end

function Rat:damageRoll(): number
	return J.Random.NormalIntRange(1, 4)
end

function Rat:attackSkill(_target: any): number
	return 8
end

function Rat:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 1)
end

function Rat:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	if self.alignment == J.Char.Alignment.ALLY then
		bundle:put(RAT_ALLY, true)
	end
end

function Rat:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	if bundle:contains(RAT_ALLY) then
		self.alignment = J.Char.Alignment.ALLY
	end
end

return Rat
