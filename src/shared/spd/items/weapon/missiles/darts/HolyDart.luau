-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/HolyDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local TippedDart = J.TippedDart
local HolyDart = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.HolyDart", TippedDart)

function HolyDart:init()
	TippedDart.init(self)
	self._image = J.ItemSpriteSheet.HOLY_DART or 0
end

function HolyDart:damageRoll(owner: any): number
	if Class.isA(owner, J.Hero) then
		if owner:attackTarget().alignment == owner.alignment then
			return 0 --does not deal damage to allies
		end
	end
	return TippedDart.damageRoll(self, owner)
end

function HolyDart:proc(attacker: any, defender: any, damage: number): number
	--do nothing to the hero when processing charged shot
	if self.processingChargedShot and defender == attacker then
		return TippedDart.proc(self, attacker, defender, damage)
	end

	local Buff = J.Buff
	local Bless = J.Bless
	local Char = J.Char
	if attacker.alignment == defender.alignment then
		Buff.affect(defender, Bless, Jm.round(Bless.DURATION))
		return 0 --also skips on-hit fx like enchants for allies
	end

	if Char.hasProp(defender, Char.Property.UNDEAD) or Char.hasProp(defender, Char.Property.DEMONIC) then
		defender.sprite:emitter():start(J.ShadowParticle.UP, Jm.f32(0.05), 10 + self:buffedLvl())
		J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
		local Dungeon = J.Dungeon
		defender:damage(
			J.Random.NormalIntRange(10 + Dungeon.scalingDepth() // 3, 20 + Dungeon.scalingDepth() // 3),
			self
		)
	--also do not bless enemies if processing charged shot
	elseif not self.processingChargedShot then
		Buff.affect(defender, Bless, Jm.round(Bless.DURATION))
	end

	return TippedDart.proc(self, attacker, defender, damage)
end

return HolyDart
