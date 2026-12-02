-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfBlink.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static throwPath is a local of this module.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Runestone = J.Runestone
local StoneOfBlink = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfBlink", Runestone)

local throwPath: any = nil

function StoneOfBlink:init()
	Runestone.init(self)
	self._image = J.ItemSpriteSheet.STONE_BLINK or 0
end

function StoneOfBlink:throwPos(user: any, dst: number): number
	local Ballistica = J.Ballistica
	throwPath = Class.make(Ballistica, user.pos, dst, Ballistica.PROJECTILE)
	return throwPath.collisionPos
end

function StoneOfBlink:onThrow(cell: number)
	if J.Actor.findChar(cell) ~= nil and throwPath.dist >= 1 then
		cell = throwPath.path:get(throwPath.dist - 1)
	end
	throwPath = nil
	Runestone.onThrow(self, cell)
end

function StoneOfBlink:activate(cell: number)
	J.ScrollOfTeleportation.teleportToLocation(J.Item.curUser, cell)
end

return StoneOfBlink
