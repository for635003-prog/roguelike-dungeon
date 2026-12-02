-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/warrior/HeroicLeap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The jump's Callback is a plain function handed to the sprite.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local HeroicLeap =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.warrior.HeroicLeap", ArmorAbility)

local FlavourBuff = J.FlavourBuff
local DoubleJumpTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.warrior.HeroicLeap$DoubleJumpTracker",
	FlavourBuff
)
HeroicLeap.DoubleJumpTracker = DoubleJumpTracker

function HeroicLeap:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 35
end

function HeroicLeap:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function HeroicLeap:chargeUse(hero: any): number
	local chargeUse = ArmorAbility.chargeUse(self, hero)
	if hero:buff(DoubleJumpTracker) ~= nil then
		--reduced charge use by 16%/30%/41%/50%
		chargeUse = f32(chargeUse * 0.84 ^ hero:pointsInTalent(J.Talent.DOUBLE_JUMP))
	end
	return chargeUse
end

function HeroicLeap:activate(armor: any, hero: any, target: number?)
	if target ~= nil then
		local Actor = J.Actor
		local Ballistica = J.Ballistica

		if hero.rooted then
			J.PixelScene.shake(1, 1)
			return
		end

		local route = Class.make(Ballistica, hero.pos, target, bit32.bor(Ballistica.STOP_TARGET, Ballistica.STOP_SOLID))
		local cell = route.collisionPos

		--can't occupy the same cell as another char, so move back one.
		local backTrace = route.dist - 1
		while Actor.findChar(cell) ~= nil and cell ~= hero.pos do
			cell = route.path:get(backTrace)
			backTrace -= 1
		end

		armor.charge = f32(armor.charge - self:chargeUse(hero))
		J.Item.updateQuickslot()

		local dest = cell
		hero:busy()
		hero.sprite:jump(hero.pos, cell, function()
			local Dungeon = J.Dungeon
			local Char = J.Char
			local Talent = J.Talent
			local Buff = J.Buff
			local Hero = J.Hero
			local WandOfBlastWave = J.WandOfBlastWave

			hero:move(dest)
			Dungeon.level:occupyCell(hero)
			Dungeon.observe()
			J.GameScene.updateFog()

			for _, i in J.PathFinder.NEIGHBOURS8 do
				local mob = Actor.findChar(hero.pos + i)
				if mob ~= nil and mob ~= hero and mob.alignment ~= Char.Alignment.ALLY then
					if hero:hasTalent(Talent.BODY_SLAM) then
						local points = hero:pointsInTalent(Talent.BODY_SLAM)
						local damage = Hero.heroDamageIntRange(points, 4 * points)
						damage += Jm.round(f32(f32(hero:drRoll() * f32(0.25)) * points))
						damage -= mob:drRoll()
						mob:damage(damage, hero)
					end
					if mob.pos == hero.pos + i and hero:hasTalent(Talent.IMPACT_WAVE) then
						local trajectory = Class.make(Ballistica, mob.pos, mob.pos + i, Ballistica.MAGIC_BOLT)
						local strength = 1 + hero:pointsInTalent(Talent.IMPACT_WAVE)
						WandOfBlastWave.throwChar(mob, trajectory, strength, true, true, self)
						if J.Random.Int(4) < hero:pointsInTalent(Talent.IMPACT_WAVE) then
							Buff.prolong(mob, J.Vulnerable, 5)
						end
					end
				end
			end

			WandOfBlastWave.BlastWave.blast(dest)
			J.PixelScene.shake(2, 0.5)

			J.Invisibility.dispel()
			hero:spendAndNext(Actor.TICK)

			if hero:buff(DoubleJumpTracker) ~= nil then
				hero:buff(DoubleJumpTracker):detach()
			else
				if hero:hasTalent(Talent.DOUBLE_JUMP) then
					Buff.affect(hero, DoubleJumpTracker, 3)
				end
			end
		end)
	end
end

function HeroicLeap:icon(): number
	return J.HeroIcon.HEROIC_LEAP
end

function HeroicLeap:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.BODY_SLAM, Talent.IMPACT_WAVE, Talent.DOUBLE_JUMP, Talent.HEROIC_ENERGY)
end

return HeroicLeap
