-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndInfoArmorAbility.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local WndTitledMessage = J.WndTitledMessage
local WndInfoArmorAbility =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndInfoArmorAbility", WndTitledMessage)

function WndInfoArmorAbility:init(_cls: any, ability: any)
	local Messages = J.Messages
	WndTitledMessage.init(self, Class.make(J.HeroIcon, ability), Messages.titleCase(ability:name()), ability:desc())

	local talentList = Class.make(J.ArrayList)
	J.Talent.initArmorTalents(ability, talentList)
	local Ratmogrify = J.Ratmogrify
	Ratmogrify.useRatroicEnergy = Class.isA(ability, Ratmogrify)

	local talentPane = Class.make(J.TalentsPane.TalentTierPane, talentList:get(3), 4, J.TalentButton.Mode.INFO)
	talentPane.title:text(Messages.titleCase(Messages.get(J.WndHeroInfo, "talents")))
	talentPane:setRect(0, self.height + 5, self.width, talentPane:height())
	self:add(talentPane)
	self:resize(self.width, Jm.toInt(talentPane:bottom()))
end

function WndInfoArmorAbility:targetHeight(): number
	return WndTitledMessage.targetHeight(self) - 40
end

return WndInfoArmorAbility
