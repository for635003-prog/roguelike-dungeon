-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/NewsScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The news page. On Roblox no news service is set (services/news/News.luau), so it shows the
-- original's offline path: the news info box and the link to the site. The private static
-- NewsInfo and ArticleButton are NewsScene.NewsInfo and NewsScene.ArticleButton. WndArticle
-- extends WndTitledMessage: it is made the first time it is asked for (NewsScene.wndArticle()).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local NewsScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.NewsScene", PixelScene)

local BTN_HEIGHT = 22
local BTN_WIDTH = 100

local NewsInfo: any, ArticleButton: any

function NewsScene:init()
	PixelScene.init(self)
	self.displayingNoArticles = false
end

function NewsScene:create()
	PixelScene.create(self)

	local Camera, Icons, Messages, News = J.Camera, J.Icons, J.Messages, J.News

	PixelScene.uiCamera.visible = false

	local w = Camera.main.width
	local h = Camera.main.height
	local insets = self:getCommonInsets()

	local BG = Class.make(J.TitleBackground, w, h)
	self:add(BG)

	w = Jm.toInt(f32(w - f32(insets.left + insets.right)))
	h = Jm.toInt(f32(h - f32(insets.top + insets.bottom)))

	local fullWidth = if PixelScene.landscape() then 202 else 100
	local left = Jm.toInt(insets.left) + Jm.idiv(w - fullWidth, 2)

	local btnExit = Class.make(J.ExitButton)
	btnExit:setPos(f32(f32(insets.left + w) - btnExit:width()), insets.top)
	self:add(btnExit)

	local title = Class.make(J.IconTitle, Icons.NEWS:get(), Messages.get(self, "title"))
	title:setSize(200, 0)
	title:setPos(
		f32(insets.left + f32(f32(w - title:reqWidth()) / 2)),
		f32(insets.top + f32(f32(20 - title:height()) / 2))
	)
	PixelScene.align(title)
	self:add(title)

	local top = f32(18 + insets.top)

	self.displayingNoArticles = not News.articlesAvailable()
	if self.displayingNoArticles or Messages.lang() ~= J.Languages.ENGLISH then
		local newsInfo = Class.make(NewsInfo)
		newsInfo:setRect(left, top, fullWidth, 0)
		self:add(newsInfo)

		top = newsInfo:bottom()
	end

	if not self.displayingNoArticles then
		local articles = News.articles()

		local articleSpace = f32(f32(f32(h - top) - 2) + insets.top)
		local rows = articles:size()
		if PixelScene.landscape() then
			rows = rows // 2
		end
		rows += 1

		while f32(articleSpace / f32(BTN_HEIGHT + 0.5)) < rows do
			articles:removeAt(articles:size() - 1)
			if PixelScene.landscape() then
				articles:removeAt(articles:size() - 1)
			end
			rows -= 1
		end

		local gap = f32(f32(articleSpace - BTN_HEIGHT * rows) / rows)

		local rightCol = false
		for _, article in articles do
			local b = Class.make(ArticleButton, article)
			b.multiline = true
			if not rightCol then
				top = f32(top + gap)
				b:setRect(left, top, BTN_WIDTH, BTN_HEIGHT)
			else
				b:setRect(left + fullWidth - BTN_WIDTH, top, BTN_WIDTH, BTN_HEIGHT)
			end
			PixelScene.align(b)
			self:add(b)
			if not PixelScene.landscape() then
				top = f32(top + BTN_HEIGHT)
			else
				if rightCol then
					top = f32(top + BTN_HEIGHT)
				end
				rightCol = not rightCol
			end
		end
		top = f32(top + gap)
	else
		top = f32(top + 20)
	end

	local StyledButton = J.StyledButton
	local btnSite = Class.make(StyledButton, J.Chrome.Type.GREY_BUTTON_TR, Messages.get(self, "read_more"))
	btnSite.onClick = function(b: any)
		StyledButton.onClick(b)
		J.Game.platform:openURI("https://ShatteredPixel.com")
	end
	btnSite:icon(Icons.get(Icons.NEWS))
	btnSite:textColor(J.Window.TITLE_COLOR)
	btnSite:setRect(left, top, fullWidth, BTN_HEIGHT)
	self:add(btnSite)
end

function NewsScene:onBackPressed()
	J.ShatteredPixelDungeon.switchNoFade(J.TitleScene)
end

function NewsScene:update()
	if self.displayingNoArticles and J.News.articlesAvailable() then
		J.ShatteredPixelDungeon.seamlessResetScene()
	end
	PixelScene.update(self)
end

-- ---------- NewsInfo ----------

NewsInfo = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.NewsScene$NewsInfo", J.Component)
NewsScene.NewsInfo = NewsInfo

function NewsInfo:createChildren()
	local Messages, SPDSettings, News, SPD = J.Messages, J.SPDSettings, J.News, J.ShatteredPixelDungeon
	local RedButton = J.RedButton
	self.button = nil

	self.bg = J.Chrome.get(J.Chrome.Type.GREY_BUTTON_TR)
	self:add(self.bg)

	local message = ""

	if Messages.lang() ~= J.Languages.ENGLISH then
		message ..= Messages.get(self, "english_warn")
	end

	if not News.articlesAvailable() then
		if SPDSettings.news() then
			if SPDSettings.WiFi() and not J.Game.platform:connectedToUnmeteredNetwork() then
				message ..= "\n\n" .. Messages.get(self, "metered_network")

				local button = Class.make(RedButton, Messages.get(self, "enable_data"))
				button.onClick = function(b: any)
					RedButton.onClick(b)
					SPDSettings.WiFi(false)
					News.checkForNews()
					SPD.seamlessResetScene()
				end
				self.button = button
				self:add(button)
			else
				message ..= "\n\n" .. Messages.get(self, "no_internet")
			end
		else
			message ..= "\n\n" .. Messages.get(self, "news_disabled")

			local button = Class.make(RedButton, Messages.get(self, "enable_news"))
			button.onClick = function(b: any)
				RedButton.onClick(b)
				SPDSettings.news(true)
				News.checkForNews()
				SPD.seamlessResetScene()
			end
			self.button = button
			self:add(button)
		end
	end

	if string.sub(message, 1, 2) == "\n\n" then
		message = string.sub(message, 3)
	end

	self.text = J.PixelScene.renderTextBlock(message, 6)
	self.text:hardlight(J.CharSprite.WARNING)
	self:add(self.text)
end

function NewsInfo:layout()
	local bg, text, button = self.bg, self.text, self.button
	local x, y, width = self.x, self.y, self._width
	bg.x = x
	bg.y = y

	text:maxWidth(Jm.toInt(width) - bg:marginHor())
	text:setPos(f32(x + bg:marginLeft()), f32(f32(y + bg:marginTop()) + 1))

	self._height = f32(text:bottom() - y)

	if button ~= nil then
		self._height = f32(self._height + 4)
		button.multiline = true
		button:setSize(f32(width - bg:marginHor()), 16)
		button:setSize(f32(width - bg:marginHor()), math.max(button:reqHeight(), 16))
		button:setPos(f32(x + f32(f32(width - button:width()) / 2)), f32(y + self._height))
		self._height = f32(button:bottom() - y)
	end

	self._height = f32(self._height + (bg:marginBottom() + 1))

	bg:size(width, self._height)
end

-- ---------- ArticleButton ----------

ArticleButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.NewsScene$ArticleButton", J.StyledButton)
NewsScene.ArticleButton = ArticleButton

-- new ArticleButton(article)
function ArticleButton:init(article: any)
	self.date = nil
	J.StyledButton.init(self, J.Chrome.Type.GREY_BUTTON_TR, article.title, 6)
	self.article = article

	local News, SPDSettings = J.News, J.SPDSettings
	self:icon(News.parseArticleIcon(article))
	local lastRead = SPDSettings.newsLastRead()
	if lastRead > 0 and article.date > lastRead then
		self:textColor(J.Window.SHPX_COLOR)
	end

	local date = Class.make(J.BitmapText, News.parseArticleDate(article), PixelScene.pixelFont)
	date.scale:set(PixelScene.align(0.5))
	date:hardlight(0x888888)
	date:measure()
	self.date = date
	self:add(date)
end

function ArticleButton:layout()
	J.StyledButton.layout(self)

	local icon, text, bg, date = self._icon, self._text, self.bg, self.date
	local x, y, width, height = self.x, self.y, self._width, self._height

	icon.x = f32(f32(x + bg:marginLeft()) + f32(f32(16 - f32(icon:width())) / 2))
	PixelScene.align(icon)
	text:setPos(f32(f32(x + bg:marginLeft()) + 18), text:top())

	if date ~= nil then
		date.x = f32(f32(f32(f32(x + width) - bg:marginRight()) - f32(date:width())) + 1)
		date.y = f32(f32(f32(f32(y + height) - bg:marginBottom()) - f32(date:height())) + f32(2.5))
		PixelScene.align(date)
	end
end

function ArticleButton:onClick()
	J.StyledButton.onClick(self)
	local SPDSettings = J.SPDSettings
	self:textColor(J.Window.WHITE)
	if self.article.date > SPDSettings.newsLastRead() then
		SPDSettings.newsLastRead(self.article.date)
	end
	local WndArticle = NewsScene.wndArticle()
	if WndArticle ~= nil then
		J.ShatteredPixelDungeon.scene():addToFront(Class.make(WndArticle, self.article))
	end
end

-- ---------- WndArticle ----------

local WndArticle: any = nil

-- the private static WndArticle (a WndTitledMessage), made on first use
function NewsScene.wndArticle(): any
	if WndArticle ~= nil then
		return WndArticle
	end
	local WndTitledMessage = J.WndTitledMessage
	WndArticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.NewsScene$WndArticle", WndTitledMessage)

	function WndArticle:init(article: any)
		WndTitledMessage.init(self, J.News.parseArticleIcon(article), article.title, article.summary)

		local RedButton = J.RedButton
		local link = Class.make(RedButton, J.Messages.get(NewsScene, "read_more"))
		link.onClick = function(b: any)
			RedButton.onClick(b)
			J.Game.platform:openURI(article.URL)
		end
		link:setRect(0, self.height + 2, self.width, BTN_HEIGHT)
		self:add(link)
		self:resize(self.width, Jm.toInt(link:bottom()))
	end

	return WndArticle
end

return NewsScene
