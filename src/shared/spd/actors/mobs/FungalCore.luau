-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/FungalCore.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/mining_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Mob = J.Mob
local FungalCore = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.FungalCore", Mob)

function FungalCore:init()
	Mob.init(self)
	self.HT = 300
	self.HP = self.HT
	self.spriteClass = J.FungalCoreSprite

	self.EXP = 20

	self.state = self.PASSIVE

	self._properties:add(J.Char.Property.IMMOVABLE)
	self._properties:add(J.Char.Property.BOSS)
end

function FungalCore:reset(): boolean
	return true
end

function FungalCore:spawningWeight(): number
	return 0
end

function FungalCore:die(cause: any)
	Mob.die(self, cause)
	J.Blacksmith.Quest.beatBoss()
end

return FungalCore
