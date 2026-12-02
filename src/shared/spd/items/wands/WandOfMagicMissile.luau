-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfMagicMissile.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- MagicCharge's field `level` shares its name with its method, so the field is `_level`
-- (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local DamageWand = J.DamageWand
local WandOfMagicMissile =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfMagicMissile", DamageWand)

function WandOfMagicMissile:init()
	DamageWand.init(self)
	self._image = J.ItemSpriteSheet.WAND_MAGIC_MISSILE
end

function WandOfMagicMissile:minAt(lvl: number): number
	return 2 + lvl
end

function WandOfMagicMissile:maxAt(lvl: number): number
	return 8 + 2 * lvl
end

function WandOfMagicMissile:onZap(bolt: any)
	local Random = J.Random
	local ch = J.Actor.findChar(bolt.collisionPos)
	if ch ~= nil then
		self:wandProc(ch, self:chargesPerCast())
		ch:damage(self:damageRoll(), self)
		J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_MAGIC, 1, Random.Float(f32(0.87), f32(1.15)))

		ch.sprite:burst(0xFFFFFFFF, self:buffedLvl() // 2 + 2)

		--apply the magic charge buff if we have another wand in inventory of a lower level, or already have the buff
		local curUser = J.Item.curUser
		local MagicCharge = WandOfMagicMissile.MagicCharge
		for _, wandCharger in curUser:buffs(J.Wand.Charger) do
			if wandCharger:wand():buffedLvl() < self:buffedLvl() or curUser:buff(MagicCharge) ~= nil then
				J.Buff.prolong(curUser, MagicCharge, MagicCharge.DURATION):setup(self)
				break
			end
		end
	else
		J.Dungeon.level:pressCell(bolt.collisionPos)
	end
end

function WandOfMagicMissile:onHit(_staff: any, attacker: any, _defender: any, _damage: number)
	local SpellSprite = J.SpellSprite
	SpellSprite.show(attacker, SpellSprite.CHARGE)
	for _, c in attacker:buffs(J.Wand.Charger) do
		if c:wand() ~= self then
			c:gainCharge(f32(f32(0.5) * J.Wand.procChanceMultiplier(attacker)))
		end
	end
end

function WandOfMagicMissile:initialCharges(): number
	return 3
end

-- ---------- MagicCharge ----------

local FlavourBuff = J.FlavourBuff
local MagicCharge =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfMagicMissile$MagicCharge", FlavourBuff)
WandOfMagicMissile.MagicCharge = MagicCharge

MagicCharge.DURATION = 4

function MagicCharge:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.announced = true

	self._level = 0
	self._wandJustApplied = nil --we don't bundle this as it's only used right as the buff is applied
end

function MagicCharge:setup(wand: any)
	if self._level < wand:buffedLvl() then
		self._level = wand:buffedLvl()
		self._wandJustApplied = wand
	end
end

function MagicCharge:detach()
	FlavourBuff.detach(self)
	J.Item.updateQuickslot()
end

function MagicCharge:level(): number
	return self._level
end

--this is used briefly so that a wand of magic missile can't clear the buff it just applied
function MagicCharge:wandJustApplied(): any
	local result = self._wandJustApplied
	self._wandJustApplied = nil
	return result
end

function MagicCharge:icon(): number
	return J.BuffIndicator.UPGRADE
end

function MagicCharge:tintIcon(icon: any)
	icon:hardlight(f32(0.2), f32(0.6), 1)
end

function MagicCharge:iconFadePercent(): number
	return math.max(0, f32(f32(MagicCharge.DURATION - self:visualcooldown()) / MagicCharge.DURATION))
end

function MagicCharge:desc(): string
	return J.Messages.get(self, "desc", self:level(), self:dispTurns())
end

local LEVEL = "level"

function MagicCharge:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(LEVEL, self._level)
end

function MagicCharge:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self._level = bundle:getInt(LEVEL)
end

return WandOfMagicMissile
