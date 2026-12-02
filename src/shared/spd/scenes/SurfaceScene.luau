-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/SurfaceScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The victory screen on the surface. The private static nested classes Sky, Cloud, Avatar, Pet and
-- GrassPatch are fields of this module. The calendar is java/GregorianCalendar.luau. Sky draws its
-- gradient through NoosaScript as the original does (its FloatBuffer is a JArray of 16 floats);
-- GrassPatch skews its matrix with glwrap's Matrix. The anonymous PointerArea and RedButton are
-- objects of their classes with their overrides assigned. Image's field `texture` is `_texture`,
-- Visual's `width`/`height` are `_width`/`_height`. Pet's onComplete(Animation) keeps CharSprite's
-- onComplete(Tweener), the other overload of the same Luau method.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local SurfaceScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.SurfaceScene", PixelScene)

local P = "com.shatteredpixel.shatteredpixeldungeon.scenes.SurfaceScene$"

local FRAME_WIDTH = 88
local FRAME_HEIGHT = 125

local FRAME_MARGIN_TOP = 9
local FRAME_MARGIN_X = 4

local BUTTON_HEIGHT = 20

local SKY_WIDTH = 80
local SKY_HEIGHT = 112

local NSTARS = 100
local NCLOUDS = 5

local Visual, Image = J.Visual, J.Image
local Sky = Class.new(P .. "Sky", Visual)
SurfaceScene.Sky = Sky
local Cloud = Class.new(P .. "Cloud", Image)
SurfaceScene.Cloud = Cloud
local Avatar = Class.new(P .. "Avatar", Image)
SurfaceScene.Avatar = Avatar
local Pet = Class.new(P .. "Pet", J.RatSprite)
SurfaceScene.Pet = Pet
local GrassPatch = Class.new(P .. "GrassPatch", Image)
SurfaceScene.GrassPatch = GrassPatch

function SurfaceScene:init()
	PixelScene.init(self)
	self.rats = nil
	self.viewport = nil
	self.ratJumpTimer = f32(0.02)
end

function SurfaceScene:create()
	PixelScene.create(self)

	local Assets, Camera, Dungeon, Random = J.Assets, J.Camera, J.Dungeon, J.Random
	local align = PixelScene.align

	J.Music.INSTANCE:playTracks(J.JArray.of(Assets.Music.THEME_2, Assets.Music.THEME_1), J.JArray.of(1, 1), false)

	PixelScene.uiCamera.visible = false

	local w = Camera.main.width
	local h = Camera.main.height

	local insets = self:getCommonInsets()

	local BG = Class.make(J.TitleBackground, w, h)
	self:add(BG)

	w = Jm.toInt(w - (insets.left + insets.right))
	h = Jm.toInt(h - (insets.top + insets.bottom))

	local vx = align(f32(insets.left + f32((w - SKY_WIDTH) / 2)))
	local vy = align(f32(insets.top + f32((h - SKY_HEIGHT - BUTTON_HEIGHT) / 2)))

	local s = Camera.main:cameraToScreen(vx, vy)
	self.viewport = Class.make(Camera, s.x, s.y, SKY_WIDTH, SKY_HEIGHT, PixelScene.defaultZoom)
	Camera.add(self.viewport)

	local window = Class.make(J.Group)
	window._camera = self.viewport
	self:add(window)

	local Calendar = J.GregorianCalendar
	local cal = Calendar.getInstance()
	local dayTime = cal:get(Calendar.HOUR_OF_DAY) >= 8 and cal:get(Calendar.HOUR_OF_DAY) <= 19

	local sky = Class.make(Sky, dayTime)
	sky.scale:set(SKY_WIDTH, SKY_HEIGHT)
	window:add(sky)

	if not dayTime then
		for _ = 0, NSTARS - 1 do
			local size = Random.Float()
			local star = Class.make(J.ColorBlock, size, size, 0xFFFFFFFF)
			star.x = f32(Random.Float(SKY_WIDTH) - f32(size / 2))
			star.y = f32(Random.Float(SKY_HEIGHT) - f32(size / 2))
			star.am = f32(size * f32(1 - f32(star.y / SKY_HEIGHT)))
			window:add(star)
		end
	end

	local range = SKY_HEIGHT * 2 // 3
	for i = 0, NCLOUDS - 1 do
		local cloud = Class.make(
			Cloud,
			f32(f32((NCLOUDS - 1 - i) * f32(range / NCLOUDS)) + Random.Float(f32(range / NCLOUDS))),
			dayTime
		)
		window:add(cloud)
	end

	local nPatches = Jm.toInt(f32(sky:width() / GrassPatch.WIDTH) + 1)

	for i = 0, nPatches * 4 - 1 do
		local patch = Class.make(GrassPatch, f32(f32((i - f32(0.75)) * GrassPatch.WIDTH) / 4), SKY_HEIGHT + 1, dayTime)
		patch:brightness(if dayTime then f32(0.7) else f32(0.4))
		window:add(patch)
	end

	local a = Class.make(Avatar, Dungeon.hero.heroClass)
	-- Removing semitransparent contour
	a.am = 2
	a.aa = -1
	a.x = f32((SKY_WIDTH - a._width) / 2)
	a.y = f32(SKY_HEIGHT - a._height)
	align(a)

	if Class.isA(Dungeon.hero.armorAbility, J.Ratmogrify) then
		self.rats = J.JArray.new(30, nil)
		for i = 0, self.rats.length - 1 do
			local pet = Class.make(Pet)
			pet.rm, pet.gm, pet.bm = f32(1.2), f32(1.2), f32(1.2)
			pet.x = Random.Int(SKY_WIDTH) - 10
			pet.y = f32(SKY_HEIGHT - pet._height)
			window:add(pet)
			self.rats[i] = pet
			if dayTime then
				pet:brightness(f32(1.2))
			end
		end
	end

	local pet = Class.make(Pet)
	pet.rm, pet.gm, pet.bm = f32(1.2), f32(1.2), f32(1.2)
	pet.x = SKY_WIDTH // 2 + 2
	pet.y = f32(SKY_HEIGHT - pet._height)
	align(pet)

	--allies. Attempts to pick highest level, but prefers rose > earth > ward.
	--Rose level is halved because it's easier to upgrade
	local allySprite = nil

	--picks the highest between ghost's weapon, armor, and rose level/2
	local belongings = Dungeon.hero.belongings
	local roseLevel = 0
	local rose = belongings:getItem(J.DriedRose)
	if rose ~= nil then
		roseLevel = Jm.idiv(rose:level(), 2)
		if rose:ghostWeapon() ~= nil then
			roseLevel = math.max(roseLevel, rose:ghostWeapon():level())
		end
		if rose:ghostArmor() ~= nil then
			roseLevel = math.max(roseLevel, rose:ghostArmor():level())
		end
	end

	local WandOfLivingEarth, WandOfWarding = J.WandOfLivingEarth, J.WandOfWarding
	local earthLevel = if belongings:getItem(WandOfLivingEarth) == nil
		then 0
		else belongings:getItem(WandOfLivingEarth):level()
	local wardLevel = if belongings:getItem(WandOfWarding) == nil then 0 else belongings:getItem(WandOfWarding):level()

	local staff = belongings:getItem(J.MagesStaff)
	if staff ~= nil then
		if staff:wandClass() == WandOfLivingEarth then
			earthLevel = math.max(earthLevel, staff:level())
		elseif staff:wandClass() == WandOfWarding then
			wardLevel = math.max(wardLevel, staff:level())
		end
	end

	if roseLevel >= 3 and roseLevel >= earthLevel and roseLevel >= wardLevel then
		allySprite = Class.make(J.GhostSprite)
		if dayTime then
			allySprite:alpha(f32(0.4))
		end
	elseif earthLevel >= 3 and earthLevel >= wardLevel then
		allySprite = Class.make(J.EarthGuardianSprite)
	elseif wardLevel >= 3 then
		allySprite = Class.make(J.WardSprite)
		allySprite:updateTier(math.min(wardLevel + 2, 6))
	end

	if allySprite ~= nil then
		allySprite:add(J.CharSprite.State.PARALYSED)
		allySprite.scale = Class.make(J.PointF, 2, 2)
		allySprite.x = f32(a.x - f32(allySprite:width() * f32(0.75)))
		allySprite.y = f32(SKY_HEIGHT - allySprite:height())
		align(allySprite)
		window:add(allySprite)
	end

	if belongings:getItem(J.RemainsItem) ~= nil then
		local grave = Class.make(Image, Assets.Interfaces.SURFACE, 88, 74, 16, 22)

		grave.x = f32(f32(a.x + a:width()) + 10)
		grave.y = f32(f32(a.y + a:height()) - grave:height())
		window:add(grave)
	end

	window:add(a)
	window:add(pet)

	local area = Class.make(J.PointerArea, sky)
	area.onClick = function(_area: any, _event: any)
		pet:jump()
	end
	window:add(area)

	for i = 0, nPatches - 1 do
		local patch = Class.make(GrassPatch, f32((i - f32(0.5)) * GrassPatch.WIDTH), SKY_HEIGHT, dayTime)
		patch:brightness(if dayTime then 1 else f32(0.8))
		window:add(patch)
	end

	local frame = Class.make(Image, Assets.Interfaces.SURFACE)

	frame:frame(0, 0, FRAME_WIDTH, FRAME_HEIGHT)
	frame.x = vx - FRAME_MARGIN_X
	frame.y = vy - FRAME_MARGIN_TOP
	self:add(frame)

	if dayTime then
		a:brightness(f32(1.2))
		pet:brightness(f32(1.2))
	else
		frame:hardlight(0xDDEEFF)
	end

	local gameOver = Class.make(J.RedButton, J.Messages.get(self, "exit"))
	gameOver.onClick = function(_b: any)
		J.Game.switchScene(J.RankingsScene)
	end
	gameOver:setSize(SKY_WIDTH - FRAME_MARGIN_X * 2, BUTTON_HEIGHT)
	gameOver:setPos(frame.x + FRAME_MARGIN_X * 2, f32(f32(frame.y + frame._height) + 4))
	self:add(gameOver)

	self:fadeIn()
end

function SurfaceScene:update()
	if self.rats ~= nil then
		self.ratJumpTimer = f32(self.ratJumpTimer - J.Game.elapsed)
		while self.ratJumpTimer <= 0 do
			self.ratJumpTimer = f32(self.ratJumpTimer + f32(0.02))
			J.Random.element(self.rats):jump()
		end
	end

	PixelScene.update(self)
end

function SurfaceScene:destroy()
	J.Camera.remove(self.viewport)
	PixelScene.destroy(self)
end

function SurfaceScene:onBackPressed() end

-- ---------------- Sky ----------------

local day = J.JArray.of(0xFF4488FF, 0xFFCCEEFF)
local night = J.JArray.of(0xFF001155, 0xFF335980)

function Sky:init(dayTime: boolean)
	Visual.init(self, 0, 0, 1, 1)

	self.texture = J.TextureCache.createGradient(if dayTime then day else night)

	local vertices = J.JArray.new(16, 0)

	vertices[2] = f32(0.25)
	vertices[6] = f32(0.25)
	vertices[10] = f32(0.75)
	vertices[14] = f32(0.75)

	vertices[3] = 0
	vertices[7] = 1
	vertices[11] = 1
	vertices[15] = 0

	vertices[0] = 0
	vertices[1] = 0

	vertices[4] = 1
	vertices[5] = 0

	vertices[8] = 1
	vertices[9] = 1

	vertices[12] = 0
	vertices[13] = 1

	self.verticesBuffer = vertices
end

function Sky:draw()
	Visual.draw(self)

	local script = J.NoosaScript.get()

	self.texture:bind()

	script:camera(self:camera())

	script:model(self.matrix)
	script:lighting(self.rm, self.gm, self.bm, self.am, self.ra, self.ga, self.ba, self.aa)

	script:drawQuad(self.texture, self.verticesBuffer)
end

-- ---------------- Cloud ----------------

Cloud.lastIndex = -1

function Cloud:init(y: number, dayTime: boolean)
	Image.init(self, J.Assets.Interfaces.SURFACE)

	local Random = J.Random
	local index
	repeat
		index = Random.Int(3)
	until index ~= Cloud.lastIndex

	if index == 0 then
		self:frame(88, 0, 49, 20)
	elseif index == 1 then
		self:frame(88, 20, 49, 22)
	elseif index == 2 then
		self:frame(88, 42, 50, 18)
	end

	Cloud.lastIndex = index

	self.y = y

	self.scale:set(f32(1 - f32(y / SKY_HEIGHT)))
	self.x = f32(Random.Float(f32(SKY_WIDTH + self:width())) - self:width())
	self.speed.x = f32(self.scale.x * (if dayTime then 8 else -8))

	if dayTime then
		self:tint(0xCCEEFF, f32(1 - self.scale.y))
	else
		self.rm, self.gm, self.bm = 3, 3, 3
		self.ra, self.ga, self.ba = f32(-2.1), f32(-2.1), f32(-2.1)
	end
end

function Cloud:update()
	Image.update(self)
	if self.speed.x > 0 and self.x > SKY_WIDTH then
		self.x = -self:width()
	elseif self.speed.x < 0 and self.x < -self:width() then
		self.x = SKY_WIDTH
	end
end

-- ---------------- Avatar ----------------

Avatar.WIDTH = 24
Avatar.HEIGHT = 32

function Avatar:init(cl: any)
	Image.init(self, J.Assets.Sprites.AVATARS)
	self:frame(Class.make(J.TextureFilm, self._texture, Avatar.WIDTH, Avatar.HEIGHT):get(cl:ordinal()))
end

-- ---------------- Pet ----------------

function Pet:jump()
	self:play(self.run)
end

-- onComplete(Animation anim); a Tweener goes on to CharSprite's onComplete(Tweener)
function Pet:onComplete(anim: any)
	if Class.isA(anim, J.Tweener) then
		J.RatSprite.onComplete(self, anim)
		return
	end
	if anim == self.run then
		self:idle()
	end
end

-- ---------------- GrassPatch ----------------

GrassPatch.WIDTH = 16
GrassPatch.HEIGHT = 14

function GrassPatch:init(tx: number, ty: number, forward: boolean)
	Image.init(self, J.Assets.Interfaces.SURFACE)
	local Random = J.Random
	self.a = Random.Float(5)
	self.angle = 0

	self:frame(88 + Random.Int(4) * GrassPatch.WIDTH, 60, GrassPatch.WIDTH, GrassPatch.HEIGHT)

	self.tx = tx
	self.ty = ty

	self.forward = forward
end

function GrassPatch:update()
	Image.update(self)
	self.a += J.Random.Float(f32(J.Game.elapsed * 5))
	self.angle = (2 + math.cos(self.a)) * (if self.forward then 0.2 else -0.2)

	self.scale.y = f32(math.cos(self.angle))

	self.x = f32(self.tx + f32(f32(math.tan(self.angle)) * self._width))
	self.y = f32(self.ty - f32(self.scale.y * self._height))
end

function GrassPatch:updateMatrix()
	Image.updateMatrix(self)
	J.Matrix.skewX(self.matrix, f32(self.angle / J.Matrix.G2RAD))
end

return SurfaceScene
