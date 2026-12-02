-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/ReclaimTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static array COLORS of ItemSprite.Glowing is made on first use (`colors()`), as Ankh's and
-- Armor's glowings are: made at load it would load the sprites with the spell.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local TargetedSpell = J.TargetedSpell
local ReclaimTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.ReclaimTrap", TargetedSpell)

local OUT_QUANTITY = 5

function ReclaimTrap:init()
	TargetedSpell.init(self)
	self._image = J.ItemSpriteSheet.RECLAIM_TRAP

	self.talentChance = f32(1 / OUT_QUANTITY)
end

function ReclaimTrap:affectTarget(bolt: any, hero: any)
	local Dungeon = J.Dungeon
	local ReclaimedTrap = ReclaimTrap.ReclaimedTrap

	local storedTrap = nil
	if hero:buff(ReclaimedTrap) ~= nil then
		storedTrap = hero:buff(ReclaimedTrap).trap
		hero:buff(ReclaimedTrap):detach()
	end

	if storedTrap == nil then
		local t = Dungeon.level.traps:get(bolt.collisionPos)
		if t ~= nil and t.active and t.visible then
			t:disarm() --even disarms traps that normally wouldn't be

			J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
			J.ScrollOfRecharging.charge(hero)
			J.Buff.affect(hero, ReclaimedTrap).trap = Class.of(t)

			J.Bestiary.setSeen(Class.of(t))
		else
			J.GLog.w(J.Messages.get(self, "no_trap"))
		end

		--spell is not consumed, so doesn't count as a full use
		J.Invisibility.dispel()
		J.Item.curUser:spendAndNext(self:timeToCast())
	else
		local t = J.Reflection.newInstance(storedTrap)
		t.pos = bolt.collisionPos
		t.reclaimed = true
		J.Bestiary.countEncounter(Class.of(t))
		t:activate()
		self:onSpellused()
	end
end

function ReclaimTrap:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local desc = TargetedSpell.desc(self)
	local ReclaimedTrap = ReclaimTrap.ReclaimedTrap
	if Dungeon.hero ~= nil and Dungeon.hero.belongings:contains(self) and Dungeon.hero:buff(ReclaimedTrap) ~= nil then
		desc ..= "\n\n" .. Messages.get(self, "desc_trap", Messages.get(Dungeon.hero:buff(ReclaimedTrap).trap, "name"))
	end
	return desc
end

local COLORS: any = nil
local function colors(): any
	if COLORS == nil then
		local Glowing = J.ItemSprite.Glowing
		COLORS = J.JArray.of(
			Class.make(Glowing, 0xFF0000),
			Class.make(Glowing, 0xFF8000),
			Class.make(Glowing, 0xFFFF00),
			Class.make(Glowing, 0x00FF00),
			Class.make(Glowing, 0x00FFFF),
			Class.make(Glowing, 0x8000FF),
			Class.make(Glowing, 0xFFFFFF),
			Class.make(Glowing, 0x808080),
			Class.make(Glowing, 0x000000)
		)
	end
	return COLORS
end
ReclaimTrap.colors = colors

function ReclaimTrap:glowing(): any
	local Dungeon = J.Dungeon
	local ReclaimedTrap = ReclaimTrap.ReclaimedTrap
	if Dungeon.hero ~= nil and Dungeon.hero.belongings:contains(self) and Dungeon.hero:buff(ReclaimedTrap) ~= nil then
		return colors()[J.Reflection.newInstance(Dungeon.hero:buff(ReclaimedTrap).trap).color]
	end
	return nil
end

function ReclaimTrap:value(): number
	return Jm.toInt(f32(60 * f32(self._quantity / OUT_QUANTITY)))
end

function ReclaimTrap:energyVal(): number
	return Jm.toInt(f32(12 * f32(self._quantity / OUT_QUANTITY)))
end

-- ---------- ReclaimTrap.Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.ReclaimTrap$Recipe", SimpleRecipe)
ReclaimTrap.Recipe = Recipe
Recipe.OUT_QUANTITY = OUT_QUANTITY

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.ScrollOfMagicMapping, J.MetalShard)
	self.inQuantity = J.JArray.of(1, 1)

	self._cost = 8

	self.output = ReclaimTrap
	self.outQuantity = OUT_QUANTITY
end

function Recipe:brew(ingredients: any): any
	J.Catalog.countUse(J.MetalShard)
	return SimpleRecipe.brew(self, ingredients)
end

-- ---------- ReclaimedTrap ----------

local Buff = J.Buff
local ReclaimedTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.ReclaimTrap$ReclaimedTrap", Buff)
ReclaimTrap.ReclaimedTrap = ReclaimedTrap

function ReclaimedTrap:init()
	Buff.init(self)
	self.revivePersists = true

	self.trap = nil
end

local TRAP = "trap"

function ReclaimedTrap:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(TRAP, self.trap)
end

function ReclaimedTrap:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.trap = bundle:getClass(TRAP)
end

return ReclaimTrap
