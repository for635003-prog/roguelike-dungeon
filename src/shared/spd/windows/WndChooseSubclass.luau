-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndChooseSubclass.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous IconButtons and RedButtons are objects of their classes with their overrides
-- assigned; the anonymous WndOptions are made with Class.makeWith and their onSelect. IconButton's
-- field `icon` is `_icon`. `Random.oneOf(T[])` given an array draws one element of it, as
-- `Random.element(array)` does with the same draw.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndChooseSubclass = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndChooseSubclass", Window)

local WIDTH = 130
local GAP = 2

-- the shuffle button's pulse while the random victory badge can still be earned
local function pulse(btn: any)
	if J.Statistics.qualifiedForRandomVictoryBadge then
		btn._icon:tint(1, 1, 1, f32(math.abs(math.cos(f32(1.5) * math.pi * J.Game.timeTotal) / 2)))
	end
end
WndChooseSubclass.pulse = pulse

function WndChooseSubclass:init(tome: any, hero: any)
	Window.init(self)

	local PixelScene, Messages, Icons, IconButton, RedButton =
		J.PixelScene, J.Messages, J.Icons, J.IconButton, J.RedButton
	local WndOptions = J.WndOptions
	local wnd = self

	local titlebar = Class.make(J.IconTitle)
	titlebar:icon(Class.make(J.ItemSprite, tome:image(), nil))
	titlebar:label(tome:name())
	titlebar:setRect(0, 0, WIDTH - 16, 0)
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
							local cls = J.Random.element(hero.heroClass:subClasses())
							tome:choose(cls)
							J.GameScene.show(Class.make(J.WndInfoSubclass, hero.heroClass, cls))
						end
					end,
				},
				Icons.get(Icons.SHUFFLE),
				Messages.get(WndChooseSubclass, "random_title"),
				Messages.get(WndChooseSubclass, "random_sure"),
				Messages.get(WndChooseSubclass, "yes"),
				Messages.get(WndChooseSubclass, "no")
			)
		)
	end
	function random.update(btn: any)
		pulse(btn)
		IconButton.update(btn)
	end
	function random.hoverText(_btn: any): string?
		return Messages.get(WndChooseSubclass, "random_title")
	end
	random:setRect(WIDTH - 16, 0, 16, 16)
	self:add(random)

	local message = PixelScene.renderTextBlock(6)
	message:text(Messages.get(self, "message"), WIDTH)
	message:setPos(titlebar:left(), f32(titlebar:bottom() + GAP))
	self:add(message)

	local pos = f32(message:bottom() + 3 * GAP)
	for _, subCls in hero.heroClass:subClasses() do
		local btnCls = Class.make(RedButton, subCls:shortDesc(), 6)
		function btnCls.onClick(_btn: any)
			J.GameScene.show(
				Class.makeWith(
					WndOptions,
					{
						onSelect = function(o: any, index: number)
							o:hide()
							if index == 0 and wnd.parent ~= nil then
								wnd:hide()
								tome:choose(subCls)
								J.Statistics.qualifiedForRandomVictoryBadge = false
							end
						end,
					},
					Class.make(J.HeroIcon, subCls),
					Messages.titleCase(subCls:title()),
					Messages.get(wnd, "are_you_sure"),
					Messages.get(wnd, "yes"),
					Messages.get(wnd, "no")
				)
			)
		end
		btnCls.leftJustify = true
		btnCls.multiline = true
		btnCls:setSize(WIDTH - 20, f32(btnCls:reqHeight() + 2))
		btnCls:setRect(0, pos, WIDTH - 20, f32(btnCls:reqHeight() + 2))
		self:add(btnCls)

		local clsInfo = Class.make(IconButton, Icons.get(Icons.INFO))
		function clsInfo.onClick(_btn: any)
			J.GameScene.show(Class.make(J.WndInfoSubclass, J.Dungeon.hero.heroClass, subCls))
		end
		clsInfo:setRect(WIDTH - 20, f32(btnCls:top() + f32(btnCls:height() - 20) / 2), 20, 20)
		self:add(clsInfo)

		pos = f32(btnCls:bottom() + GAP)
	end

	local btnCancel = Class.make(RedButton, Messages.get(self, "cancel"))
	function btnCancel.onClick(_btn: any)
		wnd:hide()
	end
	btnCancel:setRect(0, pos, WIDTH, 18)
	self:add(btnCancel)

	self:resize(WIDTH, Jm.toInt(btnCancel:bottom()))
end

return WndChooseSubclass
