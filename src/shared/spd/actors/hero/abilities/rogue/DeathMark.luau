-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/rogue/DeathMark.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local DeathMark =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.DeathMark", ArmorAbility)

local FlavourBuff = J.FlavourBuff
local DoubleMarkTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.DeathMark$DoubleMarkTracker",
	FlavourBuff
)
DeathMark.DoubleMarkTracker = DoubleMarkTracker

local DeathMarkTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.DeathMark$DeathMarkTracker",
	FlavourBuff
)
DeathMark.DeathMarkTracker = DeathMarkTracker

function DeathMark:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 25
end

function DeathMark:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function DeathMark:targetedPos(_user: any, dst: number): number
	return dst
end

function DeathMark:chargeUse(hero: any): number
	local chargeUse = ArmorAbility.chargeUse(self, hero)
	if hero:buff(DoubleMarkTracker) ~= nil then
		--reduced charge use by 30%/50%/65%/75%
		chargeUse = f32(chargeUse * 0.707 ^ hero:pointsInTalent(J.Talent.DOUBLE_MARK))
	end
	return chargeUse
end

function DeathMark:activate(armor: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	local Buff = J.Buff

	local ch = J.Actor.findChar(target)

	if ch == nil or not Dungeon.level.heroFOV[target] then
		GLog.w(Messages.get(self, "no_target"))
		return
	elseif ch.alignment ~= J.Char.Alignment.ENEMY then
		GLog.w(Messages.get(self, "ally_target"))
		return
	end

	if ch ~= nil then
		Buff.affect(ch, DeathMarkTracker, DeathMarkTracker.DURATION):setInitialHP(ch.HP)
	end

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	J.Item.updateQuickslot()
	hero.sprite:zap(target)

	hero:next()

	if hero:buff(DoubleMarkTracker) ~= nil then
		hero:buff(DoubleMarkTracker):detach()
	elseif hero:hasTalent(J.Talent.DOUBLE_MARK) then
		Buff.affect(hero, DoubleMarkTracker, f32(0.01))
	end
end

function DeathMark.processFearTheReaper(ch: any)
	if ch.HP > 0 or ch:buff(DeathMarkTracker) == nil then
		return
	end

	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local Buff = J.Buff
	local hero = Dungeon.hero
	if hero:hasTalent(Talent.FEAR_THE_REAPER) then
		if hero:pointsInTalent(Talent.FEAR_THE_REAPER) >= 2 then
			Buff.prolong(ch, J.Terror, 5).object = hero:id()
		end
		Buff.prolong(ch, J.Cripple, 5)

		if hero:pointsInTalent(Talent.FEAR_THE_REAPER) >= 3 then
			local PathFinder = J.PathFinder
			local passable = J.BArray.not_(Dungeon.level.solid, nil)
			PathFinder.buildDistanceMap(ch.pos, passable, 3)

			for _, near in J.Actor.chars() do
				if
					near ~= ch
					and near.alignment == J.Char.Alignment.ENEMY
					and PathFinder.distance[near.pos] ~= Jm.INT_MAX
				then
					if hero:pointsInTalent(Talent.FEAR_THE_REAPER) == 4 then
						Buff.prolong(near, J.Terror, 5).object = hero:id()
					end
					Buff.prolong(near, J.Cripple, 5)
				end
			end
		end
	end
end

function DeathMark:icon(): number
	return J.HeroIcon.DEATH_MARK
end

function DeathMark:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.FEAR_THE_REAPER, Talent.DEATHLY_DURABILITY, Talent.DOUBLE_MARK, Talent.HEROIC_ENERGY)
end

-- ---------- DeathMarkTracker ----------

DeathMarkTracker.DURATION = 5

function DeathMarkTracker:init()
	FlavourBuff.init(self)
	self.initialHP = 0

	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function DeathMarkTracker:icon(): number
	return J.BuffIndicator.INVERT_MARK
end

function DeathMarkTracker:tintIcon(icon: any)
	icon:hardlight(1, f32(0.2), f32(0.2))
end

function DeathMarkTracker:iconFadePercent(): number
	return math.max(0, f32(f32(DeathMarkTracker.DURATION - self:visualcooldown()) / DeathMarkTracker.DURATION))
end

function DeathMarkTracker:setInitialHP(hp: number)
	if self.initialHP < hp then
		self.initialHP = hp
	end
end

function DeathMarkTracker:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		target.deathMarked = true
		return true
	else
		return false
	end
end

-- the death mark's vfx and Deathly Durability's shield, shared by detach and detachOnDeath
local function deathlyDurability(self: any)
	local Dungeon = J.Dungeon
	local target = self.target
	local shld =
		Jm.round(f32(self.initialHP * f32(f32(0.125) * Dungeon.hero:pointsInTalent(J.Talent.DEATHLY_DURABILITY))))
	if shld > 0 and target.alignment ~= J.Char.Alignment.ALLY then
		Dungeon.hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(shld), J.FloatingText.SHIELDING)
		J.Buff.affect(Dungeon.hero, J.Barrier):setShield(shld)
	end
end

local function deathVfx(target: any)
	target.sprite:flash()
	target.sprite:bloodBurstA(target.sprite:center(), target.HT * 2)
	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.HIT_STAB)
	Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
end

function DeathMarkTracker:detach()
	FlavourBuff.detach(self)
	local target = self.target
	target.deathMarked = false
	if not target:isAlive() then
		deathVfx(target)
		target:die(self)
		deathlyDurability(self)
	end
end

--if something is already dying when death mark is attached, need to avoid triggering die() again
function DeathMarkTracker:detachOnDeath()
	FlavourBuff.detach(self)
	local target = self.target
	target.deathMarked = false
	--trigger death mark vfx and deathly durability if the target would have died with death mark ending normally
	if not target:isAlive() then
		deathVfx(target)
		deathlyDurability(self)
	end
end

local INITIAL_HP = "initial_hp"

function DeathMarkTracker:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(INITIAL_HP, self.initialHP)
end

function DeathMarkTracker:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.initialHP = bundle:getInt(INITIAL_HP)
end

return DeathMark
