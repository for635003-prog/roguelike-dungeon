-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/Scroll.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static runes are made on first use (Scroll.runes()). ScrollToStone's static map `stones` is
-- `ScrollToStone.stones()`, made on first use.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Scroll = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll", Item)

Scroll.AC_READ = "READ"

Scroll.TIME_TO_READ = 1

local runes: any = nil
function Scroll.runes(): any
	if runes == nil then
		local ItemSpriteSheet = J.ItemSpriteSheet
		runes = Class.make(J.LinkedHashMap)
		runes:put("KAUNAN", ItemSpriteSheet.SCROLL_KAUNAN or 0)
		runes:put("SOWILO", ItemSpriteSheet.SCROLL_SOWILO or 0)
		runes:put("LAGUZ", ItemSpriteSheet.SCROLL_LAGUZ or 0)
		runes:put("YNGVI", ItemSpriteSheet.SCROLL_YNGVI or 0)
		runes:put("GYFU", ItemSpriteSheet.SCROLL_GYFU or 0)
		runes:put("RAIDO", ItemSpriteSheet.SCROLL_RAIDO or 0)
		runes:put("ISAZ", ItemSpriteSheet.SCROLL_ISAZ or 0)
		runes:put("MANNAZ", ItemSpriteSheet.SCROLL_MANNAZ or 0)
		runes:put("NAUDIZ", ItemSpriteSheet.SCROLL_NAUDIZ or 0)
		runes:put("BERKANAN", ItemSpriteSheet.SCROLL_BERKANAN or 0)
		runes:put("ODAL", ItemSpriteSheet.SCROLL_ODAL or 0)
		runes:put("TIWAZ", ItemSpriteSheet.SCROLL_TIWAZ or 0)
	end
	return runes
end

Scroll.handler = nil :: any

function Scroll.initLabels()
	Scroll.handler = Class.make(J.ItemStatusHandler, J.Generator.Category.SCROLL.classes, Scroll.runes())
end

function Scroll.clearLabels()
	Scroll.handler = nil
end

function Scroll.save(bundle: any)
	Scroll.handler:save(bundle)
end

function Scroll.saveSelectively(bundle: any, items: any)
	local classes = Class.make(J.ArrayList)
	local ExoticScroll = J.ExoticScroll
	for _, i in items do
		if Class.isA(i, ExoticScroll) then
			local exoToReg = ExoticScroll.exoToReg
			if not classes:contains(exoToReg:get(Class.of(i))) then
				classes:add(exoToReg:get(Class.of(i)))
			end
		elseif Class.isA(i, Scroll) then
			if not classes:contains(Class.of(i)) then
				classes:add(Class.of(i))
			end
		end
	end
	Scroll.handler:saveClassesSelectively(bundle, classes)
end

function Scroll.restore(bundle: any)
	Scroll.handler = Class.make(J.ItemStatusHandler, J.Generator.Category.SCROLL.classes, Scroll.runes(), bundle)
end

function Scroll:init()
	Item.init(self)
	self.rune = nil

	--affects how strongly on-scroll talents trigger from this scroll
	self.talentFactor = 1
	--the chance (0-1) of whether on-scroll talents trigger from this potion
	self.talentChance = 1

	self.stackable = true
	self._defaultAction = Scroll.AC_READ

	--anonymous scrolls are always IDed, do not affect ID status,
	--and their sprite is replaced by a placeholder if they are not known,
	--useful for items that appear in UIs, or which are only spawned for their effects
	self.anonymous = false

	self:reset()
end

function Scroll:anonymize()
	if not self:isKnown() then
		self._image = J.ItemSpriteSheet.SCROLL_HOLDER or 0
	end
	self.anonymous = true
end

function Scroll:reset()
	Item.reset(self)
	local handler = Scroll.handler
	if handler ~= nil and handler:contains(self) then
		self._image = handler:image(self)
		self.rune = handler:label(self)
	else
		self._image = J.ItemSpriteSheet.SCROLL_KAUNAN or 0
		self.rune = "KAUNAN"
	end
end

function Scroll:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(Scroll.AC_READ)
	return actions
end

function Scroll:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == Scroll.AC_READ then
		local Messages = J.Messages
		local GLog = J.GLog
		local bookRecharge = if true then J.UnstableSpellbook.bookRecharge else J.UnstableSpellbook.bookRecharge
		if hero:buff(J.MagicImmune) ~= nil then
			GLog.w(Messages.get(self, "no_magic"))
		elseif hero:buff(J.Blindness) ~= nil then
			GLog.w(Messages.get(self, "blinded"))
		elseif
			hero:buff(bookRecharge) ~= nil
			and hero:buff(bookRecharge):isCursed()
			and not (Class.isA(self, J.ScrollOfRemoveCurse) or Class.isA(self, J.ScrollOfAntiMagic))
		then
			GLog.n(Messages.get(self, "cursed"))
		else
			self:doRead()
		end
	end
end

-- public abstract void doRead();
function Scroll:doRead()
	error("abstract method Scroll.doRead called on " .. tostring(Class.of(self)), 2)
end

function Scroll:readAnimation()
	local Invisibility = J.Invisibility
	Invisibility.dispel()
	local curUser = Item.curUser
	curUser:spend(Scroll.TIME_TO_READ)
	curUser:busy()
	curUser.sprite:read()

	if not self.anonymous then
		J.Catalog.countUse(Class.of(self))
	end
	if J.Random.Float() < self.talentChance then
		local Talent = J.Talent
		Talent.onScrollUsed(curUser, curUser.pos, self.talentFactor, Class.of(self))
	end
end

function Scroll:isKnown(): boolean
	return self.anonymous or (Scroll.handler ~= nil and Scroll.handler:isKnown(self))
end

function Scroll:setKnown()
	if not self.anonymous then
		if not self:isKnown() then
			Scroll.handler:know(self)
			Item.updateQuickslot()
		end

		if J.Dungeon.hero:isAlive() then
			J.Catalog.setSeen(Class.of(self))
			J.Statistics.itemTypesDiscovered:add(Class.of(self))
		end
	end
end

function Scroll:identify(byHero: boolean?): any
	Item.identify(self, byHero)

	if not self:isKnown() then
		self:setKnown()
	end
	return self
end

function Scroll:name(): string
	return if self:isKnown() then Item.name(self) else J.Messages.get(self, self.rune)
end

function Scroll:info(): string
	--skip custom notes if anonymized and un-Ided
	return if self.anonymous and (Scroll.handler == nil or not Scroll.handler:isKnown(self))
		then self:desc()
		else Item.info(self)
end

function Scroll:desc(): string
	return if self:isKnown() then Item.desc(self) else J.Messages.get(self, "unknown_desc")
end

function Scroll:isUpgradable(): boolean
	return false
end

function Scroll:isIdentified(): boolean
	return self:isKnown()
end

function Scroll.getKnown(): any
	return Scroll.handler:known()
end

function Scroll.getUnknown(): any
	return Scroll.handler:unknown()
end

function Scroll.allKnown(): boolean
	return Scroll.handler ~= nil and Scroll.handler:known():size() == J.Generator.Category.SCROLL.classes.length
end

function Scroll:value(): number
	return 30 * self._quantity
end

function Scroll:energyVal(): number
	return 6 * self._quantity
end

-- ---------- PlaceHolder ----------

local PlaceHolder = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll$PlaceHolder", Scroll)
Scroll.PlaceHolder = PlaceHolder

function PlaceHolder:init()
	Scroll.init(self)
	self._image = J.ItemSpriteSheet.SCROLL_HOLDER or 0
end

function PlaceHolder:isSimilar(item: any): boolean
	local regToExo = J.ExoticScroll.regToExo
	return regToExo:containsKey(Class.of(item)) or regToExo:containsValue(Class.of(item))
end

function PlaceHolder:doRead() end

function PlaceHolder:info(): string
	return ""
end

-- ---------- ScrollToStone ----------

local ScrollToStone = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll$ScrollToStone", J.Recipe)
Scroll.ScrollToStone = ScrollToStone

local stones: any = nil
-- the static HashMap `stones`: scroll class to runestone class
function ScrollToStone.stones(): any
	if stones == nil then
		local map = Class.make(J.HashMap)
		map:put(J.ScrollOfIdentify, J.StoneOfIntuition)
		map:put(J.ScrollOfLullaby, J.StoneOfDeepSleep)
		map:put(J.ScrollOfMagicMapping, J.StoneOfClairvoyance)
		map:put(J.ScrollOfMirrorImage, J.StoneOfFlock)
		map:put(J.ScrollOfRetribution, J.StoneOfBlast)
		map:put(J.ScrollOfRage, J.StoneOfAggression)
		map:put(J.ScrollOfRecharging, J.StoneOfShock)
		map:put(J.ScrollOfRemoveCurse, J.StoneOfDetectMagic)
		map:put(J.ScrollOfTeleportation, J.StoneOfBlink)
		map:put(J.ScrollOfTerror, J.StoneOfFear)
		map:put(J.ScrollOfTransmutation, J.StoneOfAugmentation)
		map:put(J.ScrollOfUpgrade, J.StoneOfEnchantment)
		stones = map
	end
	return stones
end

function ScrollToStone:testIngredients(ingredients: any): boolean
	if
		ingredients:size() ~= 1
		or not Class.isA(ingredients:get(0), Scroll)
		or not ScrollToStone.stones():containsKey(Class.of(ingredients:get(0)))
	then
		return false
	end

	return true
end

function ScrollToStone:cost(_ingredients: any): number
	return 0
end

function ScrollToStone:brew(ingredients: any): any
	if not self:testIngredients(ingredients) then
		return nil
	end

	local s = ingredients:get(0)

	s:quantity(s:quantity() - 1)
	if Class.isA(J.ShatteredPixelDungeon.scene(), J.AlchemyScene) then
		if not s:isIdentified() then
			J.ShatteredPixelDungeon.scene():showIdentify(s)
		end
	else
		s:identify()
	end

	return J.Item.newInstance(ScrollToStone.stones():get(Class.of(s))):quantity(2)
end

function ScrollToStone:sampleOutput(ingredients: any): any
	if not self:testIngredients(ingredients) then
		return nil
	end

	local s = ingredients:get(0)

	if not s:isKnown() then
		return Class.make(J.Runestone.PlaceHolder):quantity(2)
	else
		return J.Item.newInstance(ScrollToStone.stones():get(Class.of(s))):quantity(2)
	end
end

return Scroll
