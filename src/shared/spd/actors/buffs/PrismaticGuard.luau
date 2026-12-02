-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/PrismaticGuard.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- One method for each of the original's overloads (docs/PORTING.md section 9): set(int HP) and
-- set(PrismaticImage img) are told apart by the argument's type; the instance maxHP() and the
-- static maxHP(Hero) by whether they are given this buff or a hero.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local PrismaticGuard = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.PrismaticGuard", Buff)

function PrismaticGuard:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.HP = 0

	self.powerOfManyTurns = 0
end

function PrismaticGuard:act(): boolean
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local hero = self.target

	local closest: any = nil
	local v = hero:visibleEnemies()
	for i = 0, v - 1 do
		local mob = hero:visibleEnemy(i)
		if
			mob:isAlive()
			and not mob:isInvulnerable(J.PrismaticImage)
			and mob.state ~= mob.PASSIVE
			and mob.state ~= mob.WANDERING
			and mob.state ~= mob.SLEEPING
			and not hero.mindVisionEnemies:contains(mob)
			and (closest == nil or level:distance(hero.pos, mob.pos) < level:distance(hero.pos, closest.pos))
		then
			closest = mob
		end
	end

	if closest ~= nil and level:distance(hero.pos, closest.pos) < 5 then
		-- spawn guardian
		local bestPos = -1
		local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8
		for i = 0, NEIGHBOURS8.length - 1 do
			local p = hero.pos + NEIGHBOURS8[i]
			if J.Actor.findChar(p) == nil and level.passable[p] then
				if bestPos == -1 or level:trueDistance(p, closest.pos) < level:trueDistance(bestPos, closest.pos) then
					bestPos = p
				end
			end
		end
		if bestPos ~= -1 then
			local pris = Class.make(J.PrismaticImage)
			pris:duplicate(hero, Jm.toInt(math.floor(self.HP)))
			if self.powerOfManyTurns > 0 then
				Buff.affect(pris, J.PowerOfMany.PowerBuff, self.powerOfManyTurns)
			end
			pris.state = pris.HUNTING
			J.GameScene.add(pris, 1)
			J.ScrollOfTeleportation.appear(pris, bestPos)

			self:detach()
		else
			self:spend(J.Actor.TICK)
		end
	else
		self:spend(J.Actor.TICK)
	end

	if self.HP < self:maxHP() and J.Regeneration.regenOn() then
		self.HP = f32(self.HP + f32(0.1))
	end
	if self.powerOfManyTurns > 0 then
		self.powerOfManyTurns = f32(self.powerOfManyTurns - 1)
		if self.powerOfManyTurns <= 0 then
			self.powerOfManyTurns = 0
			J.BuffIndicator.refreshHero()
		end
	end

	return true
end

-- set(int HP), or set(PrismaticImage img)
function PrismaticGuard:set(x: any)
	if type(x) == "number" then
		self.HP = x
		self.powerOfManyTurns = 0
		return
	end
	local img = x
	self.HP = img.HP
	local PowerBuff = J.PowerOfMany.PowerBuff
	if img:buff(PowerBuff) ~= nil then
		self.powerOfManyTurns = f32(img:buff(PowerBuff):cooldown() + 1)
	else
		self.powerOfManyTurns = 0
	end
end

-- maxHP() on this buff, or the static maxHP(Hero)
function PrismaticGuard.maxHP(x: any): number
	if Class.isA(x, PrismaticGuard) then
		return PrismaticGuard.maxHP(x.target)
	end
	local hero = x
	return 10 + Jm.toInt(math.floor(f32(hero.lvl * 2.5))) -- half of hero's HP
end

function PrismaticGuard:isEmpowered(): boolean
	return self.powerOfManyTurns > 0
end

function PrismaticGuard:icon(): number
	return J.BuffIndicator.ARMOR
end

function PrismaticGuard:tintIcon(icon: any)
	if self:isEmpowered() then
		icon:hardlight(3, 3, 2)
	else
		icon:hardlight(1, 1, 2)
	end
end

function PrismaticGuard:iconFadePercent(): number
	return f32(1 - f32(self.HP / self:maxHP()))
end

function PrismaticGuard:iconTextDisplay(): string
	return tostring(Jm.toInt(self.HP))
end

function PrismaticGuard:desc(): string
	local desc = J.Messages.get(self, "desc", Jm.toInt(self.HP), self:maxHP())
	if self:isEmpowered() then
		desc ..= "\n\n" .. J.Messages.get(self, "desc_many", Jm.toInt(self.powerOfManyTurns))
	end
	return desc
end

local HEALTH = "hp"
local POWER_TURNS = "power_turns"

function PrismaticGuard:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(HEALTH, self.HP)
	bundle:put(POWER_TURNS, self.powerOfManyTurns)
end

function PrismaticGuard:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.HP = bundle:getFloat(HEALTH)
	self.powerOfManyTurns = bundle:getFloat(POWER_TURNS)
end

return PrismaticGuard
