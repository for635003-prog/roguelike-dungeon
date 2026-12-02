-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/SummonElemental.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field initializer's anonymous WndBag.ItemSelector `selector` is made per spell in init, as
-- InventoryScroll's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Spell = J.Spell
local SummonElemental = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.SummonElemental", Spell)

SummonElemental.AC_IMBUE = "IMBUE"

local OUT_QUANTITY = 6

-- Elemental.<name>.class
local function ele(name: string): any
	return J.Elemental[name]
end

-- new WndBag.ItemSelector(){...}
local function newItemSelector(): any
	return Class.make(J.WndBag.ItemSelector)
end

function SummonElemental:init()
	Spell.init(self)
	self._image = J.ItemSpriteSheet.SUMMON_ELE

	self.talentChance = f32(1 / OUT_QUANTITY)

	self.summonClass = ele("AllyNewBornElemental")

	local this = self
	local selector = newItemSelector()
	selector.textPrompt = function(_s: any): string
		return J.Messages.get(SummonElemental, "imbue_prompt")
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return item:isIdentified()
			and (
				Class.isA(item, J.PotionOfLiquidFlame)
				or Class.isA(item, J.PotionOfFrost)
				or Class.isA(item, J.ScrollOfRecharging)
				or Class.isA(item, J.ScrollOfTransmutation)
			)
	end
	selector.onSelect = function(_s: any, item: any)
		this:onImbueSelect(item)
	end
	self.selector = selector
end

function SummonElemental:actions(hero: any): any
	local actions = Spell.actions(self, hero)
	actions:add(SummonElemental.AC_IMBUE)
	return actions
end

function SummonElemental:execute(hero: any, action: string?)
	Spell.execute(self, hero, action)

	if action == SummonElemental.AC_IMBUE then
		J.GameScene.selectItem(self.selector)
	end
end

function SummonElemental:onCast(hero: any)
	local Actor = J.Actor
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	local Random = J.Random
	local ScrollOfTeleportation = J.ScrollOfTeleportation
	local curUser = J.Item.curUser

	local spawnPoints = Class.make(J.ArrayList)

	for i = 0, PathFinder.NEIGHBOURS8.length - 1 do
		local p = hero.pos + PathFinder.NEIGHBOURS8[i]
		if Actor.findChar(p) == nil and Dungeon.level.passable[p] then
			spawnPoints:add(p)
		end
	end

	if not spawnPoints:isEmpty() then
		local Elemental = J.Elemental
		local InvisAlly = SummonElemental.InvisAlly
		for _, ch in Actor.chars() do
			if Class.isA(ch, Elemental) and ch:buff(InvisAlly) ~= nil then
				ScrollOfTeleportation.appear(ch, Random.element(spawnPoints))
				ch.state = ch.HUNTING
				curUser:spendAndNext(Actor.TICK)
				return
			end
		end

		local elemental = J.Reflection.newInstance(self.summonClass)
		J.GameScene.add(elemental)
		J.Buff.affect(elemental, InvisAlly)
		elemental:setSummonedALly()
		elemental.HP = elemental.HT
		ScrollOfTeleportation.appear(elemental, Random.element(spawnPoints))
		J.Invisibility.dispel(curUser)
		curUser.sprite:operate(curUser.pos)
		curUser:spendAndNext(Actor.TICK)

		self:detach(Dungeon.hero.belongings.backpack)
		J.Catalog.countUse(Class.of(self))
		if Random.Float() < self.talentChance then
			J.Talent.onScrollUsed(curUser, curUser.pos, self.talentFactor, Class.of(self))
		end
	else
		J.GLog.w(J.Messages.get(J.SpiritHawk, "no_space"))
	end
end

function SummonElemental:glowing(): any
	local Glowing = J.ItemSprite.Glowing
	local summonClass = self.summonClass
	if summonClass == ele("FireElemental") then
		return Class.make(Glowing, 0xFFBB33)
	end
	if summonClass == ele("FrostElemental") then
		return Class.make(Glowing, 0x8EE3FF)
	end
	if summonClass == ele("ShockElemental") then
		return Class.make(Glowing, 0xFFFF85)
	end
	if summonClass == ele("ChaosElemental") then
		return Class.make(Glowing, 0xE3E3E3, 0.5)
	end
	return Spell.glowing(self)
end

function SummonElemental:desc(): string
	local Messages = J.Messages
	local summonClass = self.summonClass
	local desc = Spell.desc(self)

	desc ..= "\n\n"

	if summonClass == ele("AllyNewBornElemental") then
		desc ..= Messages.get(self, "desc_newborn")
	end
	if summonClass == ele("FireElemental") then
		desc ..= Messages.get(self, "desc_fire")
	end
	if summonClass == ele("FrostElemental") then
		desc ..= Messages.get(self, "desc_frost")
	end
	if summonClass == ele("ShockElemental") then
		desc ..= Messages.get(self, "desc_shock")
	end
	if summonClass == ele("ChaosElemental") then
		desc ..= Messages.get(self, "desc_chaos")
	end

	return desc
end

local SUMMON_CLASS = "summon_class"

function SummonElemental:storeInBundle(bundle: any)
	Spell.storeInBundle(self, bundle)
	bundle:put(SUMMON_CLASS, self.summonClass)
end

function SummonElemental:restoreFromBundle(bundle: any)
	Spell.restoreFromBundle(self, bundle)
	if bundle:contains(SUMMON_CLASS) then
		self.summonClass = bundle:getClass(SUMMON_CLASS)
	end

	local ItemSpriteSheet = J.ItemSpriteSheet
	local summonClass = self.summonClass
	if summonClass == ele("AllyNewBornElemental") then
		self._image = ItemSpriteSheet.SUMMON_ELE
	end
	if summonClass == ele("FireElemental") then
		self._image = ItemSpriteSheet.SUMMON_ELE_FIRE
	end
	if summonClass == ele("FrostElemental") then
		self._image = ItemSpriteSheet.SUMMON_ELE_FROST
	end
	if summonClass == ele("ShockElemental") then
		self._image = ItemSpriteSheet.SUMMON_ELE_SHOCK
	end
	if summonClass == ele("ChaosElemental") then
		self._image = ItemSpriteSheet.SUMMON_ELE_CHAOS
	end
end

-- selector.onSelect(item)
function SummonElemental:onImbueSelect(item: any)
	if item == nil then
		return
	end

	local Dungeon = J.Dungeon
	local Sample = J.Sample
	local Sounds = J.Assets.Sounds
	local ItemSpriteSheet = J.ItemSpriteSheet
	local curUser = J.Item.curUser

	item:detach(Dungeon.hero.belongings.backpack)
	if Class.isA(item, J.PotionOfLiquidFlame) then
		Sample.INSTANCE:play(Sounds.BURNING)
		curUser.sprite:emitter():burst(J.FlameParticle.FACTORY, 12)
		self.summonClass = ele("FireElemental")
		self._image = ItemSpriteSheet.SUMMON_ELE_FIRE
	elseif Class.isA(item, J.PotionOfFrost) then
		Sample.INSTANCE:play(Sounds.SHATTER)
		curUser.sprite:emitter():burst(J.MagicMissile.MagicParticle.FACTORY, 12)
		self.summonClass = ele("FrostElemental")
		self._image = ItemSpriteSheet.SUMMON_ELE_FROST
	elseif Class.isA(item, J.ScrollOfRecharging) then
		Sample.INSTANCE:play(Sounds.ZAP)
		curUser.sprite:emitter():burst(J.ShaftParticle.FACTORY, 12)
		self.summonClass = ele("ShockElemental")
		self._image = ItemSpriteSheet.SUMMON_ELE_SHOCK
	elseif Class.isA(item, J.ScrollOfTransmutation) then
		Sample.INSTANCE:play(Sounds.READ)
		curUser.sprite:emitter():burst(J.RainbowParticle.BURST, 12)
		self.summonClass = ele("ChaosElemental")
		self._image = ItemSpriteSheet.SUMMON_ELE_CHAOS
	end

	curUser.sprite:operate(curUser.pos)

	J.Item.updateQuickslot()
end

-- ---------- InvisAlly ----------

local AllyBuff = J.AllyBuff
local InvisAlly = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.SummonElemental$InvisAlly", AllyBuff)
SummonElemental.InvisAlly = InvisAlly

function InvisAlly:fx(on: boolean)
	local CharSprite = J.CharSprite
	if on then
		self.target.sprite:add(CharSprite.State.HEARTS)
	else
		self.target.sprite:remove(CharSprite.State.HEARTS)
	end
end

-- ---------- SummonElemental.Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.SummonElemental$Recipe", SimpleRecipe)
SummonElemental.Recipe = Recipe
Recipe.OUT_QUANTITY = OUT_QUANTITY

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.Embers)
	self.inQuantity = J.JArray.of(1)

	self._cost = 10

	self.output = SummonElemental
	self.outQuantity = OUT_QUANTITY
end

return SummonElemental
