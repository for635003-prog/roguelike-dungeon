-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Buff.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's fields `resistances` and `immunities` share their names with methods, so the fields
-- are `_resistances` and `_immunities`. The static detach(target, cl) and the instance detach()
-- are one function: with a class it is the static one (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Actor = J.Actor
local Buff = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff", Actor)

-- determines how the buff is announced when it is shown.
Buff.buffType = J.JEnum.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff$buffType",
	{ "POSITIVE", "NEGATIVE", "NEUTRAL" }
)

-- Buffs which declare their total incoming damage over time (even an average)
-- This is used in health bar visuals to show total incoming damage
-- int totalIncomingDMG();
Buff.DOTbuff = Class.interface("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff$DOTbuff")

function Buff:init()
	Actor.init(self)
	self.target = nil

	-- whether this buff was already extended by the mnemonic prayer spell
	self.mnemonicExtended = false

	self._actPriority = Actor.BUFF_PRIO -- low priority, towards the end of a turn

	self.type = Buff.buffType.NEUTRAL

	-- whether or not the buff announces its name
	self.announced = false

	-- whether a buff should persist through revive effects or similar (e.g. transmogrify)
	self.revivePersists = false

	self._resistances = Class.make(J.HashSet)
	self._immunities = Class.make(J.HashSet)
end

function Buff:resistances(): any
	return Class.make(J.HashSet, self._resistances)
end

function Buff:immunities(): any
	return Class.make(J.HashSet, self._immunities)
end

function Buff:attachTo(target: any): boolean
	if target:isImmune(Class.of(self)) then
		return false
	end

	self.target = target

	if target:add(self) then
		if target.sprite ~= nil then
			self:fx(true)
		end
		return true
	end
	self.target = nil
	return false
end

-- detach() on a buff, or Buff.detach(target, cl) for every buff of that class on target
function Buff.detach(self: any, cl: any?)
	if cl ~= nil then
		local target = self
		for _, b in target:buffs(cl) do
			b:detach()
		end
		return
	end
	if self.target:remove(self) and self.target.sprite ~= nil then
		self:fx(false)
	end
end

function Buff:act(): boolean
	self:diactivate()
	return true
end

function Buff:icon(): number
	return J.BuffIndicator.NONE
end

-- some buffs may want to tint the base texture color of their icon
function Buff:tintIcon(_icon: any)
	-- do nothing by default
end

-- percent (0-1) to fade out out the buff icon, usually if buff is expiring
function Buff:iconFadePercent(): number
	return 0
end

-- text to display on large buff icons in the desktop UI
function Buff:iconTextDisplay(): string
	return ""
end

-- visual effect usually attached to the sprite of the character the buff is attacked to
function Buff:fx(_on: boolean)
	-- do nothing by default
end

function Buff:heroMessage(): string?
	local msg = J.Messages.get(self, "heromsg")
	if msg == "" then
		return nil
	end
	return msg
end

function Buff:name(): string
	return J.Messages.get(self, "name")
end

function Buff:desc(): string
	return J.Messages.get(self, "desc")
end

-- to handle the common case of showing how many turns are remaining in a buff description.
function Buff:dispTurns(input: number): string
	return J.Messages.decimalFormat("#.##", input)
end

-- buffs act after the hero, so it is often useful to use cooldown+1 when display buff time remaining
function Buff:visualcooldown(): number
	return J.Jm.f32(self:cooldown() + 1)
end

local MNEMONIC_EXTENDED = "mnemonic_extended"

function Buff:storeInBundle(bundle: any)
	Actor.storeInBundle(self, bundle)
	if self.mnemonicExtended then
		bundle:put(MNEMONIC_EXTENDED, self.mnemonicExtended)
	end
end

function Buff:restoreFromBundle(bundle: any)
	Actor.restoreFromBundle(self, bundle)
	if bundle:contains(MNEMONIC_EXTENDED) then
		self.mnemonicExtended = bundle:getBoolean(MNEMONIC_EXTENDED)
	end
end

-- creates a fresh instance of the buff and attaches that, this allows duplication.
-- append(target, buffClass) and, for FlavourBuffs, append(target, buffClass, duration)
function Buff.append(target: any, buffClass: any, duration: number?): any
	local buff = Class.make(buffClass)
	buff:attachTo(target)
	if duration ~= nil then
		buff:spend(J.Jm.f32(duration * target:resist(buffClass)))
	end
	return buff
end

-- same as append, but prevents duplication.
function Buff.affect(target: any, buffClass: any, duration: number?): any
	local buff = target:buff(buffClass)
	if buff == nil then
		buff = Buff.append(target, buffClass)
	end
	if duration ~= nil then
		buff:spend(J.Jm.f32(duration * target:resist(buffClass)))
	end
	return buff
end

-- postpones an already active buff, or creates & attaches a new buff and delays that.
function Buff.prolong(target: any, buffClass: any, duration: number): any
	local buff = Buff.affect(target, buffClass)
	buff:postpone(J.Jm.f32(duration * target:resist(buffClass)))
	return buff
end

function Buff.count(target: any, buffclass: any, count: number): any
	local buff = Buff.affect(target, buffclass)
	buff:countUp(count)
	return buff
end

return Buff
