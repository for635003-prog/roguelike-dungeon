-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/TelekineticGrab.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local TargetedSpell = J.TargetedSpell
local TelekineticGrab =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.TelekineticGrab", TargetedSpell)

local OUT_QUANTITY = 8

function TelekineticGrab:init()
	TargetedSpell.init(self)
	self._image = J.ItemSpriteSheet.TELE_GRAB

	self.talentChance = f32(1 / OUT_QUANTITY)
end

function TelekineticGrab:fx(bolt: any, callback: () -> ())
	local curUser = J.Item.curUser
	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(curUser.sprite.parent, MagicMissile.BEACON, curUser.sprite, bolt.collisionPos, callback)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function TelekineticGrab:timeToCast(): number
	--time is processed in the spell's logic, as it relates to items picked up
	return 0
end

function TelekineticGrab:affectTarget(bolt: any, hero: any)
	local Actor = J.Actor
	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	local PinCushion = J.PinCushion

	local ch = Actor.findChar(bolt.collisionPos)

	--special logic for DK when he is on his throne
	if ch == nil and bolt.path:size() > bolt.dist + 1 then
		ch = Actor.findChar(bolt.path:get(bolt.dist + 1))
		if not (Class.isA(ch, J.DwarfKing) and Dungeon.level.solid[ch.pos]) then
			ch = nil
		end
	end

	local totalpickupTime = 0
	if ch ~= nil and ch:buff(PinCushion) ~= nil then
		while ch:buff(PinCushion) ~= nil do
			local item = ch:buff(PinCushion):grabOne()

			if item:doPickUp(hero, ch.pos) then
				totalpickupTime = f32(totalpickupTime + item:pickupDelay())
				GLog.i(Messages.capitalize(Messages.get(hero, "you_now_have", item:name())))
			else
				GLog.w(Messages.get(self, "cant_grab"))
				Dungeon.level:drop(item, ch.pos).sprite:drop()
				break
			end
		end

		--casting the spell takes at most 1 turn
		if totalpickupTime > 1 then
			hero:spend(-f32(totalpickupTime - 1))
		end
	elseif Dungeon.level.heaps:get(bolt.collisionPos) ~= nil then
		local h = Dungeon.level.heaps:get(bolt.collisionPos)

		if h.type ~= J.Heap.Type.HEAP then
			GLog.w(Messages.get(self, "cant_grab"))
			hero:spend(Actor.TICK)
			h.sprite:drop()
		else
			while not h:isEmpty() do
				local item = h:peek()
				if item:doPickUp(hero, h.pos) then
					h:pickUp()
					totalpickupTime = f32(totalpickupTime + item:pickupDelay())
					GLog.i(Messages.capitalize(Messages.get(hero, "you_now_have", item:name())))
				else
					GLog.w(Messages.get(self, "cant_grab"))
					h.sprite:drop()
					break
				end
			end

			--casting the spell takes at most 1 turn
			if totalpickupTime > 1 then
				hero:spend(-f32(totalpickupTime - 1))
			end
		end
	else
		GLog.w(Messages.get(self, "no_target"))
		hero:spend(Actor.TICK)
	end
	self:onSpellused()
end

function TelekineticGrab:value(): number
	return Jm.toInt(f32(50 * f32(self._quantity / OUT_QUANTITY)))
end

function TelekineticGrab:energyVal(): number
	return Jm.toInt(f32(10 * f32(self._quantity / OUT_QUANTITY)))
end

-- ---------- TelekineticGrab.Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.TelekineticGrab$Recipe", SimpleRecipe)
TelekineticGrab.Recipe = Recipe
Recipe.OUT_QUANTITY = OUT_QUANTITY

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.LiquidMetal)
	self.inQuantity = J.JArray.of(10)

	self._cost = 10

	self.output = TelekineticGrab
	self.outQuantity = OUT_QUANTITY
end

return TelekineticGrab
