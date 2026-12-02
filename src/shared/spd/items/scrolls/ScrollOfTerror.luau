-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfTerror.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Scroll = J.Scroll
local ScrollOfTerror = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfTerror", Scroll)

function ScrollOfTerror:init()
	Scroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_TERROR
end

function ScrollOfTerror:doRead()
	local curUser = J.Item.curUser
	local Dungeon = J.Dungeon
	local Terror = J.Terror

	self:detach(curUser.belongings.backpack)
	Class.make(J.Flare, 5, 32):color(0xFF0000, true):show(curUser.sprite, 2)
	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)

	local count = 0
	local affected = nil
	for _, mob in Dungeon.level.mobs:toArray() do
		if mob.alignment ~= J.Char.Alignment.ALLY and Dungeon.level.heroFOV[mob.pos] then
			J.Buff.affect(mob, Terror, Terror.DURATION).object = curUser:id()

			if mob:buff(Terror) ~= nil then
				count += 1
				affected = mob
			end
		end
	end

	local GLog = J.GLog
	local Messages = J.Messages
	if count == 0 then
		GLog.i(Messages.get(self, "none"))
	elseif count == 1 then
		GLog.i(Messages.get(self, "one", affected:name()))
	else
		GLog.i(Messages.get(self, "many"))
	end
	self:identify()

	self:readAnimation()
end

function ScrollOfTerror:value(): number
	return if self:isKnown() then 40 * self._quantity else Scroll.value(self)
end

return ScrollOfTerror
