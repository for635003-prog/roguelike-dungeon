-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Wraith.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- spawnAround(pos[, cls]) and spawnAt(pos[, cls]) are the original's overloads; the private
-- spawnAt(pos, cls, allowAdjacent) is the same function with its third argument. GameScene.add(w,
-- delay) puts the wraith on the level (Dungeon.level.mobs.add without GameScene); the fade-in and
-- particles need the sprite the scene makes, so they run only when it exists (docs/PORTING.md
-- section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Wraith = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Wraith", Mob)

local SPAWN_DELAY = 2

local LEVEL = "level"

function Wraith:init()
	Mob.init(self)
	self.level = 0

	self.spriteClass = J.WraithSprite

	self.HT = 1
	self.HP = self.HT
	self.EXP = 0

	self.maxLvl = -2

	self.flying = true

	self._properties:add(J.Char.Property.UNDEAD)
	self._properties:add(J.Char.Property.INORGANIC)
end

function Wraith:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(LEVEL, self.level)
end

function Wraith:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.level = bundle:getInt(LEVEL)
	self:adjustStats(self.level)
end

function Wraith:damageRoll(): number
	return J.Random.NormalIntRange(1 + Jm.idiv(self.level, 2), 2 + self.level)
end

function Wraith:attackSkill(_target: any): number
	return 10 + self.level
end

function Wraith:adjustStats(level: number)
	self.level = level
	self._defenseSkill = self:attackSkill(nil) * 5
	self.enemySeen = true
end

function Wraith:spawningWeight(): number
	return 0
end

function Wraith:reset(): boolean
	self.state = self.WANDERING
	return true
end

-- spawnAround(pos) and spawnAround(pos, wraithClass)
function Wraith.spawnAround(pos: number, wraithClass: any?)
	for _, n in J.PathFinder.NEIGHBOURS4 do
		Wraith.spawnAt(pos + n, wraithClass, false)
	end
end

-- spawnAt(pos), spawnAt(pos, wraithClass), and the private spawnAt(pos, wraithClass, allowAdjacent)
function Wraith.spawnAt(pos: number, wraithClass: any?, allowAdjacent: boolean?): any
	if allowAdjacent == nil then
		allowAdjacent = true
	end
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Random = J.Random

	--if the position itself is blocked, try to place in an adjacent cell if allowed
	if Dungeon.level.solid[pos] or Actor.findChar(pos) ~= nil then
		local candidates = Class.make(J.ArrayList)

		for _, i in J.PathFinder.NEIGHBOURS8 do
			if not Dungeon.level.solid[pos + i] and Actor.findChar(pos + i) == nil then
				candidates:add(pos + i)
			end
		end

		if allowAdjacent and not candidates:isEmpty() then
			pos = Random.element(candidates)
		else
			pos = -1
		end
	end

	if pos ~= -1 then
		local w
		local TormentedSpirit = J.TormentedSpirit
		--if no wraith type is specified, 1/100 chance for exotic, otherwise normal
		if wraithClass == nil then
			local RatSkull = J.RatSkull
			local multiplier = RatSkull.exoticChanceMultiplier()
			local altChance = f32(f32(1 / f32(100)) * multiplier)
			if Random.Float() < altChance then
				w = Class.make(TormentedSpirit)
			else
				w = Class.make(Wraith)
			end
		else
			w = J.Reflection.newInstance(wraithClass)
		end
		w:adjustStats(Dungeon.scalingDepth())
		w.pos = pos
		w.state = w.HUNTING
		J.GameScene.add(w, SPAWN_DELAY)
		Dungeon.level:occupyCell(w)

		if w.sprite ~= nil then
			w.sprite:alpha(0)
			w.sprite.parent:add(Class.make(J.AlphaTweener, w.sprite, 1, f32(0.5)))

			if Class.isA(w, TormentedSpirit) then
				w.sprite:emitter():burst(J.ChallengeParticle.FACTORY, 10)
			else
				w.sprite:emitter():burst(J.ShadowParticle.CURSE, 5)
			end
		end

		return w
	else
		return nil
	end
end

return Wraith
