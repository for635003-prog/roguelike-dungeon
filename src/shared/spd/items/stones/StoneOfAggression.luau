-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfAggression.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested buff Aggression is StoneOfAggression.Aggression. Its detach() is Buff's instance
-- detach; called with a class it is Buff's static detach (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Runestone = J.Runestone
local StoneOfAggression =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfAggression", Runestone)

function StoneOfAggression:init()
	Runestone.init(self)
	self._image = J.ItemSpriteSheet.STONE_AGGRESSION or 0
end

function StoneOfAggression:activate(cell: number)
	local Char = J.Char
	local ch = J.Actor.findChar(cell)

	if ch ~= nil and not Char.hasProp(ch, Char.Property.BOSS) and not Char.hasProp(ch, Char.Property.MINIBOSS) then
		J.Buff.prolong(ch, StoneOfAggression.Aggression, StoneOfAggression.Aggression.DURATION)
	end

	local Speck = J.Speck
	J.CellEmitter.center(cell):start(Speck.factory(Speck.SCREAM), Jm.f32(0.3), 3)
	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
end

-- ---------- Aggression ----------

local FlavourBuff = J.FlavourBuff
local Aggression =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfAggression$Aggression", FlavourBuff)
StoneOfAggression.Aggression = Aggression

Aggression.DURATION = 20

function Aggression:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Aggression:icon(): number
	local BuffIndicator = J.BuffIndicator
	return BuffIndicator.TARGETED
end

function Aggression:iconFadePercent(): number
	return math.max(0, Jm.f32(Jm.f32(Aggression.DURATION - self:visualcooldown()) / Aggression.DURATION))
end

function Aggression:detach(cl: any?)
	if cl ~= nil then
		FlavourBuff.detach(self, cl)
		return
	end
	local Char = J.Char
	local target = self.target
	--if our target is an enemy, reset any enemy-to-enemy aggro involving it
	if target:isAlive() then
		if target.alignment == Char.Alignment.ENEMY then
			local Mob = J.Mob
			for _, m in J.Dungeon.level.mobs do
				if m.alignment == Char.Alignment.ENEMY and m:isTargeting(target) then
					m:aggro(nil)
				end
				if Class.isA(target, Mob) and target:isTargeting(m) then
					target:aggro(nil)
				end
			end
		end
	end
	FlavourBuff.detach(self)
end

return StoneOfAggression
