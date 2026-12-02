-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/FlashingTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Trap = J.Trap
local FlashingTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.FlashingTrap", Trap)

function FlashingTrap:init()
	Trap.init(self)
	self.color = Trap.GREY
	self.shape = Trap.STARS

	self.disarmedByActivation = false
	self.avoidsClosedSpaces = true
end

function FlashingTrap:activate()
	local Dungeon = J.Dungeon
	local Buff = J.Buff

	local c = J.Actor.findChar(self.pos)

	if c ~= nil then
		local damage = math.max(0, (4 + self:scalingDepth() // 2) - Jm.idiv(c:drRoll(), 2))
		Buff.affect(c, J.Bleeding):set(damage)
		local Blindness, Cripple = J.Blindness, J.Cripple
		Buff.prolong(c, Blindness, Blindness.DURATION)
		Buff.prolong(c, Cripple, Jm.f32(Cripple.DURATION * 2))
		if Class.isA(c, J.Mob) then
			local HazardAssistTracker = Trap.HazardAssistTracker
			Buff.prolong(c, HazardAssistTracker, HazardAssistTracker.DURATION)
			if c.state == c.HUNTING then
				c.state = c.WANDERING
			end
			c:beckon(Dungeon.level:randomDestination(c))
		end
	end

	if Dungeon.level.heroFOV[self.pos] then
		J.GameScene.flash(0x80FFFFFF)
		J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)
	end
end

return FlashingTrap
