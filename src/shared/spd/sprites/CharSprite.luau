-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/CharSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The animations `idle`, `attack`, `operate`, `zap` and `die` share their names with methods, so
-- the fields are `_idle`, `_attack`, `_operate`, `_zap`, `_die` (`run` keeps its name); the field
-- `aura` is `_aura` beside aura(color, rays) (docs/PORTING.md section 9). The overloads
-- attack(cell)/attack(cell, callback), operate and zap are one method each, told apart by the
-- number of arguments, so a subclass that overrides only the one-argument form (as the original's
-- do) still passes a callback on to this class's; play(anim)/play(anim, force) the same, the
-- two-argument form being MovieClip's. remove(State) and Gizmo's remove() are one method.
-- onComplete(Tweener) and onComplete(Animation) are one method told apart by the argument's class:
-- the subclasses' overrides compare it with their animations, which a tweener never is.
-- Callbacks are functions. sprite.wait() (Object.wait while the sprite moves) is `wait()`, which
-- yields the actor thread (Actor.waitForSprite); isMoving going false is the original's notifyAll.
-- DungeonTilemap.SIZE, worldToTile, raisedTileCenterToWorld and PixelScene.align are reached
-- through CharSprite.tileSize, align and raisedTileCenterToWorld, which the other sprites call;
-- they are the original's static calls.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MovieClip = J.MovieClip
local CharSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite", MovieClip)
Class.implements(CharSprite, J.Tweener.Listener)
Class.implements(CharSprite, MovieClip.Listener)

-- Color constants for floating text
CharSprite.DEFAULT = 0xFFFFFF
CharSprite.POSITIVE = 0x00FF00
CharSprite.NEGATIVE = 0xFF0000
CharSprite.WARNING = 0xFF8800
CharSprite.NEUTRAL = 0xFFFF00

CharSprite.DEFAULT_MOVE_INTERVAL = f32(0.1)
local moveInterval = CharSprite.DEFAULT_MOVE_INTERVAL
local FLASH_INTERVAL = f32(0.05)

CharSprite.State = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite$State", {
	"BURNING",
	"LEVITATING",
	"INVISIBLE",
	"PARALYSED",
	"FROZEN",
	"ILLUMINATED",
	"CHILLED",
	"DARKENED",
	"MARKED",
	"HEALING",
	"SHIELDED",
	"HEARTS",
	"GLOWING",
	"AURA",
})
local State = CharSprite.State

-- ---- the view around a sprite (see the header) ----

-- DungeonTilemap.SIZE
local function tileSize(): number
	return J.DungeonTilemap.SIZE
end
CharSprite.tileSize = tileSize

-- PixelScene.align(Camera camera, float pos)
local function align(camera: any, pos: number): number
	return J.PixelScene.align(camera, pos)
end
CharSprite.align = align

-- DungeonTilemap.worldToTile(float x, float y, int width)
local function worldToTile(x: number, y: number, width: number): number
	return J.DungeonTilemap.worldToTile(x, y, width)
end

-- DungeonTilemap.raisedTileCenterToWorld(int pos)
local function raisedTileCenterToWorld(pos: number): any
	return J.DungeonTilemap.raisedTileCenterToWorld(pos)
end
CharSprite.raisedTileCenterToWorld = raisedTileCenterToWorld

function CharSprite:init()
	MovieClip.init(self)

	--the amount the sprite is raised from flat when viewed in a raised perspective
	self.perspectiveRaise = f32(6 / 16) --6 pixels

	--the width and height of the shadow are a percentage of sprite size
	--offset is the number of pixels the shadow is moved down or up (handy for some animations)
	self.renderShadow = false
	self.shadowWidth = f32(1.2)
	self.shadowHeight = f32(0.25)
	self.shadowOffset = f32(0.25)

	self.visibleOutOfFFOV = false

	self._idle = nil
	self.run = nil
	self._attack = nil
	self._operate = nil
	self._zap = nil
	self._die = nil

	self.animCallback = nil

	self.motion = nil

	self.burning = nil
	self.chilled = nil
	self.marked = nil
	self.levitation = nil
	self.healing = nil
	self.hearts = nil

	self.iceBlock = nil
	self.darkBlock = nil
	self.glowBlock = nil
	self.light = nil
	self.shield = nil
	self.invisible = nil
	self._aura = nil

	self.emo = nil
	self.health = nil

	self.jumpTweener = nil
	self.jumpCallback = nil

	self.flashTime = 0

	self.sleeping = false

	self.ch = nil

	--used to prevent the actor associated with this sprite from acting until movement completes
	self.isMoving = false

	-- HashSet<State>: an enum's hash is its identity, so Java's order is the JVM's; insertion order
	-- here (docs/PORTING.md section 4)
	self.stateAdditions = Class.make(J.HashSet)
	self.auraColor = 0
	self.auraRays = 0
	self.stateRemovals = Class.make(J.HashSet)
	self.shadowMatrix = J.JArray.new(16, 0)

	self.listener = self
end

-- play(Animation anim); play(anim, force) is MovieClip's
function CharSprite:play(anim: any, ...: any)
	if select("#", ...) > 0 then
		MovieClip.play(self, anim, ...)
		return
	end
	--Shouldn't interrupt the dying animation
	if self.curAnim == nil or self.curAnim ~= self._die then
		MovieClip.play(self, anim)
	end
end

--intended to be used for placing a character in the game world
function CharSprite:link(ch: any)
	self:linkVisuals(ch)

	self.ch = ch
	ch.sprite = self

	self:place(ch.pos)
	self:turnTo(ch.pos, J.Random.Int(J.Dungeon.level:length()))
	self.renderShadow = true

	if ch ~= J.Dungeon.hero then
		if self.health == nil then
			self.health = Class.make(J.CharHealthIndicator, ch)
		else
			self.health:target(ch)
		end
	end

	ch:updateSpriteState()
end

function CharSprite:destroy()
	MovieClip.destroy(self)
	if self.ch ~= nil and self.ch.sprite == self then
		self.ch.sprite = nil
	end
end

--used for just updating a sprite based on a given character, not linking them or placing in the game
function CharSprite:linkVisuals(_ch: any)
	--do nothing by default
end

function CharSprite:worldToCamera(cell: number): any
	local csize = tileSize()
	local width = J.Dungeon.level:width()
	local main = J.Camera.main

	return Class.make(
		J.PointF,
		align(main, f32(f32(f32((cell % width) + f32(0.5)) * csize) - f32(self:width() * f32(0.5)))),
		align(
			main,
			f32(
				f32(f32(f32((cell // width) + f32(1.0)) * csize) - f32(self:height()))
					- f32(csize * self.perspectiveRaise)
			)
		)
	)
end

function CharSprite:place(cell: number)
	self:point(self:worldToCamera(cell))
end

function CharSprite:showStatus(color: number, text: string, ...: any)
	self:showStatusWithIcon(color, text, J.FloatingText.NO_ICON, ...)
end

function CharSprite:showStatusWithIcon(color: number, text: string, icon: any, ...: any)
	if self.visible then
		if select("#", ...) > 0 then
			text = J.Messages.format(text, ...)
		end
		local x = self:destinationCenter().x
		local y = f32(self:destinationCenter().y - f32(self:height() / 2))
		local pos = worldToTile(x, f32(y + self:height()), J.Dungeon.level:width())
		if self.ch ~= nil then
			J.FloatingText.show(x, y, pos, text, color, icon, true)
		else
			J.FloatingText.show(x, y, -1, text, color, icon, true)
		end
	end
end

function CharSprite:idle()
	self:play(self._idle)
end

function CharSprite:move(from: number, to: number)
	self:turnTo(from, to)

	self:play(self.run)

	self.motion = Class.make(J.PosTweener, self, self:worldToCamera(to), moveInterval)
	self.motion.listener = self
	self.parent:add(self.motion)

	self.isMoving = true

	if self.visible and J.Dungeon.level.water[from] and self.ch ~= nil and not self.ch.flying then
		J.GameScene.ripple(from)
	end
end

function CharSprite.setMoveInterval(interval: number)
	moveInterval = f32(interval)
end

--returns where the center of this sprite will be after it completes any motion in progress
function CharSprite:destinationCenter(): any
	local motion = self.motion
	if motion ~= nil and motion.elapsed >= 0 then
		return Class.make(
			J.PointF,
			f32(motion.end_.x + f32(self:width() / 2)),
			f32(motion.end_.y + f32(self:height() / 2))
		)
	else
		return self:center()
	end
end

function CharSprite:interruptMotion()
	if self.motion ~= nil then
		self.motion:stop(false)
	end
end

-- attack(int cell) and attack(int cell, Callback callback)
function CharSprite:attack(cell: number, ...: any)
	if select("#", ...) == 0 then
		self:attack(cell, nil)
		return
	end
	self.animCallback = ...
	self:turnTo(self.ch.pos, cell)
	self:play(self._attack)
end

-- operate(int cell) and operate(int cell, Callback callback)
function CharSprite:operate(cell: number, ...: any)
	if select("#", ...) == 0 then
		self:operate(cell, nil)
		return
	end
	self.animCallback = ...
	self:turnTo(self.ch.pos, cell)
	self:play(self._operate)
end

-- zap(int cell) and zap(int cell, Callback callback)
function CharSprite:zap(cell: number, ...: any)
	if select("#", ...) == 0 then
		self:zap(cell, nil)
		return
	end
	self.animCallback = ...
	self:turnTo(self.ch.pos, cell)
	self:play(self._zap)
end

function CharSprite:turnTo(from: number, to: number)
	local width = J.Dungeon.level:width()
	local fx = from % width
	local tx = to % width
	if tx > fx then
		self.flipHorizontal = false
	elseif tx < fx then
		self.flipHorizontal = true
	end
end

-- jump(from, to, callback) and jump(from, to, height, duration, callback)
function CharSprite:jump(from: number, to: number, a: any, duration: number?, callback: any?)
	if duration == nil then
		local distance = f32(math.max(1, J.Dungeon.level:trueDistance(from, to)))
		self:jump(from, to, f32(distance * 2), f32(distance * f32(0.1)), a)
		return
	end
	local height = a :: number
	self.jumpCallback = callback

	self.jumpTweener = Class.make(CharSprite.JumpTweener, self, self:worldToCamera(to), height, duration)
	self.jumpTweener.listener = self
	self.parent:add(self.jumpTweener)

	self:turnTo(from, to)
end

function CharSprite:die()
	self.sleeping = false
	self:processStateRemoval(State.PARALYSED)
	self:play(self._die)

	self:hideEmo()

	if self.health ~= nil then
		self.health:killAndErase()
	end
end

function CharSprite:emitter(): any
	local emitter = J.GameScene.emitter()
	if emitter ~= nil then
		emitter:pos(self)
	end
	return emitter
end

function CharSprite:centerEmitter(): any
	local emitter = J.GameScene.emitter()
	if emitter ~= nil then
		emitter:pos(self:center())
	end
	return emitter
end

function CharSprite:bottomEmitter(): any
	local emitter = J.GameScene.emitter()
	if emitter ~= nil then
		emitter:pos(self.x, f32(self.y + self._height), self._width, 0)
	end
	return emitter
end

function CharSprite:burst(color: number, n: number)
	if self.visible then
		J.Splash.at(self:center(), color, n)
	end
end

function CharSprite:bloodBurstA(from: any, damage: number)
	if self.visible then
		local c = self:center()
		local n = Jm.toInt(math.min(9 * math.sqrt(damage / self.ch.HT), 9))
		J.Splash.at(c, J.PointF.angle(from, c), f32(f32(3.1415926) / 2), self:blood(), n)
	end
end

function CharSprite:blood(): number
	return 0xFFBB0000
end

function CharSprite:flash()
	self.ra, self.ba, self.ga = 1, 1, 1
	self.flashTime = FLASH_INTERVAL
end

function CharSprite:add(state: any)
	--instant as it just changes an animation property that will get read later
	if state == State.PARALYSED then
		self.paused = true
	else
		self.stateRemovals:remove(state)
		self.stateAdditions:add(state)
	end
end

--Aura needs color and ray count data too
function CharSprite:aura(color: number, nRays: number)
	self:add(State.AURA)
	self.auraColor = color
	self.auraRays = nRays
end

function CharSprite:processStateAddition(state: any)
	if state == State.BURNING then
		if self.burning ~= nil then
			self.burning.on = false
		end
		self.burning = self:emitter()
		self.burning:pour(J.FlameParticle.FACTORY, f32(0.06))
		if self.visible then
			J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
		end
	elseif state == State.LEVITATING then
		if self.levitation ~= nil then
			self.levitation.on = false
		end
		self.levitation = self:emitter()
		self.levitation:pour(J.Speck.factory(J.Speck.JET), f32(0.02))
	elseif state == State.INVISIBLE then
		if self.invisible ~= nil then
			self.invisible:killAndErase()
		end
		self.invisible = Class.make(J.AlphaTweener, self, f32(0.4), f32(0.4))
		if self.parent ~= nil then
			self.parent:add(self.invisible)
		else
			self:alpha(f32(0.4))
		end
	elseif state == State.PARALYSED then
		self.paused = true
	elseif state == State.FROZEN then
		if self.iceBlock ~= nil then
			self.iceBlock:killAndErase()
		end
		self.iceBlock = J.IceBlock.freeze(self)
	elseif state == State.ILLUMINATED then
		if self.light ~= nil then
			self.light:putOut()
		end
		self.light = Class.make(J.TorchHalo, self)
		J.GameScene.effect(self.light)
	elseif state == State.CHILLED then
		if self.chilled ~= nil then
			self.chilled.on = false
		end
		self.chilled = self:emitter()
		self.chilled:pour(J.SnowParticle.FACTORY, f32(0.1))
	elseif state == State.DARKENED then
		if self.darkBlock ~= nil then
			self.darkBlock:killAndErase()
		end
		self.darkBlock = J.DarkBlock.darken(self)
	elseif state == State.MARKED then
		if self.marked ~= nil then
			self.marked.on = false
		end
		self.marked = self:emitter()
		self.marked:pour(J.ShadowParticle.UP, f32(0.1))
	elseif state == State.HEALING then
		if self.healing ~= nil then
			self.healing.on = false
		end
		self.healing = self:emitter()
		self.healing:pour(J.Speck.factory(J.Speck.HEALING), f32(0.5))
	elseif state == State.SHIELDED then
		if self.shield ~= nil then
			self.shield:killAndErase()
		end
		self.shield = Class.make(J.ShieldHalo, self)
		J.GameScene.effect(self.shield)
	elseif state == State.HEARTS then
		if self.hearts ~= nil then
			self.hearts.on = false
		end
		self.hearts = self:emitter()
		self.hearts:pour(J.Speck.factory(J.Speck.HEART), f32(0.5))
	elseif state == State.GLOWING then
		if self.glowBlock ~= nil then
			self.glowBlock:killAndErase()
		end
		self.glowBlock = J.GlowBlock.lighten(self)
	elseif state == State.AURA then
		if self._aura ~= nil then
			self._aura:killAndErase()
		end
		local size = f32(math.max(self:width(), self:height()))
		size = f32(math.max(size + 4, 16))
		self._aura = Class.make(J.Flare, self.auraRays, size)
		self._aura.angularSpeed = 90
		self._aura:color(self.auraColor, true)
		self._aura.visible = self.visible

		if self.parent ~= nil then
			self._aura:show(self, 0)
		end
	end
end

-- remove(State state); remove() with no argument is Gizmo's
function CharSprite:remove(state: any?)
	if state == nil then
		MovieClip.remove(self)
		return
	end
	--instant as it just changes an animation property that will get read later
	if state == State.PARALYSED then
		self.paused = false
	else
		self.stateAdditions:remove(state)
		self.stateRemovals:add(state)
	end
end

function CharSprite:clearAura()
	self:remove(State.AURA)
end

function CharSprite:processStateRemoval(state: any)
	if state == State.BURNING then
		if self.burning ~= nil then
			self.burning.on = false
			self.burning = nil
		end
	elseif state == State.LEVITATING then
		if self.levitation ~= nil then
			self.levitation.on = false
			self.levitation = nil
		end
	elseif state == State.INVISIBLE then
		if self.invisible ~= nil then
			self.invisible:killAndErase()
			self.invisible = nil
		end
		self:alpha(1)
	elseif state == State.PARALYSED then
		self.paused = false
	elseif state == State.FROZEN then
		if self.iceBlock ~= nil then
			self.iceBlock:melt()
			self.iceBlock = nil
		end
	elseif state == State.ILLUMINATED then
		if self.light ~= nil then
			self.light:putOut()
			self.light = nil
		end
	elseif state == State.CHILLED then
		if self.chilled ~= nil then
			self.chilled.on = false
			self.chilled = nil
		end
	elseif state == State.DARKENED then
		if self.darkBlock ~= nil then
			self.darkBlock:lighten()
			self.darkBlock = nil
		end
	elseif state == State.MARKED then
		if self.marked ~= nil then
			self.marked.on = false
			self.marked = nil
		end
	elseif state == State.HEALING then
		if self.healing ~= nil then
			self.healing.on = false
			self.healing = nil
		end
	elseif state == State.SHIELDED then
		if self.shield ~= nil then
			self.shield:putOut()
		end
	elseif state == State.HEARTS then
		if self.hearts ~= nil then
			self.hearts.on = false
			self.hearts = nil
		end
	elseif state == State.GLOWING then
		if self.glowBlock ~= nil then
			self.glowBlock:darken()
			self.glowBlock = nil
		end
	elseif state == State.AURA then
		if self._aura ~= nil then
			self._aura:killAndErase()
			self._aura = nil
		end
	end
end

function CharSprite:update()
	if self.paused and self.ch ~= nil and self.curAnim ~= nil and not self.curAnim.looped and not self.finished then
		self.listener:onComplete(self.curAnim)
		self.finished = true
	end

	MovieClip.update(self)

	if self.flashTime > 0 then
		self.flashTime = f32(self.flashTime - J.Game.elapsed)
		if self.flashTime <= 0 then
			self:resetColor()
		end
	end

	for _, s in self.stateAdditions do
		self:processStateAddition(s)
	end
	self.stateAdditions:clear()
	for _, s in self.stateRemovals do
		self:processStateRemoval(s)
	end
	self.stateRemovals:clear()

	local visible = self.visible
	if self.burning ~= nil then
		self.burning.visible = visible
	end
	if self.levitation ~= nil then
		self.levitation.visible = visible
	end
	if self.iceBlock ~= nil then
		self.iceBlock.visible = visible
	end
	if self.light ~= nil then
		self.light.visible = visible
	end
	if self.chilled ~= nil then
		self.chilled.visible = visible
	end
	if self.darkBlock ~= nil then
		self.darkBlock.visible = visible
	end
	if self.marked ~= nil then
		self.marked.visible = visible
	end
	if self.healing ~= nil then
		self.healing.visible = visible
	end
	if self.hearts ~= nil then
		self.hearts.visible = visible
	end
	--shield fx updates its own visibility
	if self._aura ~= nil then
		if self._aura.parent == nil then
			self._aura:show(self, 0)
		end
		self._aura.visible = visible
		self._aura:point(self:center())
	end
	if self.glowBlock ~= nil then
		self.glowBlock.visible = visible
	end

	if self.sleeping then
		self:showSleep()
	else
		self:hideSleep()
	end
	if self.emo ~= nil and self.emo.alive then
		self.emo.visible = self.visible
	end
end

function CharSprite:resetColor()
	MovieClip.resetColor(self)
	if self.invisible ~= nil then
		self:alpha(f32(0.4))
	end
end

function CharSprite:showSleep()
	if not Class.isA(self.emo, J.EmoIcon.Sleep) then
		if self.emo ~= nil then
			self.emo:killAndErase()
		end
		self.emo = Class.make(J.EmoIcon.Sleep, self)
		self.emo.visible = self.visible
	end
	self:idle()
end

function CharSprite:hideSleep()
	if Class.isA(self.emo, J.EmoIcon.Sleep) then
		self.emo:killAndErase()
		self.emo = nil
	end
end

function CharSprite:showAlert()
	if not Class.isA(self.emo, J.EmoIcon.Alert) then
		if self.emo ~= nil then
			self.emo:killAndErase()
		end
		self.emo = Class.make(J.EmoIcon.Alert, self)
		self.emo.visible = self.visible
	end
end

function CharSprite:hideAlert()
	if Class.isA(self.emo, J.EmoIcon.Alert) then
		self.emo:killAndErase()
		self.emo = nil
	end
end

function CharSprite:showInvestigate()
	if not Class.isA(self.emo, J.EmoIcon.Investigate) then
		if self.emo ~= nil then
			self.emo:killAndErase()
		end
		self.emo = Class.make(J.EmoIcon.Investigate, self)
		self.emo.visible = self.visible
	end
end

function CharSprite:hideInvestigate()
	if Class.isA(self.emo, J.EmoIcon.Investigate) then
		self.emo:killAndErase()
		self.emo = nil
	end
end

function CharSprite:showLost()
	if not Class.isA(self.emo, J.EmoIcon.Lost) then
		if self.emo ~= nil then
			self.emo:killAndErase()
		end
		self.emo = Class.make(J.EmoIcon.Lost, self)
		self.emo.visible = self.visible
	end
end

function CharSprite:hideLost()
	if Class.isA(self.emo, J.EmoIcon.Lost) then
		self.emo:killAndErase()
		self.emo = nil
	end
end

function CharSprite:hideEmo()
	if self.emo ~= nil then
		self.emo:killAndErase()
		self.emo = nil
	end
end

function CharSprite:kill()
	MovieClip.kill(self)

	self:hideEmo()

	for _, s in State.values() do
		self:processStateRemoval(s)
	end

	if self.health ~= nil then
		self.health:killAndErase()
	end
end

function CharSprite:updateMatrix()
	MovieClip.updateMatrix(self)
	local Matrix = J.Matrix
	local shadowMatrix = self.shadowMatrix
	Matrix.copy(self.matrix, shadowMatrix)
	Matrix.translate(
		shadowMatrix,
		f32(f32(self._width * f32(1 - self.shadowWidth)) / 2),
		f32(f32(self._height * f32(1 - self.shadowHeight)) + self.shadowOffset)
	)
	Matrix.scale(shadowMatrix, self.shadowWidth, self.shadowHeight)
end

-- draw(): the shadow pass, then the sprite. The port's Image keeps no vertex buffer, so only the
-- texture is checked.
function CharSprite:draw()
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

-- onComplete(Tweener tweener) and onComplete(Animation anim)
function CharSprite:onComplete(x: any)
	if Class.isA(x, J.Tweener) then
		local tweener = x
		if tweener == self.jumpTweener then
			if self.visible and J.Dungeon.level.water[self.ch.pos] and not self.ch.flying then
				J.GameScene.ripple(self.ch.pos)
			end
			if self.jumpCallback ~= nil then
				self.jumpCallback()
			end
			J.GameScene.sortMobSprites()
		elseif tweener == self.motion then
			self.isMoving = false

			self.motion:killAndErase()
			self.motion = nil
			if self.ch ~= nil then
				self.ch:onMotionComplete()
			end

			J.GameScene.sortMobSprites()
			-- notifyAll(): the actor thread waiting on this sprite sees isMoving false
		end
		return
	end

	local anim = x
	if self.animCallback ~= nil then
		local executing = self.animCallback
		self.animCallback = nil
		executing()
	else
		if anim == self._attack then
			self:idle()
			self.ch:onAttackComplete()
		elseif anim == self._operate then
			self:idle()
			self.ch:onOperateComplete()
		end
	end
end

-- Object.wait() on the sprite while it moves: the actor thread yields until isMoving is false.
-- Returns true if the thread was interrupted.
function CharSprite:wait(): boolean
	return J.Actor.waitForSprite(self)
end

-- ---------- CharSprite.JumpTweener (private static) ----------

local Tweener = J.Tweener
local JumpTweener = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite$JumpTweener", Tweener)
CharSprite.JumpTweener = JumpTweener

-- new JumpTweener(CharSprite visual, PointF pos, float height, float time); `end` is `end_`
function JumpTweener:init(visual: any, pos: any, height: number, time: number)
	Tweener.init(self, visual, time)

	self.visual = visual
	self.start = visual:point()
	self.end_ = pos

	self.height = f32(height)
end

function JumpTweener:updateValues(progress: number)
	local hVal = f32(f32(f32(-self.height * 4) * progress) * f32(1 - progress))
	self.visual:point(J.PointF.inter(self.start, self.end_, progress):offset(0, hVal))
	self.visual.shadowOffset = f32(f32(0.25) - f32(hVal * f32(0.8)))
end

return CharSprite
