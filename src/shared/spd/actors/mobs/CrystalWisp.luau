-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/CrystalWisp.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested LightBeam. Checked against the compiled original by
-- tests/spec/mining_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Mob = J.Mob
local CrystalWisp = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CrystalWisp", Mob)

function CrystalWisp:init()
	Mob.init(self)
	self.spriteClass = J.CrystalWispSprite

	self.HT = 30
	self.HP = self.HT
	self._defenseSkill = 16

	self.EXP = 7
	self.maxLvl = -2

	self.flying = true

	self._properties:add(J.Char.Property.INORGANIC)

	-- the constructor's body
	local CrystalWispSprite = J.CrystalWispSprite
	local r = J.Random.Int(3)
	if r == 1 then
		self.spriteClass = CrystalWispSprite.Green
	elseif r == 2 then
		self.spriteClass = CrystalWispSprite.Red
	else
		self.spriteClass = CrystalWispSprite.Blue
	end
end

function CrystalWisp:modifyPassable(passable: any): any
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	for i = 0, Dungeon.level:length() - 1 do
		passable[i] = passable[i] or Dungeon.level.map[i] == Terrain.MINE_CRYSTAL
	end
	return passable
end

function CrystalWisp:damageRoll(): number
	return J.Random.NormalIntRange(5, 10)
end

function CrystalWisp:attackSkill(_target: any): number
	return 18
end

function CrystalWisp:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 5)
end

function CrystalWisp:canAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	return Mob.canAttack(self, enemy)
		or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos == enemy.pos
end

function CrystalWisp:doAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	if
		J.Dungeon.level:adjacent(self.pos, enemy.pos)
		or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos ~= enemy.pos
	then
		return Mob.doAttack(self, enemy)
	else
		if self.sprite ~= nil and (self.sprite.visible or enemy.sprite.visible) then
			self.sprite:zap(enemy.pos)
			return false
		else
			self:zap()
			return true
		end
	end
end

function CrystalWisp:die(cause: any)
	self.flying = false
	Mob.die(self, cause)
end

-- ---------- CrystalWisp.LightBeam (public static) ----------

--used so resistances can differentiate between melee and magical attacks
local LightBeam = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CrystalWisp$LightBeam")
CrystalWisp.LightBeam = LightBeam

-- private void zap()
function CrystalWisp:zap()
	local Dungeon = J.Dungeon
	self:spend(1)

	J.Invisibility.dispel(self)
	local enemy = self.enemy
	if J.Char.hit(self, enemy, true) then
		local dmg = J.Random.NormalIntRange(5, 10)
		enemy:damage(dmg, Class.make(LightBeam))

		if not enemy:isAlive() and enemy == Dungeon.hero then
			J.Badges.validateDeathFromEnemyMagic()
			Dungeon.fail(self)
			J.GLog.n(J.Messages.get(self, "beam_kill"))
		end
	else
		enemy.sprite:showStatus(J.CharSprite.NEUTRAL, enemy:defenseVerb())
	end
end

function CrystalWisp:onZapComplete()
	self:zap()
	self:next()
end

CrystalWisp.SPRITE = "sprite"

function CrystalWisp:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(CrystalWisp.SPRITE, self.spriteClass)
end

function CrystalWisp:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.spriteClass = bundle:getClass(CrystalWisp.SPRITE)
end

return CrystalWisp
