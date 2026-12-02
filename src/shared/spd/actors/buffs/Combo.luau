-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Combo.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The enum ComboMove and the static nested buffs ParryTracker and RiposteTracker are fields of
-- Combo; its private statics moveBeingUsed and furyHitsLeft are locals of this module. The private
-- field `listener` holds the anonymous CellSelector.Listener, an instance of it with onSelect and
-- prompt assigned (docs/PORTING.md section 3). Callbacks are plain functions.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local Combo = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Combo", Buff)
Class.implements(Combo, J.ActionIndicator.Action)

local makeListener: (combo: any) -> any

local function talent(name: string): any
	return J.Talent[name]
end

function Combo:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.count = 0
	self.comboTime = 0
	self.initialComboTime = 5

	self.clobberUsed = false
	self.parryUsed = false

	self.listener = makeListener(self)
end

function Combo:icon(): number
	return J.BuffIndicator.COMBO
end

function Combo:tintIcon(icon: any)
	local move = self:getHighestMove()
	if move ~= nil then
		icon:hardlight(move.tintColor)
	else
		icon:resetColor()
	end
end

function Combo:iconFadePercent(): number
	return math.max(0, f32(f32(self.initialComboTime - self.comboTime) / self.initialComboTime))
end

function Combo:iconTextDisplay(): string
	return tostring(Jm.toInt(self.comboTime))
end

function Combo:hit(enemy: any)
	self.count += 1

	if self.comboTime <= 5 then
		self.comboTime = math.max(self.comboTime, 5)
		self.initialComboTime = 5
	end

	if not enemy:isAlive() or (enemy:buff(J.Corruption) ~= nil and enemy.HP == enemy.HT) then
		self.comboTime = f32(15 + f32(15 * self.target:pointsInTalent(talent("CLEAVE"))))
		self.initialComboTime = self.comboTime
	end

	if self:getHighestMove() ~= nil then
		J.ActionIndicator.setAction(self)
		J.Badges.validateMasteryCombo(self.count)

		J.GLog.p(J.Messages.get(self, "combo", self.count))
	end

	J.BuffIndicator.refreshHero() --refresh the buff visually on-hit
end

function Combo:addTime(time: number)
	self.comboTime = f32(self.comboTime + time)
end

function Combo:detach()
	Buff.detach(self)
	J.ActionIndicator.clearAction(self)
end

function Combo:act(): boolean
	self.comboTime = f32(self.comboTime - f32(J.Actor.TICK * J.HoldFast.buffDecayFactor(self.target)))
	self:spend(J.Actor.TICK)
	if self.comboTime <= 0 then
		self:detach()
	end
	return true
end

function Combo:desc(): string
	return J.Messages.get(self, "desc", self.count, self:dispTurns(self.comboTime))
end

local COUNT = "count"
local TIME = "combotime"
local INITIAL_TIME = "initialComboTime"

local CLOBBER_USED = "clobber_used"
local PARRY_USED = "parry_used"

function Combo:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(COUNT, self.count)
	bundle:put(TIME, self.comboTime)
	bundle:put(INITIAL_TIME, self.initialComboTime)

	bundle:put(CLOBBER_USED, self.clobberUsed)
	bundle:put(PARRY_USED, self.parryUsed)
end

function Combo:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.count = bundle:getInt(COUNT)
	self.comboTime = bundle:getFloat(TIME)
	self.initialComboTime = bundle:getFloat(INITIAL_TIME)

	self.clobberUsed = bundle:getBoolean(CLOBBER_USED)
	self.parryUsed = bundle:getBoolean(PARRY_USED)

	if self:getHighestMove() ~= nil then
		J.ActionIndicator.setAction(self)
	end
end

function Combo:actionName(): string
	return J.Messages.get(self, "action_name")
end

function Combo:actionIcon(): number
	return J.HeroIcon.COMBO
end

function Combo:secondaryVisual(): any
	local txt = Class.make(J.BitmapText, J.PixelScene.pixelFont)
	txt:text(tostring(self.count))
	txt:hardlight(J.CharSprite.POSITIVE)
	txt:measure()
	return txt
end

function Combo:indicatorColor(): number
	local best = self:getHighestMove()
	if best == nil then
		return 0xDFDFDF
	else
		--take the tint color and darken slightly to match buff icon
		local r = Jm.toInt(f32(bit32.rshift(best.tintColor, 16) * f32(0.875)))
		local g = Jm.toInt(f32(bit32.band(bit32.rshift(best.tintColor, 8), 0xFF) * f32(0.875)))
		local b = Jm.toInt(f32(bit32.band(best.tintColor, 0xFF) * f32(0.875)))
		return bit32.lshift(r, 16) + bit32.lshift(g, 8) + b
	end
end

function Combo:doAction()
	J.GameScene.show(Class.make(J.WndCombo, self))
end

-- ---------------- ComboMove ----------------

local ComboMove = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Combo$ComboMove", {
	{ "CLOBBER", 2, 0x00FF00 },
	{ "SLAM", 4, 0xCCFF00 },
	{ "PARRY", 6, 0xFFFF00 },
	{ "CRUSH", 8, 0xFFCC00 },
	{ "FURY", 10, 0xFF0000 },
}, function(self: any, comboReq: number, tintColor: number)
	self.comboReq = comboReq
	self.tintColor = tintColor
end)
Combo.ComboMove = ComboMove

function ComboMove:title(): string
	return J.Messages.get(self, self:name() .. ".name")
end

function ComboMove:desc(count: number): string
	local Messages = J.Messages
	local enhanced = J.Dungeon.hero:pointsInTalent(talent("ENHANCED_COMBO"))
	if self == ComboMove.SLAM then
		if count >= 3 and enhanced >= 3 then
			return Messages.get(self, self:name() .. ".empower_desc", count // 3, count * 20)
		else
			return Messages.get(self, self:name() .. ".desc", count * 20)
		end
	elseif self == ComboMove.PARRY then
		if count >= 9 and enhanced >= 2 then
			return Messages.get(self, self:name() .. ".empower_desc")
		else
			return Messages.get(self, self:name() .. ".desc")
		end
	elseif self == ComboMove.CRUSH then
		if count >= 3 and enhanced >= 3 then
			return Messages.get(self, self:name() .. ".empower_desc", count // 3, count * 25)
		else
			return Messages.get(self, self:name() .. ".desc", count * 25)
		end
	elseif self == ComboMove.FURY then
		if count >= 3 and enhanced >= 3 then
			return Messages.get(self, self:name() .. ".empower_desc", count // 3)
		else
			return Messages.get(self, self:name() .. ".desc")
		end
	else
		if count >= 7 and enhanced >= 1 then
			return Messages.get(self, self:name() .. ".empower_desc")
		else
			return Messages.get(self, self:name() .. ".desc")
		end
	end
end

function Combo:getHighestMove(): any
	local best = nil
	for _, move in ComboMove.values() do
		if self.count >= move.comboReq then
			best = move
		end
	end
	return best
end

function Combo:getComboCount(): number
	return self.count
end

function Combo:canUseMove(move: any): boolean
	if move == ComboMove.CLOBBER and self.clobberUsed then
		return false
	end
	if move == ComboMove.PARRY and self.parryUsed then
		return false
	end
	return move.comboReq <= self.count
end

local moveBeingUsed: any = nil

local furyHitsLeft = 0

function Combo:useMove(move: any)
	if move == ComboMove.PARRY then
		self.parryUsed = true
		self.comboTime = math.max(self.comboTime, 5)
		J.Invisibility.dispel()
		Buff.affect(self.target, Combo.ParryTracker, J.Actor.TICK)
		self.target:spendAndNext(J.Actor.TICK)
		J.Dungeon.hero:busy()
	else
		moveBeingUsed = move
		J.GameScene.selectCell(self.listener)
	end
end

-- ---------------- ParryTracker ----------------

local ParryTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Combo$ParryTracker", J.FlavourBuff)
Combo.ParryTracker = ParryTracker

function ParryTracker:init()
	J.FlavourBuff.init(self)
	self._actPriority = J.Actor.HERO_PRIO + 1

	self.parried = false
end

function ParryTracker:detach()
	if not self.parried and self.target:buff(Combo) ~= nil then
		self.target:buff(Combo):detach()
	end
	J.FlavourBuff.detach(self)
end

-- ---------------- RiposteTracker ----------------

local RiposteTracker = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Combo$RiposteTracker", Buff)
Combo.RiposteTracker = RiposteTracker

function RiposteTracker:init()
	Buff.init(self)
	self._actPriority = J.Actor.VFX_PRIO

	self.enemy = nil
end

function RiposteTracker:act(): boolean
	if self.target:buff(Combo) ~= nil then
		moveBeingUsed = ComboMove.PARRY
		local target, enemy = self.target, self.enemy
		target.sprite:attack(enemy.pos, function()
			target:buff(Combo):doAttack(enemy)
			self:next()
		end)
		self:detach()
		return false
	else
		self:detach()
		return true
	end
end

-- ---------------- the attack ----------------

-- private in Java; RiposteTracker calls it on the target's Combo
function Combo:doAttack(enemy: any)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local target = self.target

	J.AttackIndicator.target(enemy)

	local wasAlly = enemy.alignment == target.alignment
	local hero = target

	local dmgMulti = 1
	local dmgBonus = 0

	--variance in damage dealt
	if moveBeingUsed == ComboMove.CLOBBER then
		dmgMulti = 0
	elseif moveBeingUsed == ComboMove.SLAM then
		dmgBonus = Jm.round(f32((target:drRoll() * self.count) / 5))
	elseif moveBeingUsed == ComboMove.CRUSH then
		dmgMulti = f32(f32(0.25) * self.count)
	elseif moveBeingUsed == ComboMove.FURY then
		dmgMulti = f32(0.6)
	end

	local oldPos = enemy.pos
	if hero:attack(enemy, dmgMulti, dmgBonus, Char.INFINITE_ACCURACY) then
		--special on-hit effects
		-- selene: allow(empty_if)
		if moveBeingUsed == ComboMove.CLOBBER then
			local Ballistica = J.Ballistica
			--trace a ballistica to our target (which will also extend past them
			local trajectory = Class.make(Ballistica, target.pos, enemy.pos, Ballistica.STOP_TARGET)
			--trim it to just be the part that goes past them
			trajectory = Class.make(
				Ballistica,
				trajectory.collisionPos,
				trajectory.path:get(trajectory.path:size() - 1),
				Ballistica.PROJECTILE
			)
			--knock them back along that ballistica, ensuring they don't fall into a pit
			local dist = 2
			if enemy:isAlive() and self.count >= 7 and hero:pointsInTalent(talent("ENHANCED_COMBO")) >= 1 then
				dist += 1
				Buff.prolong(enemy, J.Vertigo, 3)
			elseif not enemy.flying then
				while dist > trajectory.dist or (dist > 0 and Dungeon.level.pit[trajectory.path:get(dist)]) do
					dist -= 1
				end
			end
			if not wasAlly then
				self:hit(enemy)
			end
			if enemy.pos == oldPos then
				J.WandOfBlastWave.throwChar(enemy, trajectory, dist, true, false, hero)
			end
		elseif moveBeingUsed == ComboMove.PARRY then
			self:hit(enemy)
		elseif moveBeingUsed == ComboMove.CRUSH then
			local PathFinder = J.PathFinder
			J.WandOfBlastWave.BlastWave.blast(enemy.pos)
			PathFinder.buildDistanceMap(target.pos, J.BArray.not_(Dungeon.level.solid, nil), 3)
			for _, ch in Actor.chars() do
				if
					ch ~= enemy
					and ch.alignment == Char.Alignment.ENEMY
					and PathFinder.distance[ch.pos] < Jm.INT_MAX
				then
					local aoeHit = Jm.round(f32(f32(target:damageRoll() * f32(0.25)) * self.count))
					aoeHit = Jm.idiv(aoeHit, 2)
					aoeHit -= ch:drRoll()
					if ch:buff(J.Vulnerable) ~= nil then
						aoeHit = Jm.toInt(f32(aoeHit * f32(1.33)))
					end
					if Class.isA(ch, J.DwarfKing) then
						--change damage type for DK so that crush AOE doesn't count for DK's challenge badge
						ch:damage(aoeHit, self)
					else
						ch:damage(aoeHit, target)
					end
					ch.sprite:bloodBurstA(target.sprite:center(), aoeHit)
					ch.sprite:flash()

					if not ch:isAlive() and hero:hasTalent(talent("LETHAL_DEFENSE")) then
						Buff.affect(hero, J.BrokenSeal.WarriorShield)
							:reduceCooldown(f32(hero:pointsInTalent(talent("LETHAL_DEFENSE")) / 3))
					end
				end
			end
		else
			--nothing
		end
	end

	J.Invisibility.dispel()

	--Post-attack behaviour
	-- selene: allow(empty_if)
	if moveBeingUsed == ComboMove.CLOBBER then
		self.clobberUsed = true
		if self:getHighestMove() == nil then
			J.ActionIndicator.clearAction(self)
		end
		hero:spendAndNext(hero:attackDelay())
	elseif moveBeingUsed == ComboMove.PARRY then
		--do nothing
	elseif moveBeingUsed == ComboMove.FURY then
		if self.count > 0 then
			furyHitsLeft = self.count
			self.count = 0
			self:detach()
			--we spend time at the start of fury
			-- this is awkward but needed to prevent exploits (quit during fury for 0 turns)
			hero:spend(hero:attackDelay())
			hero:cancelNext() --forces hits to process first even if we did something like end time freeze
		end
		furyHitsLeft -= 1
		--fury attacks as many times as you have combo count
		if
			furyHitsLeft > 0
			and enemy:isAlive()
			and hero:canAttack(enemy)
			and hero.paralysed == 0
			and (wasAlly or enemy.alignment ~= target.alignment)
		then
			target.sprite:attack(enemy.pos, function()
				self:doAttack(enemy)
			end)
		else
			furyHitsLeft = 0
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
			J.ActionIndicator.clearAction(self)
			--revert time spend due to lethal momentum
			local LethalMomentumTracker = J.Talent.LethalMomentumTracker
			if hero:buff(LethalMomentumTracker) ~= nil then
				hero:buff(LethalMomentumTracker):detach()
				hero:spend(-hero:attackDelay())
			end
			hero:next()
		end
	else
		self:detach()
		J.ActionIndicator.clearAction(self)
		hero:spendAndNext(hero:attackDelay())
	end

	if not enemy:isAlive() or (not wasAlly and enemy.alignment == target.alignment) then
		if hero:hasTalent(talent("LETHAL_DEFENSE")) then
			Buff.affect(hero, J.BrokenSeal.WarriorShield)
				:reduceCooldown(f32(hero:pointsInTalent(talent("LETHAL_DEFENSE")) / 3))
		end
	end
end

-- the anonymous CellSelector.Listener held in `listener`
makeListener = function(combo: any): any
	local listener = Class.make(J.CellSelector.Listener)

	listener.onSelect = function(_self: any, cell: number?)
		if cell == nil then
			return
		end
		local Dungeon = J.Dungeon
		local GLog = J.GLog
		local Messages = J.Messages
		local target = combo.target
		local enemy = J.Actor.findChar(cell)
		if enemy == nil or enemy == target or not Dungeon.level.heroFOV[cell] or target:isCharmedBy(enemy) then
			GLog.w(Messages.get(Combo, "bad_target"))
		elseif not target:canAttack(enemy) then
			if
				target:pointsInTalent(talent("ENHANCED_COMBO")) < 3
				or Dungeon.level:distance(target.pos, enemy.pos) > 1 + target:buff(Combo).count // 3
			then
				GLog.w(Messages.get(Combo, "bad_target"))
			else
				local Ballistica = J.Ballistica
				local c = Class.make(Ballistica, target.pos, enemy.pos, Ballistica.PROJECTILE)
				if c.collisionPos == enemy.pos then
					local leapPos = c.path:get(c.dist - 1)
					if not Dungeon.level.passable[leapPos] and not (target.flying and Dungeon.level.avoid[leapPos]) then
						GLog.w(Messages.get(Combo, "bad_target"))
					elseif Dungeon.hero.rooted then
						J.PixelScene.shake(1, 1)
						GLog.w(Messages.get(Combo, "bad_target"))
					else
						Dungeon.hero:busy()
						target.sprite:jump(target.pos, leapPos, function()
							target:move(leapPos)
							Dungeon.level:occupyCell(target)
							Dungeon.observe()
							J.GameScene.updateFog()
							target.sprite:attack(cell, function()
								combo:doAttack(enemy)
							end)
						end)
					end
				else
					GLog.w(Messages.get(Combo, "bad_target"))
				end
			end
		else
			Dungeon.hero:busy()
			target.sprite:attack(cell, function()
				combo:doAttack(enemy)
			end)
		end
	end

	listener.prompt = function(_self: any): string
		return J.Messages.get(Combo, "prompt")
	end

	return listener
end

return Combo
