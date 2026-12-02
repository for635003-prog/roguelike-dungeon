-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/mage/WildMagic.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous Delayers are Delayers with onComplete set on the instance, the anonymous Actor of
-- afterZap an Actor with act set on it; the Callbacks are plain functions.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local WildMagic =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.mage.WildMagic", ArmorAbility)

local FlavourBuff = J.FlavourBuff
local WildMagicTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.mage.WildMagic$WildMagicTracker",
	FlavourBuff
)
WildMagic.WildMagicTracker = WildMagicTracker

function WildMagic:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 25

	self.wildMagicActor = nil :: any
end

function WildMagic:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

-- 0.5f * (float)Math.pow(0.67f, points)
local function chargePerShot(hero: any): number
	return f32(0.5 * f32(f32(0.67) ^ hero:pointsInTalent(J.Talent.CONSERVED_MAGIC)))
end

function WildMagic:activate(armor: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local GLog = J.GLog
	local Messages = J.Messages
	if target == hero.pos then
		GLog.w(Messages.get(self, "self_target"))
		return
	end

	local Dungeon = J.Dungeon
	local Random = J.Random
	local Talent = J.Talent
	local ArrayList = J.ArrayList

	local wands = hero.belongings:getAllItems(J.Wand)
	Random.shuffleList(wands)

	local chargeUsePerShot = chargePerShot(hero)

	for _, w in Class.make(ArrayList, wands) do
		if w.curCharges < 1 and w.partialCharge < chargeUsePerShot then
			wands:remove(w)
		end
	end

	local maxWands = 4 + Dungeon.hero:pointsInTalent(Talent.FIRE_EVERYTHING)

	--second and third shots
	if wands:size() < maxWands then
		local seconds = Class.make(ArrayList, wands)
		local thirds = Class.make(ArrayList, wands)

		for _, w in wands do
			local totalCharge = f32(w.curCharges + w.partialCharge)
			if totalCharge < f32(2 * chargeUsePerShot) then
				seconds:remove(w)
			end
			if
				totalCharge < f32(3 * chargeUsePerShot)
				or Random.Int(4) >= Dungeon.hero:pointsInTalent(Talent.FIRE_EVERYTHING)
			then
				thirds:remove(w)
			end
		end

		Random.shuffleList(seconds)
		while not seconds:isEmpty() and wands:size() < maxWands do
			wands:add(seconds:removeAt(0))
		end

		Random.shuffleList(thirds)
		while not thirds:isEmpty() and wands:size() < maxWands do
			wands:add(thirds:removeAt(0))
		end
	else
		while wands:size() > maxWands do
			wands:removeAt(0)
		end
	end

	if wands:size() == 0 then
		GLog.w(Messages.get(self, "no_wands"))
		return
	end

	hero:busy()

	Random.shuffleList(wands)

	J.Buff.affect(hero, WildMagicTracker, 0)

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	J.Item.updateQuickslot()

	self:zapWand(wands, hero, target)
end

-- a Delayer of `time` seconds added to the hero sprite's parent, running `onComplete` at its end
local function delay(hero: any, time: number, onComplete: () -> ())
	local d = Class.make(J.Delayer, time)
	d.onComplete = function(_this: any)
		onComplete()
	end
	hero.sprite.parent:add(d)
end

-- CursedWand.cursedZap with WondrousResin forcing a positive effect, then afterZap
local function resinZap(self: any, cur: any, wands: any, hero: any, cell: number)
	local WondrousResin = J.WondrousResin
	local Ballistica = J.Ballistica
	WondrousResin.forcePositive = true
	J.CursedWand.cursedZap(cur, hero, Class.make(Ballistica, hero.pos, cell, Ballistica.MAGIC_BOLT), function()
		WondrousResin.forcePositive = false
		self:afterZap(cur, wands, hero, cell)
	end)
end

function WildMagic:zapWand(wands: any, hero: any, cell: number)
	local Game = J.Game
	local Ballistica = J.Ballistica
	local cur = wands:removeAt(0)

	local aim = Class.make(Ballistica, hero.pos, cell, cur:collisionProperties(cell))

	hero.sprite:zap(cell)

	local startTime = Game.timeTotal
	if cur:tryToZap(hero, cell) then
		if not cur.cursed then
			cur:fx(aim, function()
				cur:onZap(aim)
				local alsoCursedZap = J.Random.Float() < J.WondrousResin.extraCurseEffectChance()
				if f32(Game.timeTotal - startTime) < f32(0.33) then
					delay(hero, f32(f32(0.33) - f32(Game.timeTotal - startTime)), function()
						if alsoCursedZap then
							resinZap(self, cur, wands, hero, cell)
						else
							self:afterZap(cur, wands, hero, cell)
						end
					end)
				else
					if alsoCursedZap then
						resinZap(self, cur, wands, hero, cell)
					else
						self:afterZap(cur, wands, hero, cell)
					end
				end
			end)
		else
			J.CursedWand.cursedZap(cur, hero, Class.make(Ballistica, hero.pos, cell, Ballistica.MAGIC_BOLT), function()
				if f32(Game.timeTotal - startTime) < f32(0.33) then
					delay(hero, f32(f32(0.33) - f32(Game.timeTotal - startTime)), function()
						self:afterZap(cur, wands, hero, cell)
					end)
				else
					self:afterZap(cur, wands, hero, cell)
				end
			end)
		end
	else
		self:afterZap(cur, wands, hero, cell)
	end
end

function WildMagic:afterZap(cur: any, wands: any, hero: any, target: number)
	local Actor = J.Actor
	cur.partialCharge = f32(cur.partialCharge - chargePerShot(hero))
	if cur.partialCharge < 0 then
		cur.partialCharge = f32(cur.partialCharge + 1)
		cur.curCharges -= 1
	end
	if self.wildMagicActor ~= nil then
		self.wildMagicActor:next()
		self.wildMagicActor = nil
	end

	local ch = Actor.findChar(target)
	if not wands:isEmpty() and hero:isAlive() then
		local a = Class.make(Actor)
		a._actPriority = Actor.VFX_PRIO - 1
		a.act = function(this: any): boolean
			self.wildMagicActor = this
			self:zapWand(wands, hero, if ch == nil then target else ch.pos)
			Actor.remove(this)
			return false
		end
		Actor.add(a)
		hero:next()
	else
		if hero:buff(WildMagicTracker) ~= nil then
			hero:buff(WildMagicTracker):detach()
		end
		J.Item.updateQuickslot()
		J.Invisibility.dispel()
		if J.Random.Int(4) >= hero:pointsInTalent(J.Talent.CONSERVED_MAGIC) then
			hero:spendAndNext(Actor.TICK)
		else
			hero:next()
		end
	end
end

function WildMagic:icon(): number
	return J.HeroIcon.WILD_MAGIC
end

function WildMagic:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.WILD_POWER, Talent.FIRE_EVERYTHING, Talent.CONSERVED_MAGIC, Talent.HEROIC_ENERGY)
end

return WildMagic
