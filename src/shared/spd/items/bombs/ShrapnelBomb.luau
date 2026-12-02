-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/ShrapnelBomb.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Bomb = J.Bomb
local ShrapnelBomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.ShrapnelBomb", Bomb)

function ShrapnelBomb:init()
	Bomb.init(self)
	self._image = J.ItemSpriteSheet.SHRAPNEL_BOMB or 0
end

function ShrapnelBomb:explodesDestructively(): boolean
	return false
end

function ShrapnelBomb:explosionRange(): number
	return 8
end

function ShrapnelBomb:explode(cell: number)
	Bomb.explode(self, cell)

	local Dungeon = J.Dungeon
	local FOV = J.JArray.new(Dungeon.level:length(), false)
	local c = Dungeon.level:cellToPoint(cell)
	J.ShadowCaster.castShadow(c.x, c.y, Dungeon.level:width(), FOV, Dungeon.level.losBlocking, self:explosionRange())

	local affected = Class.make(J.ArrayList)

	for i = 0, FOV.length - 1 do
		if FOV[i] then
			if Dungeon.level.heroFOV[i] and not Dungeon.level.solid[i] then
				J.CellEmitter.center(i):burst(J.BlastParticle.FACTORY, 5)
			end
			local ch = J.Actor.findChar(i)
			if ch ~= nil then
				affected:add(ch)
			end
		end
	end

	for _, ch in affected do
		--regular bomb damage over an FOV up to 8-range
		local damage = J.Random.NormalIntRange(4 + Dungeon.scalingDepth(), 12 + 3 * Dungeon.scalingDepth())
		damage -= ch:drRoll()
		ch:damage(damage, self)
		if ch == Dungeon.hero and not ch:isAlive() then
			Dungeon.fail(self)
		end
	end
end

function ShrapnelBomb:value(): number
	--prices of ingredients
	return self._quantity * (20 + 50)
end

return ShrapnelBomb
