-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Momentum.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local Momentum = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Momentum", Buff)
Class.implements(Momentum, J.ActionIndicator.Action)

local function talentPoints(name: string): number
	return J.Dungeon.hero:pointsInTalent(J.Talent[name])
end

function Momentum:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	-- acts before the hero
	self._actPriority = J.Actor.HERO_PRIO + 1

	self.momentumStacks = 0
	self.freerunTurns = 0
	self.freerunCooldown = 0

	self.movedLastTurn = true
end

function Momentum:detach()
	Buff.detach(self)
	J.ActionIndicator.clearAction(self)
end

function Momentum:act(): boolean
	if self.freerunCooldown > 0 then
		self.freerunCooldown -= 1
	end

	if
		self.freerunCooldown == 0
		and not self:freerunning()
		and self.target.invisible > 0
		and talentPoints("SPEEDY_STEALTH") >= 1
	then
		self.momentumStacks = math.min(self.momentumStacks + 2, 10)
		self.movedLastTurn = true
		J.ActionIndicator.setAction(self)
		J.BuffIndicator.refreshHero()
	end

	if self.freerunTurns > 0 then
		if self.target.invisible == 0 or talentPoints("SPEEDY_STEALTH") < 2 then
			self.freerunTurns -= 1
		end
	elseif not self.movedLastTurn then
		self.momentumStacks =
			Jm.toInt(J.GameMath.gate(0, self.momentumStacks - 1, Jm.round(f32(self.momentumStacks * f32(0.667)))))
		if self.momentumStacks <= 0 then
			J.ActionIndicator.clearAction(self)
			J.BuffIndicator.refreshHero()
		else
			J.ActionIndicator.refresh()
		end
	end
	self.movedLastTurn = false

	self:spend(J.Actor.TICK)
	return true
end

function Momentum:gainStack()
	self.movedLastTurn = true
	if self.freerunCooldown <= 0 and not self:freerunning() then
		self:postpone(f32(self.target:cooldown() + f32(1 / self.target:speed())))
		self.momentumStacks = math.min(self.momentumStacks + 1, 10)
		J.ActionIndicator.setAction(self)
		J.BuffIndicator.refreshHero()
	end
end

function Momentum:freerunning(): boolean
	return self.freerunTurns > 0
end

function Momentum:speedMultiplier(): number
	if self:freerunning() then
		return 2
	elseif self.target.invisible > 0 and talentPoints("SPEEDY_STEALTH") == 3 then
		return 2
	else
		return 1
	end
end

function Momentum:evasionBonus(heroLvl: number, excessArmorStr: number): number
	if self.freerunTurns > 0 then
		return Jm.idiv(heroLvl, 2) + excessArmorStr * talentPoints("EVASIVE_ARMOR")
	else
		return 0
	end
end

function Momentum:icon(): number
	if self.momentumStacks > 0 or self.freerunCooldown > 0 then
		return J.BuffIndicator.MOMENTUM
	else
		return J.BuffIndicator.NONE
	end
end

function Momentum:tintIcon(icon: any)
	if self.freerunCooldown == 0 or self.freerunTurns > 0 then
		icon:hardlight(1, 1, 0)
	else
		icon:hardlight(0.5, 0.5, 1)
	end
end

function Momentum:iconFadePercent(): number
	if self.freerunTurns > 0 then
		return f32((20 - self.freerunTurns) / 20)
	elseif self.freerunCooldown > 0 then
		return f32(self.freerunCooldown / 30)
	else
		return 0
	end
end

function Momentum:iconTextDisplay(): string
	if self.freerunTurns > 0 then
		return tostring(self.freerunTurns)
	elseif self.freerunCooldown > 0 then
		return tostring(self.freerunCooldown)
	else
		return ""
	end
end

function Momentum:name(): string
	if self.freerunTurns > 0 then
		return J.Messages.get(self, "running")
	elseif self.freerunCooldown > 0 then
		return J.Messages.get(self, "resting")
	else
		return J.Messages.get(self, "momentum")
	end
end

function Momentum:desc(): string
	if self.freerunTurns > 0 then
		return J.Messages.get(self, "running_desc", self.freerunTurns)
	elseif self.freerunCooldown > 0 then
		return J.Messages.get(self, "resting_desc", self.freerunCooldown)
	else
		return J.Messages.get(self, "momentum_desc", self.momentumStacks)
	end
end

local STACKS = "stacks"
local FREERUN_TURNS = "freerun_turns"
local FREERUN_CD = "freerun_CD"

function Momentum:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(STACKS, self.momentumStacks)
	bundle:put(FREERUN_TURNS, self.freerunTurns)
	bundle:put(FREERUN_CD, self.freerunCooldown)
end

function Momentum:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.momentumStacks = bundle:getInt(STACKS)
	self.freerunTurns = bundle:getInt(FREERUN_TURNS)
	self.freerunCooldown = bundle:getInt(FREERUN_CD)
	if self.momentumStacks > 0 and self.freerunTurns <= 0 then
		J.ActionIndicator.setAction(self)
	end
	self.movedLastTurn = false
end

function Momentum:actionName(): string
	return J.Messages.get(self, "action_name")
end

function Momentum:actionIcon(): number
	return J.HeroIcon.MOMENTUM
end

function Momentum:secondaryVisual(): any
	local txt = Class.make(J.BitmapText, J.PixelScene.pixelFont)
	txt:text(tostring(Jm.toInt(self.momentumStacks)))
	txt:hardlight(J.CharSprite.POSITIVE)
	txt:measure()
	return txt
end

function Momentum:indicatorColor(): number
	return 0x444444
end

function Momentum:doAction()
	self.freerunTurns = 2 * self.momentumStacks
	-- cooldown is functionally 10+2*stacks when active effect ends
	self.freerunCooldown = 10 + 4 * self.momentumStacks
	J.Sample.INSTANCE:play(J.Assets.Sounds.MISS, 1, 0.8)
	local Speck = J.Speck
	self.target.sprite:emitter():burst(Speck.factory(Speck.JET), 5 + self.momentumStacks)
	local SpellSprite = J.SpellSprite
	SpellSprite.show(self.target, SpellSprite.HASTE, 1, 1, 0)
	self.momentumStacks = 0
	J.BuffIndicator.refreshHero()
	J.ActionIndicator.clearAction(self)
end

return Momentum
