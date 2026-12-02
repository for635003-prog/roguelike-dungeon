-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndChooseAbility.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- As WndChooseSubclass: anonymous buttons with their overrides assigned, the anonymous WndOptions
-- through Class.makeWith, `Random.oneOf(T[])` as `Random.element(array)`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndChooseAbility = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndChooseAbility", Window)

local WIDTH = 130
local GAP = 2

function WndChooseAbility:init(crown: any, armor: any, hero: any)
	Window.init(self)

	local PixelScene, Messages, Icons, IconButton, RedButton =
		J.PixelScene, J.Messages, J.Icons, J.IconButton, J.RedButton
	local WndOptions = J.WndOptions
	local wnd = self

	-- crown can be null if hero is choosing from armor
	local titlebar = Class.make(J.IconTitle)
	titlebar:icon(Class.make(J.ItemSprite, if crown == nil then armor:image() else crown:image(), nil))
	titlebar:label(Messages.titleCase(if crown == nil then armor:name() else crown:name()))
	titlebar:setRect(0, 0, WIDTH, 0)
	self:add(titlebar)

	local random = Class.make(IconButton, Icons.get(Icons.SHUFFLE))
	function random.onClick(btn: any)
		IconButton.onClick(btn)
		J.GameScene.show(
			Class.makeWith(
				WndOptions,
				{
					onSelect = function(o: any, index: number)
						WndOptions.onSelect(o, index)
						if index == 0 then
							wnd:hide()
							local abil = J.Random.element(hero.heroClass:armorAbilities())
							crown:upgradeArmor(hero, armor, abil)
							J.GameScene.show(Class.make(J.WndInfoArmorAbility, hero.heroClass, abil))
						end
					end,
				},
				Icons.get(Icons.SHUFFLE),
				Messages.get(WndChooseAbility, "random_title"),
				Messages.get(WndChooseAbility, "random_sure"),
				Messages.get(WndChooseAbility, "yes"),
				Messages.get(WndChooseAbility, "no")
			)
		)
	end
	function random.update(btn: any)
		J.WndChooseSubclass.pulse(btn)
		IconButton.update(btn)
	end
	function random.hoverText(_btn: any): string?
		return Messages.get(WndChooseAbility, "random_title")
	end
	random:setRect(WIDTH - 16, 0, 16, 16)
	if crown ~= nil then
		self:add(random)
	end

	local body = PixelScene.renderTextBlock(6)
	if crown ~= nil then
		body:text(Messages.get(self, "message"), WIDTH)
	else
		body:text(Messages.get(self, "message_no_crown"), WIDTH)
	end
	body:setPos(titlebar:left(), f32(titlebar:bottom() + GAP))
	self:add(body)

	local pos = f32(body:bottom() + 3 * GAP)
	for _, ability in hero.heroClass:armorAbilities() do
		local abilityButton = Class.make(RedButton, ability:shortDesc(), 6)
		function abilityButton.onClick(_btn: any)
			J.GameScene.show(
				Class.makeWith(
					WndOptions,
					{
						onSelect = function(o: any, index: number)
							o:hide()
							if index == 0 and wnd.parent ~= nil then
								wnd:hide()
								if crown ~= nil then
									crown:upgradeArmor(hero, armor, ability)
								else
									Class.make(J.KingsCrown):upgradeArmor(hero, nil, ability)
								end
								J.Statistics.qualifiedForRandomVictoryBadge = false
							end
						end,
					},
					Class.make(J.HeroIcon, ability),
					Messages.titleCase(ability:name()),
					Messages.get(wnd, "are_you_sure"),
					Messages.get(wnd, "yes"),
					Messages.get(wnd, "no")
				)
			)
		end
		abilityButton.leftJustify = true
		abilityButton.multiline = true
		abilityButton:setSize(WIDTH - 20, f32(abilityButton:reqHeight() + 2))
		abilityButton:setRect(0, pos, WIDTH - 20, f32(abilityButton:reqHeight() + 2))
		self:add(abilityButton)

		local abilityInfo = Class.make(IconButton, Icons.get(Icons.INFO))
		function abilityInfo.onClick(_btn: any)
			J.GameScene.show(Class.make(J.WndInfoArmorAbility, J.Dungeon.hero.heroClass, ability))
		end
		abilityInfo:setRect(WIDTH - 20, f32(abilityButton:top() + f32(abilityButton:height() - 20) / 2), 20, 20)
		self:add(abilityInfo)

		pos = f32(abilityButton:bottom() + GAP)
	end

	local cancelButton = Class.make(RedButton, Messages.get(self, "cancel"))
	function cancelButton.onClick(_btn: any)
		wnd:hide()
	end
	cancelButton:setRect(0, pos, WIDTH, 18)
	self:add(cancelButton)

	pos = f32(cancelButton:bottom() + GAP)

	self:resize(WIDTH, Jm.toInt(pos))
end

return WndChooseAbility
