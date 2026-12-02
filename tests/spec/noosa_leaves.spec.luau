-- The noosa leaves (issue #26) give the original's numbers: every line of
-- tests/fixtures/noosa_leaves.txt, printed by tools/oracle/NoosaLeavesOracle.java from the original's
-- classes, is rebuilt here from the same calls (frame times and tile data are read from the fixture
-- and replayed): TextureFilm frames, MovieClip timing and onComplete, Tilemap cells and updates,
-- NinePatch slices, SkinnedBlock texture coordinates, BitmapText quads, RenderedText widths,
-- heights, matrix offsets and glyph positions, tweener timing and values, Emitter and
-- PixelParticle on seeded generators. The textures these shapes paint for themselves (the port's
-- way of showing them, QuadTexture) are checked against the source pixels the quads point at.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32
local make = Class.make

local readu32 = buffer.readu32

local function check(cond: any, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function words(s: string): { string }
	local out = {}
	for w in string.gmatch(s, "%S+") do
		table.insert(out, w)
	end
	return out
end

-- every line as words; a line with " | " is its head (before) and the words after
local fixture: { { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/noosa_leaves.txt"), "[^\r\n]+") do
	local bar = string.find(line, " | ", 1, true)
	if bar then
		local w = { string.sub(line, 1, bar - 1) }
		for _, x in words(string.sub(line, bar + 3)) do
			table.insert(w, x)
		end
		table.insert(fixture, w)
	else
		table.insert(fixture, words(line))
	end
end

-- the fixture's lines whose first word is one of `tags` (a head counts by its first word) and,
-- when given, whose second word is `name`
local function tagged(tags: { string }, name: string?): { { string } }
	local out = {}
	for _, w in fixture do
		local tag = string.match(w[1], "^(%S+)") :: string
		if table.find(tags, tag) and (name == nil or w[2] == name) then
			table.insert(out, w)
		end
	end
	return out
end

-- a Java float as Float.toString printed it
local function float(s: string): number
	return f32(tonumber(s) :: number)
end

-- a value against a fixture word: numbers as the same float (ints print without a fraction, which
-- reads back the same), booleans and strings as printed
local function same(w: string?, v: any): boolean
	if type(v) == "number" then
		local n = tonumber(w)
		return n ~= nil and f32(n) == f32(v)
	end
	return w == tostring(v)
end

-- the port's records against the fixture's lines, in order; `tol` gives a tolerance for values the
-- port computes in doubles (Visual's matrix)
local function compare(want: { { string } }, got: { { any } }, what: string, tol: number?)
	check(#want > 0, what .. ": no lines in the fixture")
	for i = 1, math.max(#want, #got) do
		local w, g = want[i], got[i]
		if w == nil or g == nil then
			error(`{what}: {#got} records, the fixture has {#want}`, 2)
		end
		if #w ~= #g then
			error(`{what}: line {i} has {#g} values, the fixture {#w}:\n  {table.concat(w, " ")}`, 2)
		end
		for k = 1, #w do
			local ok = same(w[k], g[k])
			if not ok and tol and type(g[k]) == "number" and tonumber(w[k]) then
				ok = math.abs((tonumber(w[k]) :: number) - g[k]) <= tol
			end
			if not ok then
				error(
					`{what}: line {i} value {k} is {tostring(g[k])}, the original {w[k]}\n  {table.concat(w, " ")}`,
					2
				)
			end
		end
	end
end

-- a record: the values given, then the elements of any table among them (a list, in order)
local function rec(...: any): { any }
	local out = {}
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) == "table" and getmetatable(v) == nil then
			for _, x in v do
				table.insert(out, x)
			end
		else
			table.insert(out, v)
		end
	end
	return out
end

local function quadOf(v: any, o: number): { number }
	local q = {}
	for k = 0, 15 do
		q[k + 1] = v[o + k]
	end
	return q
end

-- the oracle's quoting: \" \\ and \u{X} for Java chars outside printable ASCII
local function escape(s: string): string
	local units, n = J.Fonts.toChars(s)
	local out = { '"' }
	for i = 0, n - 1 do
		local c = units[i]
		if c == 34 or c == 92 then
			table.insert(out, "\\" .. string.char(c))
		elseif c < 0x20 or c > 0x7E then
			table.insert(out, string.format("\\u{%X}", c))
		else
			table.insert(out, string.char(c))
		end
	end
	table.insert(out, '"')
	return table.concat(out)
end

local function setup()
	local Game = J.Game
	Game.width, Game.height = 480, 320
	Game.elapsed = 0
	Game.timeTotal = 0
	J.Camera.reset()
end

-- a frame's draw list after drawing `g`
local function frame(g: any): ({ any }, number)
	local NoosaScript = J.NoosaScript
	NoosaScript.beginFrame()
	g:draw()
	return NoosaScript.list, NoosaScript.count
end

-- an RGBA word of a pixmap
local function texel(pixmap: any, x: number, y: number): number
	return readu32(pixmap.pixels, (y * pixmap.width + x) * 4)
end

-- an RGBA word as its four bytes
local function rgba(word: number): { number }
	return { word % 256, (word // 256) % 256, (word // 65536) % 256, word // 16777216 }
end

-- straight-alpha colour `s` drawn over `d` (0..255 a channel), as GL's normal blending composes
-- layers; clear pixels have no colour
local function blend(d: { number }, s: { number }): { number }
	local a, da = s[4] / 255, d[4] / 255
	local outA = a + da * (1 - a)
	if outA == 0 then
		return { 0, 0, 0, 0 }
	end
	local out = {}
	for k = 1, 3 do
		out[k] = (s[k] * a + d[k] * da * (1 - a)) / outA
	end
	out[4] = outA * 255
	return out
end

-- the same colour to within rounding, ignoring the colour of clear pixels
local function closeRgba(got: { number }, want: { number }): boolean
	if math.abs(got[4] - want[4]) > 1 then
		return false
	end
	if want[4] < 1 then
		return true
	end
	for k = 1, 3 do
		if math.abs(got[k] - want[k]) > 1 then
			return false
		end
	end
	return true
end

-- ---------- TextureFilm ----------

local function keyOf(k: string): any
	if k == "null" then
		return nil
	elseif string.sub(k, 1, 1) == "c" then
		return utf8.char(tonumber(string.sub(k, 2)) :: number)
	end
	return tonumber(string.sub(k, 2))
end

local function checkFilm(name: string, film: any)
	local n = 0
	for _ in film.frames do
		n += 1
	end
	local count = tagged({ "filmn" }, name)
	check(
		#count == 1 and tonumber(count[1][3]) == n,
		`film {name}: {n} frames, the original {count[1] and count[1][3]}`
	)
	local want = tagged({ "film" }, name)
	local got = {}
	for _, w in want do
		-- the frame as stored (Font.get would fall back to '?')
		local r = J.TextureFilm.get(film, keyOf(w[3]))
		check(r ~= nil, `film {name}: no frame {w[3]}`)
		table.insert(got, rec("film", name, w[3], r.left, r.top, r.right, r.bottom, film:width(r), film:height(r)))
	end
	compare(want, got, "film " .. name)
end

-- ---------- MovieClip ----------

local function clipScenario(name: string): (any, { [any]: string }, { [string]: any }, { number })
	local tex = make(J.SmartTexture, J.Pixmap.new(64, 32))
	local film = make(J.TextureFilm, tex, 16, 16)
	local clip = make(J.MovieClip, tex)
	local Animation = J.MovieClip.Animation
	local names: { [any]: string } = {}
	local anims: { [string]: any } = {}
	local completes = { 0 }
	local function anim(n: string, a: any)
		names[a] = n
		anims[n] = a
		return a
	end
	local function count()
		completes[1] += 1
	end
	if name == "loop" then
		local a = anim("a", make(Animation, 15, true):frames(film, 0, 1, 2, 3))
		clip.listener = count
		clip:play(a)
	elseif name == "once" then
		local a = anim("a", make(Animation, 12, false):frames(film, 4, 5, 6))
		local b = anim("b", make(Animation, 7, true):frames(film, 7, 0))
		clip.listener = function(played: any)
			completes[1] += 1
			if played == a and completes[1] == 1 then
				clip:play(b)
			end
		end
		clip:play(a)
	elseif name == "replay" then
		local a = anim("a", make(Animation, 10, false):frames(film, 1, 2))
		anim("b", make(Animation, 30, true):frames(film, 3, 4, 5))
		clip.listener = count
		clip:play(a)
	elseif name == "null" then
		local a = anim("a", make(Animation, 20, false):frames(film, 0, 1, 2))
		clip.listener = function()
			completes[1] += 1
			clip:play(nil)
		end
		clip:play(a)
	elseif name == "rects" then
		local RectF = J.RectF
		local a =
			anim("a", make(Animation, 8, true):frames(make(RectF, 0, 0, 0.25, 0.5), make(RectF, 0.5, 0.5, 0.75, 1)))
		clip.listener = count
		clip:play(a)
	elseif name == "fast" then
		local a = anim("a", make(Animation, 60, true):frames(film, 0, 1, 2, 3, 4, 5, 6, 7))
		clip:play(a)
	else
		error("no clip scenario " .. name)
	end
	return clip, names, anims, completes
end

local function clipState(clip: any, names: { [any]: string }): { any }
	local fr = clip:frame()
	return {
		clip.curFrame,
		clip.frameTimer,
		clip.finished,
		clip:looping(),
		fr.left,
		fr.top,
		if clip.curAnim == nil then "null" else names[clip.curAnim],
	}
end

-- ---------- Tilemap ----------

local function tileData(name: string): (any, number)
	local w = tagged({ "tiledata" }, name)[1]
	local data = J.JArray.new(#w - 4, 0)
	for k = 5, #w do
		data[k - 5] = tonumber(w[k])
	end
	return data, tonumber(w[4]) :: number
end

-- a Tilemap that logs every rebuilt rect, with the oracle's needsRender (data[pos] != skip too)
local function tilemap(name: string, got: { any }, tex: any, film: any): any
	local Tilemap = J.Tilemap
	local tm = make(Tilemap, tex, film)
	tm.skip = -math.huge
	tm.needsRender = function(self: any, pos: number): boolean
		return Tilemap.needsRender(self, pos) and self.data[pos] ~= self.skip
	end
	tm.updateVertices = function(self: any)
		Tilemap.updateVertices(self)
		local u = self.updating
		table.insert(
			got,
			rec("tileup", name, u.left, u.top, u.right, u.bottom, self.topLeftUpdating, self.bottomRightUpdating)
		)
	end
	return tm
end

local function tileDump(tm: any, name: string, ev: string, got: { any })
	table.insert(got, rec("tilemap", name, ev, tm._width, tm._height, tm.mapWidth, tm.mapHeight, tm.size))
	for pos = 0, tm.size - 1 do
		table.insert(got, rec("tileq", name, ev, pos, quadOf(tm.quads, pos * 16)))
	end
end

-- every cell of the painted map is its quad's tile, texel for texel, or clear
local function checkCanvas(tm: any, what: string)
	local QuadTexture = J.QuadTexture
	local canvas = tm._canvas
	local bitmap = tm.texture._bitmap
	local cw, ch = tm.cellW, tm.cellH
	for pos = 0, tm.size - 1 do
		local o = pos * 16
		local q = tm.quads
		local cx, cy = (pos % tm.mapWidth) * cw, (pos // tm.mapWidth) * ch
		local drawn = q[o + 8] > q[o]
		local tx, ty = Jm.round(q[o + 2] * bitmap.width), Jm.round(q[o + 3] * bitmap.height)
		for dy = 0, ch - 1 do
			for dx = 0, cw - 1 do
				local want = if drawn then texel(bitmap, tx + dx, ty + dy) else 0
				local got = QuadTexture.pixel(canvas, cx + dx, cy + dy)
				if got ~= want then
					error(`{what}: cell {pos} pixel {dx},{dy} is {got}, its tile has {want}`, 2)
				end
			end
		end
	end
end

local function tileStep(tm: any, what: string)
	frame(tm)
	checkCanvas(tm, what)
end

local function tileImage(tm: any, name: string, x: number, y: number, got: { any })
	local ok, img = pcall(tm.image, tm, x, y)
	if not ok then
		check(Jm.catches(img, "NullPointerException"), "image() failed with " .. tostring(img))
		table.insert(got, rec("tileimg", name, x, y, "error"))
	elseif img == nil then
		table.insert(got, rec("tileimg", name, x, y, "null"))
	else
		local r = img:frame()
		table.insert(got, rec("tileimg", name, x, y, r.left, r.top, r.right, r.bottom, img._width, img._height))
	end
end

local TILE_TAGS = { "tileup", "tilemap", "tileq", "tileimg" }

-- ---------- NinePatch ----------

local function nineDump(np: any, name: string, ev: string, got: { any })
	local o, i = np.outterF, np.innerF
	table.insert(
		got,
		rec(
			"nine",
			name,
			ev,
			np._width,
			np._height,
			np.nWidth,
			np.nHeight,
			np:marginLeft(),
			np:marginRight(),
			np:marginTop(),
			np:marginBottom(),
			np:marginHor(),
			np:marginVer(),
			np:innerWidth(),
			np:innerHeight(),
			np:innerRight(),
			np:innerBottom(),
			o.left,
			o.top,
			o.right,
			o.bottom,
			i.left,
			i.top,
			i.right,
			i.bottom,
			np.dirty
		)
	)
	for k = 0, 8 do
		table.insert(got, rec("nineq", name, ev, k, quadOf(np.quads, k * 16)))
	end
end

-- GL's nearest sampling of the slices at each pixel centre, for patches of whole pixels whose
-- slices do not overlap, against what the patch painted
local function checkNine(np: any, what: string)
	frame(np)
	local QuadTexture = J.QuadTexture
	local canvas = np._canvas
	check(canvas.x0 == 0 and canvas.y0 == 0, what .. ": the canvas starts at 0, 0")
	local bitmap = np.texture._bitmap
	local W, H = bitmap.width, bitmap.height
	local q = np.quads
	for py = 0, canvas.ph - 1 do
		for px = 0, canvas.pw - 1 do
			local sx, sy = px + 0.5, py + 0.5
			local want = 0
			for k = 0, 8 do
				local o = k * 16
				local x0, y0, x1, y1 = q[o], q[o + 1], q[o + 8], q[o + 9]
				if sx >= x0 and sx < x1 and sy >= y0 and sy < y1 then
					local u = q[o + 2] + (sx - x0) / (x1 - x0) * (q[o + 10] - q[o + 2])
					local v = q[o + 3] + (sy - y0) / (y1 - y0) * (q[o + 11] - q[o + 3])
					local tx = math.clamp(math.floor(u * W), 0, W - 1)
					local ty = math.clamp(math.floor(v * H), 0, H - 1)
					want = texel(bitmap, tx, ty)
				end
			end
			local got = QuadTexture.pixel(canvas, px, py)
			if got ~= want then
				error(`{what}: pixel {px},{py} is {got}, the slice samples {want}`, 2)
			end
		end
	end
end

-- ---------- SkinnedBlock ----------

local function skinDump(b: any, name: string, ev: string, got: { any })
	local t = b._texture
	table.insert(
		got,
		rec(
			"skin",
			name,
			ev,
			b._width,
			b._height,
			b:offsetX(),
			b:offsetY(),
			b.scaleX,
			b.scaleY,
			t.wModeH,
			t.wModeV,
			quadOf(b.vertices, 0)
		)
	)
end

-- what the drawn quads show at model points equals the source sampled with REPEAT
local function checkRepeat(b: any, what: string)
	local list, n = frame(b)
	check(n >= 1, what .. ": nothing drawn")
	local src = b._texture
	local bitmap = src._bitmap
	local v = b.vertices
	local W, H = src.width, src.height
	local dx, dy = math.max(0.5, (v[8] - v[0]) / 140), math.max(0.5, (v[9] - v[1]) / 110)
	local x, y = 0.37, 0.61
	local checked = 0
	while y < v[9] do
		x = 0.37
		while x < v[8] do
			local u = v[2] + (x - v[0]) / (v[8] - v[0]) * (v[10] - v[2])
			local vv = v[3] + (y - v[1]) / (v[9] - v[1]) * (v[11] - v[3])
			local want = texel(bitmap, math.floor(u * W) % W, math.floor(vv * H) % H)
			local found = nil
			for i = 1, n do
				local c = list[i]
				if
					x >= math.min(c.x0, c.x1)
					and x < math.max(c.x0, c.x1)
					and y >= math.min(c.y0, c.y1)
					and y < math.max(c.y0, c.y1)
				then
					found = c
				end
			end
			check(found ~= nil, `{what}: no quad at {x},{y}`)
			local c = found :: any
			local tu = c.u0 + (x - c.x0) / (c.x1 - c.x0) * (c.u1 - c.u0)
			local tv = c.v0 + (y - c.y0) / (c.y1 - c.y0) * (c.v1 - c.v0)
			check(
				tu >= -1e-9 and tu <= 1 + 1e-9 and tv >= -1e-9 and tv <= 1 + 1e-9,
				`{what}: a quad samples past its texture`
			)
			local tb = c.tex._bitmap
			local got = texel(
				tb,
				math.clamp(math.floor(tu * c.tex.width), 0, c.tex.width - 1),
				math.clamp(math.floor(tv * c.tex.height), 0, c.tex.height - 1)
			)
			check(got == want, `{what}: at {x},{y} the quads show {got}, REPEAT samples {want}`)
			checked += 1
			x += dx
		end
		y += dy
	end
	check(checked > 100, what .. ": too few points")
	return n
end

-- ---------- RenderedText ----------

-- the glyph whose region a quad is
local function glyphOf(font: any, q: any): number
	local regions = font:getRegions()
	for id, g in font:getData().glyphs do
		if regions[g.page + 1] == q.page and g.u == q[2] and g.v == q[3] and g.u2 == q[10] and g.v2 == q[11] then
			return id
		end
	end
	return -1
end

local function byPosition(a: { any }, b: { any }): boolean
	for k = 2, 3 do
		local x, y = tonumber(a[k]) :: number, tonumber(b[k]) :: number
		if x ~= y then
			return x < y
		end
	end
	return (tonumber(a[1]) :: number) < (tonumber(b[1]) :: number)
end

-- ---------- Emitter ----------

local function emitterState(e: any): { any }
	return {
		e.count,
		e.time,
		e.on,
		e.exists,
		e.alive,
		e.lightMode,
		e.quantity,
		e.interval,
		e:countLiving(),
		e.length,
		e.started,
		e.visible,
		e.fillTarget,
		e.autoKill,
	}
end

local function emitterFactory(name: string, light: boolean, got: { any }): any
	local f = make(J.Emitter.Factory)
	f.step = -1
	f.emit = function(self: any, emitter: any, index: number, x: number, y: number)
		table.insert(got, rec("emitx", name, self.step, index, x, y))
		local p = emitter:recycle(J.PixelParticle.Shrinking)
		p:reset(x, y, 0xFF8800 + index, 3, f32(f32(0.2) + f32(index * f32(0.01))))
	end
	f.lightMode = function()
		return light
	end
	return f
end

local function particles(name: string, step: number, e: any, got: { any })
	for i = 0, e.length - 1 do
		local p = e.members:get(i)
		if p == nil then
			table.insert(got, rec("emitp", name, step, i, "null"))
		else
			table.insert(
				got,
				rec(
					"emitp",
					name,
					step,
					i,
					p.exists,
					p.alive,
					p.left,
					p.lifespan,
					p._size,
					p.scale.x,
					p.scale.y,
					p.x,
					p.y,
					p.ra,
					p.ga,
					p.ba
				)
			)
		end
	end
end

return {
	["films cut textures into the original's frames"] = function()
		local TC = J.TextureCache
		local TextureFilm = J.TextureFilm
		local chrome = TC.get("interfaces/chrome.png")
		local warrior = TC.get("sprites/warrior.png")
		local tiers = make(TextureFilm, warrior, warrior.width, 15)
		local added = make(TextureFilm, chrome)
		added:add(7, 3, 4, 10, 12)
		added:add(8, make(J.RectF, 0.25, 0.5, 0.75, 1))
		checkFilm("rat", make(TextureFilm, TC.get("sprites/rat.png"), 16, 15))
		checkFilm("sewers", make(TextureFilm, TC.get("environment/tiles_sewers.png"), 16, 16))
		checkFilm("tiers", tiers)
		checkFilm("tier0", make(TextureFilm, tiers, 0, 12, 15))
		checkFilm("tier3", make(TextureFilm, tiers, 3, 12, 15))
		checkFilm("known", make(TextureFilm, 256, 64, 12, 13))
		checkFilm("whole", make(TextureFilm, chrome))
		checkFilm("smart", make(TextureFilm, chrome, 10))
		checkFilm("added", added)
		compare(tagged({ "filmwh" }), { rec("filmwh", "added", 7, added:width(7), added:height(7)) }, "filmwh")
		-- Java's Integer and Character keys stay apart
		check(added:get(7) ~= nil and added:get("7") == nil, "an int key is not a char key")
	end,

	["movie clips change frames and complete on the original's updates"] = function()
		setup()
		for _, name in { "loop", "once", "replay", "null", "rects", "fast" } do
			local clip, names, anims, completes = clipScenario(name)
			local want = tagged({ "clipstart", "clipev", "clip" }, name)
			local got = {}
			for _, w in want do
				if w[1] == "clipstart" then
					table.insert(got, rec("clipstart", name, clipState(clip, names)))
				elseif w[1] == "clipev" then
					local ev, a = w[4], w[5]
					if ev == "play" then
						clip:play(anims[a])
					elseif ev == "playforce" then
						clip:play(anims[a], true)
					elseif ev == "pause" then
						clip.paused = true
					elseif ev == "resume" then
						clip.paused = false
					else
						error("unknown clip event " .. ev)
					end
					table.insert(got, w)
				else
					J.Game.elapsed = float(w[4])
					clip:update()
					table.insert(got, rec("clip", name, w[3], J.Game.elapsed, clipState(clip, names), completes[1]))
				end
			end
			compare(want, got, "clip " .. name)
		end
		J.Game.elapsed = 0
	end,

	["animations clone with the original's delay"] = function()
		local tex = make(J.SmartTexture, J.Pixmap.new(64, 32))
		local film = make(J.TextureFilm, tex, 16, 16)
		local want = tagged({ "clone" })
		local got = {}
		for _, w in want do
			local fps = tonumber(w[2]) :: number
			local a = make(J.MovieClip.Animation, fps, fps % 2 == 0)
			if fps % 3 == 0 then
				a:frames(film, 0, 1)
			end
			local c = a:clone()
			table.insert(got, rec("clone", fps, a.delay, c.delay, c.looped, c._frames == a._frames))
		end
		compare(want, got, "clone")
	end,

	["tilemaps build the original's cells and paint their tiles"] = function()
		setup()
		local TC = J.TextureCache
		local TextureFilm = J.TextureFilm
		local sewers = TC.get("environment/tiles_sewers.png")
		do
			local got = {}
			local tm = tilemap("sewers", got, sewers, make(TextureFilm, sewers, 16, 16))
			local data, cols = tileData("sewers")
			tm:map(data, cols)
			tileStep(tm, "map")
			tileDump(tm, "sewers", "map", got)
			for _, w in tagged({ "tilecell" }, "sewers") do
				if w[3] == "cells" then
					data[tonumber(w[4]) :: number] = tonumber(w[5])
					tm:updateMapCell(tonumber(w[4]) :: number)
				end
			end
			tileStep(tm, "cells")
			tileDump(tm, "sewers", "cells", got)
			for _, w in tagged({ "tilecell" }, "sewers") do
				if w[3] == "corners" then
					data[tonumber(w[4]) :: number] = tonumber(w[5])
					tm:updateMapCell(tonumber(w[4]) :: number)
				end
			end
			tileStep(tm, "corners")
			tileDump(tm, "sewers", "corners", got)
			-- nothing changed: nothing is rebuilt
			tileStep(tm, "idle")
			tm:updateMap()
			tileStep(tm, "full")
			tileDump(tm, "sewers", "full", got)
			for _, p in { { 0, 0 }, { 3, 1 }, { 6, 4 }, { 3, 0 }, { 4, 0 } } do
				tileImage(tm, "sewers", p[1], p[2], got)
			end
			compare(tagged(TILE_TAGS, "sewers"), got, "tilemap sewers")
		end
		do
			local got = {}
			local tm = tilemap("skip", got, sewers, make(TextureFilm, sewers, 16, 16))
			tm.skip = 5
			local data, cols = tileData("skip")
			tm:map(data, cols)
			tileStep(tm, "skip")
			tileDump(tm, "skip", "map", got)
			tm.skip = 6
			tm:updateMap()
			tileStep(tm, "skip six")
			tileDump(tm, "skip", "six", got)
			compare(tagged(TILE_TAGS, "skip"), got, "tilemap skip")
		end
		do
			local got = {}
			local wb = TC.get("environment/wall_blocking.png")
			local tm = tilemap("blocking", got, wb, make(TextureFilm, wb, 16, 16))
			local data, cols = tileData("blocking")
			tm:map(data, cols)
			tileStep(tm, "blocking")
			tileDump(tm, "blocking", "map", got)
			compare(tagged(TILE_TAGS, "blocking"), got, "tilemap blocking")
		end
		do
			local got = {}
			local tm = tilemap("odd", got, sewers, make(TextureFilm, sewers, 12, 10))
			local data, cols = tileData("odd")
			tm:map(data, cols)
			tileStep(tm, "odd")
			tileDump(tm, "odd", "map", got)
			compare(tagged(TILE_TAGS, "odd"), got, "tilemap odd")
		end
	end,

	["a tilemap is drawn as a few tiles, and a cell change repaints one"] = function()
		setup()
		local sewers = J.TextureCache.get("environment/tiles_sewers.png")
		local tm = make(J.Tilemap, sewers, make(J.TextureFilm, sewers, 16, 16))
		local data = J.JArray.new(32 * 32, 0)
		for i = 0, data.length - 1 do
			data[i] = i % 7
		end
		tm:map(data, 32)
		tm:alpha(0.5)
		local list, n = frame(tm)
		check(n == 4, "a 32x32 map of 16 px cells is 2x2 tiles of 256, drew " .. n)
		for i = 1, n do
			check(list[i].cam == J.Camera.main, "the camera field nil is Camera.main")
			check(list[i].am == 0.5, "the tilemap's colour")
		end
		check(list[4].x0 == 256 and list[4].y0 == 256 and list[4].x1 == 512, "the last tile's place")
		local versions = {}
		for k, t in tm._canvas.tiles do
			versions[k] = t.pixmap.version
		end
		data[33] = 9
		tm:updateMapCell(33)
		frame(tm)
		checkCanvas(tm, "after one cell")
		for k, t in tm._canvas.tiles do
			check((t.pixmap.version ~= versions[k]) == (k == 0), `tile {k}: only the changed cell's tile is uploaded`)
		end
		-- a cell that is not drawn is cleared
		data[33] = -1
		tm:updateMapCell(33)
		frame(tm)
		check(J.QuadTexture.pixel(tm._canvas, 16 + 5, 16 + 5) == 0, "a hidden cell is clear")
		checkCanvas(tm, "after hiding a cell")
	end,

	["nine-patches slice as the original's and paint their slices"] = function()
		setup()
		local TC = J.TextureCache
		local NinePatch = J.NinePatch
		local chrome = TC.get("interfaces/chrome.png")
		local got = {}
		local window = make(NinePatch, chrome, 0, 0, 20, 20, 6)
		nineDump(window, "window", "new", got)
		window:size(60, 40)
		nineDump(window, "window", "size1", got)
		window:size(10, 5)
		nineDump(window, "window", "size2", got)
		window:flipHorizontal(true)
		nineDump(window, "window", "fliph", got)
		window:flipVertical(true)
		nineDump(window, "window", "flipv", got)
		window:flipHorizontal(true)
		nineDump(window, "window", "fliph2", got)
		window:size(33.5, 21.25)
		nineDump(window, "window", "size3", got)
		compare(tagged({ "nine", "nineq" }, "window"), got, "nine window")

		local function simple(name: string, np: any, w: number, h: number)
			local g = {}
			nineDump(np, name, "new", g)
			np:size(w, h)
			nineDump(np, name, "size1", g)
			compare(tagged({ "nine", "nineq" }, name), g, "nine " .. name)
			return np
		end
		local tall = simple("tall", make(NinePatch, chrome, 32, 32, 32, 32, 5, 11, 5, 11), 100, 50)
		local tab = simple("tab", make(NinePatch, chrome, 65, 22, 8, 13, 3, 7, 3, 5), 20, 30)
		local pixel = simple("pixel", make(NinePatch, chrome, 45, 0, 1, 1, 0, 0, 0, 0), 40, 7)
		local margins = simple("margins", make(NinePatch, TC.get("interfaces/menu_pane.png"), 2, 3, 4, 5), 50, 40)
		local status =
			simple("status", make(NinePatch, TC.get("interfaces/status_pane.png"), 0, 0, 82, 38, 32, 0, 5, 0), 140, 38)

		local g = {}
		local shadow = make(NinePatch, TC.get("interfaces/shadow.png"), 1)
		nineDump(shadow, "shadow", "new", g)
		shadow.scale:set(16, 16)
		shadow:size(f32(152 / 16), f32(112 / 16))
		nineDump(shadow, "shadow", "size1", g)
		compare(tagged({ "nine", "nineq" }, "shadow"), g, "nine shadow")

		local big = make(NinePatch, chrome, 0, 0, 20, 20, 6)
		big:size(60, 40)
		checkNine(big, "window 60x40")
		big:flipHorizontal(true)
		big:flipVertical(true)
		checkNine(big, "window flipped")
		checkNine(tall, "tall")
		checkNine(tab, "tab")
		checkNine(pixel, "pixel")
		checkNine(margins, "margins")
		checkNine(status, "status")
	end,

	["a nine-patch is one quad, painted again only when it changes"] = function()
		setup()
		local np = make(J.NinePatch, J.TextureCache.get("interfaces/chrome.png"), 0, 0, 20, 20, 6)
		np:size(60, 40)
		local list, n = frame(np)
		check(n == 1, "one quad, drew " .. n)
		local c = list[1]
		check(c.x0 == 0 and c.y0 == 0 and c.x1 == 60 and c.y1 == 40, "the quad covers the patch")
		check(c.u0 == 0 and c.v0 == 0 and c.u1 == 1 and c.v1 == 1, "the whole painted texture")
		local version = c.tex._bitmap.version
		frame(np)
		check(list[1].tex._bitmap.version == version, "an unchanged patch is not painted again")
		np:size(61, 40)
		list = frame(np)
		check(list[1].tex._bitmap.width == 61 and list[1].x1 == 61, "a resized patch is painted at its size")

		-- ShadowBox: a linear shadow keeps its filter, and is scaled by its matrix
		local shadow = make(J.NinePatch, J.TextureCache.get("interfaces/shadow.png"), 1)
		shadow.texture:filter(J.SmartTexture.LINEAR, J.SmartTexture.LINEAR)
		shadow.scale:set(16, 16)
		shadow:size(f32(152 / 16), f32(112 / 16))
		list, n = frame(shadow)
		check(n == 1 and list[1].tex.fModeMax == J.SmartTexture.LINEAR, "the shadow's texture is linear")
		check(list[1].tex._bitmap.width == 10 and list[1].tex._bitmap.height == 7, "9.5 x 7 units in 10 x 7 pixels")
		check(math.abs(list[1].u1 - 0.95) < 1e-6 and list[1].a == 16, "half a pixel of the last column, scaled 16")
		shadow.texture:filter(J.SmartTexture.NEAREST, J.SmartTexture.NEAREST)
	end,

	["skinned blocks scroll their texture as the original's"] = function()
		setup()
		local got = {}
		local water = make(J.SkinnedBlock, 512, 320, "environment/water0.png")
		skinDump(water, "water", "new", got)
		water:offsetTo(5.5, -3.25)
		skinDump(water, "water", "to", got)
		water.autoAdjust = true
		for i = 0, 2 do
			water:offset(100, -70)
			skinDump(water, "water", "by" .. i, got)
		end
		-- GameScene.update's scrolling, at 60 frames a second
		local Game = J.Game
		local waterOfs = 0
		for i = 0, 199 do
			Game.elapsed = f32(1 / 60)
			waterOfs = f32(waterOfs - f32(5 * Game.elapsed))
			water:offsetTo(0, waterOfs)
			waterOfs = water:offsetY()
			if i % 20 == 19 then
				skinDump(water, "water", "scroll" .. i, got)
			end
		end
		Game.elapsed = 0
		water:scale_(2, 0.5)
		skinDump(water, "water", "scale", got)
		water:size(50, 30)
		skinDump(water, "water", "size", got)
		water:frame(make(J.RectF, 0.1, 0.1, 0.5, 0.5))
		skinDump(water, "water", "frame", got)
		water:offsetTo(32, -32)
		skinDump(water, "water", "edge", got)
		water:offset(32, 0)
		skinDump(water, "water", "edge2", got)
		compare(tagged({ "skin" }, "water"), got, "skin water")

		local bar = make(J.SkinnedBlock, 240, 20, J.TextureCache.createSolid(0x88000000))
		local g = {}
		skinDump(bar, "bar", "new", g)
		compare(tagged({ "skin" }, "bar"), g, "skin bar")
	end,

	["skinned blocks show REPEAT without repainting as they scroll"] = function()
		setup()
		local water = make(J.SkinnedBlock, 512, 320, "environment/water0.png")
		water.autoAdjust = true
		water:offsetTo(5.5, -3.25)
		check(checkRepeat(water, "water") == 1, "512 x 320 of a 32 px texture is one quad")
		local tex = J.NoosaScript.list[1].tex
		local version = tex._bitmap.version
		for _ = 1, 10 do
			water:offset(0.3, -1.7)
			checkRepeat(water, "scrolled water")
			check(J.NoosaScript.list[1].tex == tex and tex._bitmap.version == version, "scrolling repaints nothing")
		end
		water:scale_(2, 0.5)
		checkRepeat(water, "scaled water")
		-- a block wider than one texture can hold is cut into several quads
		local wide = make(J.SkinnedBlock, 1500, 40, "environment/water0.png")
		wide:offsetTo(-7.25, 3)
		check(checkRepeat(wide, "wide water") == 2, "1500 texels wide is two quads")
		-- a window within one period draws from the texture itself
		local small = make(J.SkinnedBlock, 20, 10, "environment/water0.png")
		small:offsetTo(4, 6)
		checkRepeat(small, "small water")
		check(J.NoosaScript.list[1].tex == small._texture, "within one period: the source")
		-- a solid colour repeats nothing
		local bar = make(J.SkinnedBlock, 240, 20, J.TextureCache.createSolid(0x88000000))
		local list, n = frame(bar)
		check(n == 1 and list[1].tex == bar._texture and list[1].u0 == 0 and list[1].u1 == 1, "a solid bar")
	end,

	["bitmap text lays out the original's quads"] = function()
		setup()
		local BitmapText = J.BitmapText
		local Font = BitmapText.Font
		local font = Font.colorMarked(J.TextureCache.get("fonts/pixel_font.png"), 0x00000000, Font.LATIN_FULL)
		font.baseLine = 6
		font.tracking = -1
		compare(
			tagged({ "font" }, "pixelfont"),
			{ rec("font", "pixelfont", font.lineHeight, font.baseLine, font.tracking) },
			"pixelfont"
		)
		checkFilm("pixelfont", font)
		local got = {}
		local texts = {
			"0",
			"12",
			"999",
			"v4.0.3",
			"+5",
			"1/20",
			"",
			"?",
			"\u{E9}",
			"x y",
			"W!",
			"Hello World",
			"~\u{7F}",
		}
		for _, t in texts do
			local q = escape(t)
			local bt = make(BitmapText, t, font)
			bt:measure()
			table.insert(got, rec("btm " .. q, bt._width, bt._height))
			bt:updateVertices()
			table.insert(got, rec("btv " .. q, bt.realLength, bt._width, bt._height))
			for i = 0, bt.realLength - 1 do
				table.insert(got, rec("btq " .. q, i, quadOf(bt.quads, i * 16)))
			end
			bt.scale:set(2)
			table.insert(got, rec("btb " .. q, bt:baseLine()))
		end
		local gone = make(BitmapText, "abc", font)
		gone:text(nil)
		gone:updateVertices()
		table.insert(got, rec("btnull", gone.realLength, gone._width, gone._height, escape(gone:text() :: string)))
		compare(tagged({ "btm", "btv", "btq", "btb", "btnull" }), got, "bitmap text")

		local tex = J.TextureCache.get("interfaces/chrome.png")
		local fixed = make(Font, tex, 30, 16, "ABCDEFGHIJKLMNOP")
		compare(
			tagged({ "font" }, "fixed"),
			{ rec("font", "fixed", fixed.lineHeight, fixed.baseLine, fixed.tracking) },
			"fixed"
		)
		checkFilm("fixed", fixed)
		local fixed2 = make(Font, tex, 25, "abcdef")
		compare(
			tagged({ "font" }, "fixed2"),
			{ rec("font", "fixed2", fixed2.lineHeight, fixed2.baseLine, fixed2.tracking) },
			"fixed2"
		)
		checkFilm("fixed2", fixed2)
		check(font:get("\u{E9}") == font:get("?") and font:get("\u{E9}") ~= nil, "a char the font lacks is '?'")
	end,

	["bitmap text is one quad over its chars' pixels"] = function()
		setup()
		local BitmapText = J.BitmapText
		local Font = BitmapText.Font
		local font = Font.colorMarked(J.TextureCache.get("fonts/pixel_font.png"), 0x00000000, Font.LATIN_FULL)
		font.baseLine = 6
		font.tracking = -1
		local bitmap = font.texture._bitmap
		for _, t in { "Hello World", "1/20", "v4.0.3" } do
			local bt = make(BitmapText, t, font)
			local list, n = frame(bt)
			check(n == 1, t .. ": one quad, drew " .. n)
			local canvas = bt._canvas
			-- the chars over a pixel, in order, blended as GL blends them (SRC_ALPHA,
			-- ONE_MINUS_SRC_ALPHA, straight alpha)
			for py = 0, canvas.ph - 1 do
				for px = 0, canvas.pw - 1 do
					local want = { 0, 0, 0, 0 }
					for i = 0, bt.realLength - 1 do
						local o = i * 16
						local q = bt.quads
						local sx, sy = px + 0.5, py + 0.5
						if sx >= q[o] and sx < q[o + 8] and sy >= q[o + 1] and sy < q[o + 9] then
							local tx = math.floor(q[o + 2] * bitmap.width + (sx - q[o]))
							local ty = math.floor(q[o + 3] * bitmap.height + (sy - q[o + 1]))
							want = blend(want, rgba(texel(bitmap, tx, ty)))
						end
					end
					local got = rgba(J.QuadTexture.pixel(canvas, px, py))
					check(
						closeRgba(got, want),
						`{t}: pixel {px},{py} is {table.concat(got, ",")}, the chars give {table.concat(want, ",")}`
					)
				end
			end
			local version = list[1].tex._bitmap.version
			bt:text(t)
			frame(bt)
			check(list[1].tex._bitmap.version == version, t .. ": the same text is not painted again")
		end
	end,

	["rendered text measures and places glyphs as the original's"] = function()
		setup()
		local RenderedText = J.RenderedText
		-- the missing-glyph report: once per char, for the snowman pixel_font.ttf lacks
		local reports = {}
		local reportException = J.Game.reportException
		J.Game.reportException = function(tr: any)
			table.insert(reports, tostring(tr))
		end
		-- the oracle's groups: a word's line, its matrix, its glyph quads
		local want: { { any } } = {}
		for _, w in tagged({ "rtext", "rtm", "rtq", "rtnull" }) do
			local tag = string.match(w[1], "^(%S+)")
			if tag == "rtext" or tag == "rtnull" then
				table.insert(want, { line = w, quads = {} })
			elseif tag == "rtm" then
				want[#want].matrix = w
			else
				table.insert(want[#want].quads, { w[2], w[3], w[4], w[5], w[6] })
			end
		end
		local got: { { any } } = {}
		local function rendered(zoom: number, rt: any)
			local g: any = {
				line = rec(
					`rtext {zoom} {rt._size} {escape(rt:text())}`,
					rt._width,
					rt._height,
					rt.renderedHeight,
					rt.visible
				),
				quads = {},
			}
			rt.x = 10.25
			rt.y = -3.5
			rt.scale:set(f32(1 / zoom))
			rt:updateMatrix()
			local m = rt.matrix
			g.matrix = rec("rtm", m[0], m[5], m[12], m[13])
			if rt.font ~= nil then
				rt:_paint()
				for i = 1, rt._glyphCount do
					local q = rt._glyphs[i]
					table.insert(g.quads, { glyphOf(rt.font, q), q[0], q[1], q[8], q[9] })
				end
			end
			table.insert(got, g)
		end
		local texts = {
			"Hello",
			"World!",
			"",
			"Ab",
			"1234",
			"j",
			"_",
			"\u{401}\u{436}\u{E7}",
			"WWW",
			"(1/2)",
			"\u{2014}",
			"a\u{2603}",
		}
		for _, zoom in { 2, 3 } do
			for _, textSize in { 6, 9 } do
				for _, t in texts do
					rendered(zoom, make(RenderedText, t, textSize * zoom))
				end
			end
			local late = make(RenderedText, 7 * zoom)
			table.insert(got, {
				line = rec("rtnull", zoom, escape(late:text() or "null"), late._width, late._height, late.visible),
				quads = {},
			})
			late:text("Late")
			rendered(zoom, late)
			late:size(5 * zoom)
			rendered(zoom, late)
		end
		J.Game.reportException = reportException
		check(#reports == 1, #reports .. " reports of missing glyphs, the original made 1")
		for _, r in reports do
			check(string.find(r, "could not render \u{2603} from string: a\u{2603}", 1, true) ~= nil, "report: " .. r)
		end
		check(#got == #want, `{#got} words, the fixture has {#want}`)
		for i, w in want do
			local g = got[i]
			local what = w.line[1]
			compare({ w.line }, { g.line }, what)
			if w.matrix then
				compare({ w.matrix }, { g.matrix }, what .. " matrix", 1e-4)
			end
			-- libGDX draws page by page and the pages are not the original's (Fonts.luau): reading order
			local wq, gq = w.quads, {}
			for _, q in g.quads do
				local s = {}
				for k, v in q do
					s[k] = if k == 1 then tostring(v) else Jm.fstr(v)
				end
				table.insert(gq, s)
			end
			table.sort(wq, byPosition)
			table.sort(gq, byPosition)
			check(#wq == #gq, `{what}: {#gq} glyphs, the original {#wq}`)
			for k = 1, #wq do
				for j = 1, 5 do
					check(
						f32(tonumber(wq[k][j]) :: number) == f32(tonumber(gq[k][j]) :: number),
						`{what}: glyph {k} value {j} is {gq[k][j]}, the original {wq[k][j]}`
					)
				end
			end
		end
	end,

	["a rendered word is one quad of its glyphs' pixels"] = function()
		setup()
		for _, c in { { "Hello", 12 }, { "WWW", 27 }, { "(1/2)", 18 } } do
			local rt = make(J.RenderedText, c[1], c[2])
			local list, n = frame(rt)
			check(n == 1, c[1] .. ": one quad, drew " .. n)
			local canvas = rt._canvas
			local glyphs = rt._glyphs
			check(
				list[1].x0 == canvas.x0 and list[1].x1 == canvas.x0 + canvas.w,
				c[1] .. ": the quad covers the glyphs"
			)
			-- where one glyph alone covers a pixel, the pixel is the glyph's
			local alone = 0
			for py = 0, canvas.ph - 1 do
				for px = 0, canvas.pw - 1 do
					local sx, sy = canvas.x0 + px + 0.5, canvas.y0 + py + 0.5
					local hits, want = 0, 0
					for i = 1, rt._glyphCount do
						local q = glyphs[i]
						if sx >= q[0] and sx < q[8] and sy >= q[1] and sy < q[9] then
							hits += 1
							local page = q.page
							local tx = math.floor(q[2] * page.width + (sx - q[0]))
							local ty = math.floor(q[3] * page.height + (sy - q[1]))
							want = readu32(page.pixels, (ty * page.width + tx) * 4)
						end
					end
					if hits == 1 then
						alone += 1
						local got = J.QuadTexture.pixel(canvas, px, py)
						if bit32.rshift(want, 24) == 0 then
							want, got = 0, if bit32.rshift(got, 24) == 0 then 0 else got
						end
						check(got == want, `{c[1]}: pixel {px},{py} is {got}, its glyph has {want}`)
					end
				end
			end
			check(alone > 50, c[1] .. ": too few pixels checked")
			local version = list[1].tex._bitmap.version
			frame(rt)
			check(list[1].tex._bitmap.version == version, c[1] .. ": drawing again paints nothing")
			local width = rt._canvas.w
			rt:text(c[1] .. "!")
			frame(rt)
			check(rt._canvas.w > width, c[1] .. ": new text is painted again")
		end
	end,

	["tweeners end and snap on the original's updates"] = function()
		setup()
		local Visual, PointF = J.Visual, J.PointF
		local function run(name: string, t: any, values: () -> { any }, events: { [number]: () -> () }?)
			local completes = { 0 }
			t.listener = function()
				completes[1] += 1
			end
			local got = { rec("tweenstart", name, t.interval, values()) }
			for _, w in tagged({ "tweenev", "tween" }, name) do
				if w[1] == "tweenev" then
					(events :: any)[tonumber(w[3]) :: number]()
					table.insert(got, w)
				else
					J.Game.elapsed = float(w[4])
					t:update()
					table.insert(
						got,
						rec("tween", name, w[3], J.Game.elapsed, t.elapsed, values(), t.alive, t.exists, completes[1])
					)
				end
			end
			compare(tagged({ "tweenstart", "tweenev", "tween" }, name), got, "tween " .. name)
		end
		local v = make(Visual, 5, 7, 10, 10)
		run("pos", make(J.PosTweener, v, make(PointF, 100, -50), 0.5), function()
			return { v.x, v.y }
		end)
		local va = make(Visual, 0, 0, 4, 4)
		va.aa = f32(0.1)
		run("alpha", make(J.AlphaTweener, va, 0.25, 0.6), function()
			return { va:alpha(), va.am, va.aa }
		end)
		local vs = make(Visual, 0, 0, 4, 4)
		run("scale", make(J.ScaleTweener, vs, make(PointF, 2, 3), 0.25), function()
			return { vs.scale.x, vs.scale.y }
		end)
		local cam = make(J.Camera, 0, 0, 100, 100, 2)
		cam.scroll:set(3, 4)
		run("camera", make(J.CameraScrollTweener, cam, make(PointF, 40, 30), 1), function()
			return { cam.scroll.x, cam.scroll.y }
		end)
		local none = function()
			return { "-" }
		end
		run("delay", make(J.Delayer, 0.3), none)
		run("delay0", make(J.Delayer), none)
		run("frames", make(J.Delayer, 0.1), none)
		run("equal", make(J.Delayer, 0.625), none)
		local vt = make(Visual, 0, 0, 4, 4)
		local stopTrue = make(J.PosTweener, vt, make(PointF, 10, 10), 1)
		run("stoptrue", stopTrue, function()
			return { vt.x, vt.y }
		end, {
			[5] = function()
				stopTrue:stop(true)
			end,
		})
		local vf = make(Visual, 0, 0, 4, 4)
		local stopFalse = make(J.PosTweener, vf, make(PointF, 10, 10), 1)
		run("stopfalse", stopFalse, function()
			return { vf.x, vf.y }
		end, {
			[5] = function()
				stopFalse:stop(false)
			end,
		})
		J.Game.elapsed = 0
	end,

	["emitters emit and particles shrink as the original's, draw for draw"] = function()
		setup()
		local Emitter, Random, Game = J.Emitter, J.Random, J.Game
		local function run(name: string, seed: number, light: boolean, start: (any, any) -> ())
			local got = {}
			Random.pushGenerator(seed)
			local e = make(Emitter)
			local f = emitterFactory(name, light, got)
			start(e, f)
			table.insert(got, rec("emitstart", name, emitterState(e)))
			for _, w in tagged({ "emitev", "emit" }, name) do
				if w[1] == "emitev" then
					local ev = w[4] .. (if w[5] then " " .. w[5] else "")
					if ev == "off" then
						e.on = false
					elseif ev == "freeze 2" then
						Game.timeTotal = 2
						Emitter.freezeEmitters = true
					elseif ev == "freeze 0.5" then
						Game.timeTotal = f32(0.5)
					elseif ev == "thaw 0" then
						Emitter.freezeEmitters = false
						Game.timeTotal = 0
					elseif ev == "revive" then
						e.visible = false
						e.fillTarget = false
						e.autoKill = false
						e:revive()
						e:burst(f, 3)
					else
						error("unknown emitter event " .. ev)
					end
					table.insert(got, w)
				else
					local step = tonumber(w[3]) :: number
					f.step = step
					Game.elapsed = float(w[4])
					if e.exists and e.active then
						e:update()
					end
					table.insert(got, rec("emit", name, step, Game.elapsed, emitterState(e)))
					particles(name, step, e, got)
				end
			end
			Random.popGenerator()
			compare(tagged({ "emitstart", "emitx", "emitev", "emit", "emitp" }, name), got, "emitter " .. name)
		end
		run("pour", 101, false, function(e, f)
			e:pos(10, 20, 30, 40)
			e:pour(f, 0.05)
		end)
		run("burst", 102, true, function(e, f)
			e:pos(5.5, 6.25)
			e:burst(f, 6)
		end)
		run("start", 103, false, function(e, f)
			local target = make(J.Visual, 3, 4, 16, 12)
			target.scale:set(1.5, 2)
			e:pos(target, 1, 2, 3, 4)
			e.fillTarget = false
			e:start(f, 0.02, 9)
		end)
		run("target", 104, false, function(e, f)
			local target = make(J.Visual, -3, 4.5, 16, 12)
			target.scale:set(1.5, 2)
			e:pos(target)
			e:pour(f, 0.03)
		end)
		run("point", 105, false, function(e, f)
			e:pos(make(J.PointF, 7, 8))
			e:startDelayed(f, 0.1, 3, 0.05)
		end)
		run("frozen", 106, false, function(e, f)
			e:pos(0, 0, 10, 10)
			e:pour(f, 0.01)
		end)
		run("revive", 107, false, function(e, f)
			e:pos(1, 2, 3, 4)
			e:burst(f, 2)
		end)
		Game.elapsed = 0
		Game.timeTotal = 0
		Emitter.freezeEmitters = false
	end,

	["a light emitter draws its particles additively"] = function()
		setup()
		local scene = make(J.Scene)
		local e = make(J.Emitter)
		scene:add(e)
		local f = make(J.Emitter.Factory)
		f.emit = function(_, emitter: any, _index: number, x: number, y: number)
			emitter:recycle(J.PixelParticle):reset(x, y, 0xFFFFFF, 2, 1)
		end
		f.lightMode = function()
			return true
		end
		J.Random.pushGenerator(5)
		e:pos(3, 4)
		e:burst(f, 2)
		J.Game.elapsed = f32(0.01)
		e:update()
		J.Random.popGenerator()
		local list, n = frame(scene)
		check(n == 2 and list[1].light and list[2].light, "particles of a light emitter blend additively")
		check(not J.Blending.light, "normal blending after the emitter")
		J.Game.elapsed = 0
	end,

	["components build children first and lay out on every move"] = function()
		local Component = J.Component
		local Box = Class.new("test.noosa_leaves.Box", Component)
		function Box:init()
			Component.init(self)
			-- a field initializer of the subclass runs after createChildren, as in Java
			self.label = "set after"
		end
		function Box:createChildren()
			self.made = self.label == nil
			self.layouts = 0
		end
		function Box:layout()
			self.layouts += 1
		end
		local b = make(Box)
		check(b.made and b.label == "set after" and b.layouts == 0, "createChildren runs before the subclass's fields")
		check(b:setPos(2, 3) == b and b.layouts == 1, "setPos lays out")
		b:setSize(10, 4)
		b:setRect(1, 2, 3, 4)
		check(b.layouts == 3, "setSize and setRect lay out")
		check(b:left() == 1 and b:right() == 4 and b:top() == 2 and b:bottom() == 6, "edges")
		check(b:centerX() == 2.5 and b:centerY() == 4 and b:width() == 3 and b:height() == 4, "centre and size")
		check(
			b:inside(1, 2) and b:inside(3.9, 5.9) and not b:inside(4, 2) and not b:inside(1, 6),
			"inside is half-open"
		)
		local c = make(Box)
		c:fill(b)
		check(c.x == 1 and c.y == 2 and c._width == 3 and c._height == 4 and c.layouts == 1, "fill copies the box")
		check(Class.isA(b, J.Group), "a component is a group")
	end,
}
