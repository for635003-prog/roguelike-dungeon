-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/GnollTrickster.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its Wandering is `GnollTrickster.Wandering`. GameScene.add
-- of a blob is Actor.add without GameScene (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Gnoll = J.Gnoll
local GnollTrickster = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollTrickster", Gnoll)

local Wandering = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollTrickster$Wandering", J.Mob.Wandering)
)
GnollTrickster.Wandering = Wandering

local COMBO = "combo"

function GnollTrickster:init()
	Gnoll.init(self)
	self.spriteClass = J.GnollTricksterSprite

	self.HT = 20
	self.HP = self.HT
	self._defenseSkill = 5

	self.EXP = 5

	self.WANDERING = Class.make(Wandering, self)
	self.state = self.WANDERING

	--at quantity of 1 and no upgrades
	self.loot = J.Generator.Category.MISSILE
	self._lootChance = 1

	self._properties:add(J.Char.Property.MINIBOSS)

	self.combo = 0
end

function GnollTrickster:attackSkill(_target: any): number
	return 16
end

function GnollTrickster:canAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	return not J.Dungeon.level:adjacent(self.pos, enemy.pos)
		and (
			Gnoll.canAttack(self, enemy)
			or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.PROJECTILE).collisionPos == enemy.pos
		)
end

function GnollTrickster:attackProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	local Buff = J.Buff
	damage = Gnoll.attackProc(self, enemy, damage)

	if self.combo >= 1 then
		--score loss is on-hit instead of on-attack as it's tied to combo
		J.Statistics.questScores[0] -= 50
	end
	--The gnoll's attacks get more severe the more the player lets it hit them
	self.combo += 1
	local effect = J.Random.Int(4) + self.combo
	if effect > 2 then
		local Burning = J.Burning
		if effect >= 6 and enemy:buff(Burning) == nil then
			if Dungeon.level.flamable[enemy.pos] then
				local fire = J.Blob.seed(enemy.pos, 4, J.Fire)
				J.GameScene.add(fire)
			end
			Buff.affect(enemy, Burning):reignite(enemy)
		else
			Buff.affect(enemy, J.Poison):set(effect - 1)
		end
	end
	return damage
end

function GnollTrickster:getCloser(target: number): boolean
	self.combo = 0 --if he's moving, he isn't attacking, reset combo.
	if self.state == self.HUNTING then
		return self.enemySeen and self:getFurther(target)
	else
		return Gnoll.getCloser(self, target)
	end
end

function GnollTrickster:aggro(ch: any)
	--cannot be aggroed to something it can't see
	--skip this check if FOV isn't initialized
	local fov = self.fieldOfView
	if ch == nil or fov == nil or fov.length ~= J.Dungeon.level:length() or fov[ch.pos] then
		Gnoll.aggro(self, ch)
	end
end

function GnollTrickster:createLoot(): any
	local drop = Gnoll.createLoot(self)
	drop:level(0)
	if drop:hasCurseEnchant() then
		drop:enchant(nil)
	end
	drop.cursed = false
	drop:identify(false)
	--half quantity, rounded up
	drop:quantity(Jm.idiv(drop:quantity() + 1, 2))
	return drop
end

function GnollTrickster:die(cause: any)
	Gnoll.die(self, cause)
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

function GnollTrickster:storeInBundle(bundle: any)
	Gnoll.storeInBundle(self, bundle)
	bundle:put(COMBO, self.combo)
end

function GnollTrickster:restoreFromBundle(bundle: any)
	Gnoll.restoreFromBundle(self, bundle)
	self.combo = bundle:getInt(COMBO)
end

return GnollTrickster
