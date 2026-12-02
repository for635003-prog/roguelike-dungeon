-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/journal/Catalog.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field useCount shares its name with the static useCount(cls): the field is `_useCount`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

--For items, but includes a few item-like effects, such as enchantments
local Catalog = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.journal.Catalog", {
	--EQUIPMENT
	"MELEE_WEAPONS",
	"ARMOR",
	"ENCHANTMENTS",
	"GLYPHS",
	"THROWN_WEAPONS",
	"WANDS",
	"RINGS",
	"ARTIFACTS",
	"TRINKETS",
	"MISC_EQUIPMENT",

	--CONSUMABLES
	"POTIONS",
	"SEEDS",
	"SCROLLS",
	"STONES",
	"FOOD",
	"EXOTIC_POTIONS",
	"EXOTIC_SCROLLS",
	"BOMBS",
	"TIPPED_DARTS",
	"BREWS_ELIXIRS",
	"SPELLS",
	"MISC_CONSUMABLES",
})

-- seen: tracks whether an item has been collected while identified
-- _useCount: tracks upgrades spent for equipment, uses for consumables (the field useCount, which
-- shares its name with the static useCount(cls))
-- (both LinkedHashMap<Class, ...>, made in __clinit)

function Catalog:items(): any
	return self.seen:keySet()
end

--should only be used when initializing
function Catalog:addItems(...: any)
	local n = select("#", ...)
	local items = if n == 1 and J.JArray.isArray((...)) then (...) else J.JArray.of(...)
	for _, item in items do
		self.seen:put(item, false)
		self._useCount:put(item, 0)
	end
end

function Catalog:title(): string
	return J.Messages.get(self, self:name() .. ".title")
end

function Catalog:totalItems(): number
	return self.seen:size()
end

function Catalog:totalSeen(): number
	local seenTotal = 0
	for _, itemSeen in self.seen:values() do
		if itemSeen then
			seenTotal += 1
		end
	end
	return seenTotal
end

Catalog.equipmentCatalogs = nil :: any
Catalog.consumableCatalogs = nil :: any

function Catalog.__clinit()
	for _, cat in Catalog.values() do
		cat.seen = Class.make(J.LinkedHashMap)
		cat._useCount = Class.make(J.LinkedHashMap)
	end

	local Category = J.Generator.Category
	local Enchantment, Glyph = J.Weapon.Enchantment, J.Armor.Glyph
	Enchantment.tables()
	Glyph.tables()

	Catalog.MELEE_WEAPONS:addItems(Category.WEP_T1.classes)
	Catalog.MELEE_WEAPONS:addItems(Category.WEP_T2.classes)
	Catalog.MELEE_WEAPONS:addItems(Category.WEP_T3.classes)
	Catalog.MELEE_WEAPONS:addItems(Category.WEP_T4.classes)
	Catalog.MELEE_WEAPONS:addItems(Category.WEP_T5.classes)

	Catalog.ARMOR:addItems(Category.ARMOR.classes)

	Catalog.THROWN_WEAPONS:addItems(Category.MIS_T1.classes)
	Catalog.THROWN_WEAPONS:addItems(Category.MIS_T2.classes)
	Catalog.THROWN_WEAPONS:addItems(Category.MIS_T3.classes)
	Catalog.THROWN_WEAPONS:addItems(Category.MIS_T4.classes)
	Catalog.THROWN_WEAPONS:addItems(Category.MIS_T5.classes)

	Catalog.ENCHANTMENTS:addItems(Enchantment.common)
	Catalog.ENCHANTMENTS:addItems(Enchantment.uncommon)
	Catalog.ENCHANTMENTS:addItems(Enchantment.rare)
	Catalog.ENCHANTMENTS:addItems(Enchantment.curses)

	Catalog.GLYPHS:addItems(Glyph.common)
	Catalog.GLYPHS:addItems(Glyph.uncommon)
	Catalog.GLYPHS:addItems(Glyph.rare)
	Catalog.GLYPHS:addItems(Glyph.curses)

	Catalog.WANDS:addItems(Category.WAND.classes)

	Catalog.RINGS:addItems(Category.RING.classes)

	Catalog.ARTIFACTS:addItems(Category.ARTIFACT.classes)

	Catalog.TRINKETS:addItems(Category.TRINKET.classes)

	Catalog.MISC_EQUIPMENT:addItems(
		J.BrokenSeal,
		J.SpiritBow,
		J.Waterskin,
		J.VelvetPouch,
		J.PotionBandolier,
		J.ScrollHolder,
		J.MagicalHolster,
		J.Amulet
	)

	Catalog.POTIONS:addItems(Category.POTION.classes)

	Catalog.SCROLLS:addItems(Category.SCROLL.classes)

	Catalog.SEEDS:addItems(Category.SEED.classes)

	Catalog.STONES:addItems(Category.STONE.classes)

	Catalog.FOOD:addItems(
		J.Food,
		J.Pasty,
		J.MysteryMeat,
		J.ChargrilledMeat,
		J.StewedMeat,
		J.FrozenCarpaccio,
		J.SmallRation,
		J.Berry,
		J.SupplyRation,
		J.Blandfruit,
		J.PhantomMeat,
		J.MeatPie
	)

	Catalog.EXOTIC_POTIONS:addItems(J.ExoticPotion.exoToReg:keySet():toArray())

	Catalog.EXOTIC_SCROLLS:addItems(J.ExoticScroll.exoToReg:keySet():toArray())

	Catalog.BOMBS:addItems(
		J.Bomb,
		J.FrostBomb,
		J.Firebomb,
		J.get("spd/items/bombs/SmokeBomb"),
		J.RegrowthBomb,
		J.WoollyBomb,
		J.Noisemaker,
		J.FlashBangBomb,
		J.HolyBomb,
		J.ArcaneBomb,
		J.ShrapnelBomb
	)

	Catalog.TIPPED_DARTS:addItems(J.TippedDart.types():values():toArray())

	Catalog.BREWS_ELIXIRS:addItems(
		J.UnstableBrew,
		J.InfernalBrew,
		J.BlizzardBrew,
		J.ShockingBrew,
		J.CausticBrew,
		J.AquaBrew,
		J.ElixirOfHoneyedHealing,
		J.ElixirOfAquaticRejuvenation,
		J.ElixirOfArcaneArmor,
		J.ElixirOfDragonsBlood,
		J.ElixirOfIcyTouch,
		J.ElixirOfToxicEssence,
		J.ElixirOfMight,
		J.ElixirOfFeatherFall
	)

	Catalog.SPELLS:addItems(
		J.UnstableSpell,
		J.WildEnergy,
		J.TelekineticGrab,
		J.PhaseShift,
		J.Alchemize,
		J.CurseInfusion,
		J.MagicalInfusion,
		J.Recycle,
		J.ReclaimTrap,
		J.SummonElemental,
		J.BeaconOfReturning
	)

	Catalog.MISC_CONSUMABLES:addItems(
		J.Gold,
		J.EnergyCrystal,
		J.Dewdrop,
		J.IronKey,
		J.GoldenKey,
		J.CrystalKey,
		J.WornKey,
		J.TrinketCatalyst,
		J.Stylus,
		J.Torch,
		J.Honeypot,
		J.Ankh,
		J.CorpseDust,
		J.Embers,
		J.CeremonialCandle,
		J.DarkGold,
		J.EscapeCrystal,
		J.VaultBeacon,
		J.DwarfToken,
		J.ImpStatue,
		J.GooBlob,
		J.TengusMask,
		J.MetalShard,
		J.KingsCrown,
		J.LiquidMetal,
		J.ArcaneResin,
		J.SealShard,
		J.BrokenStaff,
		J.CloakScrap,
		J.BowFragment,
		J.BrokenHilt,
		J.TornPage
	)

	local equipmentCatalogs = Class.make(J.ArrayList)
	equipmentCatalogs:add(Catalog.MELEE_WEAPONS)
	equipmentCatalogs:add(Catalog.ARMOR)
	equipmentCatalogs:add(Catalog.ENCHANTMENTS)
	equipmentCatalogs:add(Catalog.GLYPHS)
	equipmentCatalogs:add(Catalog.THROWN_WEAPONS)
	equipmentCatalogs:add(Catalog.WANDS)
	equipmentCatalogs:add(Catalog.RINGS)
	equipmentCatalogs:add(Catalog.ARTIFACTS)
	equipmentCatalogs:add(Catalog.TRINKETS)
	equipmentCatalogs:add(Catalog.MISC_EQUIPMENT)
	Catalog.equipmentCatalogs = equipmentCatalogs

	local consumableCatalogs = Class.make(J.ArrayList)
	consumableCatalogs:add(Catalog.POTIONS)
	consumableCatalogs:add(Catalog.SCROLLS)
	consumableCatalogs:add(Catalog.SEEDS)
	consumableCatalogs:add(Catalog.STONES)
	consumableCatalogs:add(Catalog.FOOD)
	consumableCatalogs:add(Catalog.EXOTIC_POTIONS)
	consumableCatalogs:add(Catalog.EXOTIC_SCROLLS)
	consumableCatalogs:add(Catalog.BOMBS)
	consumableCatalogs:add(Catalog.TIPPED_DARTS)
	consumableCatalogs:add(Catalog.BREWS_ELIXIRS)
	consumableCatalogs:add(Catalog.SPELLS)
	consumableCatalogs:add(Catalog.MISC_CONSUMABLES)
	Catalog.consumableCatalogs = consumableCatalogs
end

function Catalog.isSeen(cls: any): boolean
	for _, cat in Catalog.values() do
		if cat.seen:containsKey(cls) then
			return cat.seen:get(cls)
		end
	end
	return false
end

function Catalog.setSeen(cls: any)
	for _, cat in Catalog.values() do
		if cat.seen:containsKey(cls) and not cat.seen:get(cls) then
			cat.seen:put(cls, true)
			J.Journal.saveNeeded = true
		end
	end
	J.Badges.validateCatalogBadges()
end

function Catalog.useCount(cls: any): number
	for _, cat in Catalog.values() do
		if cat._useCount:containsKey(cls) then
			return cat._useCount:get(cls)
		end
	end
	return 0
end

function Catalog.countUse(cls: any)
	Catalog.countUses(cls, 1)
end

function Catalog.countUses(cls: any, uses: number)
	local INT_MAX = J.Jm.INT_MAX
	for _, cat in Catalog.values() do
		if cat._useCount:containsKey(cls) and cat._useCount:get(cls) ~= INT_MAX then
			cat._useCount:put(cls, J.Jm.i32(cat._useCount:get(cls) + uses))
			if cat._useCount:get(cls) < -1000000000 then --to catch cases of overflow
				cat._useCount:put(cls, INT_MAX)
			end
			J.Journal.saveNeeded = true
		end
	end
end

local CATALOG_CLASSES = "catalog_classes"
local CATALOG_SEEN = "catalog_seen"
local CATALOG_USES = "catalog_uses"

function Catalog.store(bundle: any)
	local classes = Class.make(J.ArrayList)
	local seen = Class.make(J.ArrayList)
	local uses = Class.make(J.ArrayList)

	for _, cat in Catalog.values() do
		for _, item in cat:items() do
			if cat.seen:get(item) or cat._useCount:get(item) > 0 then
				classes:add(item)
				seen:add(cat.seen:get(item))
				uses:add(cat._useCount:get(item))
			end
		end
	end

	local storeCls = J.JArray.new(classes:size())
	local storeSeen = J.JArray.new(seen:size(), false)
	local storeUses = J.JArray.new(uses:size(), 0)

	for i = 0, storeCls.length - 1 do
		storeCls[i] = classes:get(i)
		storeSeen[i] = seen:get(i)
		storeUses[i] = uses:get(i)
	end

	bundle:put(CATALOG_CLASSES, storeCls)
	bundle:put(CATALOG_SEEN, storeSeen)
	bundle:put(CATALOG_USES, storeUses)
end

function Catalog.restore(bundle: any)
	if bundle:contains(CATALOG_CLASSES) then
		local classes = bundle:getClassArray(CATALOG_CLASSES)
		local seen = bundle:getBooleanArray(CATALOG_SEEN)
		local uses = bundle:getIntArray(CATALOG_USES)

		for i = 0, classes.length - 1 do
			for _, cat in Catalog.values() do
				if cat.seen:containsKey(classes[i]) then
					cat.seen:put(classes[i], seen[i])
					cat._useCount:put(classes[i], uses[i])
				end
			end
		end
	end
end

function Catalog.unload()
	for _, cat in Catalog.values() do
		for _, cls in cat.seen:keySet() do
			cat.seen:put(cls, false)
			cat._useCount:put(cls, 0)
		end
	end
end

return Catalog
