-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/journal/Bestiary.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field encounterCount shares its name with the static encounterCount(cls): the field is
-- `_encounterCount`. classConversions is a HashMap keyed by Class; only get and containsKey read
-- it, so its order never shows.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

--contains all the game's various entities, mostly enemies, NPCS, and allies, but also traps and plants
local Bestiary = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.journal.Bestiary", {
	"REGIONAL",
	"BOSSES",
	"UNIVERSAL",
	"RARE",
	"QUEST",
	"NEUTRAL",
	"ALLY",
	"TRAP",
	"PLANT",
})

-- seen: tracks whether an entity has been encountered
-- _encounterCount: tracks enemy kills, trap activations, plant tramples, or just sets to 1 for
-- seen on allies (the field encounterCount, which shares its name with the static
-- encounterCount(cls))
-- (both LinkedHashMap<Class, ...>, made in __clinit)

--should only be used when initializing
function Bestiary:addEntities(...: any)
	for i = 1, select("#", ...) do
		local cls = select(i, ...)
		self.seen:put(cls, false)
		self._encounterCount:put(cls, 0)
	end
end

function Bestiary:entities(): any
	return self.seen:keySet()
end

function Bestiary:title(): string
	return J.Messages.get(self, self:name() .. ".title")
end

function Bestiary:totalEntities(): number
	return self.seen:size()
end

function Bestiary:totalSeen(): number
	local seenTotal = 0
	for _, entitySeen in self.seen:values() do
		if entitySeen then
			seenTotal += 1
		end
	end
	return seenTotal
end

--some mobs and traps have different internal classes in some cases, so need to convert here
local classConversions: any = nil

function Bestiary.__clinit()
	for _, cat in Bestiary.values() do
		cat.seen = Class.make(J.LinkedHashMap)
		cat._encounterCount = Class.make(J.LinkedHashMap)
	end

	local Shaman, Elemental, YogDzewa, YogFist = J.Shaman, J.Elemental, J.YogDzewa, J.YogFist
	local WandOfWarding, WandOfRegrowth = J.WandOfWarding, J.WandOfRegrowth

	Bestiary.REGIONAL:addEntities(
		J.Rat,
		J.Snake,
		J.Gnoll,
		J.Swarm,
		J.Crab,
		J.Slime,
		J.Skeleton,
		J.Thief,
		J.DM100,
		J.Guard,
		J.Necromancer,
		J.Bat,
		J.Brute,
		Shaman.RedShaman,
		Shaman.BlueShaman,
		Shaman.PurpleShaman,
		J.Spinner,
		J.DM200,
		J.Ghoul,
		Elemental.FireElemental,
		Elemental.FrostElemental,
		Elemental.ShockElemental,
		J.Warlock,
		J.Monk,
		J.Golem,
		J.RipperDemon,
		J.DemonSpawner,
		J.Succubus,
		J.Eye,
		J.Scorpio
	)

	Bestiary.BOSSES:addEntities(
		J.Goo,
		J.Tengu,
		J.Pylon,
		J.DM300,
		J.DwarfKing,
		YogDzewa.Larva,
		YogFist.BurningFist,
		YogFist.SoiledFist,
		YogFist.RottingFist,
		YogFist.RustedFist,
		YogFist.BrightFist,
		YogFist.DarkFist,
		YogDzewa
	)

	Bestiary.UNIVERSAL:addEntities(
		J.Wraith,
		J.Piranha,
		J.Mimic,
		J.GoldenMimic,
		J.EbonyMimic,
		J.Statue,
		J.GuardianTrap.Guardian,
		J.SentryRoom.Sentry
	)

	Bestiary.RARE:addEntities(
		J.Albino,
		J.GnollExile,
		J.HermitCrab,
		J.CausticSlime,
		J.Bandit,
		J.SpectralNecromancer,
		J.ArmoredBrute,
		J.DM201,
		Elemental.ChaosElemental,
		J.Senior,
		J.Acidic,
		J.TormentedSpirit,
		J.PhantomPiranha,
		J.CrystalMimic,
		J.ArmoredStatue
	)

	Bestiary.QUEST:addEntities(
		J.FetidRat,
		J.GnollTrickster,
		J.GreatCrab,
		Elemental.NewbornFireElemental,
		J.RotLasher,
		J.RotHeart,
		J.CrystalWisp,
		J.CrystalGuardian,
		J.CrystalSpire,
		J.GnollGuard,
		J.GnollSapper,
		J.GnollGeomancer,
		J.VaultSkeleton,
		J.VaultDM100,
		J.VaultShaman,
		J.VaultDM200,
		J.VaultSentry,
		J.VaultLaser,
		J.VaultBossElemental
	)

	Bestiary.NEUTRAL:addEntities(J.Ghost, J.RatKing, J.Shopkeeper, J.Wandmaker, J.Blacksmith, J.Imp, J.Sheep, J.Bee)

	Bestiary.ALLY:addEntities(
		J.MirrorImage,
		J.PrismaticImage,
		J.DriedRose.GhostHero,
		WandOfWarding.Ward,
		WandOfWarding.Ward.WardSentry,
		J.WandOfLivingEarth.EarthGuardian,
		J.ShadowClone.ShadowAlly,
		J.get("spd/actors/hero/abilities/rogue/SmokeBomb").NinjaLog,
		J.SpiritHawk.HawkAlly,
		J.PowerOfMany.LightAlly
	)

	Bestiary.TRAP:addEntities(
		J.WornDartTrap,
		J.PoisonDartTrap,
		J.DisintegrationTrap,
		J.GatewayTrap,
		J.ChillingTrap,
		J.BurningTrap,
		J.ShockingTrap,
		J.AlarmTrap,
		J.GrippingTrap,
		J.TeleportationTrap,
		J.OozeTrap,
		J.FrostTrap,
		J.BlazingTrap,
		J.StormTrap,
		J.GuardianTrap,
		J.FlashingTrap,
		J.WarpingTrap,
		J.ConfusionTrap,
		J.ToxicTrap,
		J.CorrosionTrap,
		J.FlockTrap,
		J.SummoningTrap,
		J.WeakeningTrap,
		J.CursingTrap,
		J.GeyserTrap,
		J.ExplosiveTrap,
		J.RockfallTrap,
		J.PitfallTrap,
		J.DistortionTrap,
		J.DisarmingTrap,
		J.GrimTrap
	)

	Bestiary.PLANT:addEntities(
		J.Rotberry,
		J.Sungrass,
		J.Fadeleaf,
		J.Icecap,
		J.Firebloom,
		J.Sorrowmoss,
		J.Swiftthistle,
		J.Blindweed,
		J.Stormvine,
		J.Earthroot,
		J.Mageroyal,
		J.Starflower,
		J.BlandfruitBush,
		WandOfRegrowth.Dewcatcher,
		WandOfRegrowth.Seedpod,
		WandOfRegrowth.Lotus
	)

	classConversions = Class.make(J.HashMap)
	classConversions:put(J.CorpseDust.DustWraith, J.Wraith)

	classConversions:put(J.Necromancer.NecroSkeleton, J.Skeleton)

	classConversions:put(J.TenguDartTrap, J.PoisonDartTrap)
	classConversions:put(J.GnollRockfallTrap, J.RockfallTrap)

	classConversions:put(J.VaultGhoul, J.Ghoul)
	classConversions:put(J.VaultElemental.Fire, Elemental.FireElemental)
	classConversions:put(J.VaultElemental.Frost, Elemental.FrostElemental)
	classConversions:put(J.VaultElemental.Shock, Elemental.ShockElemental)
	classConversions:put(J.VaultGolem, J.Golem)

	classConversions:put(J.DwarfKing.DKGhoul, J.Ghoul)
	classConversions:put(J.DwarfKing.DKWarlock, J.Warlock)
	classConversions:put(J.DwarfKing.DKMonk, J.Monk)
	classConversions:put(J.DwarfKing.DKGolem, J.Golem)

	classConversions:put(YogDzewa.YogRipper, J.RipperDemon)
	classConversions:put(YogDzewa.YogEye, J.Eye)
	classConversions:put(YogDzewa.YogScorpio, J.Scorpio)
end

function Bestiary.isSeen(cls: any): boolean
	for _, cat in Bestiary.values() do
		if cat.seen:containsKey(cls) then
			return cat.seen:get(cls)
		end
	end
	return false
end

function Bestiary.setSeen(cls: any)
	if classConversions:containsKey(cls) then
		cls = classConversions:get(cls)
	end
	for _, cat in Bestiary.values() do
		if cat.seen:containsKey(cls) and not cat.seen:get(cls) then
			cat.seen:put(cls, true)
			J.Journal.saveNeeded = true
		end
	end
	J.Badges.validateCatalogBadges()
end

function Bestiary.encounterCount(cls: any): number
	for _, cat in Bestiary.values() do
		if cat._encounterCount:containsKey(cls) then
			return cat._encounterCount:get(cls)
		end
	end
	return 0
end

--used primarily when bosses are killed and need to clean up their minions
Bestiary.skipCountingEncounters = false

function Bestiary.countEncounter(cls: any)
	Bestiary.countEncounters(cls, 1)
end

function Bestiary.countEncounters(cls: any, encounters: number)
	if Bestiary.skipCountingEncounters then
		return
	end
	if classConversions:containsKey(cls) then
		cls = classConversions:get(cls)
	end
	local INT_MAX = J.Jm.INT_MAX
	for _, cat in Bestiary.values() do
		if cat._encounterCount:containsKey(cls) and cat._encounterCount:get(cls) ~= INT_MAX then
			cat._encounterCount:put(cls, J.Jm.i32(cat._encounterCount:get(cls) + encounters))
			if cat._encounterCount:get(cls) < -1000000000 then --to catch cases of overflow
				cat._encounterCount:put(cls, INT_MAX)
			end
			J.Journal.saveNeeded = true
		end
	end
end

local BESTIARY_CLASSES = "bestiary_classes"
local BESTIARY_SEEN = "bestiary_seen"
local BESTIARY_ENCOUNTERS = "bestiary_encounters"

function Bestiary.store(bundle: any)
	local classes = Class.make(J.ArrayList)
	local seen = Class.make(J.ArrayList)
	local encounters = Class.make(J.ArrayList)

	for _, cat in Bestiary.values() do
		for _, entity in cat:entities() do
			if cat.seen:get(entity) or cat._encounterCount:get(entity) > 0 then
				classes:add(entity)
				seen:add(cat.seen:get(entity))
				encounters:add(cat._encounterCount:get(entity))
			end
		end
	end

	local storeCls = J.JArray.new(classes:size())
	local storeSeen = J.JArray.new(seen:size(), false)
	local storeEncounters = J.JArray.new(encounters:size(), 0)

	for i = 0, storeCls.length - 1 do
		storeCls[i] = classes:get(i)
		storeSeen[i] = seen:get(i)
		storeEncounters[i] = encounters:get(i)
	end

	bundle:put(BESTIARY_CLASSES, storeCls)
	bundle:put(BESTIARY_SEEN, storeSeen)
	bundle:put(BESTIARY_ENCOUNTERS, storeEncounters)
end

function Bestiary.restore(bundle: any)
	if
		bundle:contains(BESTIARY_CLASSES)
		and bundle:contains(BESTIARY_SEEN)
		and bundle:contains(BESTIARY_ENCOUNTERS)
	then
		local classes = bundle:getClassArray(BESTIARY_CLASSES)
		local seen = bundle:getBooleanArray(BESTIARY_SEEN)
		local encounters = bundle:getIntArray(BESTIARY_ENCOUNTERS)

		for i = 0, classes.length - 1 do
			for _, cat in Bestiary.values() do
				if cat.seen:containsKey(classes[i]) then
					cat.seen:put(classes[i], seen[i])
					cat._encounterCount:put(classes[i], encounters[i])
				end
			end
		end
	end
end

function Bestiary.unload()
	for _, cat in Bestiary.values() do
		for _, cls in cat.seen:keySet() do
			cat.seen:put(cls, false)
			cat._encounterCount:put(cls, 0)
		end
	end
end

return Bestiary
