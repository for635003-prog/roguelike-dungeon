-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/ChaliceOfBlood.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- chaliceRegen is a non-static inner class (Artifact.ArtifactBuff); Regeneration reads it. The
-- prick warning is WndOptions, shown once the windows are ported (Artifact.showOptions); `prick` is
-- reachable on its own.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local opt = Artifact.opt
local ChaliceOfBlood = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.ChaliceOfBlood", Artifact)

ChaliceOfBlood.AC_PRICK = "PRICK"

function ChaliceOfBlood:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_CHALICE1

	self.levelCap = 10
end

function ChaliceOfBlood:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if
		self:isEquipped(hero)
		and self:level() < self.levelCap
		and not self.cursed
		and not hero:isInvulnerable(Class.of(self))
		and hero:buff(J.MagicImmune) == nil
	then
		actions:add(ChaliceOfBlood.AC_PRICK)
	end
	return actions
end

function ChaliceOfBlood:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if action == ChaliceOfBlood.AC_PRICK then
		local Messages = J.Messages
		local minDmg = self:minPrickDmg()
		local maxDmg = self:maxPrickDmg()

		local totalHeroHP = hero.HP + hero:shielding()

		local deathChance = 0

		if totalHeroHP <= maxDmg then
			--initial death chance is the number of results that will kill you divided by total possible results
			--subtract 1 from hero HP as we want to include dmg == hp as a kill
			deathChance = f32((maxDmg - (totalHeroHP - 1)) / ((maxDmg - minDmg) + 1))
			if deathChance < f32(0.5) then
				deathChance = f32(f32((2 * deathChance) ^ 2) / 2)
			elseif deathChance < 1 then
				deathChance = f32(1 - deathChance)
				deathChance = f32(f32((2 * deathChance) ^ 2) / 2)
				deathChance = f32(1 - deathChance)
			else
				deathChance = 1
			end
		end

		local chalice = self
		Artifact.showOptions(
			{
				onSelect = function(_wnd: any, index: number)
					if index == 0 then
						chalice:prick(J.Dungeon.hero)
					end
				end,
			},
			Class.make(J.ItemSprite, self),
			Messages.titleCase(self:name()),
			Messages.get(self, "prick_warn", minDmg, maxDmg, Messages.decimalFormat("#.##", f32(100 * deathChance))),
			Messages.get(self, "yes"),
			Messages.get(self, "no")
		)
	end
end

function ChaliceOfBlood:minPrickDmg(): number
	return Jm.toInt(math.ceil(f32(3 + f32(f32(2.5) * (self:level() * self:level())))))
end

function ChaliceOfBlood:maxPrickDmg(): number
	return Jm.toInt(math.floor(f32(7 + f32(f32(3.5) * (self:level() * self:level())))))
end

function ChaliceOfBlood:prick(hero: any)
	local Messages = J.Messages
	local GLog = J.GLog
	local damage = J.Random.NormalIntRange(self:minPrickDmg(), self:maxPrickDmg())

	--need to process on-hit effects manually
	local armor = hero:buff(J.Earthroot.Armor)
	if armor ~= nil then
		damage = armor:absorb(damage)
	end

	local HolyArmBuff = opt("HolyWard$HolyArmBuff")
	if hero:buff(J.MagicImmune) ~= nil and HolyArmBuff ~= nil and hero:buff(HolyArmBuff) ~= nil then
		damage -= if hero.subClass == J.HeroSubClass.PALADIN then 3 else 1
	end

	local RockArmor = opt("WandOfLivingEarth$RockArmor")
	local rockArmor = if RockArmor ~= nil then hero:buff(RockArmor) else nil
	if rockArmor ~= nil then
		damage = rockArmor:absorb(damage)
	end

	damage -= hero:drRoll()

	hero.sprite:operate(hero.pos)
	hero:busy()
	hero:spend(J.Actor.TICK)
	GLog.w(Messages.get(self, "onprick"))
	if damage <= 0 then
		damage = 1
	else
		J.Sample.INSTANCE:play(J.Assets.Sounds.CURSED)
		hero.sprite:emitter():burst(J.ShadowParticle.CURSE, 4 + (damage // 10))
	end

	hero:damage(damage, self)

	if not hero:isAlive() then
		J.Badges.validateDeathFromFriendlyMagic()
		J.Dungeon.fail(self)
		GLog.n(Messages.get(self, "ondeath"))
	else
		self:upgrade()
		J.Catalog.countUse(Class.of(self))
	end
end

function ChaliceOfBlood:upgrade(n: any?): any
	local ISS = J.ItemSpriteSheet
	if n == nil then
		if self:level() >= 6 then
			self._image = ISS.ARTIFACT_CHALICE3
		elseif self:level() >= 2 then
			self._image = ISS.ARTIFACT_CHALICE2
		end
		return Artifact.upgrade(self)
	end
	-- upgrade(int n) calls upgrade() n times, so the override runs for each
	return Artifact.upgrade(self, n)
end

function ChaliceOfBlood:restoreFromBundle(bundle: any)
	Artifact.restoreFromBundle(self, bundle)
	local ISS = J.ItemSpriteSheet
	if self:level() >= 7 then
		self._image = ISS.ARTIFACT_CHALICE3
	elseif self:level() >= 3 then
		self._image = ISS.ARTIFACT_CHALICE2
	end
end

function ChaliceOfBlood:passiveBuff(): any
	return Class.make(ChaliceOfBlood.chaliceRegen, self)
end

function ChaliceOfBlood:charge(target: any, amount: number)
	if self.cursed or target:buff(J.MagicImmune) ~= nil then
		return
	end

	--grants 5 turns of healing up-front, if hero isn't starving
	if target:isStarving() then
		return
	end

	local healDelay = f32(10 - f32(f32(1.33) + f32(self:level() * f32(0.667))))
	healDelay = f32(healDelay / amount)
	local heal = f32(5 / healDelay)
	--effectively 0.5/1/1.5/2/2.5 HP per turn at +0/+6/+8/+9/+10
	if J.Random.Float() < math.fmod(heal, 1) then
		heal = f32(heal + 1)
	end
	if heal >= 1 and target.HP < target.HT then
		target.HP = math.min(target.HT, target.HP + Jm.toInt(heal))
		target.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(Jm.toInt(heal)), J.FloatingText.HEALING)

		if target.HP == target.HT and Class.isA(target, J.Hero) then
			target.resting = false
		end
	end
end

function ChaliceOfBlood:desc(): string
	local Messages = J.Messages
	local desc = Artifact.desc(self)

	if self:isEquipped(J.Dungeon.hero) then
		desc ..= "\n\n"
		if self.cursed then
			desc ..= Messages.get(self, "desc_cursed")
		elseif self:level() == 0 then
			desc ..= Messages.get(self, "desc_1")
		elseif self:level() < self.levelCap then
			desc ..= Messages.get(self, "desc_2")
		else
			desc ..= Messages.get(self, "desc_3")
		end
	end

	return desc
end

-- ---------- chaliceRegen ----------

local chaliceRegen = Class.inner(
	Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.items.artifacts.ChaliceOfBlood$chaliceRegen",
		Artifact.ArtifactBuff
	)
)
ChaliceOfBlood.chaliceRegen = chaliceRegen
--see Regeneration.class for effect

return ChaliceOfBlood
