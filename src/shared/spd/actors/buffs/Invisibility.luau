-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Invisibility.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static dispel() and dispel(ch) are one function: with no character it dispels the hero's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local Invisibility = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Invisibility", FlavourBuff)

Invisibility.DURATION = 20

function Invisibility:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.announced = true
end

function Invisibility:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		target.invisible += 1
		local Hero = J.Hero
		if Class.isA(target, Hero) and target.subClass == J.HeroSubClass.ASSASSIN then
			J.Buff.affect(target, J.Preparation)
		end
		if Class.isA(target, Hero) and target:hasTalent(J.Talent.PROTECTIVE_SHADOWS) then
			J.Buff.affect(target, J.Talent.ProtectiveShadowsTracker)
		end
		return true
	else
		return false
	end
end

function Invisibility:detach()
	if self.target.invisible > 0 then
		self.target.invisible -= 1
	end
	FlavourBuff.detach(self)
end

function Invisibility:icon(): number
	return J.BuffIndicator.INVISIBLE
end

function Invisibility:iconFadePercent(): number
	return math.max(0, f32(f32(Invisibility.DURATION - self:visualcooldown()) / Invisibility.DURATION))
end

function Invisibility:fx(on: boolean)
	if on then
		self.target.sprite:add(J.CharSprite.State.INVISIBLE)
	elseif self.target.invisible == 0 then
		self.target.sprite:remove(J.CharSprite.State.INVISIBLE)
	end
end

-- dispel(): the hero's, if there is a hero; dispel(ch): that character's
function Invisibility.dispel(ch: any?)
	if ch == nil then
		if J.Dungeon.hero == nil then
			return
		end

		Invisibility.dispel(J.Dungeon.hero)
		return
	end

	for _, invis in ch:buffs(Invisibility) do
		invis:detach()
	end
	local cloakBuff = ch:buff(J.CloakOfShadows.cloakStealth)
	if cloakBuff ~= nil then
		cloakBuff:dispel()
	end

	-- these aren't forms of invisibility, but do dispel at the same time as it.
	local timeFreeze = ch:buff(J.TimekeepersHourglass.timeFreeze)
	if timeFreeze ~= nil then
		timeFreeze:detach()
	end

	local prep = ch:buff(J.Preparation)
	if prep ~= nil then
		prep:detach()
	end

	local bubble = ch:buff(J.Swiftthistle.TimeBubble)
	if bubble ~= nil then
		bubble:detach()
	end

	local guard = ch:buff(J.RoundShield.GuardTracker)
	if guard ~= nil and guard.hasBlocked then
		guard:detach()
	end
end

return Invisibility
