-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/GrippingTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Trap = J.Trap
local GrippingTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.GrippingTrap", Trap)

function GrippingTrap:init()
	Trap.init(self)
	self.color = Trap.GREY
	self.shape = Trap.DOTS

	self.disarmedByActivation = false
	self.avoidsClosedSpaces = true
end

function GrippingTrap:activate()
	local Buff = J.Buff
	local Wound = J.Wound

	local c = J.Actor.findChar(self.pos)

	if c ~= nil and not c.flying then
		if Class.isA(c, J.Mob) then
			local HazardAssistTracker = Trap.HazardAssistTracker
			Buff.prolong(c, HazardAssistTracker, HazardAssistTracker.DURATION)
		end
		local damage = math.max(0, (2 + self:scalingDepth() // 2) - Jm.idiv(c:drRoll(), 2))
		Buff.affect(c, J.Bleeding):set(damage)
		local Cripple = J.Cripple
		Buff.prolong(c, Cripple, Cripple.DURATION)
		Wound.hit(c)
	else
		Wound.hit(self.pos)
	end
end

return GrippingTrap
