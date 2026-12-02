-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/CrystalWispSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private field `light` (the wisp's own TorchHalo) hides CharSprite's `light` (the ILLUMINATED
-- halo); one table cannot hold both, so the wisp's is `light_` (docs/PORTING.md section 9).
-- Float.isNaN(baseY) is `baseY ~= baseY`. The nested Blue, Green and Red differ only in their
-- texture offset and blood.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local CrystalWispSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.CrystalWispSprite", MobSprite)

local Animation = J.MovieClip.Animation

function CrystalWispSprite:init()
	MobSprite.init(self)

	self.light_ = nil

	self.baseY = 0 / 0 -- Float.NaN

	local c = self:texOffset()

	self:texture(J.Assets.Sprites.CRYSTAL_WISP)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 14)

	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(frames, c + 0)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, c + 0, c + 0, c + 0, c + 1)

	self._attack = Class.make(Animation, 16, false)
	self._attack:frames(frames, c + 2, c + 3, c + 4, c + 5)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 15, false)
	self._die:frames(frames, c + 6, c + 7, c + 8, c + 9, c + 10, c + 11, c + 12, c + 11)

	self:play(self._idle)
end

function CrystalWispSprite:blood(): number
	return 0xFF66B3FF
end

-- parent.add(new AlphaTweener(light, 1f, 0.2f){ onComplete })
local function lightUp(self: any, onComplete: (parent: any) -> ())
	local tweener = Class.make(J.AlphaTweener, self.light_, 1, f32(0.2))
	tweener.onComplete = function(t: any)
		-- `parent` is the tweener's own: an anonymous class finds its inherited field first
		onComplete(t.parent)
	end
	self.parent:add(tweener)
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function CrystalWispSprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	MobSprite.zap(self, cell)
	lightUp(self, function(parent: any)
		self.light_:alpha(f32(0.3))
		self.ch:onZapComplete()
		local ray = Class.make(J.Beam.LightRay, self:center(), J.CharSprite.raisedTileCenterToWorld(cell))
		J.Sample.INSTANCE:play(J.Assets.Sounds.RAY)
		ray:hardlight(bit32.band(self:blood(), 0x00FFFFFF))
		parent:add(ray)
	end)
end

-- attack(int cell); attack(cell, callback) is CharSprite's
function CrystalWispSprite:attack(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.attack(self, cell, ...)
		return
	end
	MobSprite.attack(self, cell)
	lightUp(self, function()
		self.light_:alpha(f32(0.3))
	end)
end

function CrystalWispSprite:link(ch: any)
	MobSprite.link(self, ch)
	self.light_ = Class.make(J.TorchHalo, self)
	self.light_:hardlight(bit32.band(self:blood(), 0x00FFFFFF))
	self.light_:alpha(f32(0.3))
	self.light_:radius(10)

	J.GameScene.effect(self.light_)
end

function CrystalWispSprite:die()
	MobSprite.die(self)
	if self.light_ ~= nil then
		self.light_:putOut()
	end
end

function CrystalWispSprite:kill()
	MobSprite.kill(self)
	if self.light_ ~= nil then
		self.light_:killAndErase()
	end
end

function CrystalWispSprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()
	end
	MobSprite.onComplete(self, anim)
end

function CrystalWispSprite:place(cell: number)
	MobSprite.place(self, cell)
	self.baseY = self.y
end

-- point(PointF p); point() with no argument is Visual's
function CrystalWispSprite:point(p: any?): any
	if p == nil then
		return MobSprite.point(self)
	end
	MobSprite.point(self, p)
	self.baseY = self.y
	return p
end

function CrystalWispSprite:update()
	MobSprite.update(self)

	if not self.paused and self.curAnim ~= self._die then
		if self.baseY ~= self.baseY then
			self.baseY = self.y
		end
		local s = math.abs(f32(math.sin(J.Game.timeTotal)))
		self.y = f32(self.baseY + s)
		self.shadowOffset = f32(f32(0.25) - f32(f32(0.8) * s))
	end

	if self.light_ ~= nil then
		self.light_.visible = self.visible
		self.light_:point(self:center())
	end
end

function CrystalWispSprite:turnTo(_from: number, _to: number)
	--do nothing
end

-- abstract
function CrystalWispSprite:texOffset(): number
	error("CrystalWispSprite.texOffset is abstract", 2)
end

-- ---------- CrystalWispSprite.Blue, Green, Red ----------

local function variant(name: string, offset: number, blood: number): any
	local cls =
		Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.CrystalWispSprite$" .. name, CrystalWispSprite)
	function cls:texOffset(): number
		return offset
	end
	function cls:blood(): number
		return blood
	end
	CrystalWispSprite[name] = cls
	return cls
end

variant("Blue", 0, 0xFF66B3FF)
variant("Green", 13, 0xFF2EE62E)
variant("Red", 26, 0xFFFF7F00)

return CrystalWispSprite
