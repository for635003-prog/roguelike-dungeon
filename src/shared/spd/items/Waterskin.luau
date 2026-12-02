-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Waterskin.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Item = J.Item
local Waterskin = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Waterskin", Item)

local MAX_VOLUME = 20

local AC_DRINK = "DRINK"

local TIME_TO_DRINK = 1

local TXT_STATUS = "%d/%d"

function Waterskin:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.WATERSKIN or 0

	self._defaultAction = AC_DRINK

	self.unique = true

	self.volume = 0
end

local VOLUME = "volume"

function Waterskin:storeInBundle(bundle: any)
	Item.storeInBundle(self, bundle)
	bundle:put(VOLUME, self.volume)
end

function Waterskin:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)
	self.volume = bundle:getInt(VOLUME)
end

function Waterskin:actions(hero: any): any
	local actions = Item.actions(self, hero)
	if self.volume > 0 then
		actions:add(AC_DRINK)
	end
	return actions
end

function Waterskin:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == AC_DRINK then
		if self.volume > 0 then
			local missingHealthPercent = f32(1 - f32(hero.HP / hero.HT))

			--each drop is worth 5% of total health
			local dropsNeeded = f32(missingHealthPercent / f32(0.05))

			--we are getting extra heal value, scale back drops needed accordingly
			if dropsNeeded > f32(1.01) and J.VialOfBlood.delayBurstHealing() then
				dropsNeeded = f32(dropsNeeded / J.VialOfBlood.totalHealMultiplier())
			end

			--add extra drops if we can gain shielding
			local Talent = J.Talent
			local Barrier = J.Barrier
			local curShield = 0
			if hero:buff(Barrier) ~= nil then
				curShield = hero:buff(Barrier):shielding()
			end
			local maxShield = Jm.round(f32(f32(hero.HT * f32(0.2)) * hero:pointsInTalent(Talent.SHIELDING_DEW)))
			if hero:hasTalent(Talent.SHIELDING_DEW) then
				local missingShieldPercent = f32(1 - f32(curShield / maxShield))
				missingShieldPercent =
					f32(missingShieldPercent * f32(f32(0.2) * hero:pointsInTalent(Talent.SHIELDING_DEW)))
				if missingShieldPercent > 0 then
					dropsNeeded = f32(dropsNeeded + f32(missingShieldPercent / f32(0.05)))
				end
			end

			--trimming off 0.01 drops helps with floating point errors
			local dropsToConsume = Jm.toInt(math.ceil(f32(dropsNeeded - f32(0.01))))
			dropsToConsume = Jm.toInt(J.GameMath.gate(1, dropsToConsume, self.volume))

			local Dewdrop = J.Dewdrop
			if Dewdrop.consumeDew(dropsToConsume, hero, true) then
				self.volume -= dropsToConsume
				J.Catalog.countUses(Dewdrop, dropsToConsume)

				hero:spend(TIME_TO_DRINK)
				hero:busy()

				J.Sample.INSTANCE:play(J.Assets.Sounds.DRINK)
				hero.sprite:operate(hero.pos)

				Item.updateQuickslot()
			end
		else
			J.GLog.w(J.Messages.get(self, "empty"))
		end
	end
end

function Waterskin:info(): string
	local info = Item.info(self)

	local Messages = J.Messages
	if self.volume == 0 then
		info ..= "\n\n" .. Messages.get(self, "desc_water")
	else
		info ..= "\n\n" .. Messages.get(self, "desc_heal")
	end

	if self:isFull() then
		info ..= "\n\n" .. Messages.get(self, "desc_full")
	end

	return info
end

function Waterskin:empty()
	self.volume = 0
	Item.updateQuickslot()
end

function Waterskin:isUpgradable(): boolean
	return false
end

function Waterskin:isIdentified(): boolean
	return true
end

function Waterskin:isFull(): boolean
	return self.volume >= MAX_VOLUME
end

function Waterskin:collectDew(dew: any)
	local Messages = J.Messages
	J.GLog.i(Messages.get(self, "collected"))
	self.volume += dew._quantity
	if self.volume >= MAX_VOLUME then
		self.volume = MAX_VOLUME
		J.GLog.p(Messages.get(self, "full"))
	end

	Item.updateQuickslot()
end

function Waterskin:fill()
	self.volume = MAX_VOLUME
	Item.updateQuickslot()
end

function Waterskin:status(): string?
	return J.Messages.format(TXT_STATUS, self.volume, MAX_VOLUME)
end

return Waterskin
