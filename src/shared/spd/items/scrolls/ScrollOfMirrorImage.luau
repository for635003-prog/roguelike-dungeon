-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfMirrorImage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- spawnImages(hero, nImages) and spawnImages(hero, pos, nImages) are one function: with two
-- arguments the position is the hero's, as the first overload passes it on.
--
-- GameScene.add(Mob) puts the mob on the level (and adds its sprite and actor when a scene is up):
-- without GameScene, Dungeon.level.mobs.add.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Scroll = J.Scroll
local ScrollOfMirrorImage =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfMirrorImage", Scroll)

local NIMAGES = 2

function ScrollOfMirrorImage:init()
	Scroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_MIRRORIMG
end

function ScrollOfMirrorImage:doRead()
	local curUser = J.Item.curUser
	self:detach(curUser.belongings.backpack)
	if ScrollOfMirrorImage.spawnImages(curUser, NIMAGES) > 0 then
		J.GLog.i(J.Messages.get(self, "copies"))
	else
		J.GLog.i(J.Messages.get(self, "no_copies"))
	end
	self:identify()

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)

	self:readAnimation()
end

-- returns the number of images spawned; spawnImages(hero, nImages) and (hero, pos, nImages)
function ScrollOfMirrorImage.spawnImages(hero: any, a: number, b: number?): number
	local pos, nImages
	if b == nil then
		pos, nImages = hero.pos, a
	else
		pos, nImages = a, b
	end

	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local PathFinder = J.PathFinder

	local respawnPoints = Class.make(J.ArrayList)

	for i = 0, PathFinder.NEIGHBOURS9.length - 1 do
		local p = pos + PathFinder.NEIGHBOURS9[i]
		if Actor.findChar(p) == nil and Dungeon.level.passable[p] then
			respawnPoints:add(p)
		end
	end

	local MirrorImage = J.MirrorImage
	local spawned = 0
	while nImages > 0 and respawnPoints:size() > 0 do
		local index = J.Random.index(respawnPoints)

		local mob = Class.make(MirrorImage)
		mob:duplicate(hero)
		J.GameScene.add(mob)
		J.ScrollOfTeleportation.appear(mob, respawnPoints:get(index))

		respawnPoints:removeAt(index)
		nImages -= 1
		spawned += 1
	end

	return spawned
end

function ScrollOfMirrorImage:value(): number
	return if self:isKnown() then 30 * self._quantity else Scroll.value(self)
end

return ScrollOfMirrorImage
