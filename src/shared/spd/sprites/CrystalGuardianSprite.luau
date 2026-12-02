-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/CrystalGuardianSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `crumple` shares its name with the method crumple(), so it is `_crumple`
-- (docs/PORTING.md section 9). The nested Blue, Green and Red differ only in their texture offset
-- and blood, so one local function makes the three.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local CrystalGuardianSprite =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.CrystalGuardianSprite", MobSprite)

local Animation = J.MovieClip.Animation

function CrystalGuardianSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.CRYSTAL_GUARDIAN)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 15)

	local c = self:texOffset()

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 0 + c, 0 + c, 0 + c, 0 + c, 0 + c, 1 + c, 1 + c)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 2 + c, 3 + c, 4 + c, 5 + c, 6 + c, 7 + c)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 8 + c, 9 + c, 10 + c)

	self._die = Class.make(Animation, 5, false)
	self._die:frames(frames, 11 + c, 12 + c, 13 + c, 14 + c, 15 + c, 15 + c)

	self._crumple = self._die:clone()

	--this is temporary, as ideally the sprite itself should be scaled to 15x19 or so
	self.scale:set(f32(1.25))

	self:play(self._idle)
end

function CrystalGuardianSprite:blood(): number
	return 0xFF8EE3FF
end

function CrystalGuardianSprite:crumple()
	self:play(self._crumple)
end

function CrystalGuardianSprite:endCrumple()
	if self.curAnim == self._crumple then
		self:idle()
	end
end

function CrystalGuardianSprite:link(ch: any)
	MobSprite.link(self, ch)
	if Class.isA(ch, J.CrystalGuardian) and ch:recovering() then
		self:crumple()
	end
end

-- abstract
function CrystalGuardianSprite:texOffset(): number
	error("CrystalGuardianSprite.texOffset is abstract", 2)
end

-- ---------- CrystalGuardianSprite.Blue, Green, Red ----------

local function variant(name: string, offset: number, blood: number): any
	local cls = Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.sprites.CrystalGuardianSprite$" .. name,
		CrystalGuardianSprite
	)
	function cls:texOffset(): number
		return offset
	end
	function cls:blood(): number
		return blood
	end
	CrystalGuardianSprite[name] = cls
	return cls
end

variant("Blue", 0, 0xFF8EE3FF)
variant("Green", 21, 0xFF85FFC8)
variant("Red", 42, 0xFFFFBB33)

return CrystalGuardianSprite
