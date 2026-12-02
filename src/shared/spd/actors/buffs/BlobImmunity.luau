-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/BlobImmunity.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local BlobImmunity = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.BlobImmunity", FlavourBuff)

function BlobImmunity:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE

	--all harmful blobs
	local immunities = self._immunities
	immunities:add(J.Blizzard)
	immunities:add(J.ConfusionGas)
	immunities:add(J.CorrosiveGas)
	immunities:add(J.Electricity)
	immunities:add(J.Fire)
	immunities:add(J.MagicalFireRoom.EternalFire)
	immunities:add(J.Freezing)
	immunities:add(J.Inferno)
	immunities:add(J.ParalyticGas)
	immunities:add(J.Regrowth)
	immunities:add(J.SmokeScreen)
	immunities:add(J.StenchGas)
	immunities:add(J.StormCloud)
	immunities:add(J.ToxicGas)
	immunities:add(J.Web)

	immunities:add(J.Tengu.FireAbility.FireBlob)

	immunities:add(J.VaultFlameTraps)
end

BlobImmunity.DURATION = 20

function BlobImmunity:icon(): number
	return J.BuffIndicator.IMMUNITY
end

function BlobImmunity:iconFadePercent(): number
	return math.max(0, f32(f32(BlobImmunity.DURATION - self:visualcooldown()) / BlobImmunity.DURATION))
end

return BlobImmunity
