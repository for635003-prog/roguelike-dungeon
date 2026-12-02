-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/ItemSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads are one method each, told apart by their arguments: the constructors (nothing, a
-- Heap, an Item, an image with an optional Glowing), link()/link(heap), drop()/drop(from),
-- view(item)/view(heap)/view(image, glowing), and frame(int image) beside Image's frame(RectF) and
-- frame(left, top, width, height). visible(boolean) shares its name with Gizmo's field `visible`,
-- which keeps it, so the method is `visible_` (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MovieClip = J.MovieClip
local ItemSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite", MovieClip)

ItemSprite.SIZE = 16

local DROP_INTERVAL = f32(0.4)

-- new ItemSprite(), (Heap heap), (Item item), (int image), (int image, Glowing glowing)
function ItemSprite:init(a: any?, glowing: any?)
	MovieClip.init(self, J.Assets.Sprites.ITEMS)

	self.heap = nil

	self.glowing = nil

	--FIXME: a lot of this emitter functionality isn't very well implemented.
	--right now I want to ship 0.3.0, but should refactor in the future.
	self.emitter = nil

	self.phase = 0
	self.glowUp = false

	self.dropInterval = 0

	--the amount the sprite is raised from flat when viewed in a raised perspective
	self.perspectiveRaise = f32(5 / 16) --5 pixels

	--the width and height of the shadow are a percentage of sprite size
	--offset is the number of pixels the shadow is moved down or up (handy for some animations)
	self.renderShadow = false
	self.shadowWidth = 1
	self.shadowHeight = f32(0.25)
	self.shadowOffset = f32(0.5)

	self.shadowMatrix = J.JArray.new(16, 0)

	if a == nil then
		self:view(J.ItemSpriteSheet.SOMETHING, nil)
	elseif type(a) == "number" then
		self:view(a, glowing)
	else
		self:view(a)
	end
end

-- link() and link(Heap heap)
function ItemSprite:link(heap: any?)
	if heap == nil then
		self:link(self.heap)
		return
	end
	self.heap = heap
	self:view(heap)
	self.renderShadow = true
	self.visible = heap.seen
	self:place(heap.pos)
end

function ItemSprite:revive()
	MovieClip.revive(self)

	self.speed:set(0)
	self.acc:set(0)
	self.dropInterval = 0

	self.heap = nil
	if self.emitter ~= nil then
		self.emitter:killAndErase()
		self.emitter = nil
	end
end

function ItemSprite:copy(other: any)
	MovieClip.copy(self, other)
	if Class.isA(other, ItemSprite) and other.glowing ~= nil then
		self:glow(other.glowing)
	end
end

-- visible(boolean value)
function ItemSprite:visible_(value: boolean)
	self.visible = value
	if self.emitter ~= nil and not self.visible then
		self.emitter:killAndErase()
		self.emitter = nil
	end
end

function ItemSprite:worldToCamera(cell: number): any
	local CharSprite = J.CharSprite
	local csize = CharSprite.tileSize()
	local width = J.Dungeon.level:width()
	local main = J.Camera.main

	return Class.make(
		J.PointF,
		CharSprite.align(main, f32(f32(f32((cell % width) + f32(0.5)) * csize) - f32(self:width() * f32(0.5)))),
		CharSprite.align(
			main,
			f32(
				f32(f32(f32((cell // width) + f32(1.0)) * csize) - f32(self:height()))
					- f32(csize * self.perspectiveRaise)
			)
		)
	)
end

function ItemSprite:place(p: number)
	if J.Dungeon.level ~= nil then
		self:point(self:worldToCamera(p))
		self.shadowOffset = f32(0.5)
	end
end

-- drop() and drop(int from)
function ItemSprite:drop(from: number?)
	if from ~= nil then
		if self.heap.pos == from then
			self:drop()
		else
			local px = self.x
			local py = self.y
			self:drop()

			self:place(from)

			self.speed:offset(f32(f32(px - self.x) / DROP_INTERVAL), f32(f32(py - self.y) / DROP_INTERVAL))
		end
		return
	end

	if self.heap:isEmpty() then
		return
	elseif self.heap:size() == 1 then
		-- normally this would happen for any heap, however this is not applied to heaps greater than 1 in size
		-- in order to preserve an amusing visual bug/feature that used to trigger for heaps with size > 1
		-- where as long as the player continually taps, the heap sails up into the air.
		self:place(self.heap.pos)
	end

	self.dropInterval = DROP_INTERVAL

	self.speed:set(0, -100)
	self.acc:set(0, f32(f32(-self.speed.y / DROP_INTERVAL) * 2))

	if self.heap ~= nil and self.heap.seen and Class.isA(self.heap:peek(), J.Gold) then
		J.CellEmitter.center(self.heap.pos):burst(J.Speck.factory(J.Speck.COIN), 5)
		J.Sample.INSTANCE:play(J.Assets.Sounds.GOLD, 1, 1, J.Random.Float(f32(0.9), f32(1.1)))
	end
end

-- view(Item item), view(Heap heap) and view(int image, Glowing glowing)
function ItemSprite:view(a: any, glowing: any?): any
	if type(a) == "number" then
		local image = a
		if self.emitter ~= nil then
			self.emitter:killAndErase()
		end
		self.emitter = nil
		self:frame(image)
		self:glow(glowing)
		return self
	elseif Class.isA(a, J.Heap) then
		local heap = a
		if heap:size() <= 0 or heap.items == nil then
			return self:view(0, nil)
		end

		local Type = J.Heap.Type
		local ItemSpriteSheet = J.ItemSpriteSheet
		local t = heap.type
		if t == Type.HEAP or t == Type.FOR_SALE then
			self:view(heap:peek())
		elseif t == Type.CHEST then
			self:view(ItemSpriteSheet.CHEST, nil)
		elseif t == Type.LOCKED_CHEST then
			self:view(ItemSpriteSheet.LOCKED_CHEST, nil)
		elseif t == Type.CRYSTAL_CHEST then
			self:view(ItemSpriteSheet.CRYSTAL_CHEST, nil)
		elseif t == Type.TOMB then
			self:view(ItemSpriteSheet.TOMB, nil)
		elseif t == Type.SKELETON then
			self:view(ItemSpriteSheet.BONES, nil)
		elseif t == Type.REMAINS then
			self:view(ItemSpriteSheet.REMAINS, nil)
		else
			self:view(0, nil)
		end
		self:alpha(if heap.hidden then f32(0.1) else 1)
		return self
	end

	local item = a
	self:view(item:image(), item:glowing())
	local emitter = item:emitter()
	if emitter ~= nil and self.parent ~= nil then
		emitter:pos(self)
		self.parent:add(emitter)
		self.emitter = emitter
	end
	return self
end

-- frame(int image); frame(RectF) and frame(left, top, width, height) are Image's
function ItemSprite:frame(a: any?, ...: any): any
	if type(a) ~= "number" or select("#", ...) > 0 then
		return MovieClip.frame(self, a, ...)
	end
	local image = a
	local ItemSpriteSheet = J.ItemSpriteSheet
	self:frame(ItemSpriteSheet.film:get(image))

	local height = ItemSpriteSheet.film:height(image)
	--adds extra raise to very short items, so they are visible
	if height < 8 then
		self.perspectiveRaise = f32((5 + 8 - height) / 16)
	end
	return nil
end

function ItemSprite:glow(glowing: any?)
	self.glowing = glowing
	if glowing == nil then
		self:resetColor()
	end
end

function ItemSprite:kill()
	MovieClip.kill(self)
	if self.emitter ~= nil then
		self.emitter.on = false
		self.emitter.autoKill = true
	end
	self.emitter = nil
end

function ItemSprite:updateMatrix()
	MovieClip.updateMatrix(self)
	local Matrix = J.Matrix
	local shadowMatrix = self.shadowMatrix
	Matrix.copy(self.matrix, shadowMatrix)
	Matrix.translate(
		shadowMatrix,
		f32(f32(self:width() * f32(1 - self.shadowWidth)) / 2),
		f32(f32(self:height() * f32(1 - self.shadowHeight)) + self.shadowOffset)
	)
	Matrix.scale(shadowMatrix, self.shadowWidth, self.shadowHeight)
end

-- draw(): the shadow pass, then the sprite. The port's Image keeps no vertex buffer, so only the
-- texture is checked.
function ItemSprite:draw()
	if self._texture == nil then
		return
	end

	if self.renderShadow then
		local script = J.NoosaScript.get()

		self._texture:bind()

		script:camera(self:camera())

		self:updateMatrix()

		script:model(self.shadowMatrix)
		script:lighting(0, 0, 0, f32(self.am * f32(0.6)), 0, 0, 0, f32(self.aa * f32(0.6)))

		script:drawQuad(self._texture, self.vertices)
	end

	MovieClip.draw(self)
end

function ItemSprite:update()
	MovieClip.update(self)

	self.visible = (self.heap == nil or self.heap.seen)

	if self.emitter ~= nil then
		self.emitter.visible = self.visible
	end

	local elapsed = J.Game.elapsed
	if self.dropInterval > 0 then
		self.shadowOffset = f32(self.shadowOffset - f32(f32(self.speed.y * elapsed) * f32(0.8)))

		self.dropInterval = f32(self.dropInterval - elapsed)
		if self.dropInterval <= 0 then
			self.speed:set(0)
			self.acc:set(0)
			self.shadowOffset = f32(0.25)
			self:place(self.heap.pos)

			if self.visible then
				local level = J.Dungeon.level
				local Terrain = J.Terrain
				local Sounds = J.Assets.Sounds
				local Random = J.Random
				local pos = self.heap.pos
				if level.water[pos] then
					J.GameScene.ripple(pos)
				end
				-- the original's last two branches are the same
				-- selene: allow(if_same_then_else)
				if level.water[pos] then
					J.Sample.INSTANCE:play(Sounds.WATER, f32(0.8), Random.Float(1, f32(1.45)))
				elseif level.map[pos] == Terrain.EMPTY_SP then
					J.Sample.INSTANCE:play(Sounds.STURDY, f32(0.8), Random.Float(f32(1.16), f32(1.25)))
				elseif
					level.map[pos] == Terrain.GRASS
					or level.map[pos] == Terrain.EMBERS
					or level.map[pos] == Terrain.FURROWED_GRASS
				then
					J.Sample.INSTANCE:play(Sounds.GRASS, f32(0.8), Random.Float(f32(1.16), f32(1.25)))
				elseif level.map[pos] == Terrain.HIGH_GRASS then
					J.Sample.INSTANCE:play(Sounds.STEP, f32(0.8), Random.Float(f32(1.16), f32(1.25)))
				else
					J.Sample.INSTANCE:play(Sounds.STEP, f32(0.8), Random.Float(f32(1.16), f32(1.25)))
				end
			end
		end
	end

	local glowing = self.glowing
	if self.visible and glowing ~= nil then
		local flipped = false
		if self.glowUp then
			self.phase = f32(self.phase + elapsed)
			if self.phase > glowing.period then
				self.glowUp = false
				self.phase = glowing.period
				flipped = true
			end
		end
		if not flipped and not self.glowUp then
			self.phase = f32(self.phase - elapsed)
			if self.phase < 0 then
				self.glowUp = true
				self.phase = 0
			end
		end

		local value = f32(f32(self.phase / glowing.period) * f32(0.6))

		local m = f32(1 - value)
		self.rm, self.gm, self.bm = m, m, m
		self.ra = f32(glowing.red * value)
		self.ga = f32(glowing.green * value)
		self.ba = f32(glowing.blue * value)
	end
end

function ItemSprite.pick(index: number, x: number, y: number): number
	local tx = J.TextureCache.get(J.Assets.Sprites.ITEMS)
	local rows = tx.width // ItemSprite.SIZE
	local row = index // rows
	local col = index % rows
	return tx:getPixel(col * ItemSprite.SIZE + x, row * ItemSprite.SIZE + y)
end

-- ---------- ItemSprite.Glowing ----------

local Glowing = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite$Glowing")
ItemSprite.Glowing = Glowing

-- new Glowing(int color) and new Glowing(int color, float period)
function Glowing:init(color: number, period: number?)
	self.color = color

	self.red = f32(Jm.i32(bit32.arshift(color % 4294967296, 16)) / 255)
	self.green = f32(bit32.band(bit32.rshift(color % 4294967296, 8), 0xFF) / 255)
	self.blue = f32(bit32.band(color % 4294967296, 0xFF) / 255)

	self.period = f32(period or 1)
end

return ItemSprite
