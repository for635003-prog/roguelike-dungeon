-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/CausticSlime.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Slime = J.Slime
local CausticSlime = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CausticSlime", Slime)

function CausticSlime:init()
	Slime.init(self)
	self.spriteClass = J.CausticSlimeSprite

	self._properties:add(J.Char.Property.ACIDIC)
end

function CausticSlime:attackProc(enemy: any, damage: number): number
	if J.Random.Int(2) == 0 then
		local Ooze = J.Ooze
		J.Buff.affect(enemy, Ooze):set(Ooze.DURATION)
		enemy.sprite:burst(0x000000, 5)
	end

	return Slime.attackProc(self, enemy, damage)
end

function CausticSlime:rollToDropLoot()
	local Dungeon = J.Dungeon
	if Dungeon.hero.lvl > self.maxLvl + 2 then
		return
	end

	Slime.rollToDropLoot(self)

	local ofs
	repeat
		ofs = J.PathFinder.NEIGHBOURS8[J.Random.Int(8)]
	until not (Dungeon.level.solid[self.pos + ofs] and not Dungeon.level.passable[self.pos + ofs])
	local GooBlob = J.GooBlob
	Dungeon.level:drop(Class.make(GooBlob), self.pos + ofs).sprite:drop(self.pos)
end

return CausticSlime
