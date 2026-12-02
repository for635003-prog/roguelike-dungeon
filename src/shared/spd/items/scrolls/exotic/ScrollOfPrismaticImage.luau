-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfPrismaticImage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticScroll = J.ExoticScroll
local ScrollOfPrismaticImage =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfPrismaticImage", ExoticScroll)

function ScrollOfPrismaticImage:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_PRISIMG
end

function ScrollOfPrismaticImage:doRead()
	local curUser = J.Item.curUser
	local Dungeon = J.Dungeon
	local PrismaticImage = J.PrismaticImage
	self:detach(curUser.belongings.backpack)

	local found = false
	for _, m in Dungeon.level.mobs:toArray() do
		if Class.isA(m, PrismaticImage) then
			found = true
			m.HP = m.HT
			m.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(m.HT), J.FloatingText.HEALING)
		end
	end

	if not found then
		if Class.isA(J.Stasis.getStasisAlly(), PrismaticImage) then
			found = true
			J.Stasis.getStasisAlly().HP = J.Stasis.getStasisAlly().HT
		end
	end

	if not found then
		local PrismaticGuard = J.PrismaticGuard
		J.Buff.affect(curUser, PrismaticGuard):set(PrismaticGuard.maxHP(curUser))
	end

	self:identify()

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)

	self:readAnimation()
end

return ScrollOfPrismaticImage
