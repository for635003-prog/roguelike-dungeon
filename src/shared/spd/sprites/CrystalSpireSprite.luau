-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/CrystalSpireSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested Blue, Green and Red differ only in their texture offset and blood, so one local
-- function makes the three.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local CrystalSpireSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.CrystalSpireSprite", MobSprite)

local Animation = J.MovieClip.Animation

function CrystalSpireSprite:init()
	MobSprite.init(self)

	self.wasVisible = false

	self:texture(J.Assets.Sprites.CRYSTAL_SPIRE)

	local frames = Class.make(J.TextureFilm, self._texture, 29, 40)

	local c = self:texOffset()

	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(frames, 0 + c)

	self.run = self._idle:clone()
	self._attack = self._idle:clone()
	self._zap = self._idle:clone()

	self._die = Class.make(Animation, 1, false)
	self._die:frames(frames, 4 + c)

	self:play(self._idle)
end

function CrystalSpireSprite:blood(): number
	return 0xFF8EE3FF
end

function CrystalSpireSprite:updateIdle()
	local hpPercent = 1
	if self.ch ~= nil then
		hpPercent = f32(self.ch.HP / self.ch.HT)
	end

	local frames = Class.make(J.TextureFilm, self._texture, 29, 40)

	if hpPercent > f32(0.9) then
		self._idle:frames(frames, 0 + self:texOffset())
	elseif hpPercent > f32(0.67) then
		self._idle:frames(frames, 1 + self:texOffset())
	elseif hpPercent > f32(0.33) then
		self._idle:frames(frames, 2 + self:texOffset())
	else
		self._idle:frames(frames, 3 + self:texOffset())
	end
	self:play(self._idle, true)
	self.run = self._idle:clone()
	self._attack = self._idle:clone()
	self._zap = self._idle:clone()
end

function CrystalSpireSprite:link(ch: any)
	MobSprite.link(self, ch)
	self:updateIdle()
end

function CrystalSpireSprite:update()
	MobSprite.update(self)

	local ch = self.ch
	if self.curAnim ~= self._die and ch ~= nil and self.visible ~= self.wasVisible then
		local Dungeon = J.Dungeon
		local walls = J.DungeonWallsTilemap.skipCells
		local raised = J.RaisedTerrainTilemap.skipCells
		if self.visible then
			walls:add(ch.pos - 2 * Dungeon.level:width())
			walls:add(ch.pos - Dungeon.level:width())
			raised:add(ch.pos - 2 * Dungeon.level:width())
			raised:add(ch.pos - Dungeon.level:width())
		else
			walls:remove(ch.pos - 2 * Dungeon.level:width())
			walls:remove(ch.pos - Dungeon.level:width())
			raised:remove(ch.pos - 2 * Dungeon.level:width())
			raised:remove(ch.pos - Dungeon.level:width())
		end
		local GameScene = J.GameScene
		GameScene.updateMap(ch.pos - 2 * Dungeon.level:width())
		GameScene.updateMap(ch.pos - Dungeon.level:width())
		self.wasVisible = self.visible
	end
end

function CrystalSpireSprite:die()
	MobSprite.die(self)
	J.Splash.around(self, self:blood(), 100)
	local ch = self.ch
	if ch ~= nil and self.visible then
		local Dungeon = J.Dungeon
		local walls = J.DungeonWallsTilemap.skipCells
		walls:remove(ch.pos - 2 * Dungeon.level:width())
		walls:remove(ch.pos - Dungeon.level:width())
		local GameScene = J.GameScene
		GameScene.updateMap(ch.pos - 2 * Dungeon.level:width())
		GameScene.updateMap(ch.pos - Dungeon.level:width())
	end
end

function CrystalSpireSprite:turnTo(_from: number, _to: number)
	--do nothing
end

-- abstract
function CrystalSpireSprite:texOffset(): number
	error("CrystalSpireSprite.texOffset is abstract", 2)
end

-- ---------- CrystalSpireSprite.Blue, Green, Red ----------

local function variant(name: string, offset: number, blood: number): any
	local cls =
		Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.CrystalSpireSprite$" .. name, CrystalSpireSprite)
	function cls:texOffset(): number
		return offset
	end
	function cls:blood(): number
		return blood
	end
	CrystalSpireSprite[name] = cls
	return cls
end

variant("Blue", 0, 0xFF8EE3FF)
variant("Green", 8, 0xFF85FFC8)
variant("Red", 16, 0xFFFFBB33)

return CrystalSpireSprite
