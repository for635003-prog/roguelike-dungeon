-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/duelist/Challenge.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- DuelParticipant's private fields left and takenDmg are plain fields. The buffs' `immunities`
-- field is Buff's `_immunities`.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local Challenge =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.Challenge", ArmorAbility)

local FlavourBuff = J.FlavourBuff
local Buff = J.Buff

local EliminationMatchTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.Challenge$EliminationMatchTracker",
	FlavourBuff
)
Challenge.EliminationMatchTracker = EliminationMatchTracker

local DuelParticipant =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.Challenge$DuelParticipant", Buff)
Challenge.DuelParticipant = DuelParticipant

local SpectatorFreeze = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.Challenge$SpectatorFreeze",
	FlavourBuff
)
Challenge.SpectatorFreeze = SpectatorFreeze

function Challenge:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 50
end

function Challenge:icon(): number
	return J.HeroIcon.CHALLENGE
end

function Challenge:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Challenge:targetedPos(_user: any, dst: number): number
	return dst
end

function Challenge:chargeUse(hero: any): number
	local chargeUse = ArmorAbility.chargeUse(self, hero)
	if hero:buff(EliminationMatchTracker) ~= nil then
		--reduced charge use by 16%/30%/41%/50%
		chargeUse = f32(chargeUse * 0.84 ^ hero:pointsInTalent(J.Talent.ELIMINATION_MATCH))
	end
	return chargeUse
end

function Challenge:activate(armor: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local Messages = J.Messages
	local GLog = J.GLog
	local Talent = J.Talent
	local PathFinder = J.PathFinder
	local BArray = J.BArray
	local INT_MAX = Jm.INT_MAX

	local targetCh = Actor.findChar(target)
	if targetCh == nil or not Dungeon.level.heroFOV[target] then
		GLog.w(Messages.get(self, "no_target"))
		return
	end

	if hero:buff(DuelParticipant) ~= nil then
		GLog.w(Messages.get(self, "already_dueling"))
		return
	end

	if
		targetCh.alignment ~= Char.Alignment.ENEMY
		and not (Class.isA(targetCh, J.Mimic) and targetCh.alignment == Char.Alignment.NEUTRAL)
	then
		GLog.w(Messages.get(self, "ally_target"))
		return
	end

	local passable = BArray.or_(Dungeon.level.passable, Dungeon.level.avoid, nil)
	for _, c in Actor.chars() do
		if c ~= hero then
			passable[c.pos] = false
		end
	end
	PathFinder.buildDistanceMap(targetCh.pos, passable)
	local reachable = J.JArray.clone(PathFinder.distance)

	local blinkpos = hero.pos
	if hero:hasTalent(Talent.CLOSE_THE_GAP) and not hero.rooted then
		local blinkrange = 1 + hero:pointsInTalent(Talent.CLOSE_THE_GAP)
		PathFinder.buildDistanceMap(hero.pos, BArray.or_(Dungeon.level.passable, Dungeon.level.avoid, nil), blinkrange)

		for i = 0, PathFinder.distance.length - 1 do
			if
				PathFinder.distance[i] == INT_MAX
				or reachable[i] == INT_MAX
				or (not Dungeon.level.passable[i] and not (hero.flying and Dungeon.level.avoid[i]))
				or i == targetCh.pos
			then
				continue
			end

			if Dungeon.level:distance(i, targetCh.pos) < Dungeon.level:distance(blinkpos, targetCh.pos) then
				blinkpos = i
			elseif Dungeon.level:distance(i, targetCh.pos) == Dungeon.level:distance(blinkpos, targetCh.pos) then
				if Dungeon.level:trueDistance(i, hero.pos) < Dungeon.level:trueDistance(blinkpos, hero.pos) then
					blinkpos = i
				end
			end
		end
	end

	if reachable[blinkpos] == INT_MAX then
		GLog.w(Messages.get(self, "unreachable_target"))
		if hero.rooted then
			J.PixelScene.shake(1, 1)
		end
		return
	end

	if Dungeon.level:distance(blinkpos, targetCh.pos) > 5 then
		GLog.w(Messages.get(self, "distant_target"))
		if hero.rooted then
			J.PixelScene.shake(1, 1)
		end
		return
	end

	local Sample = J.Sample
	if blinkpos ~= hero.pos then
		Dungeon.hero.pos = blinkpos
		Dungeon.level:occupyCell(Dungeon.hero)
		--prevents the hero from being interrupted by seeing new enemies
		Dungeon.observe()
		J.GameScene.updateFog()
		Dungeon.hero:checkVisibleMobs()

		Dungeon.hero.sprite:place(Dungeon.hero.pos)
		J.CellEmitter.get(Dungeon.hero.pos):burst(J.Speck.factory(J.Speck.WOOL), 6)
		Sample.INSTANCE:play(J.Assets.Sounds.PUFF)
	end

	local Property = Char.Property
	local bossTarget = Char.hasProp(targetCh, Property.BOSS)
	for _, toFreeze in Actor.chars() do
		if
			toFreeze ~= targetCh
			and toFreeze.alignment ~= Char.Alignment.ALLY
			and not Class.isA(toFreeze, J.NPC)
			and (
				not bossTarget
				or not (Char.hasProp(targetCh, Property.BOSS) or Char.hasProp(targetCh, Property.BOSS_MINION))
			)
		then
			Actor.delayChar(toFreeze, DuelParticipant.DURATION)
			Buff.affect(toFreeze, SpectatorFreeze, DuelParticipant.DURATION)
		end
	end

	Buff.affect(targetCh, DuelParticipant)
	Buff.affect(hero, DuelParticipant)
	if Class.isA(targetCh, J.Mob) then
		targetCh:aggro(hero)
	end

	J.GameScene.flash(0x80FFFFFF)
	Sample.INSTANCE:play(J.Assets.Sounds.DESCEND)

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	armor:updateQuickslot()
	J.Invisibility.dispel()
	hero.sprite:zap(target)

	hero:next()

	if hero:buff(EliminationMatchTracker) ~= nil then
		hero:buff(EliminationMatchTracker):detach()
	end
end

function Challenge:talents(): any
	local Talent = J.Talent
	return J.JArray.of(
		Talent.CLOSE_THE_GAP,
		Talent.INVIGORATING_VICTORY,
		Talent.ELIMINATION_MATCH,
		Talent.HEROIC_ENERGY
	)
end

-- ---------- DuelParticipant ----------

DuelParticipant.DURATION = 10

function DuelParticipant:init()
	Buff.init(self)
	self.left = Jm.toInt(DuelParticipant.DURATION)
	self.takenDmg = 0
end

function DuelParticipant:icon(): number
	return J.BuffIndicator.CHALLENGE
end

function DuelParticipant:iconFadePercent(): number
	return math.max(0, f32(f32(DuelParticipant.DURATION - self.left) / DuelParticipant.DURATION))
end

function DuelParticipant:iconTextDisplay(): string
	return tostring(self.left)
end

function DuelParticipant:addDamage(dmg: number)
	self.takenDmg += dmg
end

function DuelParticipant:act(): boolean
	local Dungeon = J.Dungeon
	local target = self.target
	self.left -= 1
	if self.left == 0 then
		self:detach()
	else
		local other = nil
		for _, ch in J.Actor.chars() do
			if ch ~= target and ch:buff(DuelParticipant) ~= nil then
				other = ch
			end
		end

		if other == nil or target.alignment == other.alignment or Dungeon.level:distance(target.pos, other.pos) > 5 then
			self:detach()
		end
	end

	self:spend(J.Actor.TICK)
	return true
end

function DuelParticipant:detach()
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	Buff.detach(self)
	local target = self.target
	if target ~= Dungeon.hero then
		if not target:isAlive() or target.alignment == Dungeon.hero.alignment then
			J.Sample.INSTANCE:play(J.Assets.Sounds.BOSS)

			if Dungeon.hero:hasTalent(Talent.INVIGORATING_VICTORY) then
				local heroBuff = Dungeon.hero:buff(DuelParticipant)

				local hpToHeal = 0
				if heroBuff ~= nil then
					hpToHeal = heroBuff.takenDmg
				end

				--heals for 30%/50%/65%/75% of taken damage plus 5/10/15/20 bonus, based on talent points
				hpToHeal =
					Jm.round(hpToHeal * (1 - f32(0.707) ^ Dungeon.hero:pointsInTalent(Talent.INVIGORATING_VICTORY)))
				hpToHeal += 5 * Dungeon.hero:pointsInTalent(Talent.INVIGORATING_VICTORY)
				hpToHeal = math.min(hpToHeal, Dungeon.hero.HT - Dungeon.hero.HP)
				if hpToHeal > 0 then
					Dungeon.hero.HP += hpToHeal
					Dungeon.hero.sprite:emitter():start(J.Speck.factory(J.Speck.HEALING), f32(0.33), 6)
					Dungeon.hero.sprite:showStatusWithIcon(
						J.CharSprite.POSITIVE,
						tostring(hpToHeal),
						J.FloatingText.HEALING
					)
				end
			end
		end
	else
		if Dungeon.hero:isAlive() then
			J.GameScene.flash(0x80FFFFFF)

			if Dungeon.hero:hasTalent(Talent.ELIMINATION_MATCH) then
				Buff.affect(target, EliminationMatchTracker, 3)
			end
		end
	end

	for _, ch in J.Actor.chars() do
		if ch:buff(SpectatorFreeze) ~= nil then
			ch:buff(SpectatorFreeze):detach()
		end
		if ch:buff(DuelParticipant) ~= nil and ch ~= target then
			ch:buff(DuelParticipant):detach()
		end
	end
end

function DuelParticipant:desc(): string
	return J.Messages.get(self, "desc", self.left)
end

local LEFT = "left"
local TAKEN_DMG = "taken_dmg"

function DuelParticipant:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
	bundle:put(TAKEN_DMG, self.takenDmg)
end

function DuelParticipant:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getInt(LEFT)
	self.takenDmg = bundle:getInt(TAKEN_DMG)
end

-- ---------- SpectatorFreeze ----------

function SpectatorFreeze:init()
	FlavourBuff.init(self)
	self._immunities:addAll(Class.make(J.BlobImmunity):immunities())
end

function SpectatorFreeze:fx(on: boolean)
	local State = J.CharSprite.State
	local target = self.target
	if on then
		target.sprite:add(State.DARKENED)
		target.sprite:add(State.PARALYSED)
	else
		--allies can't be spectator frozen, so just check doom
		if target:buff(J.Doom) == nil then
			target.sprite:remove(State.DARKENED)
		end
		if target.paralysed == 0 then
			target.sprite:remove(State.PARALYSED)
		end
	end
end

function SpectatorFreeze:detach()
	FlavourBuff.detach(self)
	if self:cooldown() > 0 then
		J.Actor.delayChar(self.target, -self:cooldown())
	end
end

return Challenge
