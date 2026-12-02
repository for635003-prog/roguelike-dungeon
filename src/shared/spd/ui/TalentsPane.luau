-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/TalentsPane.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- TalentsPane(mode) and TalentsPane(mode, talents) are one init, told apart by the argument count.
-- The nested static class is `TalentsPane.TalentTierPane`; its anonymous IconButton, WndOptions and
-- TalentButtons are objects of those classes with their overrides put on them (docs/PORTING.md
-- section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local ScrollPane = J.ScrollPane
local TalentsPane = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.TalentsPane", ScrollPane)

local TalentTierPane

-- TalentsPane(TalentButton.Mode mode) or TalentsPane(mode, ArrayList<LinkedHashMap<Talent, Integer>>)
function TalentsPane:init(mode: any, ...: any)
	local Dungeon = J.Dungeon
	local talents
	if select("#", ...) == 0 then
		talents = Dungeon.hero.talents
	else
		talents = ...
	end

	ScrollPane.init(self, Class.make(J.Component))
	self.panes = Class.make(J.ArrayList)
	self.separators = Class.make(J.ArrayList)

	local hero = Dungeon.hero
	local Ratmogrify = J.Ratmogrify
	Ratmogrify.useRatroicEnergy = hero ~= nil and Class.isA(hero.armorAbility, Ratmogrify)

	local Talent, Badges, TalentButton = J.Talent, J.Badges, J.TalentButton
	local Badge = Badges.Badge
	local tiersAvailable = 1

	if mode == TalentButton.Mode.INFO then
		if not Badges.isUnlocked(Badge.LEVEL_REACHED_1) then
			tiersAvailable = 1
		elseif not Badges.isUnlocked(Badge.LEVEL_REACHED_2) or not Badges.isUnlocked(Badge.BOSS_SLAIN_2) then
			tiersAvailable = 2
		elseif not Badges.isUnlocked(Badge.BOSS_SLAIN_4) then
			tiersAvailable = 3
		else
			tiersAvailable = Talent.MAX_TALENT_TIERS
		end
	else
		while
			tiersAvailable < Talent.MAX_TALENT_TIERS
			and hero.lvl + 1 >= Talent.tierLevelThresholds[tiersAvailable + 1]
		do
			tiersAvailable += 1
		end
		if tiersAvailable > 2 and hero.subClass == J.HeroSubClass.NONE then
			tiersAvailable = 2
		elseif tiersAvailable > 3 and hero.armorAbility == nil then
			tiersAvailable = 3
		end
	end

	tiersAvailable = math.min(tiersAvailable, talents:size())

	local ColorBlock = J.ColorBlock
	local content = self._content
	for i = 0, math.min(tiersAvailable, talents:size()) - 1 do
		if talents:get(i):isEmpty() then
			continue
		end

		local pane = Class.make(TalentTierPane, talents:get(i), i + 1, mode)
		self.panes:add(pane)
		content:add(pane)

		local sep = Class.make(ColorBlock, 0, 1, 0xFF000000)
		self.separators:add(sep)
		content:add(sep)
	end

	self.sep = Class.make(ColorBlock, 0, 1, 0xFF000000)
	content:add(self.sep)

	self.blocker = Class.make(ColorBlock, 0, 0, 0xFF222222)
	content:add(self.blocker)

	local PixelScene, Messages = J.PixelScene, J.Messages
	if tiersAvailable == 1 then
		self.blockText = PixelScene.renderTextBlock(Messages.get(self, "unlock_tier2"), 6)
		content:add(self.blockText)
	elseif tiersAvailable == 2 then
		self.blockText = PixelScene.renderTextBlock(Messages.get(self, "unlock_tier3"), 6)
		content:add(self.blockText)
	elseif tiersAvailable == 3 then
		self.blockText = PixelScene.renderTextBlock(Messages.get(self, "unlock_tier4"), 6)
		content:add(self.blockText)
	else
		self.blockText = nil
	end

	for i = self.panes:size() - 1, 0, -1 do
		content:bringToFront(self.panes:get(i))
	end
end

function TalentsPane:layout()
	ScrollPane.layout(self)

	local width, height = self._width, self._height
	local panes, separators = self.panes, self.separators
	local top = 0
	for i = 0, panes:size() - 1 do
		top += 2
		panes:get(i):setRect(self.x, top, width, 0)
		top = panes:get(i):bottom()

		local sep = separators:get(i)
		sep.x = 0
		sep.y = top + 2
		sep:size(width, 1)

		top += 3
	end

	local bottom
	local blocker, blockText = self.blocker, self.blockText
	if blockText ~= nil then
		bottom = math.max(height, top + 20)

		blocker.x = 0
		blocker.y = top
		blocker:size(width, bottom - top)

		blockText:maxWidth(Jm.toInt(width))
		blockText:align(J.RenderedTextBlock.CENTER_ALIGN)
		blockText:setPos((width - blockText:width()) / 2, blocker.y + (bottom - blocker.y - blockText:height()) / 2)
	else
		bottom = math.max(height, top)

		blocker.visible = false
	end

	self._content:setSize(width, bottom)
end

-- ---------- TalentTierPane ----------

local Component = J.Component
TalentTierPane = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.TalentsPane$TalentTierPane", Component)
TalentsPane.TalentTierPane = TalentTierPane

local function setupStars(self: any)
	local stars = self.stars
	if not stars:isEmpty() then
		for _, im in stars do
			im:killAndErase()
		end
		stars:clear()
	end

	local Talent, hero, Speck = J.Talent, J.Dungeon.hero, J.Speck
	local tier = self.tier
	local thresholds = Talent.tierLevelThresholds
	local totStars = thresholds[tier + 1] - thresholds[tier] + hero:bonusTalentPoints(tier)
	local openStars = hero:talentPointsAvailable(tier)
	local usedStars = hero:talentPointsSpent(tier)
	for i = 0, totStars - 1 do
		local im = Class.make(Speck):image(Speck.STAR)
		stars:add(im)
		self:add(im)
		if i >= openStars and i < (openStars + usedStars) then
			im:tint(0.75, 0.75, 0.75, 0.9)
		elseif i >= (openStars + usedStars) then
			im:tint(0, 0, 0, 0.9)
		end
	end

	if self._random ~= nil and openStars == 0 then
		self._random:killAndErase()
		self._random:destroy()
		self._random = nil
	end
end

-- the anonymous IconButton that spends a tier's points at random
local function randomButton(pane: any): any
	local Icons, Messages = J.Icons, J.Messages
	local IconButton = J.IconButton
	local random = Class.make(IconButton, Icons.SHUFFLE:get())
	function random.onClick(btn: any)
		IconButton.onClick(btn)
		local WndOptions = J.WndOptions
		J.GameScene.show(
			Class.makeWith(
				WndOptions,
				{
					onSelect = function(wnd: any, index: number)
						WndOptions.onSelect(wnd, index)
						-- safety check to ensure previous UI is still there
						if pane.parent == nil then
							return
						end
						if index == 0 or index == 1 then
							local hero = J.Dungeon.hero
							while hero:talentPointsAvailable(pane.tier) > 0 do
								local button = J.Random.element(pane.buttons)
								if hero:pointsInTalent(button.talent) < button.talent:maxPoints() then
									button:upgradeTalent()
									if index == 1 then
										break
									end
								end
							end
							setupStars(pane)
							pane:layout()
						end
					end,
				},
				Icons.SHUFFLE:get(),
				Messages.get(TalentsPane, "random_title"),
				Messages.get(TalentsPane, "random_sure"),
				Messages.get(TalentsPane, "random_yes"),
				Messages.get(TalentsPane, "random_one"),
				Messages.get(TalentsPane, "random_no")
			)
		)
	end
	function random.update(btn: any)
		if J.Dungeon.hero.lvl >= 3 and J.Statistics.qualifiedForRandomVictoryBadge then
			btn._icon:tint(1, 1, 1, Jm.f32(math.abs(math.cos(1.5 * math.pi * J.Game.timeTotal) / 2)))
		end
		IconButton.update(btn)
	end
	return random
end

function TalentTierPane:init(talents: any, tier: number, mode: any)
	self.stars = Class.make(J.ArrayList)
	self._random = nil
	Component.init(self)

	self.tier = tier

	local PixelScene, Messages, TalentButton = J.PixelScene, J.Messages, J.TalentButton
	self.title = PixelScene.renderTextBlock(Messages.titleCase(Messages.get(TalentsPane, "tier", tier)), 9)
	self.title:hardlight(J.Window.TITLE_COLOR)
	self:add(self.title)

	if mode == TalentButton.Mode.UPGRADE then
		setupStars(self)
		if J.Dungeon.hero:talentPointsAvailable(tier) > 0 then
			self._random = randomButton(self)
			self:add(self._random)
		end
	end

	local pane = self
	self.buttons = Class.make(J.ArrayList)
	for _, talent in talents:keySet() do
		local btn = Class.make(TalentButton, tier, talent, talents:get(talent), mode)
		function btn.upgradeTalent(b: any)
			TalentButton.upgradeTalent(b)
			if b.parent ~= nil then
				setupStars(pane)
				pane:layout()
			end
		end
		self.buttons:add(btn)
		self:add(btn)
	end
end

function TalentTierPane:layout()
	Component.layout(self)

	local PixelScene, Talent, TalentButton = J.PixelScene, J.Talent, J.TalentButton
	local tier, title, stars, buttons = self.tier, self.title, self.stars, self.buttons
	local x, y, width = self.x, self.y, self._width
	local thresholds = Talent.tierLevelThresholds
	local regStars = thresholds[tier + 1] - thresholds[tier]

	local titleWidth = title:width()
	titleWidth = Jm.f32(titleWidth + 2 + math.min(stars:size(), regStars) * 6)
	title:setPos(Jm.f32(x + Jm.f32(Jm.f32(width - titleWidth) / 2)), y)

	-- the positions are Java floats: align rounds them, so a double can land on the other side
	local f32 = Jm.f32
	local left = f32(f32(title:right()) + 2)

	local starTop = f32(title:top())
	if regStars < stars:size() then
		starTop = f32(starTop - 2)
	end

	for _, star in stars do
		star.x = left
		star.y = starTop
		PixelScene.align(star)
		left = f32(left + 6)
		regStars -= 1
		if regStars == 0 then
			starTop = f32(starTop + 6)
			left = f32(f32(title:right()) + 2)
		end
	end

	if self._random ~= nil then
		self._random:setRect(width - 16, y - 2, 16, 14)
	end

	local gap = Jm.f32((width - buttons:size() * TalentButton.WIDTH) / (buttons:size() + 1))
	left = f32(x + gap)
	for _, btn in buttons do
		btn:setPos(left, f32(f32(title:bottom()) + 4))
		PixelScene.align(btn)
		left = f32(f32(left + btn:width()) + gap)
	end

	self._height = f32(buttons:get(0):bottom() - y)
end

return TalentsPane
