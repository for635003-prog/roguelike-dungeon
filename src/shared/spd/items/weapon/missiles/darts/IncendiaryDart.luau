-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/IncendiaryDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TippedDart = J.TippedDart
local IncendiaryDart =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.IncendiaryDart", TippedDart)

function IncendiaryDart:init()
	TippedDart.init(self)
	self._image = J.ItemSpriteSheet.INCENDIARY_DART or 0
end

function IncendiaryDart:onThrow(cell: number)
	local Dungeon = J.Dungeon
	local enemy = J.Actor.findChar(cell)
	if (enemy == nil or enemy == J.Item.curUser) and Dungeon.level.flamable[cell] then
		local fire = J.Blob.seed(cell, 4, J.Fire)
		J.GameScene.add(fire)
		self:decrementDurability()
		if self.durability > 0 or self.spawnedForEffect then
			TippedDart.onThrow(self, cell)
		else
			Dungeon.level:drop(Class.make(J.Dart):quantity(1), cell).sprite:drop()
		end
	else
		TippedDart.onThrow(self, cell)
	end
end

function IncendiaryDart:proc(attacker: any, defender: any, damage: number): number
	--when processing charged shot, only burn enemies
	if not self.processingChargedShot or attacker.alignment ~= defender.alignment then
		J.Buff.affect(defender, J.Burning):reignite(defender)
	end
	return TippedDart.proc(self, attacker, defender, damage)
end

return IncendiaryDart
