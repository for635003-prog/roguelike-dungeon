-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/BuffIndicator.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private statics heroInstance and bossInstance are fields of the class; `synchronized`
-- disappears. The removed icons' anonymous AlphaTweener is an AlphaTweener with its updateValues
-- and onComplete assigned (docs/PORTING.md section 3). BuffButton (a private static class) is
-- `BuffIndicator.BuffButton`; its field `icon` is IconButton's `_icon`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local BuffIndicator = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.BuffIndicator", Component)

--transparent icon
BuffIndicator.NONE = 127

--FIXME this is becoming a mess, should do a big cleaning pass on all of these
--and think about tinting options
BuffIndicator.MIND_VISION = 0
BuffIndicator.LEVITATION = 1
BuffIndicator.FIRE = 2
BuffIndicator.POISON = 3
BuffIndicator.PARALYSIS = 4
BuffIndicator.HUNGER = 5
BuffIndicator.STARVATION = 6
BuffIndicator.TIME = 7
BuffIndicator.OOZE = 8
BuffIndicator.AMOK = 9
BuffIndicator.TERROR = 10
BuffIndicator.ROOTS = 11
BuffIndicator.INVISIBLE = 12
BuffIndicator.SHADOWS = 13
BuffIndicator.WEAKNESS = 14
BuffIndicator.FROST = 15
BuffIndicator.BLINDNESS = 16
BuffIndicator.COMBO = 17
BuffIndicator.FURY = 18
BuffIndicator.HERB_HEALING = 19
BuffIndicator.ARMOR = 20
BuffIndicator.HEART = 21
BuffIndicator.LIGHT = 22
BuffIndicator.CRIPPLE = 23
BuffIndicator.BARKSKIN = 24
BuffIndicator.IMMUNITY = 25
BuffIndicator.BLEEDING = 26
BuffIndicator.MARK = 27
BuffIndicator.DEFERRED = 28
BuffIndicator.DROWSY = 29
BuffIndicator.MAGIC_SLEEP = 30
BuffIndicator.THORNS = 31
BuffIndicator.FORESIGHT = 32
BuffIndicator.VERTIGO = 33
BuffIndicator.RECHARGING = 34
BuffIndicator.LOCKED_FLOOR = 35
BuffIndicator.CORRUPT = 36
BuffIndicator.BLESS = 37
BuffIndicator.RAGE = 38
BuffIndicator.SACRIFICE = 39
BuffIndicator.BERSERK = 40
BuffIndicator.HASTE = 41
BuffIndicator.PREPARATION = 42
BuffIndicator.WELL_FED = 43
BuffIndicator.HEALING = 44
BuffIndicator.WEAPON = 45
BuffIndicator.VULNERABLE = 46
BuffIndicator.HEX = 47
BuffIndicator.DEGRADE = 48
BuffIndicator.PINCUSHION = 49
BuffIndicator.UPGRADE = 50
BuffIndicator.MOMENTUM = 51
BuffIndicator.ANKH = 52
BuffIndicator.NOINV = 53
BuffIndicator.TARGETED = 54
BuffIndicator.IMBUE = 55
BuffIndicator.ENDURE = 56
BuffIndicator.INVERT_MARK = 57
BuffIndicator.NATURE_POWER = 58
BuffIndicator.AMULET = 59
BuffIndicator.DUEL_CLEAVE = 60
BuffIndicator.DUEL_GUARD = 61
BuffIndicator.DUEL_SPIN = 62
BuffIndicator.DUEL_EVASIVE = 63
BuffIndicator.DUEL_DANCE = 64
BuffIndicator.DUEL_BRAWL = 65
BuffIndicator.DUEL_XBOW = 66
BuffIndicator.CHALLENGE = 67
BuffIndicator.MONK_ENERGY = 68
BuffIndicator.DUEL_COMBO = 69
BuffIndicator.DAZE = 70
BuffIndicator.DISGUISE = 71
BuffIndicator.WAND = 72
BuffIndicator.HOLY_WEAPON = 73
BuffIndicator.HOLY_ARMOR = 74
BuffIndicator.SPELL_FOOD = 75
BuffIndicator.LIGHT_SHIELD = 76
BuffIndicator.HOLY_SIGHT = 77
BuffIndicator.GLYPH_RECALL = 78
BuffIndicator.ASCEND = 79
BuffIndicator.PROT_AURA = 80
BuffIndicator.ILLUMINATED = 81
BuffIndicator.TRINITY_FORM = 82
BuffIndicator.MANY_POWER = 83
BuffIndicator.SEAL_SHIELD = 84
BuffIndicator.THROWN_WEP = 85

BuffIndicator.SIZE_SMALL = 7
BuffIndicator.SIZE_LARGE = 16

BuffIndicator.heroInstance = nil :: any
BuffIndicator.bossInstance = nil :: any

-- BuffIndicator(Char ch, boolean large)
function BuffIndicator:init(ch: any, large: boolean)
	Component.init(self)
	self.buffButtons = Class.make(J.LinkedHashMap)
	self.needsRefresh = false
	self.ch = nil
	self.large = false

	--in some cases we want to limit some rows but not all by just reducing width
	self.rowWidthLimits = J.JArray.new(9, 0) --0 = no limit

	--sometimes we also need to slightly lower a row, to avoid having to cut off width
	self.rowHeightAdjusts = J.JArray.new(9, 0) --0 = default adjust of 1

	self.buffsHidden = false

	self.maxBuffs = 14 --by default

	self.ch = ch
	self.large = large
	if ch == J.Dungeon.hero then
		BuffIndicator.heroInstance = self
	end
end

function BuffIndicator:destroy()
	Component.destroy(self)

	if self == BuffIndicator.heroInstance then
		BuffIndicator.heroInstance = nil
	end
end

function BuffIndicator:update()
	Component.update(self)
	if self.needsRefresh then
		self.needsRefresh = false
		self:layout()
	end
end

function BuffIndicator:layout()
	local PixelScene = J.PixelScene
	local NONE = BuffIndicator.NONE

	local newBuffs = Class.make(J.ArrayList)
	for _, buff in self.ch:buffs() do
		if buff:icon() ~= NONE then
			newBuffs:add(buff)
		end
	end

	local large = self.large
	local size = if large then BuffIndicator.SIZE_LARGE else BuffIndicator.SIZE_SMALL

	local buffButtons = self.buffButtons
	--remove any icons no longer present
	for _, buff in buffButtons:keySet():toArray() do
		if not newBuffs:contains(buff) then
			local icon = buffButtons:get(buff)._icon
			icon:originToCenter()
			icon:alpha(f32(0.6))
			self:add(icon)
			local tweener = Class.make(J.AlphaTweener, icon, 0, f32(0.6))
			function tweener.updateValues(tw: any, progress: number)
				J.AlphaTweener.updateValues(tw, progress)
				tw.image.scale:set(f32(1 + 5 * progress))
			end
			function tweener.onComplete(tw: any)
				tw.image:killAndErase()
			end
			self:add(tweener)

			buffButtons:get(buff):destroy()
			self:remove(buffButtons:get(buff))
			buffButtons:remove(buff)
		end
	end

	--add new icons
	for _, buff in newBuffs do
		if not buffButtons:containsKey(buff) then
			local icon = Class.make(BuffIndicator.BuffButton, buff, large)
			self:add(icon)
			buffButtons:put(buff, icon)
		end
	end

	--layout
	local row = 1
	local rowTop = 0
	local pos = 0
	local lastIconRight = 0
	local total = 0
	local x, y, width, height = self.x, self.y, self._width, self._height
	for _, icon in buffButtons:values() do
		if total >= self.maxBuffs then
			icon.visible = false
			continue
		end

		icon.visible = true

		--offset is needed to handle adjusting oversized click boxes on multiple rows
		icon.topOffset = if row > 1 and not large then -1 else 0
		icon:updateIcon()
		--button areas are slightly oversized, especially on small buttons
		icon:setRect(x + pos * (size + 1), y + rowTop - icon.topOffset, size + 1, size + (if large then 0 else 5))
		PixelScene.align(icon)

		pos += 1

		lastIconRight = icon:right() - 1

		--if we're out of overall width but have more height, or this row has hits its limit
		if
			(rowTop + 2 * size + 2 <= height and (pos * (size + 1) + size > width))
			or (self.rowWidthLimits[row] ~= 0 and pos * (size + 1) + size > self.rowWidthLimits[row])
		then
			row += 1
			rowTop += size + 1 + self.rowHeightAdjusts[row]
			pos = 0
		end
		total += 1
	end

	self.buffsHidden = false
	--squish buff icons together if there isn't enough room
	local excessWidth = lastIconRight - self:right()
	if excessWidth > 0 then
		--if multiple rows, only compress last row
		local buttons = Class.make(J.ArrayList)
		local lastRowY = PixelScene.align(y + rowTop)
		local i = 1
		for _, button in buffButtons:values() do
			if i > self.maxBuffs then
				button.visible = false
				self.buffsHidden = true
				continue
			end
			if button:top() + button.topOffset == lastRowY then
				buttons:add(button)
			end
			i += 1
		end

		local leftAdjust = f32(excessWidth / (buttons:size() - 1))
		--can't squish by more than 50%
		if leftAdjust >= f32(size * f32(0.48)) then
			leftAdjust = f32(size * 0.5)
		end
		local cumulativeAdjust = f32(leftAdjust * (buttons:size() - 1))

		J.Collections.reverse(buttons)
		for _, icon in buttons do
			icon:setPos(icon:left() - cumulativeAdjust, icon:top())
			icon.visible = icon:right() <= self:right() + 1
			if not icon.visible then
				self.buffsHidden = true
			end
			PixelScene.align(icon)
			self:bringToFront(icon)
			icon:givePointerPriority()
			cumulativeAdjust = f32(cumulativeAdjust - leftAdjust)
		end
	end

	if self == BuffIndicator.heroInstance and buffButtons:size() >= 10 then
		J.Badges.validateManyBuffs()
	end
end

function BuffIndicator:allBuffsVisible(): boolean
	return not self.buffsHidden
end

-- ---------------- BuffButton ----------------

local IconButton = J.IconButton
local BuffButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.BuffIndicator$BuffButton", IconButton)
BuffIndicator.BuffButton = BuffButton

function BuffButton:init(buff: any, large: boolean)
	-- Java's defaults while the super constructor lays the button out (icon() calls layout())
	self.large = false
	self.topOffset = 0
	IconButton.init(self, Class.make(J.BuffIcon, buff, large))
	self.buff = buff
	self.large = large
	self.topOffset = 0

	self:bringToFront(self.grey)
	self:bringToFront(self.text)
end

function BuffButton:createChildren()
	IconButton.createChildren(self)
	self.grey = Class.make(J.Image, J.TextureCache.createSolid(0xCC666666))
	self:add(self.grey)

	self.text = Class.make(J.BitmapText, J.PixelScene.pixelFont)
	self:add(self.text)
end

function BuffButton:updateIcon()
	local buff, icon, grey, text = self.buff, self._icon, self.grey, self.text
	icon:refresh(buff)
	--round up to the nearest pixel if <50% faded, otherwise round down
	if not self.large or #buff:iconTextDisplay() == 0 then
		text.visible = false
		grey.visible = true
		local fadeHeight = f32(J.GameMath.gate(0, buff:iconFadePercent(), 1) * icon:height())
		local zoom = if self:camera() ~= nil then self:camera():zoom() else 1
		if fadeHeight < icon:height() / 2 then
			grey.scale:set(icon:width(), f32(math.ceil(f32(zoom * fadeHeight)) / zoom))
		else
			grey.scale:set(icon:width(), f32(math.floor(f32(zoom * fadeHeight)) / zoom))
		end
	elseif #buff:iconTextDisplay() ~= 0 then
		text.visible = true
		grey.visible = false
		local Buff, CharSprite = J.Buff, J.CharSprite
		if buff.type == Buff.buffType.POSITIVE then
			text:hardlight(CharSprite.POSITIVE)
		elseif buff.type == Buff.buffType.NEGATIVE then
			text:hardlight(CharSprite.NEGATIVE)
		end
		text:alpha(f32(0.7))

		text:text(buff:iconTextDisplay())
		text:measure()
	end
end

function BuffButton:layout()
	IconButton.layout(self)
	local grey, icon, text = self.grey, self._icon, self.text
	local gx = self.x + (if self.large then 0 else 1)
	grey.x, icon.x = gx, gx
	local gy = self.y + (if self.large then 0 else 2) + self.topOffset
	grey.y, icon.y = gy, gy

	local PixelScene = J.PixelScene
	if text._width > self:width() then
		text.scale:set(PixelScene.align(0.5))
	else
		text.scale:set(1)
	end

	text.x = self.x + self:width() - text:width() - 1
	text.y = self.y + self:width() - text:baseLine() - 2
end

function BuffButton:onClick()
	if self.buff:icon() ~= BuffIndicator.NONE then
		J.GameScene.show(Class.make(J.WndInfoBuff, self.buff))
	end
end

function BuffButton:onPointerDown()
	--don't affect buff color
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
end

function BuffButton:onPointerUp()
	--don't affect buff color
end

function BuffButton:hoverText(): string?
	return J.Messages.titleCase(self.buff:name())
end

-- ---------------- statics ----------------

function BuffIndicator.refreshHero()
	if BuffIndicator.heroInstance ~= nil then
		BuffIndicator.heroInstance.needsRefresh = true
	end
end

function BuffIndicator.refreshBoss()
	if BuffIndicator.bossInstance ~= nil then
		BuffIndicator.bossInstance.needsRefresh = true
	end
end

function BuffIndicator.setBossInstance(boss: any)
	BuffIndicator.bossInstance = boss
end

return BuffIndicator
