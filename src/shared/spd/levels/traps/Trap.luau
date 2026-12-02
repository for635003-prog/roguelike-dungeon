-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/Trap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.Trap")
Class.implements(Trap, J.Bundlable)

-- trap colors
Trap.RED = 0
Trap.ORANGE = 1
Trap.YELLOW = 2
Trap.GREEN = 3
Trap.TEAL = 4
Trap.VIOLET = 5
Trap.WHITE = 6
Trap.GREY = 7
Trap.BLACK = 8

-- trap shapes
Trap.DOTS = 0
Trap.WAVES = 1
Trap.GRILL = 2
Trap.STARS = 3
Trap.DIAMOND = 4
Trap.CROSSHAIR = 5
Trap.LARGE_DOT = 6

function Trap:init()
	self.color = 0
	self.shape = 0

	self.pos = 0
	self.reclaimed = false -- if this trap was spawned by reclaim trap

	self.visible = false
	self.active = true
	self.disarmedByActivation = true

	self.canBeHidden = true
	self.canBeSearched = true

	-- whether this trap should avoid being placed in enclosed areas like hallways
	self.avoidsClosedSpaces = false
end

function Trap:set(pos: number): any
	self.pos = pos
	return self
end

function Trap:reveal(): any
	self.visible = true
	J.GameScene.updateMap(self.pos)
	return self
end

function Trap:hide(): any
	if self.canBeHidden then
		self.visible = false
		J.GameScene.updateMap(self.pos)
		return self
	end
	return self:reveal()
end

function Trap:trigger()
	if self.active then
		local Dungeon = J.Dungeon
		if Dungeon.level.heroFOV[self.pos] then
			J.Sample.INSTANCE:play(J.Assets.Sounds.TRAP)
		end
		if self.disarmedByActivation then
			self:disarm()
		end
		Dungeon.level:discover(self.pos)
		J.Bestiary.setSeen(Class.of(self))
		J.Bestiary.countEncounter(Class.of(self))
		self:activate()
	end
end

-- public abstract void activate()
function Trap:activate()
	error("abstract method Trap.activate called on " .. tostring(Class.of(self)), 2)
end

function Trap:disarm()
	self.active = false
	J.Dungeon.level:disarmTrap(self.pos)
end

-- returns the depth value the trap should use for determining its power
-- If the trap is part of the level, it should use the true depth
-- If it's not part of the level (e.g. effect from reclaim trap), use scaling depth
function Trap:scalingDepth(): number
	local Dungeon = J.Dungeon
	return if self.reclaimed or Dungeon.level.traps:get(self.pos) ~= self then Dungeon.scalingDepth() else Dungeon.depth
end

function Trap:name(): string
	return J.Messages.get(self, "name")
end

function Trap:desc(): string
	local Messages = J.Messages
	local desc = ""
	if not self.active then
		desc ..= Messages.get(J.WndInfoTrap, "inactive") .. "\n\n"
	end
	desc ..= Messages.get(self, "desc")
	return desc
end

local POS = "pos"
local VISIBLE = "visible"
local ACTIVE = "active"

function Trap:restoreFromBundle(bundle: any)
	self.pos = bundle:getInt(POS)
	self.visible = bundle:getBoolean(VISIBLE)
	if bundle:contains(ACTIVE) then
		self.active = bundle:getBoolean(ACTIVE)
	end
end

function Trap:storeInBundle(bundle: any)
	bundle:put(POS, self.pos)
	bundle:put(VISIBLE, self.visible)
	bundle:put(ACTIVE, self.active)
end

-- this buff is used to keep track of hazards recently affecting a character
local FlavourBuff = J.FlavourBuff
Trap.HazardAssistTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.Trap$HazardAssistTracker", FlavourBuff)
Trap.HazardAssistTracker.DURATION = 50

return Trap
