-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Paralysis.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static nested ParalysisResist is Paralysis.ParalysisResist. Its overridden immunities()
-- builds a new set each call, as the original's does.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local FlavourBuff = J.FlavourBuff
local Paralysis = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Paralysis", FlavourBuff)

Paralysis.DURATION = 10

function Paralysis:init()
	FlavourBuff.init(self)
	self.type = Buff.buffType.NEGATIVE
	self.announced = true
end

function Paralysis:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		target.paralysed += 1
		return true
	else
		return false
	end
end

function Paralysis:processDamage(damage: number)
	if self.target == nil then
		return
	end
	local ParalysisResist = Paralysis.ParalysisResist
	local resist = self.target:buff(ParalysisResist)
	if resist == nil then
		resist = Buff.affect(self.target, ParalysisResist)
	end
	resist.damage += damage
	local Random = J.Random
	if Random.NormalIntRange(0, resist.damage) >= Random.NormalIntRange(0, self.target.HP) then
		if J.Dungeon.level.heroFOV[self.target.pos] then
			self.target.sprite:showStatus(J.CharSprite.NEUTRAL, J.Messages.get(self, "out"))
		end
		resist:processJustResisted()
		self:detach()
	end
end

function Paralysis:detach()
	FlavourBuff.detach(self)
	if self.target.paralysed > 0 then
		self.target.paralysed -= 1
	end
end

function Paralysis:icon(): number
	return J.BuffIndicator.PARALYSIS
end

function Paralysis:iconFadePercent(): number
	return math.max(0, f32(f32(Paralysis.DURATION - self:visualcooldown()) / Paralysis.DURATION))
end

function Paralysis:fx(on: boolean)
	if on then
		self.target.sprite:add(J.CharSprite.State.PARALYSED)
	elseif self.target.paralysed <= 1 then
		self.target.sprite:remove(J.CharSprite.State.PARALYSED)
	end
end

-- ---------------- ParalysisResist ----------------

local ParalysisResist =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Paralysis$ParalysisResist", Buff)
Paralysis.ParalysisResist = ParalysisResist

function ParalysisResist:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE
	self.damage = 0
	self.justResisted = false
end

function ParalysisResist:actPriority(): number
	if self.target ~= nil then
		-- always acts after its target
		-- mainly to ensure 1 action of immunity after para resist
		return self.target:actPriority() + 1
	else
		return self._actPriority
	end
end

function ParalysisResist:act(): boolean
	self.justResisted = false
	if self.target:buff(Paralysis) == nil then
		self.damage = Jm.toInt(self.damage - math.ceil(f32(self.damage / 10)))
		if self.damage <= 0 then
			self:detach()
		end
	end
	self:spend(J.Actor.TICK)
	return true
end

function ParalysisResist:processJustResisted()
	self.justResisted = true
	-- always acts right after target's next action
	self:spend(f32(self.target:cooldown() - self:cooldown()))
end

function ParalysisResist:immunities(): any
	local result = Class.make(J.HashSet)
	if self.justResisted then
		result:add(Paralysis)
	end
	return result
end

local DAMAGE = "damage"
local JUST_RESISTED = "just_resisted"

function ParalysisResist:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(DAMAGE, self.damage)
	bundle:put(JUST_RESISTED, self.justResisted)
end

function ParalysisResist:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.damage = bundle:getInt(DAMAGE)
	self.justResisted = bundle:getBoolean(JUST_RESISTED)
end

return Paralysis
