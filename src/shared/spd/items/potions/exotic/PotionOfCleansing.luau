-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/PotionOfCleansing.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads cleanse(ch) and cleanse(ch, duration) are one function: no duration is
-- Cleanse.DURATION. The nested buff is PotionOfCleansing.Cleanse.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local ExoticPotion = J.ExoticPotion
local PotionOfCleansing =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfCleansing", ExoticPotion)

function PotionOfCleansing:init()
	ExoticPotion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_CLEANSE
end

function PotionOfCleansing:apply(hero: any)
	self:identify()

	PotionOfCleansing.cleanse(hero)
	Class.make(J.Flare, 6, 32):color(0xFF4CD2, true):show(J.Item.curUser.sprite, 2)
end

function PotionOfCleansing:shatter(cell: number)
	local Actor = J.Actor
	if Actor.findChar(cell) == nil then
		ExoticPotion.shatter(self, cell)
	else
		self:splash(cell)
		if J.Dungeon.level.heroFOV[cell] then
			J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
			self:identify()
		end

		if Actor.findChar(cell) ~= nil then
			PotionOfCleansing.cleanse(Actor.findChar(cell))
		end
	end
end

-- cleanse(ch) and cleanse(ch, duration)
function PotionOfCleansing.cleanse(ch: any, duration: number?)
	local Buff = J.Buff
	local d = if duration == nil then PotionOfCleansing.Cleanse.DURATION else duration
	for _, b in ch:buffs() do
		if b.type == Buff.buffType.NEGATIVE and not Class.isA(b, J.AllyBuff) and not Class.isA(b, J.LostInventory) then
			b:detach()
		end
		if Class.isA(b, J.Hunger) then
			b:satisfy(J.Hunger.STARVING)
		end
	end
	Buff.prolong(ch, PotionOfCleansing.Cleanse, d)
end

-- ---------- Cleanse ----------

local FlavourBuff = J.FlavourBuff
local Cleanse =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfCleansing$Cleanse", FlavourBuff)
PotionOfCleansing.Cleanse = Cleanse

function Cleanse:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

Cleanse.DURATION = 5

function Cleanse:icon(): number
	return J.BuffIndicator.IMMUNITY
end

function Cleanse:tintIcon(icon: any)
	icon:hardlight(1, 0, 2)
end

function Cleanse:iconFadePercent(): number
	return math.max(0, f32(f32(Cleanse.DURATION - self:visualcooldown()) / Cleanse.DURATION))
end

return PotionOfCleansing
