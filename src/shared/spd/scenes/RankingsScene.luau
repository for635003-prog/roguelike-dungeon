-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/RankingsScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rankings table. The public static Record (a row) is RankingsScene.Record.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local RankingsScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.RankingsScene", PixelScene)

local ROW_HEIGHT_MAX = 20
local ROW_HEIGHT_MIN = 12

local MAX_ROW_WIDTH = 160

local GAP = 4

local Record: any

function RankingsScene:create()
	PixelScene.create(self)

	local Assets, Camera, Messages, Icons = J.Assets, J.Camera, J.Messages, J.Icons
	local Rankings, Window = J.Rankings, J.Window

	J.Music.INSTANCE:playTracks(J.JArray.of(Assets.Music.THEME_1, Assets.Music.THEME_2), J.JArray.of(1, 1), false)

	PixelScene.uiCamera.visible = false

	local w = Camera.main.width
	local h = Camera.main.height
	local insets = self:getCommonInsets()

	local BG = Class.make(J.TitleBackground, w, h)
	self:add(BG)

	w = Jm.toInt(f32(w - f32(insets.left + insets.right)))
	h = Jm.toInt(f32(h - f32(insets.top + insets.bottom)))

	local INSTANCE = Rankings.INSTANCE
	INSTANCE:load()

	local title = Class.make(J.IconTitle, Icons.RANKINGS:get(), Messages.get(self, "title"))
	title:setSize(200, 0)
	title:setPos(
		f32(insets.left + f32(f32(w - title:reqWidth()) / 2)),
		f32(insets.top + f32(f32(20 - title:height()) / 2))
	)
	PixelScene.align(title)
	self:add(title)

	if INSTANCE.records:size() > 0 then
		-- attempts to give each record as much space as possible, ideally as much space as portrait mode
		local rowHeight =
			-- (h - 26) / size is an int division
			J.GameMath.gate(ROW_HEIGHT_MIN, Jm.idiv(h - 26, INSTANCE.records:size()), ROW_HEIGHT_MAX)

		local left = f32(f32(f32(w - math.min(MAX_ROW_WIDTH, w)) / 2) + GAP)
		local top = f32(f32(h - f32(rowHeight * INSTANCE.records:size())) / 2)

		local pos = 0

		for _, rec in INSTANCE.records do
			local row = Class.make(Record, pos, pos == INSTANCE.lastRecord, rec)
			local offset = 0
			if rowHeight <= 14 then
				offset = if pos % 2 == 1 then 5 else -5
			end
			row:setRect(
				f32(f32(insets.left + left) + offset),
				f32(f32(insets.top + top) + f32(pos * rowHeight)),
				f32(w - f32(left * 2)),
				rowHeight
			)
			self:add(row)

			pos += 1
		end

		if INSTANCE.totalNumber >= Rankings.TABLE_SIZE then
			local label = PixelScene.renderTextBlock(8)
			label:hardlight(0xCCCCCC)
			label:setHightlighting(true, Window.SHPX_COLOR)
			label:text(Messages.get(self, "total") .. " _" .. INSTANCE.wonNumber .. "_/" .. INSTANCE.totalNumber)
			self:add(label)

			label:setPos(
				f32(insets.left + f32(f32(w - label:width()) / 2)),
				f32(f32(f32(insets.top + h) - label:height()) - 2 * GAP)
			)
			PixelScene.align(label)
		end
	else
		local noRec = PixelScene.renderTextBlock(Messages.get(self, "no_games"), 8)
		noRec:hardlight(0xCCCCCC)
		noRec:setPos(
			f32(insets.left + f32(f32(w - noRec:width()) / 2)),
			f32(insets.top + f32(f32(h - noRec:height()) / 2))
		)
		PixelScene.align(noRec)
		self:add(noRec)
	end

	local btnExit = Class.make(J.ExitButton)
	btnExit:setPos(f32(f32(Camera.main.width - btnExit:width()) - insets.right), insets.top)
	self:add(btnExit)

	local left = f32(insets.left + (if PixelScene.landscape() and not J.DeviceCompat.isDesktop() then 10 else 0))

	if INSTANCE.latestDaily ~= nil then
		local IconButton = J.IconButton
		local btnDailies = Class.make(IconButton, Icons.CALENDAR:get())
		btnDailies.onClick = function(_b: any)
			J.ShatteredPixelDungeon.scene():addToFront(Class.make(J.WndDailies))
		end
		btnDailies.onPointerUp = function(b: any)
			b._icon:hardlight(0.5, 1, 2)
		end
		btnDailies:icon():hardlight(0.5, 1, 2)
		btnDailies:setRect(left, insets.top, 16, 20)
		left = f32(left + 16)
		self:add(btnDailies)
	end

	local Badges, SPDSettings = J.Badges, J.SPDSettings
	if J.Dungeon.daily then
		self:addToFront(Class.make(J.WndDailies))
	elseif Badges.isUnlocked(Badges.Badge.VICTORY) and not SPDSettings.victoryNagged() then
		SPDSettings.victoryNagged(true)
		self:add(Class.make(J.WndVictoryCongrats))
	end

	self:fadeIn()
end

function RankingsScene:destroy()
	PixelScene.destroy(self)
	-- so that opening daily records does not trigger WndDailies opening on future visits
	J.Dungeon.daily = false
	J.Dungeon.dailyReplay = false
end

function RankingsScene:onBackPressed()
	J.ShatteredPixelDungeon.switchNoFade(J.TitleScene)
end

-- ---------- Record ----------

Record = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.RankingsScene$Record", J.Button)
RankingsScene.Record = Record

local RECORD_GAP = 4

local TEXT_WIN = { [0] = 0xFFFF88, [1] = 0xB2B25F }
local TEXT_LOSE = { [0] = 0xDDDDDD, [1] = 0x888888 }
local FLARE_WIN = 0x888866
local FLARE_LOSE = 0x666666

-- new Record(pos, latest, rec)
function Record:init(pos: number, latest: boolean, rec: any)
	self.flare = nil
	J.Button.init(self)

	local Messages, Icons, ItemSprite, ItemSpriteSheet = J.Messages, J.Icons, J.ItemSprite, J.ItemSpriteSheet
	local position, desc, depth, level = self.position, self.desc, self.depth, self.level
	local shield, steps, classIcon = self.shield, self.steps, self.classIcon

	self.rec = rec

	if latest then
		self.flare = Class.make(J.Flare, 6, 24)
		self.flare.angularSpeed = 90
		self.flare:color(if rec.win then FLARE_WIN else FLARE_LOSE)
		self:addToBack(self.flare)
	end

	if pos ~= J.Rankings.TABLE_SIZE - 1 then
		position:text(tostring(pos + 1))
	else
		position:text(" ")
	end
	position:measure()

	desc:text(Messages.titleCase(rec:desc()))

	local odd = pos % 2

	if rec.win then
		shield:copy(Class.make(ItemSprite, ItemSpriteSheet.AMULET, nil))
		position:hardlight(TEXT_WIN[odd])
		desc:hardlight(TEXT_WIN[odd])
		depth:hardlight(TEXT_WIN[odd])
		level:hardlight(TEXT_WIN[odd])
	else
		position:hardlight(TEXT_LOSE[odd])
		desc:hardlight(TEXT_LOSE[odd])
		depth:hardlight(TEXT_LOSE[odd])
		level:hardlight(TEXT_LOSE[odd])

		if rec.depth ~= 0 then
			depth:text(tostring(rec.depth))
			depth:measure()
			steps:copy(Icons.STAIRS:get())

			self:add(steps)
			self:add(depth)
		end

		if rec.ascending then
			shield:copy(Class.make(ItemSprite, ItemSpriteSheet.AMULET, nil))
			shield:hardlight(0.4, 0.4, 0.7)
		end
	end

	if rec.daily then
		shield:copy(Icons.get(Icons.CALENDAR))
		shield:hardlight(0.5, 1, 2)
	elseif rec.customSeed ~= "" then
		shield:copy(Icons.get(Icons.SEED))
		shield:hardlight(1, 1.5, 0.67)
	end

	if rec.herolevel ~= 0 then
		level:text(tostring(rec.herolevel))
		level:measure()
		self:add(level)
	end

	classIcon:copy(Icons.get(rec.heroClass))
	if rec.heroClass == J.HeroClass.ROGUE then
		-- cloak of shadows needs to be brightened a bit
		classIcon:brightness(2)
	end
end

function Record:createChildren()
	J.Button.createChildren(self)

	local Image, BitmapText = J.Image, J.BitmapText

	self.shield = Class.make(Image, Class.make(J.ItemSprite, J.ItemSpriteSheet.TOMB, nil))
	self:add(self.shield)

	self.position = Class.make(BitmapText, PixelScene.pixelFont)
	self:add(self.position)

	self.desc = PixelScene.renderTextBlock(7)
	self:add(self.desc)

	self.depth = Class.make(BitmapText, PixelScene.pixelFont)

	self.steps = Class.make(Image)

	self.classIcon = Class.make(Image)
	self:add(self.classIcon)

	self.level = Class.make(BitmapText, PixelScene.pixelFont)
end

function Record:layout()
	J.Button.layout(self)

	local x, y, width, height = self.x, self.y, self._width, self._height
	local shield, position, classIcon, level = self.shield, self.position, self.classIcon, self.level
	local steps, depth, desc = self.steps, self.depth, self.desc

	shield.x = f32(x + f32(f32(16 - shield._width) / 2))
	shield.y = f32(y + f32(f32(height - shield._height) / 2))
	PixelScene.align(shield)

	position.x = f32(shield.x + f32(f32(shield._width - f32(position:width())) / 2))
	position.y = f32(f32(shield.y + f32(f32(shield._height - f32(position:height())) / 2)) + 1)
	PixelScene.align(position)

	if self.flare ~= nil then
		self.flare:point(shield:center())
	end

	classIcon.x = f32(f32(f32(x + width) - 16) + f32(f32(16 - f32(classIcon:width())) / 2))
	classIcon.y = f32(shield.y + f32(f32(16 - f32(classIcon:height())) / 2))
	PixelScene.align(classIcon)

	level.x = f32(classIcon.x + f32(f32(classIcon._width - f32(level:width())) / 2))
	level.y = f32(f32(classIcon.y + f32(f32(classIcon._height - f32(level:height())) / 2)) + 1)
	PixelScene.align(level)

	steps.x = f32(f32(f32(x + width) - 32) + f32(f32(16 - f32(steps:width())) / 2))
	steps.y = f32(shield.y + f32(f32(16 - f32(steps:height())) / 2))
	PixelScene.align(steps)

	depth.x = f32(steps.x + f32(f32(steps._width - f32(depth:width())) / 2))
	depth.y = f32(f32(steps.y + f32(f32(steps._height - f32(depth:height())) / 2)) + 1)
	PixelScene.align(depth)

	desc:maxWidth(Jm.toInt(f32(steps.x - f32(f32(x + 16) + RECORD_GAP))))
	desc:setPos(f32(f32(x + 16) + RECORD_GAP), f32(f32(shield.y + f32(f32(shield._height - desc:height()) / 2)) + 1))
	PixelScene.align(desc)
end

-- TODO these elements should have a background or something so they are more clearly buttons
--  (a bit like games in progress)

function Record:onPointerDown()
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
end

function Record:onClick()
	self.parent:add(Class.make(J.WndRanking, self.rec))
end

return RankingsScene
