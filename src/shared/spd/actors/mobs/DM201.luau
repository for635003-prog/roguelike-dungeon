-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/DM201.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Its private inner Hunting is `DM201.Hunting` (a Mob.Hunting, not DM200's). The
-- private zap() is a local function, as DM200's is. Checked against the compiled original by
-- tests/spec/caves_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local DM200 = J.DM200
local Mob = J.Mob
local DM201 = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DM201", DM200)

local Hunting =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DM201$Hunting", Mob.Hunting))
DM201.Hunting = Hunting

function DM201:init()
	DM200.init(self)
	self.spriteClass = J.DM201Sprite

	self.HT = 120
	self.HP = self.HT

	self._properties:add(J.Char.Property.IMMOVABLE)

	self.HUNTING = Class.make(Hunting, self)

	self.threatened = false
end

function DM201:damageRoll(): number
	return J.Random.NormalIntRange(15, 25)
end

function DM201:damage(dmg: number, src: any)
	local Dungeon = J.Dungeon
	if not Class.isA(src, J.get("spd/actors/buffs/Corruption")) then
		if
			(Class.isA(src, J.Char) and not Dungeon.level:adjacent(self.pos, src.pos))
			or self.enemy == nil
			or not Dungeon.level:adjacent(self.pos, self.enemy.pos)
		then
			self.threatened = true
		end
	end
	DM200.damage(self, dmg, src)
end

-- private void zap()
local function zap(self: any)
	local Dungeon, GameScene, Blob, CorrosiveGas = J.Dungeon, J.GameScene, J.Blob, J.CorrosiveGas
	self.threatened = false
	self:spend(J.Actor.TICK)

	GameScene.add(Blob.seed(self.enemy.pos, 15, CorrosiveGas):setStrength(8))
	for _, i in J.PathFinder.NEIGHBOURS8 do
		if not Dungeon.level.solid[self.enemy.pos + i] then
			GameScene.add(Blob.seed(self.enemy.pos + i, 5, CorrosiveGas):setStrength(8))
		end
	end
end

function DM201:onZapComplete()
	zap(self)
	self:next()
end

function DM201:canVent(_target: number): boolean
	return false
end

function DM201:getCloser(_target: number): boolean
	return false
end

function DM201:getFurther(_target: number): boolean
	return false
end

function DM201:rollToDropLoot()
	local Dungeon, PathFinder, Random = J.Dungeon, J.PathFinder, J.Random
	if Dungeon.hero.lvl > self.maxLvl + 2 then
		return
	end

	DM200.rollToDropLoot(self)

	local ofs
	repeat
		ofs = PathFinder.NEIGHBOURS8[Random.Int(8)]
	until not (Dungeon.level.solid[self.pos + ofs] and not Dungeon.level.passable[self.pos + ofs])
	Dungeon.level:drop(Class.make(J.MetalShard), self.pos + ofs).sprite:drop(self.pos)
end

-- ---------- DM201.Hunting (private inner, a Mob.Hunting) ----------

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	if mob.threatened and enemyInFOV then
		if mob.sprite ~= nil and (mob.sprite.visible or mob.enemy.sprite.visible) then
			mob.sprite:zap(mob.enemy.pos)
			return false
		else
			zap(mob)
			return true
		end
	else
		return Mob.Hunting.act(self, enemyInFOV, justAlerted)
	end
end

return DM201
