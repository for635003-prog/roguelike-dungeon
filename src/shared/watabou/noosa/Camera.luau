-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/Camera.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's fields `zoom`, `screenWidth`, `screenHeight` and `followTarget` share their names with
-- methods, so the fields are `_zoom`, `_screenWidth`, `_screenHeight` and `_followTarget`
-- (docs/PORTING.md section 9). `matrix` is the original's NDC matrix; the presenter maps it to
-- device pixels, so PixelCamera's override of updateMatrix keeps working.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Gizmo = J.Gizmo
local Camera = Class.new("com.watabou.noosa.Camera", Gizmo)

local all = Class.make(J.ArrayList)

Camera.invW2 = 0
Camera.invH2 = 0
Camera.main = nil :: any

-- reset() or reset(newCamera)
function Camera.reset(newCamera: any?): any
	local Game = J.Game
	Camera.invW2 = 2 / Game.width
	Camera.invH2 = 2 / Game.height
	local length = all:size()
	for i = 0, length - 1 do
		all:get(i):destroy()
	end
	all:clear()
	Camera.main = Camera.add(newCamera or Camera.createFullscreen(1))
	return Camera.main
end

function Camera.add(camera: any): any
	all:add(camera)
	return camera
end

function Camera.remove(camera: any): any
	all:remove(camera)
	return camera
end

function Camera.updateAll()
	local length = all:size()
	for i = 0, length - 1 do
		local c = all:get(i)
		if c ~= nil and c.exists and c.active then
			c:update()
		end
	end
end

-- All cameras in the order they were added (the presenter clips by them).
function Camera.allCameras(): any
	return all
end

function Camera.createFullscreen(zoom: number): any
	local Game = J.Game
	local w = math.ceil(Game.width / zoom)
	local h = math.ceil(Game.height / zoom)
	-- (int)(width - w*zoom) / 2: zero or negative, so the division must truncate, not floor
	local c = Class.make(
		Camera,
		Jm.idiv(Jm.toInt(Game.width - w * zoom), 2),
		Jm.idiv(Jm.toInt(Game.height - h * zoom), 2),
		w,
		h,
		zoom
	)
	c.fullScreen = true
	return c
end

-- new Camera(x, y, width, height, zoom)
function Camera:init(x: number, y: number, width: number, height: number, zoom: number)
	Gizmo.init(self)
	local PointF = J.PointF
	self.fullScreen = false

	self.x = x
	self.y = y
	self.width = width
	self.height = height
	self._zoom = zoom

	self._screenWidth = Jm.toInt(width * zoom)
	self._screenHeight = Jm.toInt(height * zoom)

	self.edgeScroll = Class.make(PointF)
	self.scroll = Class.make(PointF)
	self.centerOffset = Class.make(PointF)

	self.matrix = J.JArray.new(16, 0)
	J.Matrix.setIdentity(self.matrix)

	self.shakeMagX = 10
	self.shakeMagY = 10
	self.shakeTime = 0
	self.shakeDuration = 1

	self.shakeX = 0
	self.shakeY = 0

	self._followTarget = nil
	self.panTarget = Class.make(PointF)
	-- camera moves at a speed such that it will pan to its current target in 1/intensity seconds
	-- keep in mind though that this speed is constantly decreasing, so actual pan time is higher
	self.panIntensity = 0
	-- what percentage of the screen to ignore when follow panning.
	-- 0% means always keep in the center, 50% would mean pan until target is within center 50% of screen
	self.followDeadzone = 0
end

function Camera:destroy()
	self.panIntensity = 0
end

-- zoom(value) or zoom(value, fx, fy). Without arguments it returns the zoom (Java's field).
function Camera:zoom(value: number?, fx: number?, fy: number?): number
	if value == nil then
		return self._zoom
	end
	if fx == nil then
		return self:zoom(value, self.scroll.x + self.width / 2, self.scroll.y + self.height / 2)
	end
	local offsetAdjust = self.centerOffset:clone()
	self.centerOffset:scale(self._zoom):invScale(value)

	self._zoom = value
	self.width = Jm.toInt(self._screenWidth / value)
	self.height = Jm.toInt(self._screenHeight / value)

	self:snapTo(fx - offsetAdjust.x, (fy :: number) - offsetAdjust.y)
	return value
end

function Camera:resize(width: number, height: number)
	self.width = width
	self.height = height
	self._screenWidth = Jm.toInt(width * self._zoom)
	self._screenHeight = Jm.toInt(height * self._zoom)
end

function Camera:update()
	Gizmo.update(self)

	local deadX, deadY = 0, 0
	local target = self._followTarget
	if target ~= nil and target.visible then
		-- manually assign here to avoid an allocation from sprite.center()
		self.panTarget.x = target.x + target:width() / 2
		self.panTarget.y = target.y + target:height() / 2
		self.panTarget:offset(self.centerOffset)
		deadX = self.width * self.followDeadzone / 2
		deadY = self.height * self.followDeadzone / 2
	end

	if self.panIntensity > 0 then
		local panX = self.panTarget.x - (self.scroll.x + self.width / 2)
		local panY = self.panTarget.y - (self.scroll.y + self.height / 2)

		if panX > deadX then
			panX -= deadX
		elseif panX < -deadX then
			panX += deadX
		else
			panX = 0
		end

		if panY > deadY then
			panY -= deadY
		elseif panY < -deadY then
			panY += deadY
		else
			panY = 0
		end

		local elapsed = J.Game.elapsed
		panX *= math.min(1, elapsed * self.panIntensity)
		panY *= math.min(1, elapsed * self.panIntensity)

		self.scroll:offset(panX, panY)
	end

	self.shakeTime -= J.Game.elapsed
	if self.shakeTime > 0 then
		local damping = self.shakeTime / self.shakeDuration
		local Random = J.Random
		self.shakeX = Random.Float(-self.shakeMagX, self.shakeMagX) * damping
		self.shakeY = Random.Float(-self.shakeMagY, self.shakeMagY) * damping
	else
		self.shakeX = 0
		self.shakeY = 0
	end

	self:updateMatrix()
end

function Camera:center(): any
	return Class.make(J.PointF, self.width / 2, self.height / 2)
end

function Camera:hitTest(x: number, y: number): boolean
	return x >= self.x and y >= self.y and x < self.x + self._screenWidth and y < self.y + self._screenHeight
end

function Camera:shift(point: any)
	self.scroll:offset(point)
	self.panIntensity = 0
end

function Camera:setCenterOffset(x: number, y: number)
	self.scroll.x += x - self.centerOffset.x
	self.scroll.y += y - self.centerOffset.y
	if self.panTarget ~= nil then
		self.panTarget.x += x - self.centerOffset.x
		self.panTarget.y += y - self.centerOffset.y
	end
	self.centerOffset:set(x, y)
end

-- snapTo(x, y) or snapTo(PointF)
function Camera:snapTo(x: any, y: number?)
	if y == nil then
		self:snapTo(x.x, x.y)
		return
	end
	self.scroll:set(x - self.width / 2, y - self.height / 2):offset(self.centerOffset)
	self.panIntensity = 0
	self._followTarget = nil
end

function Camera:panTo(dst: any, intensity: number)
	self.panTarget = dst:offset(self.centerOffset)
	self.panIntensity = intensity
	self._followTarget = nil
end

function Camera:panFollow(target: any, intensity: number)
	self._followTarget = target
	self.panIntensity = intensity
end

function Camera:followTarget(): any
	return self._followTarget
end

function Camera:setFollowDeadzone(deadzone: number)
	self.followDeadzone = deadzone
end

function Camera:screenToCamera(x: number, y: number): any
	return Class.make(J.PointF, (x - self.x) / self._zoom + self.scroll.x, (y - self.y) / self._zoom + self.scroll.y)
end

function Camera:cameraToScreen(x: number, y: number): any
	return Class.make(
		J.Point,
		Jm.toInt((x - self.scroll.x) * self._zoom + self.x),
		Jm.toInt((y - self.scroll.y) * self._zoom + self.y)
	)
end

function Camera:screenWidth(): number
	return self.width * self._zoom
end

function Camera:screenHeight(): number
	return self.height * self._zoom
end

function Camera:updateMatrix()
	local m = self.matrix
	m[0] = self._zoom * Camera.invW2
	m[5] = -self._zoom * Camera.invH2

	m[12] = -1 + self.x * Camera.invW2 - (self.scroll.x + self.shakeX) * m[0]
	m[13] = 1 - self.y * Camera.invH2 - (self.scroll.y + self.shakeY) * m[5]
end

function Camera:shake(magnitude: number, duration: number)
	self.shakeMagX = magnitude
	self.shakeMagY = magnitude
	self.shakeTime = duration
	self.shakeDuration = duration
end

return Camera
