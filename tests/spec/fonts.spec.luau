-- The baked FreeType text (src/shared/Gfx/Fonts.luau over src/shared/Assets/Fonts) is the original's:
-- every glyph's metrics and pixels at every baked size, and the layout and quads of sample texts,
-- equal what tests/fixtures/fonts.txt says the original made (printed by tools/oracle/FontsOracle.java
-- on libGDX 1.14.2 FreeType, rendered afresh in another order than the baker's). Also the 3x5
-- pixel font's cut.
local fs = require("@lune/fs")
local L = require("../lib/load")
local Fonts = L.shared("Gfx/Fonts")
local Jm = L.shared("java/Jm")
local Class = L.shared("Class")

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function lines(): { { string } }
	local out = {}
	for line in string.gmatch(fs.readFile("tests/fixtures/fonts.txt"), "[^\r\n]+") do
		table.insert(out, { line })
	end
	return out
end

local function words(s: string): { string }
	local out = {}
	for w in string.gmatch(s, "%S+") do
		table.insert(out, w)
	end
	return out
end

-- a Java float as Float.toString printed it
local function float(s: string): number
	return Jm.f32(tonumber(s) :: number)
end

-- Adler-32, as java.util.zip.Adler32
local function adler()
	local a, b = 1, 0
	return function(byte: number?): number
		if byte ~= nil then
			a = (a + byte) % 65521
			b = (b + a) % 65521
		end
		return b * 65536 + a
	end
end

local function sumRect(sum, page: any, x0: number, y0: number, w: number, h: number)
	for y = y0, y0 + h - 1 do
		for x = x0, x0 + w - 1 do
			local o = (y * page.width + x) * 4
			for k = 0, 3 do
				sum(buffer.readu8(page.pixels, o + k))
			end
		end
	end
end

-- the oracle's quoted text: \" \\ and \u{X} for Java chars, surrogate pairs joined
local function unquote(q: string): string
	local out = {}
	local i = 2
	local pending: number? = nil
	while i < #q do
		local c = string.sub(q, i, i)
		local code
		if c == "\\" then
			local n = string.sub(q, i + 1, i + 1)
			if n == "u" then
				local close = string.find(q, "}", i, true) :: number
				code = tonumber(string.sub(q, i + 3, close - 1), 16) :: number
				i = close + 1
			else
				code = string.byte(n)
				i += 2
			end
		else
			code = string.byte(c)
			i += 1
		end
		if code >= 0xD800 and code < 0xDC00 then
			pending = code
		elseif code >= 0xDC00 and code < 0xE000 and pending then
			table.insert(out, utf8.char(0x10000 + (pending - 0xD800) * 0x400 + (code - 0xDC00)))
			pending = nil
		else
			table.insert(out, utf8.char(code))
		end
	end
	return table.concat(out)
end

-- The batch RenderedText draws through, recording quads as the oracle's Capture does.
local function capture(font: any)
	local quads = {}
	local batch = {}
	function batch.draw(_, page: any, v: any, offset: number, count: number)
		local pageIndex = table.find(font:getRegions(), page) :: number - 1
		for i = offset, offset + count - 1, 20 do
			local x, y, u, vv = v[i], v[i + 1], v[i + 3], v[i + 4]
			local y2, v2, x2, u2 = v[i + 6], v[i + 9], v[i + 10], v[i + 13]
			local id = -1
			for _, g in font:getData().glyphs do
				if g.page == pageIndex and g.u == u and g.v == vv and g.u2 == u2 and g.v2 == v2 then
					id = g.id
				end
			end
			local px, py = Jm.round(u * page.width), Jm.round(vv * page.height)
			local pw, ph = Jm.round(u2 * page.width) - px, Jm.round(v2 * page.height) - py
			local sum = adler()
			sumRect(sum, page, px, py, pw, ph)
			table.insert(quads, { id = id, x = x, y = y, x2 = x2, y2 = y2, pw = pw, ph = ph, sum = sum() })
		end
	end
	return batch, quads
end

-- Kilobytes the collector counts as allocated by 50 calls of `fn`, once warm. Luau's collector is
-- incremental and runs its steps only when code allocates: a step that runs inside a round frees
-- garbage made before it and can make the count drop, so such a round proves nothing and is
-- measured again. A function that allocates nothing never triggers a step, so its rounds read 0.
local function allocated(fn: () -> ()): number
	for _ = 1, 3 do
		fn()
	end
	-- the smallest growth over rounds the collector left alone: a function that allocates on
	-- every call grows in every round, while a one-off (a pool table rehashing, the runtime's own
	-- bookkeeping, seen once on CI as 0.39 KB) shows in one round only
	local least: number? = nil
	local clean = 0
	for _ = 1, 1000 do
		local before = collectgarbage("count")
		for _ = 1, 50 do
			fn()
		end
		local after = collectgarbage("count")
		if after >= before then
			local grown = after - before
			least = if least == nil then grown else math.min(least, grown)
			clean += 1
			if clean >= 5 or grown == 0 then
				return least :: number
			end
		end
	end
	if least ~= nil then
		return least
	end
	error("the collector freed memory in every round")
end

return {
	["drawing the same text again allocates nothing"] = function()
		-- the measure itself sees a table made per call
		local kept = {}
		check(allocated(function()
			kept[1] = {}
		end) > 0 and kept[1] ~= nil, "allocated() missed an allocation")

		local pages = 0
		local batch = {}
		function batch.draw(_, _page: any, _v: any, _offset: number, _count: number)
			pages += 1
		end
		-- several lines with a blank one, '\r', Cyrillic, a no-break space, a character the font
		-- lacks and a surrogate pair; at 96 px the glyphs of this text sit on more than one page
		local text =
			"Hello, world!\r\n\n\u{41F}\u{440}\u{438}\u{432}\u{435}\u{442} 1\u{A0}234\nsnow\u{2603}man smile\u{1F600}"
		for _, size in { 12, 96 } do
			local font = Fonts.getFont(size, text, true, true)
			local first = font:draw(batch, text, 0, 0)
			pages = 0
			local again = font:draw(batch, text, 0, 0)
			check(again == first, `{size} px: draw made a new layout`)
			check(again.width == Class.make(Fonts.GlyphLayout, font, text).width, `{size} px: pooled layout width`)
			check(size ~= 96 or pages >= 2, `{size} px: the text is drawn from {pages} page, not several`)
			local kb = allocated(function()
				font:draw(batch, text, 0, 0)
			end)
			check(kb == 0, `{size} px: 50 draws of the same text allocated {kb} KB`)
		end
	end,

	["the font cache is emptied by reset, with its pages"] = function()
		local font = Fonts.getFont(12, "a", true, true)
		local pages = font:getRegions()
		check(pages[1].pixels ~= nil, "a loaded font has page pixels")
		Fonts.reset()
		for _, page in pages do
			check(page.pixels == nil, "reset kept a page's pixels")
		end
		local again = Fonts.getFont(12, "a", true, true)
		check(again ~= font, "getFont gave the font made before reset")
		check(again:getRegions()[1].pixels ~= nil, "the size is read again")
		check(again:getData().lineHeight == font:getData().lineHeight, "the size read again differs")
	end,

	["every baked glyph is the original's, at every size"] = function()
		local chars, n = Fonts.toChars(Fonts.chars)
		local sizes = 0
		for _, l in lines() do
			local w = words(l[1])
			if w[1] ~= "font" then
				continue
			end
			sizes += 1
			local size = tonumber(w[2]) :: number
			local font = Fonts.getFont(size, "a", true, true)
			local d = font:getData()
			local got = {
				d.lineHeight,
				d.capHeight,
				d.ascent,
				d.descent,
				d.down,
				d.spaceXadvance,
				d.xHeight,
				d.missingGlyph.id,
				n,
			}
			for k = 1, #got do
				check(got[k] == tonumber(w[k + 2]), `size {size}: metric {k} is {got[k]}, the original {w[k + 2]}`)
			end
			local sum = adler()
			for k = 0, n - 1 do
				local g = d:getGlyph(chars[k])
				check(g.id == chars[k], `size {size}: char {chars[k]} not baked`)
				for _, v in { g.id, g.width, g.height, g.xoffset, g.yoffset, g.xadvance } do
					sum(v % 256)
				end
				sumRect(sum, font:getRegions()[g.page + 1], g.srcX, g.srcY, g.width, g.height)
			end
			check(sum() == tonumber(w[12]), `size {size}: glyphs differ from the original's`)
		end
		check(sizes == 37, "sizes in the fixture: " .. sizes)
	end,

	["sample texts lay out and draw as the original's"] = function()
		local ls = lines()
		local texts = 0
		local i = 1
		while i <= #ls do
			local l = ls[i][1]
			i += 1
			if string.sub(l, 1, 5) ~= "text " then
				continue
			end
			texts += 1
			local bar = string.find(l, " | ", 1, true) :: number
			local head = words(string.sub(l, 1, bar))
			local size = tonumber(head[4]) :: number
			local q = string.sub(l, #head[1] + #head[2] + #head[3] + #head[4] + 5, bar - 1)
			local text = unquote(q)
			local w = words(string.sub(l, bar + 3))
			local what = `{size} px {q}`

			local font = Fonts.getFont(size, text, true, true)
			local glyphs = Class.make(Fonts.GlyphLayout, font, text)
			check(glyphs.width == float(w[1]), `{what}: width {glyphs.width}, the original {w[1]}`)
			check(glyphs.height == float(w[2]), `{what}: height {glyphs.height}, the original {w[2]}`)
			check(glyphs.glyphCount == tonumber(w[3]), `{what}: glyph count {glyphs.glyphCount}`)
			check(glyphs.runs.size == tonumber(w[4]), `{what}: runs {glyphs.runs.size}`)
			local k = 5
			for r = 0, glyphs.runs.size - 1 do
				local run = glyphs.runs:get(r)
				check(w[k] == "run", what .. ": run")
				check(run.x == float(w[k + 1]) and run.y == float(w[k + 2]), `{what}: run {r} at {run.x}, {run.y}`)
				check(run.width == float(w[k + 3]), `{what}: run {r} width {run.width}, the original {w[k + 3]}`)
				check(run.glyphs.size == tonumber(w[k + 4]), `{what}: run {r} glyphs {run.glyphs.size}`)
				k += 5
			end
			if text == "" then
				continue
			end
			local units, n = Fonts.toChars(text)
			local last = font:getData():getGlyph(units[n - 1])
			check(w[k] == "last", what .. ": last")
			check(
				last.id == tonumber(w[k + 1])
					and last.width == tonumber(w[k + 2])
					and last.xadvance == tonumber(w[k + 3]),
				`{what}: last glyph {last.id} {last.width} {last.xadvance}`
			)

			-- libGDX draws page by page, and the original's pages are not this port's (Fonts.luau), so
			-- the quads are compared in reading order
			local batch, quads = capture(font)
			font:draw(batch, text, 0, 0)
			local function before(a: any, b: any): boolean
				if a.x ~= b.x then
					return a.x < b.x
				elseif a.y ~= b.y then
					return a.y < b.y
				end
				return a.id < b.id
			end
			table.sort(quads, before)
			local want = {}
			while i <= #ls and string.sub(ls[i][1], 1, 2) == "q " do
				table.insert(want, words(ls[i][1]))
				i += 1
			end
			table.sort(want, function(a, b)
				return before(
					{ x = float(a[3]), y = float(a[4]), id = tonumber(a[2]) },
					{ x = float(b[3]), y = float(b[4]), id = tonumber(b[2]) }
				)
			end)
			local j = 0
			for _, e in want do
				j += 1
				local g = quads[j]
				check(g ~= nil, `{what}: quad {j} missing`)
				check(g.id == tonumber(e[2]), `{what}: quad {j} glyph {g.id}, the original {e[2]}`)
				check(
					g.x == float(e[3]) and g.y == float(e[4]) and g.x2 == float(e[5]) and g.y2 == float(e[6]),
					`{what}: quad {j} at {g.x},{g.y} {g.x2},{g.y2}, the original {e[3]},{e[4]} {e[5]},{e[6]}`
				)
				check(g.pw == tonumber(e[7]) and g.ph == tonumber(e[8]), `{what}: quad {j} is {g.pw}x{g.ph}`)
				check(g.sum == tonumber(e[9]), `{what}: quad {j} pixels differ`)
			end
			check(j == #quads, `{what}: {#quads} quads, the original {j}`)
		end
		check(texts > 200, "texts in the fixture: " .. texts)
	end,

	["sizes FreeType cannot make give no font"] = function()
		for _, l in lines() do
			local w = words(l[1])
			if w[1] == "null" then
				check(w[3] == "true" and w[5] == "true", "the original made a font")
				check(Fonts.getFont(0, "a", true, true) == nil, "size 0")
				check(Fonts.getFont(-1, "a", true, true) == nil, "size -1")
				return
			end
		end
		error("no null line in the fixture")
	end,

	-- issue #143: what the original draws with droid_sans is Roblox's own text (the smooth font)
	["text for droid_sans gets the smooth font"] = function()
		local cjk, ar = Fonts.getFont(12, "\u{4E2D}", true, true), Fonts.getFont(12, "a\u{0627}", true, true)
		check(cjk ~= nil and cjk.smooth == true and cjk.size == 12, "CJK")
		check(ar ~= nil and ar.smooth == true, "Arabic")
		for _, s in { "\u{AC00}", "\u{3042}", "\u{30A2}", "\u{3001}", "\u{FF01}", "\u{FE8D}" } do
			check(Fonts.getFont(9, s, true, true).smooth == true, "smooth " .. s)
		end
		local latin = Fonts.getFont(12, "abc", true, true)
		check(latin ~= nil and latin.smooth == nil, "Latin")
		-- the estimate without a platform: full width is one size, anything else half
		check(cjk:measure("\u{4E2D}\u{6587}") == 24 and cjk:measure("ab") == 12, "estimated widths")
		-- the system font: every text
		Fonts.systemFont = true
		check(Fonts.getFont(12, "abc", true, true).smooth == true, "Latin with the system font")
		Fonts.systemFont = false
		check(Fonts.getFont(0, "\u{4E2D}", true, true) == nil, "size 0")
	end,

	-- issue #143: a font holds the chosen language's glyphs, and every glyph without one
	["a font holds the chosen language's glyphs"] = function()
		local Index = L.shared("Assets/Fonts/Index")
		Fonts.reset()
		Fonts.setLanguage("ru")
		local d = Fonts.getFont(12, "a", true, true):getData()
		check(d:getGlyph(0x416).id == 0x416, "Ж in Russian")
		check(d:getGlyph(0x1EA0).id == 0xFFFD, "Ạ is not held in Russian")
		Fonts.reset()
		Fonts.setLanguage("vi")
		d = Fonts.getFont(12, "a", true, true):getData()
		check(d:getGlyph(0x1EA0).id == 0x1EA0, "Ạ in Vietnamese")
		-- the language names are in the base, so every language shows them
		check(d:getGlyph(0x411).id == 0x411, "Б of the language names")
		check(string.find(Index.base, "\u{3BB}", 1, true) ~= nil, "λ of ελληνικά in the base")
		Fonts.reset()
		Fonts.setLanguage(nil)
	end,

	["the pixel font is cut as the original cuts it"] = function()
		local pf = Fonts.pixelFont()
		local seen = 0
		for _, l in lines() do
			local w = words(l[1])
			if w[1] == "pixelfont" then
				check(pf.image.w == tonumber(w[2]) and pf.image.h == tonumber(w[3]), "pixel_font.png size")
				check(pf.lineHeight == float(w[4]) and pf.baseLine == float(w[5]), "lineHeight " .. pf.lineHeight)
			elseif w[1] == "pf" then
				seen += 1
				local c = tonumber(w[2]) :: number
				-- Font.get falls back to '?'
				local r = pf.frames[c] or pf.frames[63]
				check(
					r.left == float(w[3])
						and r.top == float(w[4])
						and r.right == float(w[5])
						and r.bottom == float(w[6]),
					`char {c}: {r.left} {r.top} {r.right} {r.bottom}`
				)
				-- TextureFilm.width/height: frame size times the texture's
				local width = Jm.f32(Jm.f32(r.right - r.left) * pf.image.w)
				local height = Jm.f32(Jm.f32(r.bottom - r.top) * pf.image.h)
				check(width == float(w[7]) and height == float(w[8]), `char {c}: {width}x{height}`)
			end
		end
		check(seen == #Fonts.LATIN_FULL + 1, "pixel font chars " .. seen)
	end,

	["every font module is under 180k characters"] = function()
		for _, f in fs.readDir("src/shared/Assets/Fonts") do
			local n = #fs.readFile("src/shared/Assets/Fonts/" .. f)
			check(n < 180000, f .. " has " .. n .. " characters")
		end
	end,
}
