-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/RecallInscription.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = J.ClericSpell
local RecallInscription =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.RecallInscription", ClericSpell)

local FlavourBuff = J.FlavourBuff
local UsedItemTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.RecallInscription$UsedItemTracker",
	FlavourBuff
)
RecallInscription.UsedItemTracker = UsedItemTracker

RecallInscription.INSTANCE = Class.make(RecallInscription)

function RecallInscription:icon(): number
	return J.HeroIcon.RECALL_GLYPH
end

function RecallInscription:desc(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	return Messages.get(self, "desc", if Dungeon.hero:pointsInTalent(J.Talent.RECALL_INSCRIPTION) == 2 then 300 else 10)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

function RecallInscription:onCast(tome: any, hero: any)
	if hero:buff(UsedItemTracker) == nil then
		return
	end

	local item = J.Reflection.newInstance(hero:buff(UsedItemTracker).item)

	item:setCurrent(hero)

	hero.sprite:operate(hero.pos)
	J.Enchanting.show(hero, item)

	if Class.isA(item, J.Scroll) then
		item:anonymize()
		item.talentChance = 0 --does not trigger on-scroll effects
		item:doRead()
	elseif Class.isA(item, J.Runestone) then
		item:anonymize()
		if Class.isA(item, J.InventoryStone) then
			item:directActivate()
		else
			--we're already on the render thread, but we want to delay this
			--as things like time freeze cancel can stop stone throwing from working
			J.Game.runOnRenderThread(function()
				item:doThrow(hero)
			end)
		end
	end

	self:onSpellCast(tome, hero)

	if hero:buff(UsedItemTracker) ~= nil then
		hero:buff(UsedItemTracker):detach()
	end
end

function RecallInscription:chargeUse(hero: any): number
	if hero:buff(UsedItemTracker) ~= nil then
		local item = hero:buff(UsedItemTracker).item
		if Class.extends(item, J.ExoticScroll) then
			if item == J.ScrollOfMetamorphosis or item == J.ScrollOfEnchantment then
				return 8
			else
				return 4
			end
		elseif Class.extends(item, J.Scroll) then
			if item == J.ScrollOfTransmutation then
				return 6
			else
				return 3
			end
		elseif Class.extends(item, J.Runestone) then
			if item == J.StoneOfAugmentation or item == J.StoneOfEnchantment then
				return 4
			else
				return 2
			end
		end
	end
	return 0
end

function RecallInscription:canCast(hero: any): boolean
	return ClericSpell.canCast(self, hero)
		and hero:hasTalent(J.Talent.RECALL_INSCRIPTION)
		and hero:buff(UsedItemTracker) ~= nil
end

-- ---------- UsedItemTracker ----------

function UsedItemTracker:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.item = nil
end

function UsedItemTracker:icon(): number
	return J.BuffIndicator.GLYPH_RECALL
end

function UsedItemTracker:iconFadePercent(): number
	local duration = if J.Dungeon.hero:pointsInTalent(J.Talent.RECALL_INSCRIPTION) == 2 then 300 else 10
	return math.max(0, f32(f32(duration - self:visualcooldown()) / duration))
end

function UsedItemTracker:desc(): string
	local Messages = J.Messages
	return Messages.get(self, "desc", Messages.titleCase(J.Reflection.newInstance(self.item):name()), self:dispTurns())
end

local ITEM = "item"

function UsedItemTracker:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(ITEM, self.item)
end

function UsedItemTracker:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.item = bundle:getClass(ITEM)
end

return RecallInscription
