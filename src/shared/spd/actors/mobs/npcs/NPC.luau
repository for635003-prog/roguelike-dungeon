-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/NPC.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Mob = J.Mob
local NPC = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.NPC", Mob)

function NPC:init()
	Mob.init(self)
	self.HT = 1
	self.HP = self.HT
	self.EXP = 0

	self.alignment = J.Char.Alignment.NEUTRAL
	self.state = self.PASSIVE
end

function NPC:act(): boolean
	if J.Dungeon.level.heroFOV[self.pos] then
		J.Bestiary.setSeen(Class.of(self))
	end

	return Mob.act(self)
end

function NPC:beckon(_cell: number) end

return NPC
