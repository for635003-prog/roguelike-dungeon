-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndVictoryCongrats.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `Icons.X.get()` is `Icons.get(Icons.X)`. The int `height` grows by float sums as Java's compound
-- assignment does: the sum in floats, then cut to an int.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndVictoryCongrats = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndVictoryCongrats", Window)
-- public WndVictoryCongrats(): PixelScene.restoreWindows can make it again
WndVictoryCongrats.__publicNoArgInit = true

function WndVictoryCongrats:init()
	Window.init(self)

	local PixelScene, Messages, Icons, RedButton = J.PixelScene, J.Messages, J.Icons, J.RedButton
	local ItemSprite, ItemSpriteSheet = J.ItemSprite, J.ItemSpriteSheet
	local wnd = self

	local width = if PixelScene.landscape() then 180 else 120
	local height = 0

	local title = Class.make(J.IconTitle, Class.make(ItemSprite, ItemSpriteSheet.AMULET), Messages.get(self, "title"))
	title:setRect(0, 0, width, 0)
	self:add(title)

	local text = PixelScene.renderTextBlock(Messages.get(self, "start_text"), 6)
	text:maxWidth(width)
	text:setPos(0, title:bottom() + 4)
	self:add(text)

	height = Jm.toInt(f32(text:bottom())) + 6

	local chalImg = Icons.get(Icons.CHALLENGE_COLOR)
	chalImg.y = height
	chalImg.x = f32((16 - chalImg:width()) / 2)
	PixelScene.align(chalImg)
	self:add(chalImg)

	local chalTxt = PixelScene.renderTextBlock(Messages.get(self, "challenges"), 6)
	chalTxt:maxWidth(width - 16)
	chalTxt:setPos(16, height)
	self:add(chalTxt)

	if chalTxt:height() > chalImg:height() then
		chalImg.y = f32(chalImg.y + f32(chalTxt:height() - chalImg:height()) / 2)
		PixelScene.align(chalImg)
	end

	height = Jm.toInt(f32(height + f32(math.max(chalImg:height(), chalTxt:height()) + 6)))

	local seedImg = Class.make(ItemSprite, ItemSpriteSheet.SEED_SUNGRASS)
	seedImg.y = height
	seedImg.x = f32((16 - seedImg:width()) / 2)
	PixelScene.align(seedImg)
	self:add(seedImg)

	local seedTxt = PixelScene.renderTextBlock(Messages.get(self, "custom_seeds"), 6)
	seedTxt:maxWidth(width - 16)
	seedTxt:setPos(16, height)
	self:add(seedTxt)

	if seedTxt:height() > seedImg:height() then
		seedImg.y = f32(seedImg.y + f32(seedTxt:height() - seedImg:height()) / 2)
		PixelScene.align(seedImg)
	end

	height = Jm.toInt(f32(height + f32(math.max(seedImg:height(), seedTxt:height()) + 6)))

	local dailyImg = Icons.get(Icons.CALENDAR)
	dailyImg:hardlight(0.5, 1, 2)
	dailyImg.y = height
	dailyImg.x = f32((16 - dailyImg:width()) / 2)
	PixelScene.align(dailyImg)
	self:add(dailyImg)

	local dailyTxt = PixelScene.renderTextBlock(Messages.get(self, "dailies"), 6)
	dailyTxt:maxWidth(width - 16)
	dailyTxt:setPos(16, height)
	self:add(dailyTxt)

	if dailyTxt:height() > dailyImg:height() then
		dailyImg.y = f32(dailyImg.y + f32(dailyTxt:height() - dailyImg:height()) / 2)
		PixelScene.align(dailyImg)
	end

	height = Jm.toInt(f32(height + f32(math.max(dailyImg:height(), dailyTxt:height()) + 6)))

	-- this game asks for no support: the thanks alone, and Close takes the support button's place
	-- too (src/shared/Rebrand; docs/PORTING.md section 9)
	local rebrand = J.Rebrand.ON

	local finalTxt = PixelScene.renderTextBlock(
		if rebrand
			then Messages.get(self, "thank_you")
			else Messages.get(self, "thank_you") .. " " .. Messages.get(self, "support_prompt"),
		6
	)
	finalTxt:maxWidth(width)
	finalTxt:setPos(0, height)
	self:add(finalTxt)

	height = Jm.toInt(f32(finalTxt:bottom())) + 4

	local btnSupport = nil
	if not rebrand then
		btnSupport = Class.make(RedButton, Messages.get(self, "support"))
		function btnSupport.onClick(_btn: any)
			J.ShatteredPixelDungeon.switchScene(J.SupporterScene)
		end
		btnSupport:icon(Icons.get(Icons.GOLD))
		btnSupport:setRect(0, height, Jm.idiv(width, 2), 18)
		self:add(btnSupport)
	end

	local btnClose = Class.make(RedButton, Messages.get(self, "close"))
	function btnClose.onClick(_btn: any)
		wnd:hide()
	end
	btnClose:icon(Icons.get(Icons.EXIT))
	if btnSupport ~= nil then
		btnClose:setRect(btnSupport:right() + 1, height, Jm.idiv(width, 2) - 1, 18)
	else
		btnClose:setRect(0, height, width, 18)
	end
	self:add(btnClose)

	self:resize(width, Jm.toInt(f32(btnClose:bottom())))
end

function WndVictoryCongrats:onBackPressed()
	--do nothing
end

return WndVictoryCongrats
