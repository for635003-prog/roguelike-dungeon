-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/Shuriken.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local MissileWeapon = J.MissileWeapon
local Shuriken = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.Shuriken", MissileWeapon)

function Shuriken:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.SHURIKEN or 0
	self._hitSound = J.Assets.Sounds.HIT_STAB
	self.hitSoundPitch = f32(1.2)

	self.tier = 2
	self.baseUses = 5
end

-- max() and max(lvl)
function Shuriken:max(lvl: number?): number
	if lvl == nil then
		return MissileWeapon.max(self)
	end
	return 4 * self.tier --8 base, down from 10
		+ (if self.tier == 1 then 2 * lvl else self.tier * lvl) --scaling unchanged
end

function Shuriken:onThrow(cell: number)
	MissileWeapon.onThrow(self, cell)
	local curUser = J.Item.curUser
	local ShurikenInstantTracker = Shuriken.ShurikenInstantTracker
	if curUser:buff(ShurikenInstantTracker) == nil then
		--1 less turn as the attack will be instant
		J.FlavourBuff.affect(curUser, ShurikenInstantTracker, ShurikenInstantTracker.DURATION - 1)
	end
end

function Shuriken:castDelay(user: any, cell: number): number
	return if user:buff(Shuriken.ShurikenInstantTracker) ~= nil then MissileWeapon.castDelay(self, user, cell) else 0
end

-- ---------- ShurikenInstantTracker ----------

local FlavourBuff = J.FlavourBuff
local ShurikenInstantTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.Shuriken$ShurikenInstantTracker",
	FlavourBuff
)
Shuriken.ShurikenInstantTracker = ShurikenInstantTracker

ShurikenInstantTracker.DURATION = 20

function ShurikenInstantTracker:icon(): number
	return J.BuffIndicator.THROWN_WEP
end

function ShurikenInstantTracker:tintIcon(icon: any)
	icon:hardlight(f32(0.6), f32(0.6), f32(0.6))
end

function ShurikenInstantTracker:iconFadePercent(): number
	return math.max(
		0,
		f32(f32(ShurikenInstantTracker.DURATION - self:visualcooldown()) / ShurikenInstantTracker.DURATION)
	)
end

return Shuriken
