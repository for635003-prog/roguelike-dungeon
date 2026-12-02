-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/AboutScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The credits. Their text is the original's own, written into its source (not its messages), and
-- kept word for word: the licence asks that every credit stays. The private static CreditsBlock is
-- AboutScene.CreditsBlock; its link's PointerArea asks the platform to open the address. Under
-- Rebrand.ON the port's own entry comes first and the original's credits follow, moved down.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local AboutScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.AboutScene", PixelScene)

local CreditsBlock: any

function AboutScene:create()
	PixelScene.create(self)

	local Camera, Icons, Window = J.Camera, J.Icons, J.Window
	local landscape = PixelScene.landscape()

	local colWidth = if landscape then 120 else 130
	local fullWidth = colWidth * (if landscape then 2 else 1)

	local w = Camera.main.width
	local h = Camera.main.height

	local insets = self:getCommonInsets()

	local BG = Class.make(J.TitleBackground, w, h)
	self:add(BG)

	-- darkens the arches
	self:add(Class.make(J.ColorBlock, w, h, 0x44000000))

	local list = Class.make(J.ScrollPane, Class.make(J.Component))
	self:add(list)

	local content = list:content()
	content:clear()

	-- *** Roguelike Dungeon (this port; not in the original) ***

	-- The port's entry goes above every original credit, which all keep their places relative to
	-- one another, moved down by `portOfs` (src/shared/Rebrand; docs/PORTING.md section 9).
	local portOfs = 0
	if J.Rebrand.ON then
		local Rebrand = J.Rebrand
		local hasSource = Rebrand.SOURCE_URL ~= ""
		local port = Class.make(
			CreditsBlock,
			true,
			Window.TITLE_COLOR,
			J.Messages.get("roguelike.aboutscene.title"),
			nil,
			J.Messages.get("roguelike.aboutscene.body"),
			if hasSource then (string.gsub(Rebrand.SOURCE_URL, "^https?://", "")) else nil,
			if hasSource then Rebrand.SOURCE_URL else nil
		)
		port:setRect(f32(f32(w - colWidth) / 2), f32(insets.top + 6), colWidth, 0)
		content:add(port)

		self:addLine(f32(port:bottom() + 4), content)

		-- a whole number of pixels, so every credit lands on the pixel grid where it did
		portOfs = math.ceil(f32(f32(port:bottom() + 8) - f32(insets.top + 6)))
	end

	-- *** Shattered Pixel Dungeon Credits ***

	local shpx = Class.make(
		CreditsBlock,
		true,
		Window.SHPX_COLOR,
		"Shattered Pixel Dungeon",
		Icons.SHPX:get(),
		"Developed by: _Evan Debenham_\nBased on Pixel Dungeon's open source",
		"ShatteredPixel.com",
		"https://ShatteredPixel.com"
	)
	if landscape then
		shpx:setRect(f32(f32(f32(w - fullWidth) / 2) - 6), f32(f32(insets.top + 26) + portOfs), 120, 0)
	else
		shpx:setRect(f32(f32(w - fullWidth) / 2), f32(f32(insets.top + 6) + portOfs), 120, 0)
	end
	content:add(shpx)

	local aleks = Class.make(
		CreditsBlock,
		false,
		Window.SHPX_COLOR,
		"Splash & Dungeon Art:",
		Icons.ALEKS:get(),
		"Aleksandar Komitov",
		"alekskomitov.com",
		"https://www.alekskomitov.com/"
	)
	aleks:setSize(f32(colWidth / 2), 0)
	if landscape then
		aleks:setPos(shpx:right(), f32(f32(insets.top + 6) + portOfs))
	else
		aleks:setPos(f32(f32(w / 2) - f32(colWidth / 2)), f32(shpx:bottom() + 6))
	end
	content:add(aleks)

	local lumine = Class.make(
		CreditsBlock,
		false,
		Window.SHPX_COLOR,
		"Composer:",
		Icons.LUMINE:get(),
		"Lumine Haaristo",
		"youtube.com/@Lumine...",
		"https://www.youtube.com/@LumineThomasHaaristo"
	)
	lumine:setRect(aleks:right(), aleks:top(), f32(colWidth / 2), 0)
	content:add(lumine)

	local pumpkin = Class.make(
		CreditsBlock,
		false,
		Window.SHPX_COLOR,
		"Item Pixel Art:",
		Icons.PUMPKINVOLT:get(),
		"PumpkinVolt",
		nil,
		nil
	)
	pumpkin:setSize(f32(colWidth / 2), 0)
	pumpkin:setRect(aleks:left(), f32(aleks:bottom() + 6), f32(colWidth / 2), 0)
	content:add(pumpkin)

	local celesti = Class.make(
		CreditsBlock,
		false,
		Window.SHPX_COLOR,
		"Sound Effects:",
		Icons.CELESTI:get(),
		"Celesti",
		"celesti-whispers.itch.io",
		"https://celesti-whispers.itch.io/"
	)
	celesti:setRect(pumpkin:right(), pumpkin:top(), f32(colWidth / 2), 0)
	content:add(celesti)

	local alastair = Class.make(
		CreditsBlock,
		false,
		Window.SHPX_COLOR,
		"Additional Pixel Art:",
		Icons.ALASTAIR:get(),
		"Alastair Braun",
		nil,
		nil
	)
	alastair:setSize(f32(colWidth / 2), 0)
	alastair:setRect(pumpkin:left(), f32(celesti:bottom() + 6), f32(colWidth / 2), 0)
	content:add(alastair)

	-- *** Pixel Dungeon Credits ***

	local WATA_COLOR = 0x55AAFF
	local wata = Class.make(
		CreditsBlock,
		true,
		WATA_COLOR,
		"Pixel Dungeon",
		Icons.WATA:get(),
		"Developed by: _Watabou_\nInspired by Brian Walker's Brogue",
		"watabou.itch.io",
		"https://watabou.itch.io/"
	)
	-- the original's two branches are the same
	-- selene: allow(if_same_then_else)
	if landscape then
		wata:setRect(shpx:left(), f32(alastair:bottom() + 8), colWidth, 0)
	else
		wata:setRect(shpx:left(), f32(alastair:bottom() + 8), colWidth, 0)
	end
	content:add(wata)

	self:addLine(f32(wata:top() - 4), content)

	local cube = Class.make(CreditsBlock, false, WATA_COLOR, "Music:", Icons.CUBE_CODE:get(), "Cube Code", nil, nil)
	cube:setSize(f32(colWidth / 2), 0)
	if landscape then
		cube:setPos(
			f32(wata:right() + f32(colWidth / 4)),
			f32(wata:top() + f32(f32(wata:height() - cube:height()) / 2))
		)
	else
		cube:setPos(f32(aleks:left() + f32(colWidth / 4)), f32(wata:bottom() + 6))
	end
	content:add(cube)

	-- *** libGDX Credits ***

	local GDX_COLOR = 0xE44D3C
	local gdx = Class.make(
		CreditsBlock,
		true,
		GDX_COLOR,
		"libGDX",
		Icons.LIBGDX:get(),
		"ShatteredPD is powered by _libGDX_!",
		"libgdx.com",
		"https://libgdx.com/"
	)
	if landscape then
		gdx:setRect(wata:left(), f32(wata:bottom() + 8), colWidth, 0)
	else
		gdx:setRect(wata:left(), f32(cube:bottom() + 8), colWidth, 0)
	end
	content:add(gdx)

	self:addLine(f32(gdx:top() - 4), content)

	local arcnor = Class.make(
		CreditsBlock,
		false,
		GDX_COLOR,
		"Pixel Dungeon GDX:",
		Icons.ARCNOR:get(),
		"Edu García",
		"gamedev.place/@arcnor",
		"https://mastodon.gamedev.place/@arcnor"
	)
	arcnor:setSize(f32(colWidth / 2), 0)
	if landscape then
		arcnor:setPos(gdx:right(), f32(gdx:top() + f32(f32(gdx:height() - arcnor:height()) / 2)))
	else
		arcnor:setPos(aleks:left(), f32(gdx:bottom() + 6))
	end
	content:add(arcnor)

	local purigro = Class.make(
		CreditsBlock,
		false,
		GDX_COLOR,
		"Shattered GDX Help:",
		Icons.PURIGRO:get(),
		"Kevin MacMartin",
		"github.com/prurigro",
		"https://github.com/prurigro/"
	)
	purigro:setRect(f32(arcnor:right() + 2), arcnor:top(), f32(colWidth / 2), 0)
	content:add(purigro)

	-- *** Transifex Credits ***

	local transifex = Class.make(
		CreditsBlock,
		true,
		Window.TITLE_COLOR,
		nil,
		nil,
		"ShatteredPD is community-translated via _Transifex_! Thank you so much to all of Shattered's volunteer translators!",
		"transifex.com/shattered-pixel/...",
		"https://explore.transifex.com/shattered-pixel/shattered-pixel-dungeon/"
	)
	transifex:setRect(f32(f32(Camera.main.width - colWidth) / 2), f32(purigro:bottom() + 12), colWidth, 0)
	content:add(transifex)

	self:addLine(f32(transifex:top() - 4), content)

	self:addLine(f32(transifex:bottom() + 4), content)

	-- *** Freesound Credits ***

	local freesound = Class.make(
		CreditsBlock,
		true,
		Window.TITLE_COLOR,
		nil,
		nil,
		"Shattered Pixel Dungeon uses the following sound samples from _freesound.org_:\n\n"
			.. "Creative Commons Attribution License:\n"
			.. "_SFX ATTACK SWORD 001.wav_ by _JoelAudio_\n"
			.. "_Pack: Slingshots and Longbows_ by _saturdaysoundguy_\n"
			.. "_Cracking/Crunching, A.wav_ by _InspectorJ_\n"
			.. "_Extracting a sword.mp3_ by _Taira Komori_\n"
			.. "_Pack: Uni Sound Library_ by _timmy h123_\n\n"
			.. "Creative Commons Zero License:\n"
			.. "_Pack: Movie Foley: Swords_ by _Black Snow_\n"
			.. "_machine gun shot 2.flac_ by _qubodup_\n"
			.. "_m240h machine gun burst 4.flac_ by _qubodup_\n"
			.. "_Pack: Onomatopoeia_ by _Adam N_\n"
			.. "_Pack: Watermelon_ by _lolamadeus_\n"
			.. "_metal chain_ by _Mediapaja2009_\n"
			.. "_Pack: Sword Clashes Pack_ by _JohnBuhr_\n"
			.. "_Pack: Metal Clangs and Pings_ by _wilhellboy_\n"
			.. "_Pack: Stabbing Stomachs & Crushing Skulls_ by _TheFilmLook_\n"
			.. "_Sheep bleating_ by _zachrau_\n"
			.. "_Lemon,Juicy,Squeeze,Fruit.wav_ by _Filipe Chagas_\n"
			.. "_Lemon,Squeeze,Squishy,Fruit.wav_ by _Filipe Chagas_",
		"freesound.org",
		"https://www.freesound.org"
	)
	freesound:setRect(f32(transifex:left() - 10), f32(transifex:bottom() + 8), colWidth + 20, 0)
	content:add(freesound)

	content:setSize(fullWidth, f32(f32(freesound:bottom() + 10) + insets.bottom))

	list:setRect(0, 0, w, h)
	list:scrollTo(0, 0)

	local btnExit = Class.make(J.ExitButton)
	local ofs = if PixelScene.landscape() then 0 else 4
	btnExit:setPos(Camera.main.width - btnExit:width() - ofs, ofs)
	self:add(btnExit)

	-- fadeIn();
end

function AboutScene:onBackPressed()
	J.ShatteredPixelDungeon.switchScene(J.TitleScene)
end

function AboutScene:addLine(y: number, content: any)
	local line = Class.make(J.ColorBlock, J.Camera.main.width, 1, 0xFF333333)
	line.y = y
	content:add(line)
end

-- ---------- CreditsBlock ----------

CreditsBlock = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.AboutScene$CreditsBlock", J.Component)
AboutScene.CreditsBlock = CreditsBlock

-- many elements can be null, but body is assumed to have content.
function CreditsBlock:init(
	large: boolean,
	highlight: number,
	title: string?,
	avatar: any,
	body: string,
	linkText: string?,
	linkUrl: string?
)
	J.Component.init(self)

	local RenderedTextBlock = J.RenderedTextBlock

	self.large = large
	self.title = nil
	self.avatar = nil
	self.flare = nil
	self.link = nil
	self.linkUnderline = nil
	self.linkButton = nil

	if title ~= nil then
		self.title = PixelScene.renderTextBlock(title, if large then 8 else 6)
		if highlight ~= -1 then
			self.title:hardlight(highlight)
		end
		self:add(self.title)
	end

	if avatar ~= nil then
		self.avatar = avatar
		self:add(self.avatar)
	end

	if large and highlight ~= -1 and self.avatar ~= nil then
		self.flare = Class.make(J.Flare, 7, 24):color(highlight, true):show(self.avatar, 0)
		self.flare.angularSpeed = 20
	end

	self.body = PixelScene.renderTextBlock(body, 6)
	if highlight ~= -1 then
		self.body:setHightlighting(true, highlight)
	end
	if large then
		self.body:align(RenderedTextBlock.CENTER_ALIGN)
	end
	self:add(self.body)

	if linkText ~= nil and linkUrl ~= nil then
		local color = 0xFFFFFFFF
		if highlight ~= -1 then
			color = bit32.bor(0xFF000000, highlight)
		end
		self.linkUnderline = Class.make(J.ColorBlock, 1, 1, color)
		self:add(self.linkUnderline)

		self.link = PixelScene.renderTextBlock(linkText, 6)
		if highlight ~= -1 then
			self.link:hardlight(highlight)
		end
		self:add(self.link)

		local linkButton = Class.make(J.PointerArea, 0, 0, 0, 0)
		linkButton.onClick = function(_a: any, _event: any)
			J.Game.platform:openURI(linkUrl)
		end
		self.linkButton = linkButton
		self:add(linkButton)
	end
end

function CreditsBlock:layout()
	J.Component.layout(self)

	local title, avatar, body, link = self.title, self.avatar, self.body, self.link
	local x = self.x

	local topY = self:top()

	if title ~= nil then
		title:maxWidth(Jm.toInt(self:width()))
		title:setPos(f32(x + f32(f32(self:width() - title:width()) / 2)), topY)
		topY = f32(topY + f32(title:height() + (if self.large then 2 else 1)))
	end

	if self.large then
		if avatar ~= nil then
			avatar.x = f32(x + f32(f32(self:width() - f32(avatar:width())) / 2))
			avatar.y = topY
			PixelScene.align(avatar)
			if self.flare ~= nil then
				self.flare:point(avatar:center())
			end
			topY = f32(f32(avatar.y + f32(avatar:height())) + 2)
		end

		body:maxWidth(Jm.toInt(self:width()))
		body:setPos(f32(x + f32(f32(self:width() - body:width()) / 2)), topY)
		topY = f32(topY + f32(body:height() + 2))
	else
		if avatar ~= nil then
			avatar.x = x
			body:maxWidth(Jm.toInt(f32(f32(self:width() - avatar._width) - 1)))

			local fullAvHeight = math.max(f32(avatar:height()), 16)
			if fullAvHeight > body:height() then
				avatar.y = f32(topY + f32(f32(fullAvHeight - f32(avatar:height())) / 2))
				PixelScene.align(avatar)
				body:setPos(
					f32(f32(avatar.x + f32(avatar:width())) + 1),
					f32(topY + f32(f32(fullAvHeight - body:height()) / 2))
				)
				topY = f32(topY + f32(fullAvHeight + 1))
			else
				avatar.y = f32(topY + f32(f32(body:height() - fullAvHeight) / 2))
				PixelScene.align(avatar)
				body:setPos(f32(f32(avatar.x + f32(avatar:width())) + 1), topY)
				topY = f32(topY + f32(body:height() + 2))
			end
		else
			topY = f32(topY + 1)
			body:maxWidth(Jm.toInt(self:width()))
			body:setPos(x, topY)
			topY = f32(topY + f32(body:height() + 2))
		end
	end

	if link ~= nil then
		if self.large then
			topY = f32(topY + 1)
		end
		link:maxWidth(Jm.toInt(self:width()))
		link:setPos(f32(x + f32(f32(self:width() - link:width()) / 2)), topY)
		topY = f32(topY + f32(link:height() + 2))

		local linkButton = self.linkButton
		linkButton.x = f32(link:left() - 1)
		linkButton.y = f32(link:top() - 1)
		linkButton._width = f32(link:width() + 2)
		linkButton._height = f32(link:height() + 2)

		local linkUnderline = self.linkUnderline
		linkUnderline:size(link:width(), PixelScene.align(f32(0.49)))
		linkUnderline.x = link:left()
		linkUnderline.y = f32(link:bottom() + 1)
	end

	topY = f32(topY - 2)

	self._height = math.max(self._height, f32(topY - self:top()))
end

return AboutScene
