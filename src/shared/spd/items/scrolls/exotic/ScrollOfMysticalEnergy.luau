-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfMysticalEnergy.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticScroll = J.ExoticScroll
local ScrollOfMysticalEnergy =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfMysticalEnergy", ExoticScroll)

function ScrollOfMysticalEnergy:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_MYSTENRG
end

function ScrollOfMysticalEnergy:doRead()
	local curUser = J.Item.curUser
	self:detach(curUser.belongings.backpack)

	--append buff
	J.Buff.affect(curUser, J.ArtifactRecharge):set(30).ignoreHornOfPlenty = false

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)

	local SpellSprite = J.SpellSprite
	SpellSprite.show(curUser, SpellSprite.CHARGE, 0, 1, 1)
	self:identify()
	J.ScrollOfRecharging.charge(curUser)

	self:readAnimation()
end

return ScrollOfMysticalEnergy
