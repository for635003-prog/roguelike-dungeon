-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/AntiMagic.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- RESISTS is filled by the static initializer. ScrollOfPsionicBlast has landed and is added
-- directly. Java's HashSet of classes iterates in identity-hash order; this one in the order of the
-- original's adds.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local AntiMagic = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.AntiMagic", Glyph)

local TEAL: any = nil

function AntiMagic.__clinit()
	local RESISTS = Class.make(J.HashSet)
	AntiMagic.RESISTS = RESISTS
	-- a class by its simple name, nested names after `$`
	local function add(name: string)
		local cls = nil
		for part in string.gmatch(name, "[^%$]+") do
			cls = if cls == nil then J[part] else cls[part]
		end
		RESISTS:add(cls)
	end
	add("MagicalSleep")
	add("Charm")
	add("Weakness")
	add("Vulnerable")
	add("Hex")
	add("Degrade")

	add("DisintegrationTrap")
	add("GrimTrap")

	add("ArcaneBomb")
	add("HolyBomb$HolyDamage")
	add("ScrollOfRetribution")
	RESISTS:add(J.ScrollOfPsionicBlast)
	add("ScrollOfTeleportation")
	add("HolyDart")

	add("GuidingLight")
	add("HolyWeapon")
	add("Sunray")
	add("HolyLance")
	add("Smite")
	add("Judgement")

	add("ElementalBlast")
	add("CursedWand")
	add("WandOfBlastWave")
	add("WandOfDisintegration")
	add("WandOfFireblast")
	add("WandOfFrost")
	add("WandOfLightning")
	add("WandOfLivingEarth")
	add("WandOfMagicMissile")
	add("WandOfPrismaticLight")
	add("WandOfTransfusion")
	add("WandOfWarding$Ward")

	add("ChaliceOfBlood")

	add("ElementalStrike")
	add("Blazing")
	add("Shocking")
	add("Grim")
	add("Crystal")

	add("WarpBeacon")

	add("DM100$LightningBolt")
	add("Shaman$EarthenBolt")
	add("CrystalWisp$LightBeam")
	add("Warlock$DarkBolt")
	add("Eye$DeathGaze")
	add("YogFist$BrightFist$LightBeam")
	add("YogFist$DarkFist$DarkBolt")
end

function AntiMagic:proc(_armor: any, _attacker: any, _defender: any, damage: number): number
	--no proc effect, triggers in Char.damage
	return damage
end

function AntiMagic.drRoll(owner: any, level: number): number
	if level == -1 then
		return 0
	else
		return J.Random.NormalIntRange(
			Jm.round(f32(level * Glyph.genericProcChanceMultiplier(owner))),
			Jm.round(f32(f32(3 + f32(level * f32(1.5))) * Glyph.genericProcChanceMultiplier(owner)))
		)
	end
end

function AntiMagic:glowing(): any
	if TEAL == nil then
		TEAL = Class.make(J.ItemSprite.Glowing, 0x88EEFF)
	end
	return TEAL
end

return AntiMagic
