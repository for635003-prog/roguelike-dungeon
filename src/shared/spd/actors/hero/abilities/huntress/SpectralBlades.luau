-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/huntress/SpectralBlades.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each blade's anonymous Callback is a plain function, kept in the HashSet `callbacks` as the
-- original keeps its Callback objects. The private findChar is the local `findChar`.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local SpectralBlades =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.huntress.SpectralBlades", ArmorAbility)

function SpectralBlades:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 25
end

function SpectralBlades:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

local function findChar(path: any, hero: any, wallPenetration: number, existingTargets: any): any
	local Dungeon = J.Dungeon
	for _, cell in path.path do
		local ch = J.Actor.findChar(cell)
		if ch ~= nil then
			if ch == hero or existingTargets:contains(ch) or ch.alignment == J.Char.Alignment.ALLY then
				continue
			else
				return ch
			end
		end
		if Dungeon.level.solid[cell] then
			wallPenetration -= 1
			if wallPenetration < 0 then
				return nil
			end
		end
	end
	return nil
end

function SpectralBlades:activate(armor: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Messages = J.Messages
	local GLog = J.GLog
	local Talent = J.Talent
	local Ballistica = J.Ballistica

	if Actor.findChar(target) == hero then
		GLog.w(Messages.get(self, "self_target"))
		return
	end

	local b = Class.make(Ballistica, hero.pos, target, Ballistica.WONT_STOP)
	local targets = Class.make(J.HashSet)

	local enemy = findChar(b, hero, 2 * hero:pointsInTalent(Talent.PROJECTING_BLADES), targets)

	if enemy == nil or not hero.fieldOfView[enemy.pos] then
		GLog.w(Messages.get(self, "no_target"))
		return
	end

	targets:add(enemy)

	if hero:hasTalent(Talent.FAN_OF_BLADES) then
		local cone = Class.make(J.ConeAOE, b, 30 * hero:pointsInTalent(Talent.FAN_OF_BLADES))
		for _, ray in cone.rays do
			local toAdd = findChar(ray, hero, 2 * hero:pointsInTalent(Talent.PROJECTING_BLADES), targets)
			if toAdd ~= nil and hero.fieldOfView[toAdd.pos] then
				targets:add(toAdd)
			end
		end
		while targets:size() > 1 + hero:pointsInTalent(Talent.FAN_OF_BLADES) do
			local furthest = nil
			for _, ch in targets do
				-- selene: allow(if_same_then_else)
				if furthest == nil then
					furthest = ch
				elseif
					Dungeon.level:trueDistance(enemy.pos, ch.pos) > Dungeon.level:trueDistance(enemy.pos, furthest.pos)
				then
					furthest = ch
				end
			end
			targets:remove(furthest)
		end
	end

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	J.Item.updateQuickslot()

	local proto = Class.make(J.Shuriken)

	local callbacks = Class.make(J.HashSet)

	for _, ch in targets do
		local callback
		callback = function()
			local dmgMulti = if ch == enemy then 1 else f32(0.5)
			local accmulti = f32(1 + f32(f32(0.25) * hero:pointsInTalent(Talent.PROJECTING_BLADES)))
			if hero:hasTalent(Talent.SPIRIT_BLADES) then
				J.Buff.affect(hero, Talent.SpiritBladesTracker, 0)
			end
			hero:attack(ch, dmgMulti, 0, accmulti)
			callbacks:remove(callback)
			if callbacks:isEmpty() then
				J.Invisibility.dispel()
				hero:spendAndNext(hero:attackDelay())
			end
		end

		local m = hero.sprite.parent:recycle(J.MissileSprite)
		m:reset(hero.sprite, ch.pos, proto, callback)
		m:hardlight(f32(0.6), 1, 1)
		m:alpha(f32(0.8))

		callbacks:add(callback)
	end

	hero.sprite:zap(enemy.pos)
	hero:busy()
end

function SpectralBlades:icon(): number
	return J.HeroIcon.SPECTRAL_BLADES
end

function SpectralBlades:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.FAN_OF_BLADES, Talent.PROJECTING_BLADES, Talent.SPIRIT_BLADES, Talent.HEROIC_ENERGY)
end

return SpectralBlades
