-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/warrior/Shockwave.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local Shockwave =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.warrior.Shockwave", ArmorAbility)

function Shockwave:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 35
end

function Shockwave:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Shockwave:targetedPos(user: any, dst: number): number
	local Ballistica = J.Ballistica
	return Class.make(Ballistica, user.pos, dst, bit32.bor(Ballistica.STOP_SOLID, Ballistica.STOP_TARGET)).collisionPos
end

function Shockwave:activate(armor: any, hero: any, target: number?)
	if target == nil then
		return
	end
	if target == hero.pos then
		J.GLog.w(J.Messages.get(self, "self_target"))
		return
	end
	hero:busy()

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	J.Item.updateQuickslot()

	local Ballistica = J.Ballistica
	local Talent = J.Talent
	local MagicMissile = J.MagicMissile

	local aim = Class.make(Ballistica, hero.pos, target, Ballistica.WONT_STOP)

	local maxDist = 5 + hero:pointsInTalent(Talent.EXPANDING_WAVE)
	local dist = math.min(aim.dist, maxDist)

	local cone = Class.make(
		J.ConeAOE,
		aim,
		dist,
		60 + 15 * hero:pointsInTalent(Talent.EXPANDING_WAVE),
		bit32.bor(Ballistica.STOP_SOLID, Ballistica.STOP_TARGET)
	)

	--cast to cells at the tip, rather than all cells, better performance.
	for _, ray in cone.outerRays do
		hero.sprite.parent
			:recycle(MagicMissile)
			:reset(MagicMissile.FORCE_CONE, hero.sprite, ray.path:get(ray.dist), nil)
	end

	hero.sprite:zap(target)
	J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST, 1, 0.5)
	J.PixelScene.shake(2, 0.5)
	--final zap at 2/3 distance, for timing of the actual effect
	MagicMissile.boltFromChar(
		hero.sprite.parent,
		MagicMissile.FORCE_CONE,
		hero.sprite,
		cone.coreRay.path:get(dist * 2 // 3),
		function()
			local Actor = J.Actor
			local Char = J.Char
			local Buff = J.Buff
			local Random = J.Random

			for _, cell in cone.cells do
				local ch = Actor.findChar(cell)
				if ch ~= nil and ch.alignment ~= hero.alignment then
					local scalingStr = hero:STR() - 10
					local damage = J.Hero.heroDamageIntRange(5 + scalingStr, 10 + 2 * scalingStr)
					damage = Jm.round(f32(damage * f32(1 + f32(0.2 * hero:pointsInTalent(Talent.SHOCK_FORCE)))))
					damage -= ch:drRoll()

					if hero:pointsInTalent(Talent.STRIKING_WAVE) == 4 then
						Buff.affect(hero, Talent.StrikingWaveTracker, 0)
					end

					if Random.Int(10) < 3 * hero:pointsInTalent(Talent.STRIKING_WAVE) then
						local wasEnemy = ch.alignment == Char.Alignment.ENEMY
							or (Class.isA(ch, J.Mimic) and ch.alignment == Char.Alignment.NEUTRAL)
						damage = hero:attackProc(ch, damage)
						ch:damage(damage, hero)
						if hero.subClass == J.HeroSubClass.GLADIATOR and wasEnemy then
							Buff.affect(hero, J.Combo):hit(ch)
						end
					else
						ch:damage(damage, hero)
					end
					if ch:isAlive() then
						if Random.Int(4) < hero:pointsInTalent(Talent.SHOCK_FORCE) then
							Buff.affect(ch, J.Paralysis, 5)
						else
							Buff.affect(ch, J.Cripple, 5)
						end
					end
				end
			end

			J.Invisibility.dispel()
			hero:spendAndNext(Actor.TICK)
		end
	)
end

function Shockwave:icon(): number
	return J.HeroIcon.SHOCKWAVE
end

function Shockwave:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.EXPANDING_WAVE, Talent.STRIKING_WAVE, Talent.SHOCK_FORCE, Talent.HEROIC_ENERGY)
end

return Shockwave
