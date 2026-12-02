-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndUpgrade.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The two anonymous RedButtons are RedButtons with onClick assigned (their `super.onClick()` is
-- StyledButton's, which plays the click). ScrollOfUpgrade's static
-- `upgrade(Hero)` is `upgrade_` in the port. Layout arithmetic is in Jm.f32, as Java's floats
-- decide which device pixel PixelScene.align rounds a position to.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndUpgrade = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndUpgrade", Window)

local WIDTH = 120

local COL_1 = WIDTH / 4
local COL_2 = 5 * WIDTH / 8
local COL_3 = 7 * WIDTH / 8

local GAP = 2
local ITEMSLOT_SIZE = 18

local function istr(n: number): string
	return tostring(Jm.toInt(n))
end

function WndUpgrade:init(upgrader: any, toUpgrade: any, force: boolean)
	Window.init(self)

	local Messages, PixelScene, Dungeon = J.Messages, J.PixelScene, J.Dungeon
	local ItemSlot, ItemSprite, ColorBlock = J.ItemSlot, J.ItemSprite, J.ColorBlock
	local Weapon, Armor, Wand, Ring = J.Weapon, J.Armor, J.Wand, J.Ring
	local MissileWeapon, MeleeWeapon, MagesStaff = J.MissileWeapon, J.MeleeWeapon, J.MagesStaff
	local MagicalInfusion, ScrollOfUpgrade = J.MagicalInfusion, J.ScrollOfUpgrade
	local CharSprite = J.CharSprite

	self.upgrader = upgrader
	self.force = force

	local title = Class.make(J.IconTitle, Class.make(ItemSprite, upgrader), Messages.get(self, "title"))

	title:setRect(0, 0, WIDTH, 0)
	self:add(title)

	local quantity = upgrader:quantity()
	local moreUpgradeItem = Dungeon.hero.belongings:getItem(Class.of(upgrader))

	if moreUpgradeItem ~= nil and moreUpgradeItem ~= upgrader then
		quantity += moreUpgradeItem:quantity()
	end

	local mainText = Messages.get(self, "desc")
	if quantity > 1 then
		mainText ..= "\n" .. Messages.get(self, "remaining", quantity)
	end

	local message = PixelScene.renderTextBlock(6)
	message:text(mainText, WIDTH)
	message:setPos(0, f32(title:bottom() + GAP))
	self:add(message)

	-- *** Computing current and next level to display ***

	local levelFrom = if toUpgrade:isIdentified() then toUpgrade:level() else 0
	local levelTo = levelFrom + 1

	if Class.isA(toUpgrade, Wand) and toUpgrade.resinBonus > 0 then
		levelTo -= 1
	end

	local curseInfused = (Class.isA(toUpgrade, Weapon) and toUpgrade.curseInfusionBonus)
		or (Class.isA(toUpgrade, Armor) and toUpgrade.curseInfusionBonus)
		or (Class.isA(toUpgrade, Wand) and toUpgrade.curseInfusionBonus)

	if curseInfused then
		if Jm.idiv(toUpgrade:trueLevel(), 6) < Jm.idiv(toUpgrade:trueLevel() + 1, 6) then
			-- new level bracket for curse infusion bonus
			levelTo += 1
		end
	end

	-- *** Sprites, showing item at current level and with +1 ***

	local bg1 = Class.make(ColorBlock, ITEMSLOT_SIZE, ITEMSLOT_SIZE, 0x9953564D)
	bg1.x = COL_2 - ITEMSLOT_SIZE / 2
	bg1.y = f32(message:bottom() + 2 * GAP)
	self:add(bg1)

	local bg2 = Class.make(ColorBlock, ITEMSLOT_SIZE, ITEMSLOT_SIZE, 0x9953564D)
	bg2.x = COL_3 - ITEMSLOT_SIZE / 2
	bg2.y = f32(message:bottom() + 2 * GAP)
	self:add(bg2)

	if not toUpgrade:isIdentified() then
		if not toUpgrade.cursed and toUpgrade.cursedKnown then
			bg1:hardlight(1, 1, 2)
			bg2:hardlight(1, 1, 2)
		else
			bg1:hardlight(2, 1, 2)
			bg2:hardlight(2, 1, 2)
		end
	elseif toUpgrade.cursed and toUpgrade.cursedKnown then
		bg1:hardlight(2, 0.5, 1)
		bg2:hardlight(2, 0.5, 1)
	end

	local i1 = Class.make(ItemSprite)
	self:add(i1)
	i1:view(toUpgrade)
	i1.x = f32(COL_2 - i1:width() / 2)
	i1.y = f32(bg1.y + f32(ITEMSLOT_SIZE - i1:height()) / 2)
	PixelScene.align(i1)
	self:add(i1)

	local i2 = Class.make(ItemSprite)
	self:add(i2)
	i2:view(toUpgrade)
	i2.x = f32(COL_3 - i2:width() / 2)
	i2.y = i1.y
	PixelScene.align(i2)
	self:add(i2)

	local t1 = Class.make(J.BitmapText, PixelScene.pixelFont)
	local t2 = Class.make(J.BitmapText, PixelScene.pixelFont)
	if toUpgrade:isIdentified() then
		if levelFrom > 0 then
			t1:text("+" .. levelFrom)
		else
			t1:text("")
		end
		t1:hardlight(ItemSlot.UPGRADED)
		t2:text("+" .. levelTo)
		t2:hardlight(ItemSlot.UPGRADED)

		if curseInfused then
			t1:hardlight(ItemSlot.CURSE_INFUSED)
			t2:hardlight(ItemSlot.CURSE_INFUSED)
		end
	else
		t1:text("?")
		t2:text("+1?")
		t2:hardlight(ItemSlot.UPGRADED)
	end
	t1:measure()
	t1.x = f32(COL_2 + ITEMSLOT_SIZE / 2 - t1:width())
	t1.y = f32(f32(bg1.y + ITEMSLOT_SIZE - t1:baseLine()) - 1)
	self:add(t1)

	t2:measure()
	t2.x = f32(COL_3 + ITEMSLOT_SIZE / 2 - t2:width())
	t2.y = f32(f32(bg2.y + ITEMSLOT_SIZE - t2:baseLine()) - 1)
	self:add(t2)

	local bottom = f32(i1.y + ITEMSLOT_SIZE)

	-- *** Various lines for stats, highlighting differences between current level and +1 ***

	-- physical damage
	if Class.isA(toUpgrade, Weapon) then
		local aug = toUpgrade.augment
		bottom = self:fillFields(
			Messages.get(self, "damage"),
			istr(aug:damageFactor(toUpgrade:min(levelFrom))) .. "-" .. istr(aug:damageFactor(toUpgrade:max(levelFrom))),
			istr(aug:damageFactor(toUpgrade:min(levelTo))) .. "-" .. istr(aug:damageFactor(toUpgrade:max(levelTo))),
			bottom
		)
	end

	if Class.isA(toUpgrade, J.Crossbow) then
		bottom = self:fillFields(
			Messages.get(self, "dart_damage"),
			istr(toUpgrade:dartMin(levelFrom)) .. "-" .. istr(toUpgrade:dartMax(levelFrom)),
			istr(toUpgrade:dartMin(levelTo)) .. "-" .. istr(toUpgrade:dartMax(levelTo)),
			bottom
		)
	end

	-- bleeding (tomahawk)
	if Class.isA(toUpgrade, J.Tomahawk) then
		bottom = self:fillFields(
			Messages.get(self, "bleeding"),
			istr(Jm.round(toUpgrade:minBleed(levelFrom))) .. "-" .. istr(Jm.round(toUpgrade:maxBleed(levelFrom))),
			istr(Jm.round(toUpgrade:minBleed(levelTo))) .. "-" .. istr(Jm.round(toUpgrade:maxBleed(levelTo))),
			bottom
		)
	end

	if
		Dungeon.hero ~= nil
		and Dungeon.hero.heroClass == J.HeroClass.DUELIST
		and Class.isA(toUpgrade, MeleeWeapon)
		and toUpgrade:upgradeAbilityStat(levelFrom) ~= nil
	then
		bottom = self:fillFields(
			Messages.get(toUpgrade, "upgrade_ability_stat_name"),
			toUpgrade:upgradeAbilityStat(levelFrom),
			toUpgrade:upgradeAbilityStat(levelTo),
			bottom
		)
	end

	-- blocking (armor and shields)
	if Class.isA(toUpgrade, Armor) then
		bottom = self:fillFields(
			Messages.get(self, "blocking"),
			istr(toUpgrade:DRMin(levelFrom)) .. "-" .. istr(toUpgrade:DRMax(levelFrom)),
			istr(toUpgrade:DRMin(levelTo)) .. "-" .. istr(toUpgrade:DRMax(levelTo)),
			bottom
		)
	elseif Class.isA(toUpgrade, J.RoundShield) or Class.isA(toUpgrade, J.Greatshield) then
		-- RoundShield and Greatshield: the same two lines in the original
		bottom = self:fillFields(
			Messages.get(self, "blocking"),
			"0-" .. istr(toUpgrade:DRMax(levelFrom)),
			"0-" .. istr(toUpgrade:DRMax(levelTo)),
			bottom
		)
	end

	-- weight (i.e. strength requirement)
	if Class.isA(toUpgrade, Weapon) or Class.isA(toUpgrade, Armor) then
		bottom = self:fillFields(
			Messages.get(self, "weight"),
			istr(toUpgrade:STRReq(levelFrom)),
			istr(toUpgrade:STRReq(levelTo)),
			bottom
		)
	end

	-- durability
	if Class.isA(toUpgrade, MissileWeapon) then
		local uses1 = Jm.toInt(math.ceil(Jm.f32(100 / toUpgrade:durabilityPerUse(levelFrom))))
		local uses2 = Jm.toInt(math.ceil(Jm.f32(100 / toUpgrade:durabilityPerUse(levelTo))))
		bottom = self:fillFields(
			Messages.get(self, "durability"),
			if uses1 > 100 then "∞" else istr(uses1),
			if uses2 > 100 then "∞" else istr(uses2),
			bottom
		)

		bottom = self:fillFields(
			Messages.get(self, "quantity"),
			istr(toUpgrade:quantity()),
			istr(toUpgrade:defaultQuantity()),
			bottom
		)
	end

	-- we use a separate reference for wand properties so that mage's staff can include them
	local wand = toUpgrade
	if Class.isA(toUpgrade, MagesStaff) and toUpgrade:wandClass() ~= nil then
		wand = J.Reflection.newInstance(toUpgrade:wandClass())
	end

	-- Various wand stats (varies by wand)
	if Class.isA(wand, Wand) then
		if wand:upgradeStat1(levelFrom) ~= nil then
			bottom = self:fillFields(
				Messages.get(wand, "upgrade_stat_name_1"),
				wand:upgradeStat1(levelFrom),
				wand:upgradeStat1(levelTo),
				bottom
			)
		end
		if wand:upgradeStat2(levelFrom) ~= nil then
			bottom = self:fillFields(
				Messages.get(wand, "upgrade_stat_name_2"),
				wand:upgradeStat2(levelFrom),
				wand:upgradeStat2(levelTo),
				bottom
			)
		end
		if wand:upgradeStat3(levelFrom) ~= nil then
			bottom = self:fillFields(
				Messages.get(wand, "upgrade_stat_name_3"),
				wand:upgradeStat3(levelFrom),
				wand:upgradeStat3(levelTo),
				bottom
			)
		end
	end

	-- max charges
	if Class.isA(wand, Wand) then
		local chargeboost = levelFrom + (if Class.isA(toUpgrade, MagesStaff) then 1 else 0)
		bottom = self:fillFields(
			Messages.get(self, "charges"),
			istr(math.min(10, wand:initialCharges() + chargeboost)),
			istr(math.min(10, wand:initialCharges() + chargeboost + 1)),
			bottom
		)
	end

	-- Various ring stats (varies by ring)
	if Class.isA(toUpgrade, Ring) then
		if toUpgrade:isKnown() then
			if toUpgrade:upgradeStat1(levelFrom) ~= nil then
				bottom = self:fillFields(
					Messages.get(toUpgrade, "upgrade_stat_name_1"),
					toUpgrade:upgradeStat1(levelFrom),
					toUpgrade:upgradeStat1(levelTo),
					bottom
				)
			end
			if toUpgrade:upgradeStat2(levelFrom) ~= nil then
				bottom = self:fillFields(
					Messages.get(toUpgrade, "upgrade_stat_name_2"),
					toUpgrade:upgradeStat2(levelFrom),
					toUpgrade:upgradeStat2(levelTo),
					bottom
				)
			end
			if toUpgrade:upgradeStat3(levelFrom) ~= nil then
				bottom = self:fillFields(
					Messages.get(toUpgrade, "upgrade_stat_name_3"),
					toUpgrade:upgradeStat3(levelFrom),
					toUpgrade:upgradeStat3(levelTo),
					bottom
				)
			end
		end
	end

	-- visual separators for each column
	local sep = Class.make(ColorBlock, 1, 1, 0xFF222222)
	sep:size(1, f32(bottom - message:bottom()))
	sep.x = WIDTH / 2
	sep.y = f32(message:bottom() + GAP)
	self:add(sep)

	sep = Class.make(ColorBlock, 1, 1, 0xFF222222)
	sep:size(1, f32(bottom - message:bottom()))
	sep.x = 3 * WIDTH / 4
	sep.y = f32(message:bottom() + GAP)
	self:add(sep)

	-- *** Various extra info texts that can appear underneath stats ***

	-- warning relating to identification
	if not toUpgrade:isIdentified() then
		if Class.isA(toUpgrade, Ring) and not toUpgrade:isKnown() then
			bottom = self:addMessage(Messages.get(self, "unknown_ring"), CharSprite.WARNING, bottom)
		else
			bottom = self:addMessage(Messages.get(self, "unided"), CharSprite.WARNING, bottom)
		end
	end

	-- various messages relating to enchantments and curses
	if not Class.isA(upgrader, MagicalInfusion) then
		if
			(Class.isA(toUpgrade, Weapon) and toUpgrade:hasGoodEnchant())
			or (Class.isA(toUpgrade, Armor) and toUpgrade:hasGoodGlyph())
		then
			local lossChance
			if
				(Class.isA(toUpgrade, Weapon) and toUpgrade.enchantHardened)
				or (Class.isA(toUpgrade, Armor) and toUpgrade.glyphHardened)
			then
				lossChance = math.min(100, 10 * Jm.toInt(2 ^ (levelFrom - 6)))
			else
				lossChance = math.min(100, 10 * Jm.toInt(2 ^ (levelFrom - 4)))
				local Talent = J.Talent
				if
					Dungeon.hero ~= nil
					and Dungeon.hero.heroClass ~= J.HeroClass.WARRIOR
					and Dungeon.hero:hasTalent(Talent.RUNIC_TRANSFERENCE)
				then
					if levelFrom < 5 + Dungeon.hero:pointsInTalent(Talent.RUNIC_TRANSFERENCE) then
						lossChance = 0
					end
				end
			end

			if lossChance >= 10 then
				local warn
				if Class.isA(toUpgrade, Weapon) then
					if toUpgrade.enchantHardened then
						warn = Messages.get(self, "harden", lossChance)
					else
						warn = Messages.get(self, "enchant", lossChance)
					end
				else
					if toUpgrade.glyphHardened then
						warn = Messages.get(self, "harden", lossChance)
					else
						warn = Messages.get(self, "glyph", lossChance)
					end
				end
				bottom = self:addMessage(warn, CharSprite.WARNING, bottom)
			end
		end

		if
			(
				toUpgrade.cursed
				or (Class.isA(toUpgrade, Weapon) and toUpgrade:hasCurseEnchant())
				or (Class.isA(toUpgrade, Armor) and toUpgrade:hasCurseGlyph())
			) and toUpgrade.cursedKnown
		then
			if
				toUpgrade.cursed and (Class.isA(toUpgrade, MeleeWeapon) and toUpgrade:hasCurseEnchant())
				or (Class.isA(toUpgrade, Armor) and toUpgrade:hasCurseGlyph())
			then
				bottom = self:addMessage(Messages.get(self, "cursed_weaken"), CharSprite.POSITIVE, bottom)
			else
				bottom = self:addMessage(Messages.get(self, "cursed"), CharSprite.POSITIVE, bottom)
			end

			if curseInfused then
				bottom = self:addMessage(Messages.get(self, "curse_infusion"), CharSprite.WARNING, bottom)
			end
		end
	end

	-- warning relating to arcane resin
	if Class.isA(toUpgrade, Wand) and toUpgrade.resinBonus > 0 then
		bottom = self:addMessage(Messages.get(self, "resin"), CharSprite.WARNING, bottom)
	end

	if Class.isA(toUpgrade, MissileWeapon) and toUpgrade.extraThrownLeft then
		bottom = self:addMessage(Messages.get(self, "thrown_dust"), CharSprite.WARNING, bottom)
	end

	-- *** Buttons for confirming/cancelling ***

	local wnd = self
	local RedButton = J.RedButton
	self.btnUpgrade = Class.make(RedButton, Messages.get(self, "upgrade"))
	function self.btnUpgrade.onClick(btn: any)
		RedButton.onClick(btn)

		ScrollOfUpgrade.upgrade_(Dungeon.hero)

		local upgraded = toUpgrade
		if Class.isA(upgrader, ScrollOfUpgrade) then
			upgrader:readAnimation()
			upgraded = upgrader:upgradeItem(toUpgrade)
			J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
		elseif Class.isA(upgrader, MagicalInfusion) then
			upgrader:useAnimation()
			upgraded = upgrader:upgradeItem(toUpgrade)
		end

		if not force then
			upgrader:detach(Dungeon.hero.belongings.backpack)
		end
		local moreItem = Dungeon.hero.belongings:getItem(Class.of(upgrader))

		wnd:hide()

		if moreItem ~= nil and toUpgrade:isUpgradable() then
			J.GameScene.show(Class.make(WndUpgrade, moreItem, upgraded, false))
		end
	end
	self.btnUpgrade:setRect(0, f32(bottom + 2 * GAP), WIDTH / 2, 16)
	self:add(self.btnUpgrade)

	self.btnCancel = Class.make(RedButton, Messages.get(self, "back"))
	function self.btnCancel.onClick(btn: any)
		RedButton.onClick(btn)
		wnd:hide()
		if Class.isA(upgrader, ScrollOfUpgrade) then
			upgrader:reShowSelector(force)
		elseif Class.isA(upgrader, MagicalInfusion) then
			upgrader:reShowSelector()
		end
	end
	self.btnCancel:setRect(f32(self.btnUpgrade:right() + 1), f32(bottom + 2 * GAP), WIDTH / 2, 16)
	self:add(self.btnCancel)

	self.btnUpgrade:enable(Dungeon.hero._ready)

	self.btnUpgrade:icon(Class.make(ItemSprite, upgrader))
	self.btnCancel:icon(J.Icons.get(J.Icons.EXIT))

	bottom = Jm.toInt(self.btnCancel:bottom())

	self:resize(WIDTH, Jm.toInt(bottom))
end

function WndUpgrade:update()
	Window.update(self)
	local Dungeon = J.Dungeon
	if not self.btnUpgrade.active and Dungeon.hero._ready then
		self.btnUpgrade:enable(true)
	end
end

function WndUpgrade:onBackPressed()
	Window.onBackPressed(self)
	local upgrader = self.upgrader
	if Class.isA(upgrader, J.ScrollOfUpgrade) then
		upgrader:reShowSelector(self.force)
	elseif Class.isA(upgrader, J.MagicalInfusion) then
		upgrader:reShowSelector()
	end
end

function WndUpgrade:getItemSelector(): any
	local upgrader = self.upgrader
	if Class.isA(upgrader, J.ScrollOfUpgrade) then
		return upgrader:getSelector(self.force)
	elseif Class.isA(upgrader, J.MagicalInfusion) then
		return upgrader:getSelector()
	end
	return nil
end

function WndUpgrade:fillFields(title: string, msg1: string, msg2: string, bottom: number): number
	local Messages, Languages, PixelScene = J.Messages, J.Languages, J.PixelScene
	local RenderedTextBlock = J.RenderedTextBlock

	-- the ~ symbol is more commonly used in Chinese
	if Messages.lang() == Languages.CHI_SMPL or Messages.lang() == Languages.CHI_TRAD then
		msg1 = string.gsub(msg1, "%-", "~")
		msg2 = string.gsub(msg2, "%-", "~")
	end

	local ttl = PixelScene.renderTextBlock(6)
	ttl:align(RenderedTextBlock.CENTER_ALIGN)
	ttl:text(title, WIDTH // 2)
	ttl:setPos(f32(COL_1 - ttl:width() / 2), f32(bottom + GAP))
	PixelScene.align(ttl)
	self:add(ttl)

	local m1 = PixelScene.renderTextBlock(msg1, 6)
	m1:setPos(f32(COL_2 - m1:width() / 2), ttl:top())
	PixelScene.align(m1)
	self:add(m1)

	local m2 = PixelScene.renderTextBlock(msg2, 6)
	m2:setPos(f32(COL_3 - m2:width() / 2), ttl:top())
	PixelScene.align(m2)
	self:add(m2)

	return f32(ttl:bottom() + GAP)
end

function WndUpgrade:addMessage(text: string, color: number, bottom: number): number
	local message = J.PixelScene.renderTextBlock(6)
	message:text(text, WIDTH)
	message:setPos(0, f32(bottom + GAP))
	message:hardlight(color)
	self:add(message)

	return message:bottom()
end

return WndUpgrade
