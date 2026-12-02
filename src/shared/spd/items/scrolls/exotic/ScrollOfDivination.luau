-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfDivination.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private inner window WndDivination (a non-static inner class extending Window) is
-- `ScrollOfDivination.WndDivination`, marked Class.inner and made with its scroll first (Java's
-- ScrollOfDivination.this); the class is made by the static initializer, as Window is not this
-- module's superclass.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticScroll = J.ExoticScroll
local ScrollOfDivination =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfDivination", ExoticScroll)

function ScrollOfDivination:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_DIVINATE
end

function ScrollOfDivination:doRead()
	local curUser = J.Item.curUser
	local Random = J.Random
	local Item = J.Item
	local JArray = J.JArray

	self:detach(curUser.belongings.backpack)
	curUser.sprite.parent:add(Class.make(J.Identification, curUser.sprite:center():offset(0, -16)))

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)

	local potions = J.Potion.getUnknown()
	local scrolls = J.Scroll.getUnknown()
	local rings = J.Ring.getUnknown()

	local total = potions:size() + scrolls:size() + rings:size()

	local IDed = Class.make(J.ArrayList)
	local left = 4

	local baseProbs = JArray.of(3, 3, 3)
	local probs = JArray.clone(baseProbs)

	while left > 0 and total > 0 do
		local pick = Random.chances(probs)
		if pick == 0 then
			if potions:isEmpty() then
				probs[0] = 0
				continue
			end
			probs[0] -= 1
			local p = Item.newInstance(Random.element(potions))
			p:identify()
			IDed:add(p)
			potions:remove(Class.of(p))
		elseif pick == 1 then
			if scrolls:isEmpty() then
				probs[1] = 0
				continue
			end
			probs[1] -= 1
			local s = Item.newInstance(Random.element(scrolls))
			s:identify()
			IDed:add(s)
			scrolls:remove(Class.of(s))
		elseif pick == 2 then
			if rings:isEmpty() then
				probs[2] = 0
				continue
			end
			probs[2] -= 1
			local r = Item.newInstance(Random.element(rings))
			r:setKnown()
			IDed:add(r)
			rings:remove(Class.of(r))
		else
			probs = JArray.clone(baseProbs)
			continue
		end
		left -= 1
		total -= 1
	end

	if left == 4 then
		J.GLog.n(J.Messages.get(self, "nothing_left"))
	else
		J.GameScene.show(Class.make(ScrollOfDivination.WndDivination, self, IDed))
	end

	self:readAnimation()
	self:identify()
end

-- ---------- WndDivination ----------

function ScrollOfDivination.__clinit()
	local Window = J.Window
	local WndDivination = Class.inner(
		Class.new(
			"com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfDivination$WndDivination",
			Window
		)
	)
	ScrollOfDivination.WndDivination = WndDivination

	WndDivination.WIDTH = 120

	function WndDivination:init(outer: any, IDed: any)
		Window.init(self)
		self.outer = outer
		local Messages = J.Messages
		local IconTitle = J.IconTitle
		local WIDTH = WndDivination.WIDTH

		local cur = Class.make(
			IconTitle,
			Class.make(J.ItemSprite, outer),
			Messages.titleCase(Messages.get(ScrollOfDivination, "name"))
		)
		cur:setRect(0, 0, WIDTH, 0)
		self:add(cur)

		local msg = J.PixelScene.renderTextBlock(Messages.get(self, "desc"), 6)
		msg:maxWidth(120)
		msg:setPos(0, cur:bottom() + 2)
		self:add(msg)

		local pos = msg:bottom() + 10

		for _, i in IDed do
			cur = Class.make(IconTitle, i)
			cur:setRect(0, pos, WIDTH, 0)
			self:add(cur)
			pos = cur:bottom() + 2
		end

		self:resize(WIDTH, J.Jm.toInt(pos))
	end
end

return ScrollOfDivination
