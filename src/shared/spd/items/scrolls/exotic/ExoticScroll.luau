-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ExoticScroll.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static maps regToExo and exoToReg name the twelve exotic scrolls, which extend this class:
-- they are filled by __clinit, which J runs once those classes have loaded.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Scroll = J.Scroll
local ExoticScroll = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ExoticScroll", Scroll)

ExoticScroll.regToExo = nil :: any
ExoticScroll.exoToReg = nil :: any

function ExoticScroll.__clinit()
	local regToExo = Class.make(J.LinkedHashMap)
	local exoToReg = Class.make(J.LinkedHashMap)

	regToExo:put(J.ScrollOfUpgrade, J.ScrollOfEnchantment)
	exoToReg:put(J.ScrollOfEnchantment, J.ScrollOfUpgrade)

	regToExo:put(J.ScrollOfIdentify, J.ScrollOfDivination)
	exoToReg:put(J.ScrollOfDivination, J.ScrollOfIdentify)

	regToExo:put(J.ScrollOfRemoveCurse, J.ScrollOfAntiMagic)
	exoToReg:put(J.ScrollOfAntiMagic, J.ScrollOfRemoveCurse)

	regToExo:put(J.ScrollOfMirrorImage, J.ScrollOfPrismaticImage)
	exoToReg:put(J.ScrollOfPrismaticImage, J.ScrollOfMirrorImage)

	regToExo:put(J.ScrollOfRecharging, J.ScrollOfMysticalEnergy)
	exoToReg:put(J.ScrollOfMysticalEnergy, J.ScrollOfRecharging)

	regToExo:put(J.ScrollOfTeleportation, J.ScrollOfPassage)
	exoToReg:put(J.ScrollOfPassage, J.ScrollOfTeleportation)

	regToExo:put(J.ScrollOfLullaby, J.ScrollOfSirensSong)
	exoToReg:put(J.ScrollOfSirensSong, J.ScrollOfLullaby)

	regToExo:put(J.ScrollOfMagicMapping, J.ScrollOfForesight)
	exoToReg:put(J.ScrollOfForesight, J.ScrollOfMagicMapping)

	regToExo:put(J.ScrollOfRage, J.ScrollOfChallenge)
	exoToReg:put(J.ScrollOfChallenge, J.ScrollOfRage)

	regToExo:put(J.ScrollOfRetribution, J.ScrollOfPsionicBlast)
	exoToReg:put(J.ScrollOfPsionicBlast, J.ScrollOfRetribution)

	regToExo:put(J.ScrollOfTerror, J.ScrollOfDread)
	exoToReg:put(J.ScrollOfDread, J.ScrollOfTerror)

	regToExo:put(J.ScrollOfTransmutation, J.ScrollOfMetamorphosis)
	exoToReg:put(J.ScrollOfMetamorphosis, J.ScrollOfTransmutation)

	ExoticScroll.regToExo = regToExo
	ExoticScroll.exoToReg = exoToReg
end

function ExoticScroll:isKnown(): boolean
	local handler = Scroll.handler
	return self.anonymous or (handler ~= nil and handler:isKnown(ExoticScroll.exoToReg:get(Class.of(self))))
end

function ExoticScroll:setKnown()
	if not self:isKnown() then
		Scroll.handler:know(ExoticScroll.exoToReg:get(Class.of(self)))
		J.Item.updateQuickslot()
	end
end

function ExoticScroll:reset()
	Scroll.reset(self)
	local handler = Scroll.handler
	local exoToReg = ExoticScroll.exoToReg
	if handler ~= nil and exoToReg ~= nil and handler:contains(exoToReg:get(Class.of(self))) then
		self._image = handler:image(exoToReg:get(Class.of(self))) + 16
		self.rune = handler:label(exoToReg:get(Class.of(self)))
	end
end

--20 gold more than its none-exotic equivalent
function ExoticScroll:value(): number
	return (J.Item.newInstance(ExoticScroll.exoToReg:get(Class.of(self))):value() + 30) * self._quantity
end

--6 more energy than its none-exotic equivalent
function ExoticScroll:energyVal(): number
	return (J.Item.newInstance(ExoticScroll.exoToReg:get(Class.of(self))):energyVal() + 6) * self._quantity
end

-- ---------- ScrollToExotic ----------

local ScrollToExotic =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ExoticScroll$ScrollToExotic", J.Recipe)
ExoticScroll.ScrollToExotic = ScrollToExotic

function ScrollToExotic:testIngredients(ingredients: any): boolean
	if ingredients:size() == 1 and ExoticScroll.regToExo:containsKey(Class.of(ingredients:get(0))) then
		return true
	end

	return false
end

function ScrollToExotic:cost(_ingredients: any): number
	return 6
end

function ScrollToExotic:brew(ingredients: any): any
	for _, i in ingredients do
		i:quantity(i:quantity() - 1)
	end

	return J.Item.newInstance(ExoticScroll.regToExo:get(Class.of(ingredients:get(0))))
end

function ScrollToExotic:sampleOutput(ingredients: any): any
	return J.Item.newInstance(ExoticScroll.regToExo:get(Class.of(ingredients:get(0))))
end

return ExoticScroll
