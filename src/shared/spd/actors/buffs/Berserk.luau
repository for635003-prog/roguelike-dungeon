-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Berserk.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local ShieldBuff = J.ShieldBuff
local Berserk = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Berserk", ShieldBuff)
Class.implements(Berserk, J.ActionIndicator.Action)

local State = J.JEnum.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Berserk$State",
	{ "NORMAL", "BERSERK", "RECOVERING" }
)
Berserk.State = State

local LEVEL_RECOVER_START = 4

local TURN_RECOVERY_START = 100

local function talent(name: string): any
	return J.Talent[name]
end

function Berserk:init()
	ShieldBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.detachesAtZero = false
	self.shieldUsePriority = -1 --other shielding buffs are always consumed first

	self.state = State.NORMAL

	self.levelRecovery = 0

	self.turnRecovery = 0

	self.powerLossBuffer = 0
	self.power = 0
end

local STATE = "state"
local LEVEL_RECOVERY = "levelrecovery"
local TURN_RECOVERY = "turn_recovery"
local POWER = "power"
local POWER_BUFFER = "power_buffer"

function Berserk:storeInBundle(bundle: any)
	ShieldBuff.storeInBundle(self, bundle)
	bundle:put(STATE, self.state)
	bundle:put(POWER, self.power)
	bundle:put(POWER_BUFFER, self.powerLossBuffer)
	bundle:put(LEVEL_RECOVERY, self.levelRecovery)
	bundle:put(TURN_RECOVERY, self.turnRecovery)
end

function Berserk:restoreFromBundle(bundle: any)
	ShieldBuff.restoreFromBundle(self, bundle)

	self.state = bundle:getEnum(STATE, State)
	self.power = bundle:getFloat(POWER)
	self.powerLossBuffer = bundle:getInt(POWER_BUFFER)
	self.levelRecovery = bundle:getFloat(LEVEL_RECOVERY)
	self.turnRecovery = bundle:getInt(TURN_RECOVERY)

	if self.power >= 1 and self.state == State.NORMAL then
		J.ActionIndicator.setAction(self)
	end
end

function Berserk:act(): boolean
	local target = self.target
	if self.state == State.BERSERK then
		if target:shielding() > 0 then
			--lose 2.5% of shielding per turn, but no less than 1
			local dmg = f32(f32(math.ceil(f32(target:shielding() * f32(0.025)))) * J.HoldFast.buffDecayFactor(target))
			if J.Random.Float() < f32(math.fmod(dmg, 1)) then
				dmg = f32(dmg + 1)
			end

			ShieldBuff.processDamage(target, Jm.toInt(dmg), self)

			if target:shielding() <= 0 then
				self.state = State.RECOVERING
				self.power = 0
				J.BuffIndicator.refreshHero()
				if not target:isAlive() then
					target:die(self)
					if not target:isAlive() then
						J.Dungeon.fail(self)
					end
				end
			end
		else
			self.state = State.RECOVERING
			self.power = 0
			if not target:isAlive() then
				target:die(self)
				if not target:isAlive() then
					J.Dungeon.fail(self)
				end
			end
		end
	elseif self.state == State.NORMAL then
		if self.powerLossBuffer > 0 then
			self.powerLossBuffer -= 1
		else
			-- float times a double power: the difference is a double, cast back to a float
			local hp = f32(target.HP / target.HT)
			self.power = f32(self.power - f32(J.GameMath.gate(f32(0.1), self.power, 1) * f32(0.05)) * math.pow(hp, 2))

			if self.power < 1 then
				J.ActionIndicator.clearAction(self)
			else
				J.ActionIndicator.refresh()
			end

			if self.power <= 0 then
				self:detach()
			end
		end
	elseif self.state == State.RECOVERING and self.levelRecovery == 0 and J.Regeneration.regenOn() then
		self.turnRecovery -= 1
		if self.turnRecovery <= 0 then
			self.turnRecovery = 0
			self.state = State.NORMAL
		end
	end

	self:spend(J.Actor.TICK)
	return true
end

function Berserk:detach()
	ShieldBuff.detach(self)
	if self.state == State.BERSERK then
		self.state = State.RECOVERING
	end
	J.ActionIndicator.clearAction(self)
end

function Berserk:enchantFactor(chance: number): number
	return f32(
		chance + f32(f32(math.min(1, self.power) * f32(0.15)) * self.target:pointsInTalent(talent("ENRAGED_CATALYST")))
	)
end

function Berserk:damageFactor(dmg: number): number
	return f32(dmg * math.min(f32(1.5), f32(1 + f32(self.power / 2))))
end

function Berserk:berserking(): boolean
	if
		self.target.HP == 0
		and self.state == State.NORMAL
		and self.power >= 1
		and self.target:hasTalent(talent("DEATHLESS_FURY"))
	then
		self:startBerserking()
		J.ActionIndicator.clearAction(self)
	end

	return self.state == State.BERSERK and self.target:shielding() > 0
end

function Berserk:startBerserking()
	local target = self.target
	self.state = State.BERSERK
	local SpellSprite = J.SpellSprite
	SpellSprite.show(target, SpellSprite.BERSERK)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHALLENGE)
	J.GameScene.flash(0xFF0000)

	if target.HP > 0 then
		self.turnRecovery = TURN_RECOVERY_START
		self.levelRecovery = 0
	else
		self.levelRecovery = f32(LEVEL_RECOVER_START - target:pointsInTalent(talent("DEATHLESS_FURY")))
		self.turnRecovery = 0
	end

	local shieldAmount = self:currentShieldBoost()
	self:setShield(shieldAmount)
	target.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(shieldAmount), J.FloatingText.SHIELDING)

	J.BuffIndicator.refreshHero()
end

function Berserk:currentShieldBoost(): number
	local target = self.target
	--base multiplier scales at 1/1.5/2/2.5/3x at 100/37/20/9/0% HP
	local shieldMultiplier = f32(1 + f32(2 * f32(math.pow(f32(1 - f32(target.HP / target.HT)), 3))))

	--Endless rage effect on shield and cooldown
	if self.power > 1 then
		shieldMultiplier = f32(shieldMultiplier * self.power)
		self.levelRecovery = f32(self.levelRecovery * f32(2 - self.power))
		self.turnRecovery = Jm.toInt(f32(self.turnRecovery * f32(2 - self.power)))
	end

	local baseShield = 8
	if Class.isA(target, J.Hero) and target.belongings:armor() ~= nil then
		baseShield += 2 * target.belongings:armor():buffedLvl()
	end
	return Jm.round(f32(baseShield * shieldMultiplier))
end

--not accounting for talents
function Berserk:maxShieldBoost(): number
	local target = self.target
	local baseShield = 8
	if Class.isA(target, J.Hero) and target.belongings:armor() ~= nil then
		baseShield += 2 * target.belongings:armor():buffedLvl()
	end
	return baseShield * 3
end

local function maxPowerOf(target: any): number
	return f32(1 + f32(f32(0.1667) * target:pointsInTalent(talent("ENDLESS_RAGE"))))
end

function Berserk:damage(damage: number)
	if self.state ~= State.NORMAL then
		return
	end
	local maxPower = maxPowerOf(self.target)
	self.power = math.min(maxPower, f32(self.power + f32(f32(damage / self.target.HT) / 4)))
	J.BuffIndicator.refreshHero() --show new power immediately
	self.powerLossBuffer = 3 --2 turns until rage starts dropping
	if self.power >= 1 then
		J.ActionIndicator.setAction(self)
	end
end

function Berserk:recover(percent: number)
	if self.state == State.RECOVERING and self.levelRecovery > 0 then
		self.levelRecovery = f32(self.levelRecovery - percent)
		if self.levelRecovery <= 0 then
			self.levelRecovery = 0
			if self.turnRecovery == 0 then
				self.state = State.NORMAL
			end
		end
	end
end

function Berserk:actionName(): string
	return J.Messages.get(self, "action_name")
end

function Berserk:actionIcon(): number
	return J.HeroIcon.BERSERK
end

function Berserk:secondaryVisual(): any
	local txt = Class.make(J.BitmapText, J.PixelScene.pixelFont)
	txt:text(tostring(Jm.toInt(f32(self.power * 100))) .. "%")
	txt:hardlight(J.CharSprite.POSITIVE)
	txt:measure()
	return txt
end

function Berserk:indicatorColor(): number
	return 0x660000
end

function Berserk:doAction()
	local shield = self.target:buff(J.BrokenSeal.WarriorShield)
	if shield ~= nil and shield:maxShield() > 0 then
		self:startBerserking()
		J.ActionIndicator.clearAction(self)
	else
		J.GLog.w(J.Messages.get(self, "no_seal"))
	end
end

function Berserk:icon(): number
	return J.BuffIndicator.BERSERK
end

function Berserk:tintIcon(icon: any)
	if self.state == State.BERSERK then
		icon:hardlight(1, 0, 0)
	elseif self.state == State.RECOVERING then
		icon:hardlight(0, 0, 1)
	else
		if self.power < 1 then
			icon:hardlight(1, 0.5, 0)
		else
			icon:hardlight(1, 0, 0)
		end
	end
end

function Berserk:iconFadePercent(): number
	if self.state == State.BERSERK then
		return f32(1 - f32(self:shielding() / self:maxShieldBoost()))
	elseif self.state == State.RECOVERING then
		if self.levelRecovery > 0 then
			return f32(
				self.levelRecovery / f32(LEVEL_RECOVER_START - J.Dungeon.hero:pointsInTalent(talent("DEATHLESS_FURY")))
			)
		else
			return f32(self.turnRecovery / TURN_RECOVERY_START)
		end
	else
		local maxPower = maxPowerOf(self.target)
		return f32(f32(maxPower - self.power) / maxPower)
	end
end

function Berserk:iconTextDisplay(): string
	if self.state == State.BERSERK then
		return tostring(self:shielding())
	elseif self.state == State.RECOVERING then
		if self.levelRecovery > 0 then
			return J.Messages.decimalFormat("#.##", self.levelRecovery)
		else
			return tostring(self.turnRecovery)
		end
	else
		return tostring(Jm.toInt(f32(self.power * 100))) .. "%"
	end
end

function Berserk:name(): string
	if self.state == State.BERSERK then
		return J.Messages.get(self, "berserk")
	elseif self.state == State.RECOVERING then
		return J.Messages.get(self, "recovering")
	else
		return J.Messages.get(self, "angered")
	end
end

function Berserk:desc(): string
	local Messages = J.Messages
	local dispDamage = f32(f32(Jm.toInt(self:damageFactor(10000)) / 100) - 100)
	if self.state == State.BERSERK then
		return Messages.get(self, "berserk_desc", self:shielding())
	elseif self.state == State.RECOVERING then
		if self.levelRecovery > 0 then
			return Messages.get(self, "recovering_desc")
				.. "\n\n"
				.. Messages.get(self, "recovering_desc_levels", self.levelRecovery)
		else
			return Messages.get(self, "recovering_desc")
				.. "\n\n"
				.. Messages.get(self, "recovering_desc_turns", self.turnRecovery)
		end
	else
		return Messages.get(
			self,
			"angered_desc",
			math.floor(f32(self.power * 100)),
			dispDamage,
			self:currentShieldBoost()
		)
	end
end

return Berserk
