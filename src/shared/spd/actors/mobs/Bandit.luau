-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Bandit.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The Thief's rare alternative (MobSpawner.RARE_ALTS). Its field `item` is Thief's: Java declares
-- a second public `item` that hides it and nothing reads, so the port keeps one. Checked by
-- tests/spec/floor_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Thief = J.Thief
local Bandit = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bandit", Thief)

function Bandit:init()
	Thief.init(self)
	self.spriteClass = J.BanditSprite

	--guaranteed first drop, then 1/3, 1/9, etc.
	self._lootChance = 1
end

function Bandit:steal(hero: any): boolean
	if Thief.steal(self, hero) then
		local Buff = J.Buff
		local Blindness = J.Blindness
		local Cripple = J.Cripple
		Buff.prolong(hero, Blindness, f32(Blindness.DURATION / 2))
		--9 or 12 total dmg
		Buff.affect(hero, J.Poison):set(J.Random.IntRange(6, 7))
		Buff.prolong(hero, Cripple, f32(Cripple.DURATION / 2))
		J.Dungeon.observe()

		return true
	else
		return false
	end
end

return Bandit
