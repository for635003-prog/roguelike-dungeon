-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndGameInProgress.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A save slot's summary with Continue and Erase. `statSlot(String, String)` and `statSlot(String,
-- int)` are one statSlot (an int is written as Integer.toString writes it).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndGameInProgress = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndGameInProgress", Window)

local WIDTH = 120

function WndGameInProgress:init(slot: number)
	Window.init(self)
	self.GAP = 6
	self.pos = 0

	local Messages, Icons, GamesInProgress, SPD = J.Messages, J.Icons, J.GamesInProgress, J.ShatteredPixelDungeon
	local RedButton = J.RedButton

	local info = GamesInProgress.check(slot)

	local className
	if info.subClass ~= J.HeroSubClass.NONE then
		className = info.subClass:title()
	else
		className = info.heroClass:title()
	end

	local title = Class.make(J.IconTitle)
	title:icon(J.HeroSprite.avatar(info.heroClass, info.armorTier))
	title:label(string.upper(Messages.get(self, "title", info.level, className)))
	title:color(Window.TITLE_COLOR)
	title:setRect(0, 0, WIDTH, 0)
	self:add(title)

	if info.challenges > 0 then
		self.GAP -= 2
	end

	self.pos = f32(title:bottom() + self.GAP)

	if info.challenges > 0 then
		local btnChallenges = Class.make(RedButton, Messages.get(self, "challenges"))
		btnChallenges.onClick = function(_b: any)
			J.Game.scene():add(Class.make(J.WndChallenges, info.challenges, false))
		end
		btnChallenges:icon(Icons.get(Icons.CHALLENGE_COLOR))
		local btnW = f32(btnChallenges:reqWidth() + 2)
		btnChallenges:setRect(f32(f32(WIDTH - btnW) / 2), self.pos, btnW, 18)
		self:add(btnChallenges)

		self.pos = f32(btnChallenges:bottom() + self.GAP)
	end

	self.pos = f32(self.pos + self.GAP)

	local strBonus = info.strBonus
	if strBonus > 0 then
		self:statSlot(Messages.get(self, "str"), info.str .. " + " .. strBonus)
	elseif strBonus < 0 then
		self:statSlot(Messages.get(self, "str"), info.str .. " - " .. -strBonus)
	else
		self:statSlot(Messages.get(self, "str"), info.str)
	end
	if info.shld > 0 then
		self:statSlot(Messages.get(self, "health"), info.hp .. "+" .. info.shld .. "/" .. info.ht)
	else
		self:statSlot(Messages.get(self, "health"), info.hp .. "/" .. info.ht)
	end
	self:statSlot(Messages.get(self, "exp"), info.exp .. "/" .. J.Hero.maxExp(info.level))

	self.pos = f32(self.pos + self.GAP)
	self:statSlot(Messages.get(self, "gold"), info.goldCollected)
	self:statSlot(Messages.get(self, "depth"), info.maxDepth)
	if info.daily then
		if info.dailyReplay then
			self:statSlot(Messages.get(self, "replay_for"), "_" .. info.customSeed .. "_")
		else
			self:statSlot(Messages.get(self, "daily_for"), "_" .. info.customSeed .. "_")
		end
	elseif info.customSeed ~= "" then
		self:statSlot(Messages.get(self, "custom_seed"), "_" .. info.customSeed .. "_")
	else
		self:statSlot(Messages.get(self, "dungeon_seed"), J.DungeonSeed.convertToCode(info.seed))
	end

	self.pos = f32(self.pos + self.GAP)

	local cont = Class.make(RedButton, Messages.get(self, "continue"))
	cont.onClick = function(b: any)
		RedButton.onClick(b)

		GamesInProgress.curSlot = slot

		local Dungeon = J.Dungeon
		Dungeon.hero = nil
		Dungeon.daily = false
		Dungeon.dailyReplay = false
		J.ActionIndicator.clearAction()
		J.InterlevelScene.mode = J.InterlevelScene.Mode.CONTINUE
		SPD.switchScene(J.InterlevelScene)
	end

	local erase = Class.make(RedButton, Messages.get(self, "erase"))
	erase.onClick = function(b: any)
		RedButton.onClick(b)

		local wnd = Class.make(
			J.WndOptions,
			Icons.get(Icons.WARNING),
			Messages.get(WndGameInProgress, "erase_warn_title"),
			Messages.get(WndGameInProgress, "erase_warn_body"),
			Messages.get(WndGameInProgress, "erase_warn_yes"),
			Messages.get(WndGameInProgress, "erase_warn_no")
		)
		wnd.onSelect = function(_w: any, index: number)
			if index == 0 then
				J.Dungeon.deleteGame(slot, true)
				SPD.switchNoFade(J.StartScene)
			end
		end
		SPD.scene():add(wnd)
	end

	cont:icon(Icons.get(Icons.ENTER))
	cont:setRect(0, self.pos, WIDTH // 2 - 1, 20)
	self:add(cont)

	erase:icon(Icons.get(Icons.CLOSE))
	erase:setRect(WIDTH // 2 + 1, self.pos, WIDTH // 2 - 1, 20)
	self:add(erase)

	self:resize(WIDTH, Jm.toInt(cont:bottom()) + 1)
end

-- statSlot(String label, String value) and statSlot(String label, int value)
function WndGameInProgress:statSlot(label: string, value: any)
	local PixelScene = J.PixelScene
	if type(value) == "number" then
		value = tostring(value)
	end

	local size = 8
	local txt
	repeat
		txt = PixelScene.renderTextBlock(label, size)
		size -= 1
	until not (txt:width() >= f32(WIDTH * f32(0.55)))
	txt:setPos(0, f32(self.pos + f32(f32(6 - txt:height()) / 2)))
	PixelScene.align(txt)
	self:add(txt)

	size = 8
	repeat
		txt = PixelScene.renderTextBlock(value, size)
		size -= 1
	until not (txt:width() >= f32(WIDTH * f32(0.45)))
	txt:setPos(f32(WIDTH * f32(0.55)), f32(self.pos + f32(f32(6 - txt:height()) / 2)))
	PixelScene.align(txt)
	self:add(txt)

	self.pos = f32(self.pos + f32(self.GAP + txt:height()))
end

return WndGameInProgress
