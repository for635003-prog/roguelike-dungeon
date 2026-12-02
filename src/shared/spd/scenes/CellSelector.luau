-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/CellSelector.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The scroll area over the terrain tilemap that turns taps, drags, pinches, the wheel and held
-- movement keys into cells for GameScene. The anonymous key listener of the field keyListener is a
-- table with onSignal (docs/PORTING.md section 3); Listener is the original's abstract class, made
-- with Class.make and given onSelect and prompt on the instance. directionFromAction(...) of
-- several actions (moveFromActions) takes them as varargs, as Java's GameAction... does.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ScrollArea = J.ScrollArea
local CellSelector = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector", ScrollArea)

-- public static abstract class Listener
local Listener = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector$Listener")
CellSelector.Listener = Listener

function Listener:onSelect(_cell: number?)
	error("abstract: CellSelector.Listener.onSelect", 2)
end

function Listener:onRightClick(_cell: number?) end -- do nothing by default

function Listener:prompt(): string?
	error("abstract: CellSelector.Listener.prompt", 2)
end

local function initialDelay(): number
	local s = J.SPDSettings.movementHoldSensitivity()
	if s == 0 then
		return math.huge
	elseif s == 1 then
		return f32(0.13)
	elseif s == 2 then
		return f32(0.09)
	elseif s == 4 then
		return f32(0.03)
	end
	-- note that delay starts ticking down on the frame it is processed
	-- so in most cases the actual default wait is 50-58ms
	return f32(0.06)
end

local function directionFromAction(action: any): any
	local SPDAction, Point = J.SPDAction, J.Point
	if action == SPDAction.N then
		return Class.make(Point, 0, -1)
	end
	if action == SPDAction.NE then
		return Class.make(Point, 1, -1)
	end
	if action == SPDAction.E then
		return Class.make(Point, 1, 0)
	end
	if action == SPDAction.SE then
		return Class.make(Point, 1, 1)
	end
	if action == SPDAction.S then
		return Class.make(Point, 0, 1)
	end
	if action == SPDAction.SW then
		return Class.make(Point, -1, 1)
	end
	if action == SPDAction.W then
		return Class.make(Point, -1, 0)
	end
	if action == SPDAction.NW then
		return Class.make(Point, -1, -1)
	else
		return Class.make(Point)
	end
end

-- ~80% deadzone
local function actionFromStick(x: number, y: number): any
	local SPDAction = J.SPDAction
	if x > f32(0.5) then
		if y < f32(-0.5) then
			return SPDAction.NE
		elseif y > f32(0.5) then
			return SPDAction.SE
		elseif x > f32(0.8) then
			return SPDAction.E
		end
	elseif x < f32(-0.5) then
		if y < f32(-0.5) then
			return SPDAction.NW
		elseif y > f32(0.5) then
			return SPDAction.SW
		elseif x < f32(-0.8) then
			return SPDAction.W
		end
	elseif y > f32(0.8) then
		return SPDAction.S
	elseif y < f32(-0.8) then
		return SPDAction.N
	end
	return SPDAction.NONE
end

function CellSelector:init(map: any)
	ScrollArea.init(self, map)
	-- field initializers, in source order
	self.listener = nil
	self.enabled = false
	self.mouseZoom = 0
	self.pinching = false
	self.another = nil
	self.startZoom = 0
	self.startSpan = 0
	self.dragging = false
	self.lastPos = Class.make(J.PointF)

	local SPDAction = J.SPDAction
	-- used for movement
	self.heldAction1 = SPDAction.NONE
	self.heldAction2 = SPDAction.NONE
	-- not used for movement, but helpful if the player holds 3 keys briefly
	self.heldAction3 = SPDAction.NONE

	self.heldDelay = 0
	self.delayingForRelease = false

	local selector = self
	self.keyListener = {
		onSignal = function(_l: any, event: any): boolean
			return selector:onKeySignal(event)
		end,
	}

	self.leftStickAction = SPDAction.NONE

	-- prevents repeated inputs when the hero isn't moving
	self.lastCellMoved = 0

	-- constructor body
	self._camera = map:camera()

	self.dragThreshold = f32(J.PixelScene.defaultZoom * J.DungeonTilemap.SIZE / 2)

	self.mouseZoom = self._camera:zoom()
	J.KeyEvent.addKeyListener(self.keyListener)
end

function CellSelector:onScroll(event: any)
	local camera = self._camera
	local diff = f32(event.amount / f32(10))

	-- scale zoom difference so zooming is consistent
	local z = camera:zoom()
	diff = f32(diff / f32(f32(f32(z + 1) / z) - 1))
	diff = math.min(1, diff)
	local PixelScene = J.PixelScene
	self.mouseZoom = J.GameMath.gate(PixelScene.minZoom, f32(self.mouseZoom - diff), PixelScene.maxZoom)

	self:zoom(Jm.round(self.mouseZoom))
end

function CellSelector:onClick(event: any)
	if self.dragging then
		self.dragging = false
	else
		local Camera, Dungeon, DungeonTilemap = J.Camera, J.Dungeon, J.DungeonTilemap
		local p = Camera.main:screenToCamera(Jm.toInt(event.current.x), Jm.toInt(event.current.y))

		-- Prioritizes a sprite if it and a tile overlap, so long as that sprite isn't more than 4 pixels into another tile.
		-- The extra check prevents large sprites from blocking the player from clicking adjacent tiles

		-- hero first
		local hero = Dungeon.hero
		if hero.sprite ~= nil and hero.sprite:overlapsPoint(p.x, p.y) then
			local c = DungeonTilemap.tileCenterToWorld(hero.pos)
			if math.abs(p.x - c.x) <= 12 and math.abs(p.y - c.y) <= 12 then
				self:select(hero.pos, event.button)
				return
			end
		end

		-- then mobs
		for _, mob in Dungeon.level.mobs:toArray() do
			if mob.sprite ~= nil and mob.sprite:overlapsPoint(p.x, p.y) then
				local c = DungeonTilemap.tileCenterToWorld(mob.pos)
				if math.abs(p.x - c.x) <= 12 and math.abs(p.y - c.y) <= 12 then
					self:select(mob.pos, event.button)
					return
				end
			end
		end

		-- then heaps
		for _, heap in Dungeon.level.heaps:valueList() do
			if heap.sprite ~= nil and heap.sprite:overlapsPoint(p.x, p.y) then
				local c = DungeonTilemap.tileCenterToWorld(heap.pos)
				if math.abs(p.x - c.x) <= 12 and math.abs(p.y - c.y) <= 12 then
					self:select(heap.pos, event.button)
					return
				end
			end
		end

		self:select(self.target:screenToTile(Jm.toInt(event.current.x), Jm.toInt(event.current.y), true), event.button)
	end
end

-- private float zoom(float value)
function CellSelector:zoom(value: number): number
	local PixelScene, Dungeon, Actor = J.PixelScene, J.Dungeon, J.Actor
	value = J.GameMath.gate(PixelScene.minZoom, value, PixelScene.maxZoom)
	J.SPDSettings.zoom(Jm.toInt(value - PixelScene.defaultZoom))
	self._camera:zoom(value)

	-- Resets char and item sprite positions with the new camera zoom
	-- This is important as sprites are centered on a 16x16 tile, but may have any sprite size
	-- This can lead to none-whole coordinate, which need to be aligned with the zoom
	for _, c in Actor.chars() do
		if c.sprite ~= nil and not c.sprite.isMoving then
			c.sprite:point(c.sprite:worldToCamera(c.pos))
		end
	end
	for _, heap in Dungeon.level.heaps:valueList() do
		if heap.sprite ~= nil then
			heap.sprite:point(heap.sprite:worldToCamera(heap.pos))
		end
	end

	return value
end

function CellSelector:select(cell: number, button: number)
	local GameScene, Dungeon = J.GameScene, J.Dungeon
	if
		self.enabled
		and Dungeon.hero._ready
		and not GameScene.interfaceBlockingHero()
		and self.listener ~= nil
		and cell ~= -1
	then
		if button == J.PointerEvent.RIGHT then
			self.listener:onRightClick(cell)
		else
			self.listener:onSelect(cell)
		end
		GameScene.ready()
	else
		GameScene.cancel()
	end
end

function CellSelector:onPointerDown(event: any)
	local camera = self._camera
	camera.edgeScroll:set(-1)
	if event ~= self.curEvent and self.another == nil then
		if self.curEvent.type == J.PointerEvent.Type.UP then
			self.curEvent = event
			self:onPointerDown(event)
			return
		end

		self.pinching = true

		self.another = event
		self.startSpan = J.PointF.distance(self.curEvent.current, self.another.current)
		self.startZoom = camera:zoom()

		self.dragging = false
	elseif event ~= self.curEvent then
		self:reset()
	end
end

function CellSelector:onPointerUp(event: any)
	local camera = self._camera
	camera.edgeScroll:set(1)
	if self.pinching and (event == self.curEvent or event == self.another) then
		self.pinching = false

		self:zoom(Jm.round(camera:zoom()))

		self.dragging = true
		if event == self.curEvent then
			self.curEvent = self.another
		end
		self.another = nil
		self.lastPos:set(self.curEvent.current)
	end
end

function CellSelector:onDrag(event: any)
	local camera = self._camera
	local PointF, PixelScene = J.PointF, J.PixelScene
	if self.pinching then
		local curSpan = PointF.distance(self.curEvent.current, self.another.current)
		local zoom = f32(f32(self.startZoom * curSpan) / self.startSpan)
		camera:zoom(J.GameMath.gate(PixelScene.minZoom, f32(zoom - f32(math.fmod(zoom, f32(0.1)))), PixelScene.maxZoom))
	else
		if not self.dragging and PointF.distance(event.current, event.start) > self.dragThreshold then
			self.dragging = true
			self.lastPos:set(event.current)
		elseif self.dragging then
			camera:shift(PointF.diff(self.lastPos, event.current):invScale(camera:zoom()))
			self.lastPos:set(event.current)
		end
	end
end

-- the anonymous Signal.Listener<KeyEvent> of the field keyListener
function CellSelector:onKeySignal(event: any): boolean
	local SPDAction, GameAction, Dungeon = J.SPDAction, J.GameAction, J.Dungeon
	local camera = self._camera
	local action = J.KeyBindings.getActionForKey(event)
	if not event.pressed then
		if action == SPDAction.ZOOM_IN then
			self:zoom(camera:zoom() + 1)
			self.mouseZoom = camera:zoom()
			return true
		elseif action == SPDAction.ZOOM_OUT then
			self:zoom(camera:zoom() - 1)
			self.mouseZoom = camera:zoom()
			return true
		end

		if self.heldAction1 ~= SPDAction.NONE and self.heldAction1 == action then
			self.heldAction1 = SPDAction.NONE
			if self.heldAction2 ~= SPDAction.NONE then
				self.heldAction1 = self.heldAction2
				self.heldAction2 = SPDAction.NONE
				if self.heldAction3 ~= SPDAction.NONE then
					self.heldAction2 = self.heldAction3
					self.heldAction3 = SPDAction.NONE
				end
			end
		elseif self.heldAction2 ~= SPDAction.NONE and self.heldAction2 == action then
			self.heldAction2 = SPDAction.NONE
			if self.heldAction3 ~= SPDAction.NONE then
				self.heldAction2 = self.heldAction3
				self.heldAction3 = SPDAction.NONE
			end
		elseif self.heldAction3 ~= SPDAction.NONE and self.heldAction3 == action then
			self.heldAction3 = SPDAction.NONE
		end

		-- move from the action immediately if it was being delayed
		-- and another key wasn't recently released
		if self.heldDelay > 0 and not self.delayingForRelease then
			self.heldDelay = 0
			self:moveFromActions(action, self.heldAction1, self.heldAction2)
		end

		if self.heldAction1 == GameAction.NONE and self.heldAction2 == GameAction.NONE then
			self:resetKeyHold()
			return true
		else
			self.delayingForRelease = true
			-- in case more keys are being released
			-- note that this delay can tick down while the hero is moving
			self.heldDelay = initialDelay()
		end
	elseif not directionFromAction(action):isZero() then
		Dungeon.hero.resting = false
		self.lastCellMoved = -1
		if self.heldAction1 == SPDAction.NONE then
			self.heldAction1 = action
			self.heldDelay = initialDelay()
			self.delayingForRelease = false
		elseif self.heldAction2 == SPDAction.NONE then
			self.heldAction2 = action
		else
			self.heldAction3 = action
		end

		return true
	elseif Dungeon.hero ~= nil and Dungeon.hero.resting then
		Dungeon.hero.resting = false
		return true
	end

	return false
end

function CellSelector:update()
	ScrollArea.update(self)

	local SPDAction, GameAction, Dungeon = J.SPDAction, J.GameAction, J.Dungeon
	local stick = J.ControllerHandler.leftStickPosition
	local newLeftStick = actionFromStick(stick.x, stick.y)

	-- skip logic here if there's no input, or if input is blocked
	if
		(
			newLeftStick == self.leftStickAction
			and self.leftStickAction == GameAction.NONE
			and self.heldAction1 == SPDAction.NONE
		) or J.GameScene.interfaceBlockingHero()
	then
		return
	end

	if newLeftStick ~= self.leftStickAction then
		if self.leftStickAction == SPDAction.NONE then
			self.heldDelay = initialDelay()
			Dungeon.hero.resting = false
		elseif newLeftStick == SPDAction.NONE and self.heldDelay > 0 then
			self.heldDelay = 0
			self:moveFromActions(self.leftStickAction)
		end
		self.leftStickAction = newLeftStick
	end

	if self.heldDelay > 0 then
		self.heldDelay = f32(self.heldDelay - J.Game.elapsed)
	end

	if self.heldAction1 == SPDAction.NONE and self.leftStickAction == SPDAction.NONE then
		self.lastCellMoved = -1
	elseif Dungeon.hero._ready then
		self:processKeyHold()
	end
end

function CellSelector:moveFromActions(...: any): boolean
	local Dungeon, GameMath = J.Dungeon, J.GameMath
	if Dungeon.hero == nil or not Dungeon.hero._ready then
		return false
	end

	if J.GameScene.cancelCellSelector() then
		return false
	end

	local direction = Class.make(J.Point)
	for i = 1, select("#", ...) do
		local action = select(i, ...)
		direction:offset(directionFromAction(action))
	end
	local cell = Dungeon.hero.pos
	-- clamp to adjacent values (-1 to +1)
	cell += GameMath.gate(-1, direction.x, 1)
	cell += GameMath.gate(-1, direction.y, 1) * Dungeon.level:width()

	if cell ~= Dungeon.hero.pos and cell ~= self.lastCellMoved then
		self.lastCellMoved = cell
		if Dungeon.hero:handle(cell) then
			Dungeon.hero:next()
		end
		return true
	else
		return false
	end
end

function CellSelector:processKeyHold()
	local Dungeon = J.Dungeon
	-- prioritize moving by controller stick over moving via keys
	if not directionFromAction(self.leftStickAction):isZero() and self.heldDelay < 0 then
		Dungeon.hero._ready = true
		self.enabled = true
		Dungeon.observe()
		if self:moveFromActions(self.leftStickAction) then
			Dungeon.hero._ready = false
		end
	elseif
		not (directionFromAction(self.heldAction1):offset(directionFromAction(self.heldAction2)):isZero())
		and self.heldDelay <= 0
	then
		Dungeon.hero._ready = true
		self.enabled = true
		Dungeon.observe()
		if self:moveFromActions(self.heldAction1, self.heldAction2) then
			Dungeon.hero._ready = false
		end
	end
end

function CellSelector:resetKeyHold()
	local NONE = J.SPDAction.NONE
	self.heldAction1 = NONE
	self.heldAction2 = NONE
	self.heldAction3 = NONE
end

function CellSelector:cancel()
	if self.listener ~= nil then
		self.listener:onSelect(nil)
	end

	J.GameScene.ready()
end

function CellSelector:reset()
	ScrollArea.reset(self)
	self.another = nil
	if self.pinching then
		self.pinching = false

		self:zoom(Jm.round(self._camera:zoom()))
	end
end

function CellSelector:enable(value: boolean)
	if self.enabled ~= value then
		self.enabled = value
	end
end

function CellSelector:destroy()
	ScrollArea.destroy(self)
	J.KeyEvent.removeKeyListener(self.keyListener)
end

return CellSelector
