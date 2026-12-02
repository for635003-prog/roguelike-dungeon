-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Stone.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Stone = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Stone", Glyph)

local GREY: any = nil

local testing = false

local function evasionMultiplier(): number
	local FerretTuft = J.FerretTuft
	return FerretTuft.evasionMultiplier()
end

function Stone:proc(_armor: any, attacker: any, defender: any, damage: number): number
	testing = true
	local accuracy = attacker:attackSkill(defender)
	local evasion = defender:defenseSkill(attacker)
	testing = false

	local Dungeon = J.Dungeon
	local HeroClass = J.HeroClass
	local Talent = J.Talent
	local Char = J.Char
	local Bless, Hex, Daze = J.Bless, J.Hex, J.Daze
	local ChampionEnemy = J.ChampionEnemy
	local AscensionChallenge = J.AscensionChallenge

	--FIXME this is duplicated here because these apply in hit(), not in attack/defenseskill
	-- the true solution is probably to refactor accuracy/evasion code a little bit
	if attacker:buff(Bless) ~= nil then
		accuracy = f32(accuracy * f32(1.25))
	end
	if attacker:buff(Hex) ~= nil then
		accuracy = f32(accuracy * f32(0.8))
	end
	if attacker:buff(Daze) ~= nil then
		accuracy = f32(accuracy * f32(0.5))
	end
	for _, buff in attacker:buffs(ChampionEnemy) do
		accuracy = f32(accuracy * buff:evasionAndAccuracyFactor())
	end
	accuracy = f32(accuracy * AscensionChallenge.statModifier(attacker))
	if
		Dungeon.hero.heroClass ~= HeroClass.CLERIC
		and Dungeon.hero:hasTalent(Talent.BLESS)
		and attacker.alignment == Char.Alignment.ALLY
	then
		-- + 3%/5%
		accuracy = f32(accuracy * f32(f32(1.01) + f32(f32(0.02) * Dungeon.hero:pointsInTalent(Talent.BLESS))))
	end

	if defender:buff(Bless) ~= nil then
		evasion = f32(evasion * f32(1.25))
	end
	if defender:buff(Hex) ~= nil then
		evasion = f32(evasion * f32(0.8))
	end
	if defender:buff(Daze) ~= nil then
		evasion = f32(evasion * f32(0.5))
	end
	for _, buff in defender:buffs(ChampionEnemy) do
		evasion = f32(evasion * buff:evasionAndAccuracyFactor())
	end
	evasion = f32(evasion * AscensionChallenge.statModifier(defender))
	if
		Dungeon.hero.heroClass ~= HeroClass.CLERIC
		and Dungeon.hero:hasTalent(Talent.BLESS)
		and defender.alignment == Char.Alignment.ALLY
	then
		-- + 3%/5%
		evasion = f32(evasion * f32(f32(1.01) + f32(f32(0.02) * Dungeon.hero:pointsInTalent(Talent.BLESS))))
	end
	evasion = f32(evasion * evasionMultiplier())

	-- end of copy-pasta

	evasion = f32(evasion * Glyph.genericProcChanceMultiplier(defender))

	local hitChance
	if evasion >= accuracy then
		hitChance = f32(f32(accuracy / evasion) / 2)
	else
		hitChance = f32(1 - f32(f32(evasion / accuracy) / 2))
	end

	--75% of dodge chance is applied as damage reduction
	-- we clamp in case accuracy or evasion were negative
	hitChance = J.GameMath.gate(f32(0.25), f32(f32(1 + f32(3 * hitChance)) / 4), 1)

	damage = Jm.toInt(math.ceil(f32(damage * hitChance)))

	return damage
end

function Stone.testingEvasion(): boolean
	return testing
end

function Stone:glowing(): any
	if GREY == nil then
		GREY = Class.make(J.ItemSprite.Glowing, 0x222222)
	end
	return GREY
end

return Stone
