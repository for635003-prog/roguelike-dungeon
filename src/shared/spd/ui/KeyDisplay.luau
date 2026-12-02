-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/KeyDisplay.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The keys are a quad set drawn from the menu button texture. As NinePatch and BitmapText do
-- (docs/PORTING.md section 9), the quads are built as the original builds them (`quads`, a
-- FloatBuffer of `quadCount` quads here a 0-based float array) and painted into a texture of their
-- own when they change. The static `keyMap` (a LinkedHashMap keyed by key classes) is made on
-- first use, in the original's put order. `synchronized` disappears.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Visual = J.Visual
local KeyDisplay = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.KeyDisplay", Visual)

--mapping of key types to slots in the array, 0 is reserved for black (missed) keys
--this also determines the order these keys will appear (lower first)
--and the order they will be truncated if there is no space (higher first, larger counts first)
local keyMap: any = nil
local function getKeyMap(): any
	if keyMap == nil then
		keyMap = Class.make(J.LinkedHashMap)
		keyMap:put(J.WornKey, 1)
		keyMap:put(J.CrystalKey, 2)
		keyMap:put(J.GoldenKey, 3)
		keyMap:put(J.IronKey, 4)
	end
	return keyMap
end
KeyDisplay.keyMap = getKeyMap

function KeyDisplay:init()
	Visual.init(self, 0, 0, 0, 0)
	self.vertices = J.JArray.new(16, 0)
	self.quads = J.JArray.new(0, 0)
	self.quadCount = 0
	self.tx = J.TextureCache.get(J.Assets.Interfaces.MENU_BTN)
	self.dirty = true
	self.keys = nil
	self.totalKeys = 0
	-- the painted quads (the original's vertex buffer)
	self._canvas = J.QuadTexture.new()
end

function KeyDisplay:updateKeys()
	local Dungeon, Notes = J.Dungeon, J.Notes
	local map = getKeyMap()
	self.keys = J.JArray.new(map:size() + 1, 0)
	local keys = self.keys

	for _, rec in Notes.getRecords(Notes.KeyRecord) do
		if rec:depth() < Dungeon.depth then
			--only ever 1 black key
			keys[0] = 1
		elseif rec:depth() == Dungeon.depth and Dungeon.branch == 0 then
			local idx = map:get(rec:type())
			keys[idx] += rec:quantity()
		end
	end

	self.totalKeys = 0
	for i = 0, keys.length - 1 do
		self.totalKeys += keys[i]
	end
	self.dirty = true
end

function KeyDisplay:keyCount(): number
	return self.totalKeys
end

function KeyDisplay:draw()
	Visual.draw(self)

	if self.dirty then
		self:updateVertices()
		self:_paint()
	end

	local script = J.NoosaScript.get()

	self.tx:bind()

	script:camera(self:camera())

	script:model(self.matrix)
	script:lighting(self.rm, self.gm, self.bm, self.am, self.ra, self.ga, self.ba, self.aa)

	J.QuadTexture.draw(self._canvas, script)
end

function KeyDisplay:updateVertices()
	local Jm = J.Jm
	local width, height = self._width, self._height
	local keys = self.keys
	local map = getKeyMap()

	--assumes shorter key sprite
	local maxRows = Jm.idiv(Jm.toInt(height + 1), 5)

	--1 pixel of padding between each key
	local maxPerRow = Jm.idiv(Jm.toInt(width + 1), 4)

	local maxKeys = maxPerRow * maxRows

	while self.totalKeys > maxKeys do
		local mostType = nil
		local mostNum = 0
		for _, k in map:keySet() do
			if keys[map:get(k)] >= mostNum then
				mostType = k
				mostNum = keys[map:get(k)]
			end
		end
		keys[map:get(mostType)] -= 1
		self.totalKeys -= 1
	end

	local totalKeys = self.totalKeys
	local rows = Jm.toInt(math.ceil(f32(totalKeys / maxPerRow)))

	local shortKeys = (rows * 8) > height

	local left
	if totalKeys > maxPerRow then
		left = 0
	else
		left = f32((width + 1 - (totalKeys * 4)) / 2)
	end
	local top = f32((height + 1 - (rows * (if shortKeys then 5 else 8))) / 2)
	local quads = J.JArray.new(totalKeys * 16, 0)
	local vertices = self.vertices
	local tx = self.tx
	for i = 0, totalKeys - 1 do
		local keyIdx = 0

		if i == 0 and keys[0] > 0 then
			--black key
			keyIdx = 0
		else
			for j = 1, keys.length - 1 do
				if keys[j] > 0 then
					keys[j] -= 1
					keyIdx = j
					break
				end
			end
		end

		--texture coordinates
		local r = tx:uvRect(43 + 3 * keyIdx, if shortKeys then 8 else 0, 46 + 3 * keyIdx, if shortKeys then 12 else 7)

		vertices[2] = r.left
		vertices[3] = r.top

		vertices[6] = r.right
		vertices[7] = r.top

		vertices[10] = r.right
		vertices[11] = r.bottom

		vertices[14] = r.left
		vertices[15] = r.bottom

		--screen coordinates
		vertices[0] = left
		vertices[1] = top

		vertices[4] = left + 3
		vertices[5] = top

		vertices[8] = left + 3
		vertices[9] = top + (if shortKeys then 4 else 7)

		vertices[12] = left
		vertices[13] = top + (if shortKeys then 4 else 7)

		for k = 0, 15 do
			quads[i * 16 + k] = vertices[k]
		end

		--move to the right for more keys, drop down if the row is done
		left += 4
		if left + 3 > width then
			left = 0
			top += (if shortKeys then 5 else 8)
		end
	end
	self.quads = quads
	self.quadCount = totalKeys

	self.dirty = false
end

-- Where the original uploads the quads to its vertex buffer: paints the keys.
function KeyDisplay:_paint()
	local QuadTexture = J.QuadTexture
	local canvas = self._canvas
	local q = self.quads
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for i = 0, self.quadCount - 1 do
		local o = i * 16
		x0 = math.min(x0, q[o], q[o + 8])
		x1 = math.max(x1, q[o], q[o + 8])
		y0 = math.min(y0, q[o + 1], q[o + 9])
		y1 = math.max(y1, q[o + 1], q[o + 9])
	end
	if self.quadCount == 0 then
		x0, y0, x1, y1 = 0, 0, 0, 0
	end
	local tx = self.tx
	QuadTexture.start(canvas, x0, y0, x1, y1, tx.fModeMax == J.SmartTexture.LINEAR)
	local src = QuadTexture.ofTexture(tx)
	for i = 0, self.quadCount - 1 do
		local o = i * 16
		QuadTexture.quad(canvas, src, q[o], q[o + 1], q[o + 8], q[o + 9], q[o + 2], q[o + 3], q[o + 10], q[o + 11])
	end
	QuadTexture.finish(canvas)
end

function KeyDisplay:destroy()
	Visual.destroy(self)
	J.QuadTexture.release(self._canvas)
end

return KeyDisplay
