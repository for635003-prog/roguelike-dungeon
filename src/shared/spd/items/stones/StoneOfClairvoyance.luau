-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfClairvoyance.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Runestone = J.Runestone
local StoneOfClairvoyance =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfClairvoyance", Runestone)

local DIST = 20

function StoneOfClairvoyance:init()
	Runestone.init(self)
	self._image = J.ItemSpriteSheet.STONE_CLAIRVOYANCE or 0
end

function StoneOfClairvoyance:activate(cell: number)
	local Dungeon = J.Dungeon
	local GameScene = J.GameScene
	local c = Dungeon.level:cellToPoint(cell)

	local rounding = J.ShadowCaster.rounding[DIST]

	local left, right
	local curr
	local noticed = false
	for y = math.max(0, c.y - DIST), math.min(Dungeon.level:height() - 1, c.y + DIST) do
		if rounding[math.abs(c.y - y)] < math.abs(c.y - y) then
			left = c.x - rounding[math.abs(c.y - y)]
		else
			left = DIST
			while rounding[left] < rounding[math.abs(c.y - y)] do
				left -= 1
			end
			left = c.x - left
		end
		right = math.min(Dungeon.level:width() - 1, c.x + c.x - left)
		left = math.max(0, left)
		curr = left + y * Dungeon.level:width()
		while curr <= right + y * Dungeon.level:width() do
			GameScene.checkedCell(curr, cell)
			Dungeon.level.mapped[curr] = true

			if Dungeon.level.secret[curr] then
				Dungeon.level:discover(curr)

				if Dungeon.level.heroFOV[curr] then
					GameScene.discoverTile(curr, Dungeon.level.map[curr])
					J.ScrollOfMagicMapping.discover(curr)
					noticed = true
				end
			end
			curr += 1
		end
	end

	local Sample = J.Sample
	if noticed then
		Sample.INSTANCE:play(J.Assets.Sounds.SECRET)
	end

	Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
	GameScene.updateFog()
end

return StoneOfClairvoyance
