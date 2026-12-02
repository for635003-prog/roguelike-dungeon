-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Succubus.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. `Random.oneOf(Generator.Category.SCROLL.classes)` passes the array as the
-- varargs, which the port spells `Random.element` (docs/PORTING.md section 9). Checked against the
-- compiled original by tests/spec/city_mobs.spec.luau and halls_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Succubus = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Succubus", Mob)

function Succubus:init()
	Mob.init(self)
	self.blinkCooldown = 0

	self.spriteClass = J.SuccubusSprite

	self.HT = 80
	self.HP = self.HT
	self._defenseSkill = 25
	self.viewDistance = J.Light.DISTANCE

	self.EXP = 12
	self.maxLvl = 25

	self.loot = J.Generator.Category.SCROLL
	self._lootChance = f32(0.33)

	self._properties:add(J.Char.Property.DEMONIC)

	self.immunities:add(J.Charm)
end

function Succubus:damageRoll(): number
	return J.Random.NormalIntRange(25, 30)
end

function Succubus:attackProc(enemy: any, damage: number): number
	local Dungeon, CharSprite, FloatingText = J.Dungeon, J.CharSprite, J.FloatingText
	local Charm = J.Charm
	damage = Mob.attackProc(self, enemy, damage)

	if enemy:buff(Charm) ~= nil then
		local shield = (self.HP - self.HT) + (5 + damage)
		if shield > 0 then
			self.HP = self.HT
			if shield < 5 then
				self.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(5 - shield), FloatingText.HEALING)
			end

			J.Buff.affect(self, J.Barrier):setShield(shield)
			self.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(shield), FloatingText.SHIELDING)
		else
			self.HP += 5 + damage
			self.sprite:showStatusWithIcon(CharSprite.POSITIVE, "5", FloatingText.HEALING)
		end
		if Dungeon.level.heroFOV[self.pos] then
			J.Sample.INSTANCE:play(J.Assets.Sounds.CHARMS)
		end
	elseif J.Random.Int(3) == 0 then
		local c = J.Buff.affect(enemy, Charm, f32(Charm.DURATION / f32(2)))
		c.object = self:id()
		c.ignoreNextHit = true --so that the -5 duration from succubus hit is ignored
		if Dungeon.level.heroFOV[enemy.pos] then
			local Speck = J.Speck
			enemy.sprite:centerEmitter():start(Speck.factory(Speck.HEART), f32(0.2), 5)
			J.Sample.INSTANCE:play(J.Assets.Sounds.CHARMS)
		end
	end

	return damage
end

function Succubus:getCloser(target: number): boolean
	if
		self.fieldOfView[target]
		and J.Dungeon.level:distance(self.pos, target) > 2
		and self.blinkCooldown <= 0
		and not self.rooted
	then
		if self:blink(target) then
			self:spend(f32(-1 / self:speed()))
			return true
		else
			return false
		end
	else
		self.blinkCooldown -= 1
		return Mob.getCloser(self, target)
	end
end

-- private in the original
function Succubus:blink(target: number): boolean
	local Dungeon, Actor, Random = J.Dungeon, J.Actor, J.Random
	local Ballistica = J.Ballistica
	local Property = J.Char.Property
	local level = Dungeon.level

	local route = Class.make(Ballistica, self.pos, target, Ballistica.PROJECTILE)
	local cell = route.collisionPos

	--can't occupy the same cell as another char, so move back one.
	if Actor.findChar(cell) ~= nil and cell ~= self.pos then
		cell = route.path:get(route.dist - 1)
	end

	if level.avoid[cell] or (self:properties():contains(Property.LARGE) and not level.openSpace[cell]) then
		local candidates = Class.make(J.ArrayList)
		for _, n in J.PathFinder.NEIGHBOURS8 do
			cell = route.collisionPos + n
			if
				level.passable[cell]
				and Actor.findChar(cell) == nil
				and (not self:properties():contains(Property.LARGE) or level.openSpace[cell])
			then
				candidates:add(cell)
			end
		end
		if candidates:size() > 0 then
			cell = Random.element(candidates)
		else
			self.blinkCooldown = Random.IntRange(4, 6)
			return false
		end
	end

	J.ScrollOfTeleportation.appear(self, cell)

	self.blinkCooldown = Random.IntRange(4, 6)
	return true
end

function Succubus:attackSkill(_target: any): number
	return 40
end

function Succubus:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 10)
end

function Succubus:createLoot(): any
	local loot
	repeat
		loot = J.Random.element(J.Generator.Category.SCROLL.classes)
	until not (loot == J.ScrollOfIdentify or loot == J.ScrollOfUpgrade)

	return J.Reflection.newInstance(loot)
end

local BLINK_CD = "blink_cd"

function Succubus:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(BLINK_CD, self.blinkCooldown)
end

function Succubus:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.blinkCooldown = bundle:getInt(BLINK_CD)
end

return Succubus
