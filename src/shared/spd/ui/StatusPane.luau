-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/StatusPane.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The two hero buttons are anonymous Buttons (Class.makeWith, docs/PORTING.md section 3). The field
-- `Dot` keeps the original's name.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local StatusPane = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.StatusPane", Component)

StatusPane.talentBlink = 0

StatusPane.FLASH_RATE = f32(math.pi * 1.5) --1.5 blinks per second

--potentially extends the hero portrait space to avoid some cutouts
StatusPane.heroPaneExtraWidth = 0

--potentially shrinks and/or repositions the hp bar to avoid some cutouts
StatusPane.hpBarMaxWidth = 50

--potentially adjusts the row(s) of the the buff indicator to avoid some cutouts
StatusPane.buffBarRowMaxWidths = nil :: any
StatusPane.buffBarRowAdjusts = nil :: any

local warningColors: any = nil

-- the hero buttons' shared overrides: a click sound and the pane brightened while pressed, the
-- hero window on a click
local function heroButton(pane: any, extra: { [string]: any }?): any
	local methods: { [string]: any } = {
		onPointerDown = function(_button: any)
			J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
			pane.bg:brightness(f32(1.2))
			pane.heroPaneCutout:brightness(f32(1.2))
		end,
		onPointerUp = function(_button: any)
			pane.bg:resetColor()
			pane.heroPaneCutout:resetColor()
		end,
		onClick = function(_button: any)
			J.Camera.main:panTo(J.Dungeon.hero.sprite:center(), 5)
			J.GameScene.show(Class.make(J.WndHero))
		end,
	}
	if extra then
		for k, v in extra do
			methods[k] = v
		end
	end
	return Class.makeWith(J.Button, methods)
end

function StatusPane:init(large: boolean)
	Component.init(self)
	self.warning = 0
	self.lastTier = 0
	self.lastLvl = -1
	self.oldHP = 0
	self.oldShield = 0
	self.oldMax = 0

	local Image, NinePatch, BitmapText, PixelScene = J.Image, J.NinePatch, J.BitmapText, J.PixelScene
	local Dungeon = J.Dungeon
	local asset = J.Assets.Interfaces.STATUS

	self.large = large

	if large then
		self.bg = Class.make(NinePatch, asset, 0, 64, 41, 39, 33, 0, 4, 0)
	else
		self.bg = Class.make(NinePatch, asset, 0, 0, 82, 38, 32, 0, 5, 0)
	end
	self:add(self.bg)

	self.heroPaneCutout = Class.make(NinePatch, asset, 0, 0, 5, 36, 4, 0, 0, 0)
	self.heroPaneCutout.visible = false
	self:add(self.heroPaneCutout)

	self.hpCutout = Class.make(Image, asset, 90, 0, 12, 9)
	self.hpCutout.visible = false
	self:add(self.hpCutout)

	self.heroInfo = heroButton(self, {
		keyAction = function(_button: any): any
			return J.SPDAction.HERO_INFO
		end,
		hoverText = function(_button: any): string?
			local Messages = J.Messages
			return Messages.titleCase(Messages.get(J.WndKeyBindings, "hero_info"))
		end,
	})
	self:add(self.heroInfo)

	self.avatar = J.HeroSprite.avatar(Dungeon.hero)
	self:add(self.avatar)

	StatusPane.talentBlink = 0

	self.compass =
		Class.make(J.Compass, if J.Statistics.amuletObtained then Dungeon.level:entrance() else Dungeon.level:exit())
	self:add(self.compass)

	if large then
		self.shieldHP = Class.make(Image, asset, 0, 112, 128, 9)
	else
		self.shieldHP = Class.make(Image, asset, 0, 44, 50, 4)
	end
	self:add(self.shieldHP)

	if large then
		self.hp = Class.make(Image, asset, 0, 103, 128, 9)
	else
		self.hp = Class.make(Image, asset, 0, 40, 50, 4)
	end
	self:add(self.hp)

	if large then
		self.Dot = Class.make(Image, asset, 0, 103, 128, 9)
	else
		self.Dot = Class.make(Image, asset, 0, 40, 50, 4)
	end
	self.Dot:hardlight(0, 0, 0)
	self.Dot:alpha(f32(0.25))
	self:add(self.Dot)

	self.hpText = Class.make(BitmapText, PixelScene.pixelFont)
	self.hpText:alpha(f32(0.6))
	self:add(self.hpText)

	self.heroInfoOnBar = heroButton(self)
	self:add(self.heroInfoOnBar)

	if large then
		self.exp = Class.make(Image, asset, 0, 121, 128, 7)
	else
		self.exp = Class.make(Image, asset, 0, 48, 17, 4)
	end
	self:add(self.exp)

	self.expText = Class.make(BitmapText, PixelScene.pixelFont)
	self.expText:hardlight(0xFFFFAA)
	self.expText:alpha(f32(0.6))
	self:add(self.expText)

	self.level = Class.make(BitmapText, PixelScene.pixelFont)
	self.level:hardlight(0xFFFFAA)
	self:add(self.level)

	self.buffs = Class.make(J.BuffIndicator, Dungeon.hero, large)
	self:add(self.buffs)

	self.busy = Class.make(J.BusyIndicator)
	self:add(self.busy)

	self.counter = Class.make(J.CircleArc, 18, f32(4.25))
	self.counter:color(0x808080, true)
	self.counter:show(self, self.busy:center(), 0)
end

function StatusPane:layout()
	local PixelScene = J.PixelScene
	local large = self.large
	local x, y = self.x, self.y
	local bg, avatar, compass = self.bg, self.avatar, self.compass
	local hp, shieldHP, Dot, exp = self.hp, self.shieldHP, self.Dot, self.exp
	local hpText, expText, buffs, busy = self.hpText, self.expText, self.buffs, self.busy
	local heroPaneExtraWidth = StatusPane.heroPaneExtraWidth

	self._height = if large then 39 else 38

	local heroPaneWidth = 30 + heroPaneExtraWidth

	bg.x = x + heroPaneExtraWidth
	bg.y = y
	if large then
		bg:size(160, bg._height) --HP bars must be 128px wide atm
	else
		bg:size(StatusPane.hpBarMaxWidth + 32, bg._height) --default max right is 50px health bar + 32
	end

	avatar.x = bg.x - avatar._width / 2 + 15
	avatar.y = bg.y - avatar._height / 2 + 16
	PixelScene.align(avatar)

	self.heroInfo:setRect(x, y, heroPaneWidth, if large then 40 else 36)

	compass.x = avatar.x + avatar._width / 2 - compass.origin.x
	compass.y = avatar.y + avatar._height / 2 - compass.origin.y
	PixelScene.align(compass)

	if large then
		exp.x = x + 30
		exp.y = y + 30

		hp.x, shieldHP.x, Dot.x = x + 30, x + 30, x + 30
		hp.y, shieldHP.y, Dot.y = y + 19, y + 19, y + 19

		hpText.x = hp.x + (128 - hpText:width()) / 2
		hpText.y = hp.y + 1
		PixelScene.align(hpText)

		expText.x = exp.x + (128 - expText:width()) / 2
		expText.y = exp.y
		PixelScene.align(expText)

		self.heroInfoOnBar:setRect(self.heroInfo:right(), y + 19, 130, 20)

		--little extra for 14th buff
		buffs:setRect(x + 31, y, 142, 16)

		busy.x = x + bg._width + 1
		busy.y = y + bg._height - 9
	else
		exp.x = x + 2
		exp.y = y + 30

		if heroPaneExtraWidth > 0 then
			local heroPaneCutout = self.heroPaneCutout
			heroPaneCutout.visible = true
			heroPaneCutout.x = x
			heroPaneCutout.y = y
			heroPaneCutout:size(heroPaneExtraWidth + 4, heroPaneCutout._height)
		end

		local hpleft = x + heroPaneWidth
		if StatusPane.hpBarMaxWidth < 82 then
			--the class variable assumes the left of the bar can't move, but we can inset it 9px
			local hpWidth = J.Jm.toInt(StatusPane.hpBarMaxWidth)
			if hpWidth <= 41 then
				hpleft -= 9
				hpWidth += 9
				local hpCutout = self.hpCutout
				hpCutout.visible = true
				hpCutout.x = hpleft - 2
				hpCutout.y = y
			end
			hp:frame(50 - hpWidth, 40, 50, 4)
			shieldHP:frame(50 - hpWidth, 44, 50, 4)
		end

		hp.x, shieldHP.x, Dot.x = hpleft, hpleft, hpleft
		hp.y, shieldHP.y, Dot.y = y + 2, y + 2, y + 2

		hpText.scale:set(PixelScene.align(0.5))
		hpText.x = hp.x + 1
		hpText.y = hp.y + (hp._height - (hpText:baseLine() + hpText.scale.y)) / 2
		hpText.y -= f32(0.001) --prefer to be slightly higher
		PixelScene.align(hpText)

		expText.scale:set(PixelScene.align(0.5))
		expText.x = exp.x + 1
		expText.y = exp.y + (exp._height - (expText:baseLine() + expText.scale.y)) / 2
		expText.y -= f32(0.001) --prefer to be slightly higher
		PixelScene.align(expText)

		self.heroInfoOnBar:setRect(self.heroInfo:right(), y, 50, 9)

		if StatusPane.buffBarRowMaxWidths ~= nil then
			buffs.rowWidthLimits = StatusPane.buffBarRowMaxWidths
		end
		if StatusPane.buffBarRowAdjusts ~= nil then
			buffs.rowHeightAdjusts = StatusPane.buffBarRowAdjusts
		end
		buffs:setRect(x + heroPaneWidth + 1, y + 8, 55, 16)

		busy.x = x + 1
		busy.y = y + 37
	end

	self.counter:point(busy:center())
end

function StatusPane:update()
	Component.update(self)

	local Dungeon, Game, PixelScene = J.Dungeon, J.Game, J.PixelScene
	local hero = Dungeon.hero
	local avatar = self.avatar

	local health = hero.HP
	local shield = hero:shielding()
	local incomingDOT = hero:incomingDOT()
	local max = hero.HT

	if not hero:isAlive() then
		avatar:tint(0x000000, f32(0.5))
	elseif f32(health / max) < f32(0.334) then
		self.warning = f32(self.warning + f32(f32(Game.elapsed * 5) * f32(f32(0.4) - f32(health / max))))
		self.warning = f32(math.fmod(self.warning, 1))
		if warningColors == nil then
			warningColors = J.JArray.of(0x660000, 0xCC0000, 0x660000)
		end
		avatar:tint(J.ColorMath.interpolateColors(self.warning, warningColors), f32(0.5))
	elseif StatusPane.talentBlink > f32(0.33) then --stops early so it doesn't end in the middle of a blink
		StatusPane.talentBlink = f32(StatusPane.talentBlink - Game.elapsed)
		avatar:tint(1, 1, 0, f32(f32(math.abs(math.cos(f32(StatusPane.talentBlink * StatusPane.FLASH_RATE)))) / 2))
	else
		avatar:resetColor()
	end

	local healthPercent = f32(health / max)
	local shieldPercent = f32(shield / max)
	local DOTPercent = f32(incomingDOT / max)

	if f32(healthPercent + shieldPercent) > 1 then
		local excess = f32(healthPercent + shieldPercent)
		healthPercent = f32(healthPercent / excess)
		shieldPercent = f32(shieldPercent / excess)
		DOTPercent = f32(DOTPercent / excess)
	end

	local hp, shieldHP, Dot = self.hp, self.shieldHP, self.Dot
	hp.scale.x = healthPercent
	shieldHP.scale.x = f32(healthPercent + shieldPercent)
	Dot.scale.x = math.min(DOTPercent, shieldHP.scale.x)

	Dot.x = shieldHP.x + shieldHP:width() - Dot:width()

	local hpText, expText, exp = self.hpText, self.expText, self.exp
	if self.oldHP ~= health or self.oldShield ~= shield or self.oldMax ~= max then
		if shield <= 0 then
			hpText:text(health .. "/" .. max)
		else
			hpText:text(health .. "+" .. shield .. "/" .. max)
		end
		self.oldHP = health
		self.oldShield = shield
		self.oldMax = max
	end

	if self.large then
		exp.scale.x = f32(f32(f32(128 / exp._width) * hero.exp) / hero:maxExp())

		hpText:measure()
		hpText.x = hp.x + (128 - hpText:width()) / 2

		expText:text(hero.exp .. "/" .. hero:maxExp())
		expText:measure()
		expText.x = hp.x + (128 - expText:width()) / 2
	else
		exp.scale.x = f32(f32(f32((17 + StatusPane.heroPaneExtraWidth) / exp._width) * hero.exp) / hero:maxExp())
		expText:text(hero.exp .. "/" .. hero:maxExp())
	end

	if hero.lvl ~= self.lastLvl then
		if self.lastLvl ~= -1 then
			self:showStarParticles()
		end

		self.lastLvl = hero.lvl

		local level = self.level
		if self.large then
			level:text("lv. " .. self.lastLvl)
			level:measure()
			level.x = self.x + (30 - level:width()) / 2
			level.y = self.y + 33 - level:baseLine() / 2
		else
			level:text(tostring(self.lastLvl))
			level:measure()
			level.x = self.x + StatusPane.heroPaneExtraWidth + f32(25.5) - level:width() / 2
			level.y = self.y + 31 - level:baseLine() / 2
		end
		PixelScene.align(level)
	end

	local tier = hero:tier()
	if tier ~= self.lastTier then
		self.lastTier = tier
		avatar:copy(J.HeroSprite.avatar(hero))
	end

	self.counter:setSweep(f32(math.fmod(f32(1 - f32(math.fmod(J.Actor.now(), 1))), 1)))
end

function StatusPane:updateAvatar()
	self.avatar:copy(J.HeroSprite.avatar(J.Dungeon.hero))
end

function StatusPane:alpha(value: number)
	value = J.GameMath.gate(0, value, 1)
	self.bg:alpha(value)
	self.heroPaneCutout:alpha(value)
	self.hpCutout:alpha(value)
	self.avatar:alpha(value)
	self.shieldHP:alpha(value)
	self.hp:alpha(value)
	self.hpText:alpha(f32(0.6 * value))
	self.exp:alpha(value)
	if self.expText ~= nil then
		self.expText:alpha(f32(0.6 * value))
	end
	self.level:alpha(value)
	self.compass:alpha(value)
	self.busy:alpha(value)
	self.counter:alpha(value)
end

function StatusPane:showStarParticles()
	local Speck = J.Speck
	local emitter = self:recycle(J.Emitter)
	emitter:revive()
	emitter:pos(self.avatar:center())
	emitter:burst(Speck.factory(Speck.STAR), 12)
end

return StatusPane
