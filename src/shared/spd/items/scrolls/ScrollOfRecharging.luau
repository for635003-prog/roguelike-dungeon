-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfRecharging.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Scroll = J.Scroll
local ScrollOfRecharging =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfRecharging", Scroll)

function ScrollOfRecharging:init()
	Scroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_RECHARGE
end

function ScrollOfRecharging:doRead()
	local curUser = J.Item.curUser
	self:detach(curUser.belongings.backpack)
	local Recharging = J.Recharging
	J.Buff.affect(curUser, Recharging, Recharging.DURATION)
	ScrollOfRecharging.charge(curUser)

	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.READ)
	Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)

	J.GLog.i(J.Messages.get(self, "surge"))
	local SpellSprite = J.SpellSprite
	SpellSprite.show(curUser, SpellSprite.CHARGE)
	self:identify()

	self:readAnimation()
end

function ScrollOfRecharging.charge(user: any)
	if user.sprite ~= nil then
		local e = user.sprite:centerEmitter()
		if e ~= nil then
			e:burst(J.EnergyParticle.FACTORY, 15)
		end
	end
end

function ScrollOfRecharging:value(): number
	return if self:isKnown() then 30 * self._quantity else Scroll.value(self)
end

return ScrollOfRecharging
