-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Monk.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested Focus (Monk.Focus, a Buff). restoreFromBundle reads the float
-- focusCooldown with getInt, as the original does. Checked against the compiled original by
-- tests/spec/city_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Buff = J.Buff
local Monk = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Monk", Mob)

function Monk:init()
	Mob.init(self)
	self.spriteClass = J.MonkSprite

	self.HT = 70
	self.HP = self.HT
	self._defenseSkill = 30

	self.EXP = 11
	self.maxLvl = 21

	self.loot = J.Food
	self._lootChance = f32(0.083)

	self._properties:add(J.Char.Property.UNDEAD)

	self.focusCooldown = 0
end

function Monk:damageRoll(): number
	return J.Random.NormalIntRange(12, 25)
end

function Monk:attackSkill(_target: any): number
	return 30
end

function Monk:attackDelay(): number
	return f32(Mob.attackDelay(self) * f32(0.5))
end

function Monk:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 2)
end

function Monk:rollToDropLoot()
	J.Imp.Quest.oldProcess(self)

	Mob.rollToDropLoot(self)
end

function Monk:act(): boolean
	local result = Mob.act(self)
	if self:buff(Monk.Focus) == nil and self.state == self.HUNTING and self.focusCooldown <= 0 then
		Buff.affect(self, Monk.Focus)
	end
	return result
end

function Monk:spend(time: number)
	self.focusCooldown = f32(self.focusCooldown - time)
	Mob.spend(self, time)
end

function Monk:move(step: number, travelling: boolean?)
	-- moving reduces cooldown by an additional 0.67, giving a total reduction of 1.67f.
	-- basically monks will become focused notably faster if you kite them.
	if travelling then
		self.focusCooldown = f32(self.focusCooldown - f32(0.67))
	end
	Mob.move(self, step, travelling)
end

function Monk:defenseSkill(enemy: any): number
	if self:buff(Monk.Focus) ~= nil and self.paralysed == 0 and self.state ~= self.SLEEPING then
		return J.Char.INFINITE_EVASION
	end
	return Mob.defenseSkill(self, enemy)
end

function Monk:defenseVerb(): string
	local f = self:buff(Monk.Focus)
	if f == nil then
		return Mob.defenseVerb(self)
	else
		local Random = J.Random
		f:detach()
		if self.sprite ~= nil and self.sprite.visible then
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_PARRY, 1, Random.Float(f32(0.96), f32(1.05)))
		end
		self.focusCooldown = Random.NormalFloat(6, 7)
		return J.Messages.get(self, "parried")
	end
end

local FOCUS_COOLDOWN = "focus_cooldown"

function Monk:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(FOCUS_COOLDOWN, self.focusCooldown)
end

function Monk:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.focusCooldown = bundle:getInt(FOCUS_COOLDOWN)
end

-- ---------- Monk.Focus (public static, a Buff) ----------

local Focus = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Monk$Focus", Buff)
Monk.Focus = Focus

function Focus:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE
	self.announced = true
end

function Focus:icon(): number
	return J.BuffIndicator.MIND_VISION
end

function Focus:tintIcon(icon: any)
	icon:hardlight(f32(0.25), f32(1.5), 1)
end

return Monk
