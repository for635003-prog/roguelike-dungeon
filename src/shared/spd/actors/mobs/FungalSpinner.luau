-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/FungalSpinner.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/mining_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Spinner = J.Spinner
local FungalSpinner = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.FungalSpinner", Spinner)

function FungalSpinner:init()
	Spinner.init(self)
	self.spriteClass = J.FungalSpinnerSprite

	self.HT = 40
	self.HP = self.HT
	self._defenseSkill = 16

	self.EXP = 7
	self.maxLvl = -2

	self.immunities:add(J.Regrowth)
end

function FungalSpinner:applyWebToCell(cell: number)
	J.GameScene.add(J.Blob.seed(cell, 40, J.Regrowth))
end

function FungalSpinner:damage(dmg: number, src: any)
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local grassCells = 0
	for _, i in J.PathFinder.NEIGHBOURS9 do
		if
			Dungeon.level.map[self.pos + i] == Terrain.FURROWED_GRASS
			or Dungeon.level.map[self.pos + i] == Terrain.HIGH_GRASS
		then
			grassCells += 1
		end
	end
	--first adjacent grass cell reduces damage taken by 30%, each one after reduces by another 10%
	if grassCells > 0 then
		dmg = Jm.round(f32(f32(dmg * (8 - grassCells)) / f32(10)))
	end

	Spinner.damage(self, dmg, src)
end

function FungalSpinner:attackProc(_enemy: any, damage: number): number
	return damage --does not apply poison
end

return FungalSpinner
