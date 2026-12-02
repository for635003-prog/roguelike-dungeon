-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndHeroInfo.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static tabs are WndHeroInfo.HeroInfoTab, TalentInfoTab, SubclassInfoTab and
-- ArmorAbilityInfoTab; their field `title` is a plain field (Component has no title()). The four
-- anonymous IconTabs are IconTabs with select assigned, the info buttons IconButtons with onClick.
-- `String.split("\n\n")` drops trailing empty parts, as Java's does. Layout arithmetic is in Jm.f32.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local WndTabbed = J.WndTabbed
local WndHeroInfo = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndHeroInfo", WndTabbed)

local WIDTH = 120
local MIN_HEIGHT = 125
local MARGIN = 2

local HeroInfoTab, TalentInfoTab, SubclassInfoTab, ArmorAbilityInfoTab

-- String.split(sep) for a literal separator: Java drops the trailing empty strings
local function split(s: string, sep: string): { string }
	local parts = {}
	local start = 1
	while true do
		local i, j = string.find(s, sep, start, true)
		if i == nil then
			table.insert(parts, string.sub(s, start))
			break
		end
		table.insert(parts, string.sub(s, start, i - 1))
		start = j + 1
	end
	while #parts > 1 and parts[#parts] == "" do
		table.remove(parts)
	end
	return parts
end

local function sprite(image: number): any
	return Class.make(J.ItemSprite, image, nil)
end

function WndHeroInfo:init(cl: any)
	WndTabbed.init(self)

	local HeroClass, ItemSpriteSheet, Icons = J.HeroClass, J.ItemSpriteSheet, J.Icons
	local IconTab = WndTabbed.IconTab
	local Badges, DeviceCompat = J.Badges, J.DeviceCompat

	local tabIcon
	if cl == HeroClass.MAGE then
		tabIcon = sprite(ItemSpriteSheet.MAGES_STAFF)
	elseif cl == HeroClass.ROGUE then
		tabIcon = sprite(ItemSpriteSheet.ARTIFACT_CLOAK)
	elseif cl == HeroClass.HUNTRESS then
		tabIcon = sprite(ItemSpriteSheet.SPIRIT_BOW)
	elseif cl == HeroClass.DUELIST then
		tabIcon = sprite(ItemSpriteSheet.RAPIER)
	elseif cl == HeroClass.CLERIC then
		tabIcon = sprite(ItemSpriteSheet.ARTIFACT_TOME)
	else
		tabIcon = sprite(ItemSpriteSheet.SEAL)
	end

	local finalHeight = MIN_HEIGHT

	local heroInfo = Class.make(HeroInfoTab, cl)
	self.heroInfo = heroInfo
	self:add(heroInfo)
	heroInfo:setSize(WIDTH, MIN_HEIGHT)
	finalHeight = Jm.toInt(math.max(finalHeight, heroInfo:height()))

	local tab = Class.make(IconTab, self, tabIcon)
	tab.select = function(t: any, value: boolean)
		IconTab.select(t, value)
		heroInfo.visible = value
		heroInfo.active = value
	end
	self:add(tab)

	local talentInfo = Class.make(TalentInfoTab, cl)
	self.talentInfo = talentInfo
	self:add(talentInfo)
	talentInfo:setSize(WIDTH, MIN_HEIGHT)
	finalHeight = Jm.toInt(math.max(finalHeight, talentInfo:height()))

	tab = Class.make(IconTab, self, Icons.get(Icons.TALENT))
	tab.select = function(t: any, value: boolean)
		IconTab.select(t, value)
		talentInfo.visible = value
		talentInfo.active = value
	end
	self:add(tab)

	if Badges.isUnlocked(Badges.Badge.BOSS_SLAIN_2) or DeviceCompat.isDebug() then
		local subclassInfo = Class.make(SubclassInfoTab, cl)
		self.subclassInfo = subclassInfo
		self:add(subclassInfo)
		subclassInfo:setSize(WIDTH, MIN_HEIGHT)
		finalHeight = Jm.toInt(math.max(finalHeight, subclassInfo:height()))

		tab = Class.make(IconTab, self, sprite(ItemSpriteSheet.MASK))
		tab.select = function(t: any, value: boolean)
			IconTab.select(t, value)
			subclassInfo.visible = value
			subclassInfo.active = value
		end
		self:add(tab)
	end

	if Badges.isUnlocked(Badges.Badge.BOSS_SLAIN_4) or DeviceCompat.isDebug() then
		local abilityInfo = Class.make(ArmorAbilityInfoTab, cl)
		self.abilityInfo = abilityInfo
		self:add(abilityInfo)
		abilityInfo:setSize(WIDTH, MIN_HEIGHT)
		finalHeight = Jm.toInt(math.max(finalHeight, abilityInfo:height()))

		tab = Class.make(IconTab, self, sprite(ItemSpriteSheet.CROWN))
		tab.select = function(t: any, value: boolean)
			IconTab.select(t, value)
			abilityInfo.visible = value
			abilityInfo.active = value
		end
		self:add(tab)
	end

	self:resize(WIDTH, finalHeight)

	self:layoutTabs()
	talentInfo:layout()

	self:select(0)
end

-- offset(int, int); Window's offset(Point) hands on to it
function WndHeroInfo:offset(xOffset: any, yOffset: number?)
	if yOffset == nil then
		WndTabbed.offset(self, xOffset)
		return
	end
	WndTabbed.offset(self, xOffset, yOffset)
	self.talentInfo:layout()
end

-- ---------------- HeroInfoTab ----------------

HeroInfoTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndHeroInfo$HeroInfoTab", J.Component)
WndHeroInfo.HeroInfoTab = HeroInfoTab

function HeroInfoTab:init(cls: any)
	J.Component.init(self)
	local PixelScene, Messages, HeroClass, ItemSpriteSheet, Icons =
		J.PixelScene, J.Messages, J.HeroClass, J.ItemSpriteSheet, J.Icons

	self.title = PixelScene.renderTextBlock(Messages.titleCase(cls:title()), 9)
	self.title:hardlight(J.Window.TITLE_COLOR)
	self:add(self.title)

	local desc_entries = split(cls:desc(), "\n\n")

	self.info = J.JArray.new(#desc_entries)

	for i = 0, #desc_entries - 1 do
		self.info[i] = PixelScene.renderTextBlock(desc_entries[i + 1], 6)
		self:add(self.info[i])
	end

	local S = ItemSpriteSheet
	local icons
	if cls == HeroClass.MAGE then
		icons = J.JArray.of(sprite(S.MAGES_STAFF), sprite(S.WAND_MAGIC_MISSILE), sprite(S.SCROLL_ISAZ))
	elseif cls == HeroClass.ROGUE then
		icons = J.JArray.of(sprite(S.ARTIFACT_CLOAK), Icons.get(Icons.STAIRS), sprite(S.DAGGER), sprite(S.SCROLL_ISAZ))
	elseif cls == HeroClass.HUNTRESS then
		icons = J.JArray.of(sprite(S.SPIRIT_BOW), Icons.get(Icons.GRASS), sprite(S.GLOVES), sprite(S.SCROLL_ISAZ))
	elseif cls == HeroClass.DUELIST then
		icons = J.JArray.of(sprite(S.RAPIER), sprite(S.WAR_HAMMER), sprite(S.THROWING_SPIKE), sprite(S.SCROLL_ISAZ))
	elseif cls == HeroClass.CLERIC then
		icons = J.JArray.of(sprite(S.ARTIFACT_TOME), Icons.get(Icons.TALENT), sprite(S.CUDGEL), sprite(S.SCROLL_ISAZ))
	else
		icons = J.JArray.of(sprite(S.SEAL), sprite(S.WORN_SHORTSWORD), sprite(S.SCROLL_ISAZ))
	end
	self.icons = icons
	for _, im in icons do
		self:add(im)
	end
end

function HeroInfoTab:layout()
	J.Component.layout(self)
	local PixelScene = J.PixelScene
	local title, info, icons = self.title, self.info, self.icons
	local width = self._width

	title:setPos(f32(width - title:width()) / 2, MARGIN)

	local pos = f32(title:bottom() + 4 * MARGIN)

	for i = 0, info.length - 1 do
		info[i]:maxWidth(Jm.toInt(width) - 20)
		info[i]:setPos(20, pos)

		icons[i].x = f32(20 - icons[i]:width()) / 2
		icons[i].y = f32(info[i]:top() + f32(info[i]:height() - icons[i]:height()) / 2)
		PixelScene.align(icons[i])

		pos = f32(info[i]:bottom() + 4 * MARGIN)
	end

	self._height = math.max(self._height, f32(pos - 4 * MARGIN))
end

-- ---------------- TalentInfoTab ----------------

TalentInfoTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndHeroInfo$TalentInfoTab", J.Component)
WndHeroInfo.TalentInfoTab = TalentInfoTab

function TalentInfoTab:init(cls: any)
	J.Component.init(self)
	local PixelScene, Messages = J.PixelScene, J.Messages

	self.title = PixelScene.renderTextBlock(Messages.titleCase(Messages.get(WndHeroInfo, "talents")), 9)
	self.title:hardlight(J.Window.TITLE_COLOR)
	self:add(self.title)

	self.message = PixelScene.renderTextBlock(Messages.get(WndHeroInfo, "talents_msg"), 6)
	self:add(self.message)

	local talents = Class.make(J.ArrayList)
	J.Talent.initClassTalents(cls, talents)
	talents:get(2):clear() -- we show T3 talents with subclasses

	self.talentPane = Class.make(J.TalentsPane, J.TalentButton.Mode.INFO, talents)
	self:add(self.talentPane)
end

function TalentInfoTab:layout()
	J.Component.layout(self)
	local title, message = self.title, self.message
	local width = self._width

	title:setPos(f32(width - title:width()) / 2, MARGIN)
	message:maxWidth(Jm.toInt(width))
	message:setPos(0, f32(title:bottom() + 4 * MARGIN))

	self.talentPane:setRect(0, f32(message:bottom() + 3 * MARGIN), width, 85)

	self._height = math.max(self._height, self.talentPane:bottom())
end

-- the layout the subclass and armor ability tabs share: descriptions with an info button each
local function layoutEntries(self: any, descs: any, infos: any)
	local title, message = self.title, self.message
	local width = self._width

	title:setPos(f32(width - title:width()) / 2, MARGIN)
	message:maxWidth(Jm.toInt(width))
	message:setPos(0, f32(title:bottom() + 4 * MARGIN))

	local pos = f32(message:bottom() + 4 * MARGIN)

	for i = 0, descs.length - 1 do
		descs[i]:maxWidth(Jm.toInt(width) - 20)
		descs[i]:setPos(0, pos)

		infos[i]:setRect(width - 20, f32(descs[i]:top() + f32(descs[i]:height() - 20) / 2), 20, 20)

		pos = f32(descs[i]:bottom() + 4 * MARGIN)
	end

	self._height = math.max(self._height, f32(pos - 4 * MARGIN))
end

-- ---------------- SubclassInfoTab ----------------

SubclassInfoTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndHeroInfo$SubclassInfoTab", J.Component)
WndHeroInfo.SubclassInfoTab = SubclassInfoTab

function SubclassInfoTab:init(cls: any)
	J.Component.init(self)
	local PixelScene, Messages, Icons = J.PixelScene, J.Messages, J.Icons

	self.title = PixelScene.renderTextBlock(Messages.titleCase(Messages.get(WndHeroInfo, "subclasses")), 9)
	self.title:hardlight(J.Window.TITLE_COLOR)
	self:add(self.title)

	self.message = PixelScene.renderTextBlock(Messages.get(WndHeroInfo, "subclasses_msg"), 6)
	self:add(self.message)

	local subClasses = cls:subClasses()

	self.subClsDescs = J.JArray.new(subClasses.length)
	self.subClsInfos = J.JArray.new(subClasses.length)

	for i = 0, subClasses.length - 1 do
		self.subClsDescs[i] = PixelScene.renderTextBlock(subClasses[i]:shortDesc(), 6)
		local finalI = i
		local info = Class.make(J.IconButton, Icons.get(Icons.INFO))
		function info.onClick(_btn: any)
			J.Game.scene():addToFront(Class.make(J.WndInfoSubclass, cls, subClasses[finalI]))
		end
		self.subClsInfos[i] = info
		self:add(self.subClsDescs[i])
		self:add(self.subClsInfos[i])
	end
end

function SubclassInfoTab:layout()
	J.Component.layout(self)
	layoutEntries(self, self.subClsDescs, self.subClsInfos)
end

-- ---------------- ArmorAbilityInfoTab ----------------

ArmorAbilityInfoTab =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndHeroInfo$ArmorAbilityInfoTab", J.Component)
WndHeroInfo.ArmorAbilityInfoTab = ArmorAbilityInfoTab

function ArmorAbilityInfoTab:init(cls: any)
	J.Component.init(self)
	local PixelScene, Messages, Icons = J.PixelScene, J.Messages, J.Icons

	self.title = PixelScene.renderTextBlock(Messages.titleCase(Messages.get(WndHeroInfo, "abilities")), 9)
	self.title:hardlight(J.Window.TITLE_COLOR)
	self:add(self.title)

	self.message = PixelScene.renderTextBlock(Messages.get(WndHeroInfo, "abilities_msg"), 6)
	self:add(self.message)

	local abilities = cls:armorAbilities()

	self.abilityDescs = J.JArray.new(abilities.length)
	self.abilityInfos = J.JArray.new(abilities.length)

	for i = 0, abilities.length - 1 do
		self.abilityDescs[i] = PixelScene.renderTextBlock(abilities[i]:shortDesc(), 6)
		local finalI = i
		local info = Class.make(J.IconButton, Icons.get(Icons.INFO))
		function info.onClick(_btn: any)
			J.Game.scene():addToFront(Class.make(J.WndInfoArmorAbility, cls, abilities[finalI]))
		end
		self.abilityInfos[i] = info
		self:add(self.abilityDescs[i])
		self:add(self.abilityInfos[i])
	end
end

function ArmorAbilityInfoTab:layout()
	J.Component.layout(self)
	layoutEntries(self, self.abilityDescs, self.abilityInfos)
end

return WndHeroInfo
