-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/PotionOfPurity.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static affectedBlobs is a local of this module, set by every new potion as the
-- original's instance initializer sets it.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Potion = J.Potion
local PotionOfPurity = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfPurity", Potion)

local DISTANCE = 3

local affectedBlobs: any = nil

function PotionOfPurity:init()
	Potion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_PURITY

	local BlobImmunity = J.BlobImmunity
	affectedBlobs = if false
		then Class.make(J.ArrayList)
		else Class.make(J.ArrayList, Class.make(BlobImmunity):immunities())
end

function PotionOfPurity:shatter(cell: number)
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), DISTANCE)

	local blobs = Class.make(J.ArrayList)
	for _, c in affectedBlobs do
		local b = Dungeon.level.blobs:get(c)
		if b ~= nil and b.volume > 0 then
			blobs:add(b)
		end
	end

	local CellEmitter = J.CellEmitter
	local Speck = J.Speck
	for i = 0, Dungeon.level:length() - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			for _, blob in blobs do
				blob:clear(i)
			end

			if Dungeon.level.heroFOV[i] then
				CellEmitter.get(i):burst(Speck.factory(Speck.DISCOVER), 2)
			end
		end
	end

	self:splash(cell)
	if Dungeon.level.heroFOV[cell] then
		J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)

		self:identify()
		J.GLog.i(J.Messages.get(self, "freshness"))
	end
end

function PotionOfPurity:apply(hero: any)
	J.GLog.w(J.Messages.get(self, "protected"))
	local BlobImmunity = J.BlobImmunity
	J.Buff.prolong(hero, BlobImmunity, BlobImmunity.DURATION)
	local SpellSprite = J.SpellSprite
	SpellSprite.show(hero, SpellSprite.PURITY)
	self:identify()
end

function PotionOfPurity:value(): number
	return if self:isKnown() then 40 * self._quantity else Potion.value(self)
end

return PotionOfPurity
