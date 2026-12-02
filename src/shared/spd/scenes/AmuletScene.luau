-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/AmuletScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The win screen after the Amulet is taken: leave the dungeon (a win) or stay. Staying sets
-- InterlevelScene's mode and switches to it directly (#147).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local AmuletScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.AmuletScene", PixelScene)

local WIDTH = 120
local BTN_HEIGHT = 20
local SMALL_GAP = 2
local LARGE_GAP = 8

AmuletScene.noText = false

function AmuletScene:init()
	PixelScene.init(self)
	self.amulet = nil
	self.inGameScene = true
	self.btnExit = nil
	self.btnStay = nil
	self.timer = 0
end

function AmuletScene:create()
	PixelScene.create(self)

	local Messages, Camera, StyledButton, Chrome = J.Messages, J.Camera, J.StyledButton, J.Chrome

	local text = nil
	if not AmuletScene.noText then
		text = PixelScene.renderTextBlock(Messages.get(self, "text"), 8)
		text:maxWidth(if PixelScene.landscape() then 2 * WIDTH - 4 else WIDTH)
	end

	local amulet = Class.make(J.Image, J.Assets.Sprites.AMULET)
	self.amulet = amulet
	self:add(amulet)

	local btnExit = Class.make(StyledButton, Chrome.Type.GREY_BUTTON_TR, Messages.get(self, "exit"))
	btnExit.onClick = function(_b: any)
		local Dungeon, Game = J.Dungeon, J.Game
		Dungeon.win(J.Amulet)
		Dungeon.deleteGame(J.GamesInProgress.curSlot, true)
		J.Badges.saveGlobal()
		self.btnExit:enable(false)
		self.btnStay:enable(false)

		local Delayer = J.Delayer
		local delay = Class.make(Delayer, 0.1)
		delay.onComplete = function(_d: any)
			if J.BadgeBanner.isShowingBadges() then
				local wait = Class.make(Delayer, 3)
				wait.onComplete = function(_w: any)
					Game.switchScene(J.RankingsScene)
				end
				self:add(wait)
			else
				Game.switchScene(J.RankingsScene)
			end
		end
		self:add(delay)
		local Assets = J.Assets
		J.Music.INSTANCE:playTracks(J.JArray.of(Assets.Music.THEME_2, Assets.Music.THEME_1), J.JArray.of(1, 1), false)
	end
	btnExit:icon(Class.make(J.ItemSprite, J.ItemSpriteSheet.AMULET))
	btnExit:setSize(WIDTH, BTN_HEIGHT)
	self.btnExit = btnExit
	self:add(btnExit)

	local btnStay = Class.make(StyledButton, Chrome.Type.GREY_BUTTON_TR, Messages.get(self, "stay"))
	btnStay.onClick = function(_b: any)
		self:onBackPressed()
		self.btnExit:enable(false)
		self.btnStay:enable(false)
	end
	btnStay:icon(J.Icons.CLOSE:get())
	btnStay:setSize(WIDTH, BTN_HEIGHT)
	self.btnStay = btnStay
	self:add(btnStay)

	local insets = self:getCommonInsets()
	local w = Jm.toInt(f32(f32(Camera.main.width - insets.left) + insets.right))
	local h = Jm.toInt(f32(f32(Camera.main.height - insets.top) + insets.bottom))

	local height
	if AmuletScene.noText then
		height = f32(f32(f32(f32(amulet._height + LARGE_GAP) + btnExit:height()) + SMALL_GAP) + btnStay:height())

		amulet.x = f32(insets.left + f32(f32(w - amulet._width) / 2))
		amulet.y = f32(insets.top + f32(f32(h - height) / 2))
		PixelScene.align(amulet)

		btnExit:setPos(
			f32(insets.left + f32(f32(w - btnExit:width()) / 2)),
			f32(f32(amulet.y + amulet._height) + LARGE_GAP)
		)
		btnStay:setPos(btnExit:left(), f32(btnExit:bottom() + SMALL_GAP))
	else
		height = f32(
			f32(
				f32(f32(f32(f32(amulet._height + LARGE_GAP) + text:height()) + LARGE_GAP) + btnExit:height())
					+ SMALL_GAP
			) + btnStay:height()
		)

		amulet.x = f32(insets.left + f32(f32(w - amulet._width) / 2))
		amulet.y = f32(insets.top + f32(f32(h - height) / 2))
		PixelScene.align(amulet)

		text:setPos(f32(insets.left + f32(f32(w - text:width()) / 2)), f32(f32(amulet.y + amulet._height) + LARGE_GAP))
		PixelScene.align(text)
		self:add(text)

		btnExit:setPos(
			f32(insets.left + f32(f32(w - btnExit:width()) / 2)),
			f32(f32(text:top() + text:height()) + LARGE_GAP)
		)
		btnStay:setPos(btnExit:left(), f32(btnExit:bottom() + SMALL_GAP))
	end

	Class.make(J.Flare, 8, 48):color(0xFFDDBB, true):show(amulet, 0).angularSpeed = 30

	self:fadeIn()
end

function AmuletScene:onBackPressed()
	if self.btnExit:isActive() then
		local InterlevelScene = J.InterlevelScene
		InterlevelScene.mode = InterlevelScene.Mode.CONTINUE
		J.Game.switchScene(InterlevelScene)
	end
end

function AmuletScene:update()
	PixelScene.update(self)

	self.timer = f32(self.timer - J.Game.elapsed)
	if self.timer < 0 then
		self.timer = J.Random.Float(0.5, 5)

		local Speck = J.Speck
		local star = self:recycle(Speck)
		star:reset(0, f32(self.amulet.x + f32(10.5)), f32(self.amulet.y + f32(5.5)), Speck.DISCOVER)
		self:add(star)
	end
end

return AmuletScene
