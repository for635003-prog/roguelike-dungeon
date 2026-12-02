-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/GreatCrab.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its Wandering is `GreatCrab.Wandering`.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Crab = J.Crab
local GreatCrab = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GreatCrab", Crab)

local Wandering =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GreatCrab$Wandering", J.Mob.Wandering))
GreatCrab.Wandering = Wandering

-- Sample.INSTANCE.play(HIT_PARRY, 1, Random.Float(0.96f, 1.05f)): the pitch is drawn first
local function playParry()
	local pitch = J.Random.Float(f32(0.96), f32(1.05))
	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.HIT_PARRY, 1, pitch)
end

function GreatCrab:init()
	Crab.init(self)
	self.spriteClass = J.GreatCrabSprite

	self.HT = 25
	self.HP = self.HT
	self._defenseSkill = 0 --see damage()
	self.baseSpeed = 1

	self.EXP = 6

	self.WANDERING = Class.make(Wandering, self)
	self.state = self.WANDERING

	local MysteryMeat = J.MysteryMeat
	self.loot = Class.make(MysteryMeat):quantity(2)
	self._lootChance = 1

	self._properties:add(J.Char.Property.MINIBOSS)

	self.moving = 0
end

function GreatCrab:getCloser(target: number): boolean
	--this is used so that the crab remains slower, but still detects the player at the expected rate.
	self.moving += 1
	if self.moving < 3 then
		return Crab.getCloser(self, target)
	else
		self.moving = 0
		return true
	end
end

function GreatCrab:damage(dmg: number, src: any)
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	--crab blocks all wand damage from the hero if it sees them.
	--Direct damage is negated, but add-on effects and environmental effects go through as normal.
	if
		self.enemySeen
		and self.state ~= self.SLEEPING
		and self.paralysed == 0
		and (Class.isA(src, J.Wand) or Class.isA(src, J.ClericSpell))
		and self.enemy == Dungeon.hero
		and self.enemy.invisible == 0
	then
		J.GLog.n(Messages.get(self, "noticed"))
		self.sprite:showStatus(J.CharSprite.NEUTRAL, Messages.get(self, "def_verb"))
		playParry()
		J.Statistics.questScores[0] -= 50
	else
		Crab.damage(self, dmg, src)
	end
end

function GreatCrab:defenseSkill(enemy: any): number
	--crab blocks all melee attacks from its current target
	if
		self.enemySeen
		and self.state ~= self.SLEEPING
		and self.paralysed == 0
		and enemy == self.enemy
		and enemy.invisible == 0
	then
		if self.sprite ~= nil and self.sprite.visible then
			playParry()
			J.GLog.n(J.Messages.get(self, "noticed"))
		end
		if enemy == J.Dungeon.hero then
			J.Statistics.questScores[0] -= 50
		end
		return J.Char.INFINITE_EVASION
	end
	return Crab.defenseSkill(self, enemy)
end

function GreatCrab:die(cause: any)
	Crab.die(self, cause)
	J.Ghost.Quest.process()
end

function Wandering:randomDestination(): number
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	--of two potential wander positions, picks the one closest to the hero
	local pos1 = J.Mob.Wandering.randomDestination(self)
	local pos2 = J.Mob.Wandering.randomDestination(self)
	PathFinder.buildDistanceMap(Dungeon.hero.pos, Dungeon.level.passable)
	if PathFinder.distance[pos2] < PathFinder.distance[pos1] then
		return pos2
	else
		return pos1
	end
end

return GreatCrab
