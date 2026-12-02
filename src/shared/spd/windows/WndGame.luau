-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndGame.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each anonymous RedButton is a RedButton with onClick assigned. `pos += GAP` inside the call is
-- done before it, as Java evaluates it.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Window = J.Window
local WndGame = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndGame", Window)
WndGame.__publicNoArgInit = true

local WIDTH = 120
local BTN_HEIGHT = 20
local GAP = 2

function WndGame:init()
	Window.init(self)
	self.pos = 0

	local Messages, Icons, Dungeon, Game = J.Messages, J.Icons, J.Dungeon, J.Game
	local wnd = self

	-- settings
	local curBtn
	curBtn = Class.make(J.RedButton, Messages.get(self, "settings"))
	curBtn.onClick = function(_btn: any)
		wnd:hide()
		J.GameScene.show(Class.make(J.WndSettings))
	end
	self:addButton(curBtn)
	curBtn:icon(Icons.get(Icons.PREFS))

	-- Challenges window
	if Dungeon.challenges > 0 then
		curBtn = Class.make(J.RedButton, Messages.get(self, "challenges"))
		curBtn.onClick = function(_btn: any)
			wnd:hide()
			J.GameScene.show(Class.make(J.WndChallenges, Dungeon.challenges, false))
		end
		self:addButton(curBtn)
		curBtn:icon(Icons.get(Icons.CHALLENGE_COLOR))
	end

	-- Restart
	if Dungeon.hero == nil or not Dungeon.hero:isAlive() then
		curBtn = Class.make(J.RedButton, Messages.get(self, "start"))
		curBtn.onClick = function(_btn: any)
			-- Roguelike Dungeon: a death that waits for a revive ends first (src/shared/Revive)
			if not J.Revive.settle() then
				return
			end
			local GamesInProgress = J.GamesInProgress
			GamesInProgress.selectedClass = Dungeon.hero.heroClass
			GamesInProgress.curSlot = GamesInProgress.firstEmpty()
			J.ShatteredPixelDungeon.switchScene(J.HeroSelectScene)
		end
		self:addButton(curBtn)
		curBtn:icon(Icons.get(Icons.ENTER))
		curBtn:textColor(Window.TITLE_COLOR)

		curBtn = Class.make(J.RedButton, Messages.get(self, "rankings"))
		curBtn.onClick = function(_btn: any)
			-- Roguelike Dungeon: a death that waits for a revive ends first (src/shared/Revive)
			if not J.Revive.settle() then
				return
			end
			J.InterlevelScene.mode = J.InterlevelScene.Mode.DESCEND
			Game.switchScene(J.RankingsScene)
		end
		self:addButton(curBtn)
		curBtn:icon(Icons.get(Icons.RANKINGS))
	end

	-- Main menu
	curBtn = Class.make(J.RedButton, Messages.get(self, "menu"))
	curBtn.onClick = function(_btn: any)
		-- Roguelike Dungeon: a death that waits for a revive ends first (src/shared/Revive)
		if not J.Revive.settle() then
			return
		end
		local ok, err = pcall(Dungeon.saveAll)
		if not ok then
			if J.Jm.catches(err, "IOException") then
				J.ShatteredPixelDungeon.reportException(err)
			else
				error(err, 0)
			end
		end
		Game.switchScene(J.TitleScene)
	end
	self:addButton(curBtn)
	curBtn:icon(Icons.get(Icons.DISPLAY))
	if J.SPDSettings.intro() then
		curBtn:enable(false)
	end

	self:resize(WIDTH, self.pos)
end

function WndGame:addButton(btn: any)
	self:add(btn)
	local y = 0
	if self.pos > 0 then
		self.pos += GAP
		y = self.pos
	end
	btn:setRect(0, y, WIDTH, BTN_HEIGHT)
	self.pos += BTN_HEIGHT
end

function WndGame:addButtons(btn1: any, btn2: any)
	self:add(btn1)
	local y = 0
	if self.pos > 0 then
		self.pos += GAP
		y = self.pos
	end
	btn1:setRect(0, y, (WIDTH - GAP) / 2, BTN_HEIGHT)
	self:add(btn2)
	btn2:setRect(btn1:right() + GAP, btn1:top(), WIDTH - btn1:right() - GAP, BTN_HEIGHT)
	self.pos += BTN_HEIGHT
end

return WndGame
