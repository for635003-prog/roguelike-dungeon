-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/ItemSlot.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `item` shares its name with item(Item) (and InventorySlot's item()): it is `_item`
-- (docs/PORTING.md section 9). The virtual items (CHEST, TOMB, ...) are anonymous Item subclasses
-- in the original: Items with image and name assigned, made by __clinit. ItemSprite's
-- visible(boolean) is `visible_` (section 9). `new ItemSlot()` and `new ItemSlot(Item)` are one init.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Button = J.Button
local ItemSlot = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ItemSlot", Button)

ItemSlot.DEGRADED = 0xFF4444
ItemSlot.UPGRADED = 0x44FF44
ItemSlot.FADED = 0x999999
ItemSlot.WARNING = 0xFF8800
ItemSlot.ENHANCED = 0x3399FF
ItemSlot.MASTERED = 0xFFFF44
ItemSlot.CURSE_INFUSED = 0x8800FF

local ENABLED = 1.0
local DISABLED = 0.3

local TXT_STRENGTH = ":%d"
local TXT_TYPICAL_STR = "%d?"

local TXT_LEVEL = "%+d"

-- Special "virtual items"
local function virtual(image: string, key: string): any
	local item = Class.make(J.Item)
	function item.image(_self: any): number
		return J.ItemSpriteSheet[image]
	end
	function item.name(_self: any): string
		return J.Messages.get(J.Heap, key)
	end
	return item
end

function ItemSlot.__clinit()
	ItemSlot.CHEST = virtual("CHEST", "chest")
	ItemSlot.LOCKED_CHEST = virtual("LOCKED_CHEST", "locked_chest")
	ItemSlot.CRYSTAL_CHEST = virtual("CRYSTAL_CHEST", "crystal_chest")
	ItemSlot.TOMB = virtual("TOMB", "tomb")
	ItemSlot.SKELETON = virtual("BONES", "skeleton")
	ItemSlot.REMAINS = virtual("REMAINS", "remains")
end

-- new ItemSlot() or new ItemSlot(Item item): the second calls item(item) even for a null item
-- (WndBag's empty cells), which hides the texts; told apart by the argument count
function ItemSlot:init(...: any)
	self.itemIcon = nil
	self._item = nil
	Button.init(self)
	self.margin = Class.make(J.Rect)
	self.sprite:visible_(false)
	self:enable(false)
	if select("#", ...) > 0 then
		self:item((...))
	end
end

function ItemSlot:createChildren()
	Button.createChildren(self)

	local BitmapText, PixelScene = J.BitmapText, J.PixelScene
	self.sprite = Class.make(J.ItemSprite)
	self:add(self.sprite)

	self.status = Class.make(BitmapText, PixelScene.pixelFont)
	self:add(self.status)

	self.extra = Class.make(BitmapText, PixelScene.pixelFont)
	self:add(self.extra)

	self.level = Class.make(BitmapText, PixelScene.pixelFont)
	self:add(self.level)
end

function ItemSlot:layout()
	Button.layout(self)

	local margin = self.margin
	local PixelScene = J.PixelScene
	local x, y, width, height = self.x, self.y, self._width, self._height
	local sprite, status, extra, level, itemIcon = self.sprite, self.status, self.extra, self.level, self.itemIcon

	sprite.x = x + margin.left + (width - sprite._width - (margin.left + margin.right)) / 2
	sprite.y = y + margin.top + (height - sprite._height - (margin.top + margin.bottom)) / 2
	PixelScene.align(sprite)

	if status ~= nil then
		status:measure()
		if status._width > width - (margin.left + margin.right) then
			status.scale:set(PixelScene.align(J.Jm.f32(0.8)))
		else
			status.scale:set(1)
		end
		status.x = x + margin.left
		status.y = y + margin.top
		PixelScene.align(status)
	end

	if extra ~= nil then
		extra.x = x + (width - extra:width()) - margin.right
		extra.y = y + margin.top
		PixelScene.align(extra)

		if (status:width() + extra:width()) > width then
			extra.visible = false
		elseif self._item ~= nil then
			extra.visible = true
		end
	end

	if itemIcon ~= nil then
		local SIZE = J.ItemSpriteSheet.Icons.SIZE
		-- center the icon slightly if there is enough room
		if width >= 24 or height >= 24 then
			itemIcon.x = x + width - (SIZE + itemIcon:width()) / 2 - margin.right
			itemIcon.y = y + (SIZE - itemIcon._height) / 2 + margin.top
		else
			itemIcon.x = x + width - itemIcon:width() - margin.right
			itemIcon.y = y + margin.top
		end
		PixelScene.align(itemIcon)
	end

	if level ~= nil then
		level.x = x + (width - level:width()) - margin.right
		level.y = y + (height - level:baseLine() - 1) - margin.bottom
		PixelScene.align(level)
	end
end

function ItemSlot:alpha(value: number)
	if not self.active then
		value *= 0.3
	end
	if self.sprite ~= nil then
		self.sprite:alpha(value)
	end
	if self.extra ~= nil then
		self.extra:alpha(value)
	end
	if self.status ~= nil then
		self.status:alpha(value)
	end
	if self.itemIcon ~= nil then
		self.itemIcon:alpha(value)
	end
	if self.level ~= nil then
		self.level:alpha(value)
	end
end

function ItemSlot:clear()
	self:item(nil)
	self:enable(true)
	self.sprite:visible_(true)
	self.sprite:view(J.ItemSpriteSheet.SOMETHING, nil)
	self:layout()
end

function ItemSlot:item(item: any)
	if self._item == item then
		if item ~= nil then
			self.sprite:view(item)
		end
		self:updateText()
		return
	end

	self._item = item

	if item == nil then
		self:enable(false)
		self.sprite:visible_(false)

		self:updateText()
	else
		self:enable(true)
		self.sprite:visible_(true)

		self.sprite:view(item)
		self:updateText()
	end
end

function ItemSlot:updateText()
	if self.itemIcon ~= nil then
		self:remove(self.itemIcon)
		self.itemIcon = nil
	end

	local item = self._item
	local status, extra, level = self.status, self.extra, self.level
	if item == nil then
		status.visible = false
		extra.visible = false
		level.visible = false
		return
	else
		status.visible = true
		extra.visible = true
		level.visible = true
	end

	local Messages = J.Messages
	status:text(item:status())

	-- thrown weapons on their last use show quantity in orange, unless they are single-use
	if
		Class.isA(item, J.MissileWeapon)
		and item:durabilityLeft() <= 50
		and item:durabilityLeft() <= item:durabilityPerUse()
	then
		status:hardlight(ItemSlot.WARNING)
	else
		status:resetColor()
	end

	local Weapon, Armor = J.Weapon, J.Armor
	if item.icon ~= -1 and (item:isIdentified() or (Class.isA(item, J.Ring) and item:isKnown())) then
		extra:text(nil)

		local itemIcon = Class.make(J.Image, J.Assets.Sprites.ITEM_ICONS)
		itemIcon:frame(J.ItemSpriteSheet.Icons.film:get(item.icon))
		self.itemIcon = itemIcon
		self:add(itemIcon)
	elseif Class.isA(item, Weapon) or Class.isA(item, Armor) then
		if item.levelKnown then
			local str = item:STRReq()
			extra:text(Messages.format(TXT_STRENGTH, str))
			local hero = J.Dungeon.hero
			-- selene: allow(if_same_then_else)
			if hero ~= nil and str > hero:STR() then
				extra:hardlight(ItemSlot.DEGRADED)
			elseif Class.isA(item, Weapon) and item.masteryPotionBonus then
				extra:hardlight(ItemSlot.MASTERED)
			elseif Class.isA(item, Armor) and item.masteryPotionBonus then
				extra:hardlight(ItemSlot.MASTERED)
			else
				extra:resetColor()
			end
		else
			local str = item:STRReq(0)
			extra:text(Messages.format(TXT_TYPICAL_STR, str))
			extra:hardlight(ItemSlot.WARNING)
		end
		extra:measure()
	else
		extra:text(nil)
	end

	local trueLvl = item:visiblyUpgraded()
	local buffedLvl = item:buffedVisiblyUpgraded()

	if trueLvl ~= 0 or buffedLvl ~= 0 then
		level:text(Messages.format(TXT_LEVEL, buffedLvl))
		level:measure()
		if trueLvl == buffedLvl or buffedLvl <= 0 then
			if buffedLvl > 0 then
				if
					(Class.isA(item, Weapon) and item.curseInfusionBonus)
					or (Class.isA(item, Armor) and item.curseInfusionBonus)
					or (Class.isA(item, J.Wand) and item.curseInfusionBonus)
				then
					level:hardlight(ItemSlot.CURSE_INFUSED)
				else
					level:hardlight(ItemSlot.UPGRADED)
				end
			else
				level:hardlight(ItemSlot.DEGRADED)
			end
		else
			level:hardlight(if buffedLvl > trueLvl then ItemSlot.ENHANCED else ItemSlot.WARNING)
		end
	else
		level:text(nil)
	end

	self:layout()
end

function ItemSlot:enable(value: boolean)
	self.active = value
	-- reset properties if was pressed
	if not self.active and Button.pressedButton == self then
		self.hotArea:reset()
		Button.pressedButton = nil
		self.clickReady = false
		self:onPointerUp()
	end

	local alpha = if value then ENABLED else DISABLED
	self.sprite:alpha(alpha)
	self.status:alpha(alpha)
	self.extra:alpha(alpha)
	self.level:alpha(alpha)
	if self.itemIcon ~= nil then
		self.itemIcon:alpha(alpha)
	end
end

function ItemSlot:showExtraInfo(show: boolean)
	if show then
		self:add(self.extra)
	else
		self:remove(self.extra)
	end
end

function ItemSlot:textVisible(visible: boolean)
	if visible then
		self:add(self.status)
		self:add(self.extra)
		self:add(self.level)
	else
		self:remove(self.status)
		self:remove(self.extra)
		self:remove(self.level)
	end
end

function ItemSlot:setMargins(left: number, top: number, right: number, bottom: number)
	self.margin:set(left, top, right, bottom)
	self:layout()
end

function ItemSlot:hoverText(): string?
	local item = self._item
	if item ~= nil and item:name() ~= nil then
		return J.Messages.titleCase(item:name())
	else
		return Button.hoverText(self)
	end
end

return ItemSlot
