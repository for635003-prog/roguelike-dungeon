-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfAugmentation.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- apply(Weapon, Weapon.Augment) and apply(Armor, Armor.Augment) are one method: the two bodies are
-- the same but for the field's owner.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local InventoryStone = J.InventoryStone
local StoneOfAugmentation =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfAugmentation", InventoryStone)

function StoneOfAugmentation:init()
	InventoryStone.init(self)
	self.preferredBag = J.Belongings.Backpack
	self._image = J.ItemSpriteSheet.STONE_AUGMENTATION or 0
end

function StoneOfAugmentation:usableOnItem(item: any): boolean
	return J.ScrollOfEnchantment.enchantable(item)
end

function StoneOfAugmentation:onItemSelected(item: any)
	J.GameScene.show(Class.make(StoneOfAugmentation.wndAugment(), self, item))
end

-- apply(weapon, augment) and apply(armor, augment)
function StoneOfAugmentation:apply(item: any, augment: any)
	local Item = J.Item
	local curUser = Item.curUser

	item.augment = augment
	self:useAnimation()
	J.ScrollOfUpgrade.upgrade_(curUser)
	if not self.anonymous then
		Item.curItem:detach(curUser.belongings.backpack)
		J.Catalog.countUse(Class.of(self))
		local Talent = J.Talent
		Talent.onRunestoneUsed(curUser, curUser.pos, Class.of(self))
	end
end

function StoneOfAugmentation:value(): number
	return 30 * self._quantity
end

function StoneOfAugmentation:energyVal(): number
	return 5 * self._quantity
end

-- ---------- WndAugment ----------

local WndAugment: any = nil

-- public class WndAugment extends Window, a non-static inner class: made on first use (it loads the
-- interface), its constructor taking the stone first (Java's StoneOfAugmentation.this)
function StoneOfAugmentation.wndAugment(): any
	if WndAugment ~= nil then
		return WndAugment
	end
	local Window = J.Window
	WndAugment = Class.inner(
		Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfAugmentation$WndAugment", Window)
	)
	StoneOfAugmentation.WndAugment = WndAugment

	local WIDTH = 120
	local MARGIN = 2
	local BUTTON_WIDTH = WIDTH - MARGIN * 2
	local BUTTON_HEIGHT = 18

	function WndAugment:init(stone: any, toAugment: any)
		Window.init(self)
		self.stone = stone
		local Messages, PixelScene, RedButton = J.Messages, J.PixelScene, J.RedButton
		local Weapon, Armor = J.Weapon, J.Armor
		local wnd = self

		local titlebar = Class.make(J.IconTitle, toAugment)
		titlebar:setRect(0, 0, WIDTH, 0)
		self:add(titlebar)

		local msg = Messages.get(self, "choice")

		-- the original's two branches add the same text: one condition
		if
			(Class.isA(toAugment, Weapon) and toAugment.augment ~= Weapon.Augment.NONE)
			or (Class.isA(toAugment, Armor) and toAugment.augment ~= Armor.Augment.NONE)
		then
			msg ..= "\n\n" .. Messages.get(self, "already")
		end

		local tfMesage = PixelScene.renderTextBlock(msg, 6)
		tfMesage:maxWidth(WIDTH - MARGIN * 2)
		tfMesage:setPos(MARGIN, f32(titlebar:bottom() + MARGIN))
		self:add(tfMesage)

		local pos = f32(tfMesage:bottom() + MARGIN)

		if Class.isA(toAugment, Weapon) then
			for _, aug in Weapon.Augment.values() do
				if toAugment.augment ~= aug then
					local btnAug = Class.make(RedButton, Messages.get(self, aug:name()))
					function btnAug.onClick(_btn: any)
						wnd:hide()
						stone:apply(toAugment, aug)
					end
					btnAug:setRect(MARGIN, f32(pos + MARGIN), BUTTON_WIDTH, BUTTON_HEIGHT)
					self:add(btnAug)

					pos = btnAug:bottom()
				end
			end
		elseif Class.isA(toAugment, Armor) then
			for _, aug in Armor.Augment.values() do
				if toAugment.augment ~= aug then
					local btnAug = Class.make(RedButton, Messages.get(self, aug:name()))
					function btnAug.onClick(_btn: any)
						wnd:hide()
						stone:apply(toAugment, aug)
					end
					btnAug:setRect(MARGIN, f32(pos + MARGIN), BUTTON_WIDTH, BUTTON_HEIGHT)
					self:add(btnAug)

					pos = btnAug:bottom()
				end
			end
		end

		local btnCancel = Class.make(RedButton, Messages.get(self, "cancel"))
		function btnCancel.onClick(_btn: any)
			wnd:hide()
			stone:activate(J.Item.curUser.pos)
		end
		btnCancel:setRect(MARGIN, f32(pos + MARGIN), BUTTON_WIDTH, BUTTON_HEIGHT)
		self:add(btnCancel)

		self:resize(WIDTH, Jm.toInt(btnCancel:bottom()) + MARGIN)
	end

	function WndAugment:onBackPressed()
		Window.onBackPressed(self)
		self.stone:activate(J.Item.curUser.pos)
	end

	return WndAugment
end

return StoneOfAugmentation
