-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/ArtifactRecharge.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its field `left` shares its name with the method `left()`, so the field is `_left`
-- (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local ArtifactRecharge = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ArtifactRecharge", Buff)

ArtifactRecharge.DURATION = 30

function ArtifactRecharge:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self._left = 0
	self.ignoreHornOfPlenty = false
end

function ArtifactRecharge:act(): boolean
	if Class.isA(self.target, J.Hero) then
		local chargeAmount = math.min(1, self._left)
		if chargeAmount > 0 then
			local ArtifactBuff = J.Artifact.ArtifactBuff
			for _, b in self.target:buffs() do
				if Class.isA(b, ArtifactBuff) then
					if Class.isA(b, J.HornOfPlenty.hornRecharge) and self.ignoreHornOfPlenty then
						continue
					end
					if not b:isCursed() then
						b:charge(self.target, chargeAmount)
					end
				end
			end
		end
	end

	self._left = f32(self._left - 1)
	if self._left < 0 then -- we expire after 0 to be more consistent with wand recharging visually
		self:detach()
	else
		self:spend(J.Actor.TICK)
	end

	return true
end

function ArtifactRecharge:set(amount: number): any
	if self._left < amount then
		self._left = amount
	end
	return self
end

function ArtifactRecharge:extend(amount: number): any
	self._left = f32(self._left + amount)
	return self
end

function ArtifactRecharge:left(): number
	return self._left
end

function ArtifactRecharge:icon(): number
	return J.BuffIndicator.RECHARGING
end

function ArtifactRecharge:tintIcon(icon: any)
	icon:hardlight(0, 1, 0)
end

function ArtifactRecharge:iconFadePercent(): number
	return math.max(0, f32(f32(ArtifactRecharge.DURATION - self._left) / ArtifactRecharge.DURATION))
end

function ArtifactRecharge:iconTextDisplay(): string
	return tostring(Jm.toInt(self._left) + 1)
end

function ArtifactRecharge:desc(): string
	return J.Messages.get(self, "desc", self:dispTurns(f32(self._left + 1)))
end

local LEFT = "left"
local IGNORE_HORN = "ignore_horn"

function ArtifactRecharge:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self._left)
	bundle:put(IGNORE_HORN, self.ignoreHornOfPlenty)
end

function ArtifactRecharge:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self._left = bundle:getFloat(LEFT)
	self.ignoreHornOfPlenty = bundle:getBoolean(IGNORE_HORN)
end

function ArtifactRecharge.chargeArtifacts(hero: any, turns: number)
	local ArtifactBuff = J.Artifact.ArtifactBuff
	for _, b in hero:buffs() do
		if Class.isA(b, ArtifactBuff) and not b:isCursed() then
			if not b:isCursed() then
				b:charge(hero, turns)
			end
		end
	end
end

return ArtifactRecharge
