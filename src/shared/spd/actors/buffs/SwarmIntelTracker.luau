-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/SwarmIntelTracker.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- restoreFromBundle reads the saved float `left` with getInt, as the original does.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Buff = J.Buff
local SwarmIntelTracker = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.SwarmIntelTracker", Buff)

function SwarmIntelTracker:init()
	Buff.init(self)
	self.alertRange = 0
	self.leftAtZero = 0
end

function SwarmIntelTracker:act(): boolean
	local level = J.Dungeon.level
	local target = self.target

	self.alertRange = 0
	local lowestCooldown = 1
	for _, m in level.mobs do
		if target.fieldOfView ~= nil and target.fieldOfView.length == level:length() and target.fieldOfView[m.pos] then
			self.alertRange = math.max(self.alertRange, m:swarmAlertRange())
		end
		if m:cooldown() < lowestCooldown then
			lowestCooldown = m:cooldown()
		end
	end

	if self.alertRange > 0 then
		self.leftAtZero = 5
	else
		self.leftAtZero = f32(self.leftAtZero - target:cooldown())
	end

	-- always acts right after the next mob, or 1 turn at most
	self:spend(lowestCooldown)
	return true
end

function SwarmIntelTracker:icon(): number
	if self.alertRange == 0 and self.leftAtZero <= 0 then
		return J.BuffIndicator.NONE
	else
		return J.BuffIndicator.TARGETED
	end
end

function SwarmIntelTracker:iconFadePercent(): number
	return f32((12 - self.alertRange) / 12)
end

function SwarmIntelTracker:tintIcon(icon: any)
	if self.alertRange == 0 then
		icon:brightness(0.5)
	else
		icon:resetColor()
	end
end

function SwarmIntelTracker:iconTextDisplay(): string
	return tostring(self.alertRange)
end

function SwarmIntelTracker:desc(): string
	return J.Messages.get(self, "desc", self.alertRange)
end

SwarmIntelTracker.ALERT_RANGE = "alert_range"
SwarmIntelTracker.LEFT = "left"

function SwarmIntelTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(SwarmIntelTracker.ALERT_RANGE, self.alertRange)
	bundle:put(SwarmIntelTracker.LEFT, self.leftAtZero)
end

function SwarmIntelTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.alertRange = bundle:getInt(SwarmIntelTracker.ALERT_RANGE)
	self.leftAtZero = bundle:getInt(SwarmIntelTracker.LEFT)
end

return SwarmIntelTracker
