-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfMagicMapping.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Scroll = J.Scroll
local ScrollOfMagicMapping =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfMagicMapping", Scroll)

function ScrollOfMagicMapping:init()
	Scroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_MAGICMAP
end

function ScrollOfMagicMapping:doRead()
	local curUser = J.Item.curUser
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local GameScene = J.GameScene
	local Sample = J.Sample

	self:detach(curUser.belongings.backpack)
	local length = Dungeon.level:length()
	local map = Dungeon.level.map
	local mapped = Dungeon.level.mapped
	local discoverable = Dungeon.level.discoverable

	local noticed = false

	for i = 0, length - 1 do
		local terr = map[i]

		if discoverable[i] then
			mapped[i] = true
			if bit32.band(Terrain.flags[terr], Terrain.SECRET) ~= 0 then
				Dungeon.level:discover(i)

				if Dungeon.level.heroFOV[i] then
					GameScene.discoverTile(i, terr)
					ScrollOfMagicMapping.discover(i)

					noticed = true
				end
			end
		end
	end
	GameScene.updateFog()

	J.GLog.i(J.Messages.get(self, "layout"))
	if noticed then
		Sample.INSTANCE:play(J.Assets.Sounds.SECRET)
	end

	local SpellSprite = J.SpellSprite
	SpellSprite.show(curUser, SpellSprite.MAP)
	Sample.INSTANCE:play(J.Assets.Sounds.READ)

	self:identify()

	self:readAnimation()
end

function ScrollOfMagicMapping:value(): number
	return if self:isKnown() then 40 * self._quantity else Scroll.value(self)
end

function ScrollOfMagicMapping.discover(cell: number)
	local Speck = J.Speck
	J.CellEmitter.get(cell):start(Speck.factory(Speck.DISCOVER), J.Jm.f32(0.1), 4)
end

return ScrollOfMagicMapping
