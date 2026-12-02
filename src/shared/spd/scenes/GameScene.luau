-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/GameScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The scene of the game: the world's groups in the original's order, the HUD on uiCamera, the
-- actor thread, and the statics game logic calls. Differences, each in docs/PORTING.md section 9:
-- - The actor thread is a coroutine (Actor.newThread); update() resumes it where the original
--   notifies it, and wakes it when the sprite it waits for stops moving (Actor.threadPoll) after
--   the notify check: the original's thread, woken by the sprite's notifyAll() in the members'
--   update, is still busy when that check runs.
-- - The static add(Blob), add(Heap), add(Mob[, delay]), add(EmoIcon), add(CharHealthIndicator)
--   and add(CustomTilemap, wall) share their name with Group's add(Gizmo): one `GameScene.add`
--   dispatches on its first argument, a GameScene being the instance's add(Gizmo).
-- - The fields `status` and `prompt` share their names with the static status() and the method
--   prompt(text): they are `_status` and `_prompt`.
-- - Anonymous classes (the prompt's Toast, the game-over buttons, endIntro's Tweener, the
--   examine WndOptions, the right-click menu, defaultCellListener) are instances of their
--   superclass with the overridden methods on the instance (section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local GameScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene", PixelScene)

GameScene.scene = nil :: any

local cellSelector: any = nil

GameScene.invVisible = true

-- the actor thread (a coroutine, docs/PORTING.md section 7)
local actorThread: thread? = nil

GameScene.updateItemDisplays = false

GameScene.tagDisappeared = false
GameScene.updateTags = false

local waterOfs = 0

local lastOffset: any = nil

-- logic for preserving inventory selection windows on scene reset (e.g. via auto-rotate)
local savedSelector: any = nil

function GameScene:init()
	PixelScene.init(self)
	self.customTilemaps = Class.make(J.ArrayList)
	-- sometimes UI changes can be prompted by the actor thread.
	-- We queue any removed element destruction, rather than destroying them in the actor thread.
	self.toDestroy = Class.make(J.ArrayList)
	-- the actor thread processes at a maximum of 60 times a second
	-- this caps the speed of resting for higher refresh rate displays
	self.notifyDelay = f32(1 / 60)
	self.tagAttack = false
	self.tagLoot = false
	self.tagAction = false
	self.tagResume = false
	self.inGameScene = true
end

-- the private static CellSelector (read by the specs and by what fakes it as the oracles do)
function GameScene.cellSelector(): any
	return cellSelector
end

function GameScene.setCellSelector(c: any)
	cellSelector = c
end

-- the private static actorThread (for the specs)
function GameScene.actorThread(): thread?
	return actorThread
end

-- create() is long; its interface half and the arrival half (from layoutTags() on) are the two
-- local functions below, run in the original's order
local createInterface: (any, any, number) -> ()
local arrive: (any) -> ()

function GameScene:create()
	local Dungeon, SPDSettings, Camera, Game = J.Dungeon, J.SPDSettings, J.Camera, J.Game
	local DungeonTilemap, PlatformSupport = J.DungeonTilemap, J.PlatformSupport

	if Dungeon.hero == nil or Dungeon.level == nil then
		J.ShatteredPixelDungeon.switchNoFade(J.TitleScene)
		return
	end

	Dungeon.level:playLevelMusic()

	SPDSettings.lastClass(Dungeon.hero.heroClass:ordinal())

	PixelScene.create(self)
	Camera.main:zoom(
		J.GameMath.gate(PixelScene.minZoom, PixelScene.defaultZoom + SPDSettings.zoom(), PixelScene.maxZoom)
	)
	Camera.main.edgeScroll:set(1)

	local follow = SPDSettings.cameraFollow()
	if follow == 3 then
		Camera.main:setFollowDeadzone(f32(0.2))
	elseif follow == 2 then
		Camera.main:setFollowDeadzone(f32(0.5))
	elseif follow == 1 then
		Camera.main:setFollowDeadzone(f32(0.9))
	else
		Camera.main:setFollowDeadzone(0)
	end

	local insets = self:getCommonInsets()
	-- we want to check if large is the same as blocking here
	local largeInsetTop =
		Game.platform:getSafeInsets(PlatformSupport.INSET_LRG):scale(f32(1 / PixelScene.defaultZoom)).top

	GameScene.scene = self

	local Group, level = J.Group, Dungeon.level

	self.terrain = Class.make(Group)
	self:add(self.terrain)

	self.water = Class.make(
		J.SkinnedBlock,
		level:width() * DungeonTilemap.SIZE,
		level:height() * DungeonTilemap.SIZE,
		level:waterTex()
	)
	self.water.autoAdjust = true
	self.terrain:add(self.water)

	self.ripples = Class.make(Group)
	self.terrain:add(self.ripples)

	J.DungeonTileSheet.setupVariance(level.map.length, Dungeon.seedCurDepth())

	self.tiles = Class.make(J.DungeonTerrainTilemap)
	self.terrain:add(self.tiles)

	self.customTiles = Class.make(Group)
	self.terrain:add(self.customTiles)

	self.visualGrid = Class.make(J.GridTileMap)
	self.terrain:add(self.visualGrid)

	self.occlusion = Class.make(J.WallOcclusionTilemap)
	self.terrain:add(self.occlusion)

	self.terrainFeatures = Class.make(J.TerrainFeaturesTilemap, level.plants, level.traps)
	self.terrain:add(self.terrainFeatures)

	self.customTerrain = Class.make(Group)
	self.terrain:add(self.customTerrain)

	self.levelVisuals = level:addVisuals()
	self:add(self.levelVisuals)

	self.floorEmitters = Class.make(Group)
	self:add(self.floorEmitters)

	self.heaps = Class.make(Group)
	self:add(self.heaps)

	for _, heap in level.heaps:valueList() do
		self:addHeapSprite(heap)
	end

	self.emitters = Class.make(Group)
	self.effects = Class.make(Group)
	self.healthIndicators = Class.make(Group)
	self.emoicons = Class.make(Group)
	self.overFogEffects = Class.make(Group)

	self.mobs = Class.make(Group)
	self:add(self.mobs)

	self.hero = Class.make(J.HeroSprite)
	self.hero:place(Dungeon.hero.pos)
	self.hero:updateArmor()
	self.mobs:add(self.hero)

	for _, mob in level.mobs do
		self:addMobSprite(mob)
	end

	self.raisedTerrain = Class.make(J.RaisedTerrainTilemap)
	self:add(self.raisedTerrain)

	self.walls = Class.make(J.DungeonWallsTilemap)
	self:add(self.walls)

	self.customWalls = Class.make(Group)
	self:add(self.customWalls)

	self.levelWallVisuals = level:addWallVisuals()
	self:add(self.levelWallVisuals)

	self.wallBlocking = Class.make(J.WallBlockingTilemap)
	self:add(self.wallBlocking)

	self:add(self.emitters)
	self:add(self.effects)

	self.gases = Class.make(Group)
	self:add(self.gases)

	for _, blob in level.blobs:values() do
		blob.emitter = nil
		self:addBlobSprite(blob)
	end

	self.fog = Class.make(J.FogOfWar, level:width(), level:height())
	self:add(self.fog)

	self.spells = Class.make(Group)
	self:add(self.spells)

	self:add(self.overFogEffects)

	self.checkedCells = Class.make(Group)
	self:add(self.checkedCells)

	self.targetedCells = Class.make(Group)
	self:add(self.targetedCells)
	for _, cell in J.TargetedCell.cells:valueList() do
		cell:reset(cell.pos, cell.time)
		self.targetedCells:add(cell)
	end

	-- set these up later so that they can influence previous tilemaps if needed
	for _, visual in level.customTiles do
		self:addCustomTile(visual)
	end

	for _, visual in level.customTerrain do
		self:addCustomTerrain(visual)
	end

	for _, visual in level.customWalls do
		self:addCustomWall(visual)
	end

	self.statuses = Class.make(Group)
	self:add(self.statuses)

	self:add(self.healthIndicators)
	-- always appears ontop of other health indicators
	local target = Class.make(J.TargetHealthIndicator)
	self:add(target)

	self:add(self.emoicons)

	cellSelector = Class.make(J.CellSelector, self.tiles)
	self:add(cellSelector)

	createInterface(self, insets, largeInsetTop)
	arrive(self)
end

createInterface = function(self: any, insets: any, largeInsetTop: number)
	local SPDSettings, Game, TextureCache = J.SPDSettings, J.Game, J.TextureCache
	local uiCamera = PixelScene.uiCamera
	local MENU_WIDTH = J.MenuPane.WIDTH

	local uiSize = SPDSettings.interfaceSize()

	-- display cutouts can obstruct various UI elements, so we need to adjust for that sometimes
	local heroPaneExtraWidth = insets.left
	local menuBarMaxLeft = f32(uiCamera.width - insets.right - MENU_WIDTH)
	local hpBarMaxWidth = 50 -- default max width
	local buffBarRowLimits = J.JArray.new(9, 0)
	local buffBarRowAdjusts = J.JArray.new(9, 0)

	if largeInsetTop == 0 and insets.top > 0 then
		-- smaller non-notch cutouts are of varying size and may obstruct various UI elements
		-- some are small hole punches, some are huge dynamic islands
		local cutout = Game.platform:getDisplayCutout():scale(f32(1 / PixelScene.defaultZoom))
		-- if the cutout is positioned to obstruct the hero portrait in the status pane
		if cutout.top < 30 and cutout.left < 20 and cutout.right > 12 then
			heroPaneExtraWidth = math.max(heroPaneExtraWidth, f32(cutout.right - 12))
			-- make sure we have space to actually move it though
			heroPaneExtraWidth = math.min(heroPaneExtraWidth, uiCamera.width - PixelScene.MIN_WIDTH_P)
		-- if the cutout is positioned to obstruct the menu bar
		elseif cutout.top < 20 and cutout.left < menuBarMaxLeft + MENU_WIDTH and cutout.right > menuBarMaxLeft then
			menuBarMaxLeft = math.min(menuBarMaxLeft, f32(cutout.left - MENU_WIDTH))
			-- make sure we have space to actually move it though
			menuBarMaxLeft = math.max(menuBarMaxLeft, PixelScene.MIN_WIDTH_P - MENU_WIDTH)
		-- if the cutout is positioned to obstruct the HP bar
		elseif cutout.left < 78 and cutout.top < 4 and cutout.right > 32 then
			-- subtract starting position, but add a bit back due to end of bar
			hpBarMaxWidth = Jm.round(f32(cutout.left - 32 + 4))
			hpBarMaxWidth = math.max(hpBarMaxWidth, 21) -- cannot go below 21 (30 effective)
		end
		-- if the cutout is positioned to obstruct the buff bar
		if cutout.left < 84 and cutout.top < 10 and cutout.right > 32 and cutout.bottom > 11 then
			local i = 1
			local rowTop = 11
			-- in most cases this just obstructs one row, but dynamic island can block more =S
			while cutout.bottom > rowTop do
				if i == 1 or cutout.bottom > rowTop + 2 then -- always shorten first row
					-- subtract starting position, add a bit back to allow slight overlap
					buffBarRowLimits[i] = f32(cutout.left - 32 + 3)
				else
					-- if row is only slightly cut off, lower it instead of limiting width
					buffBarRowAdjusts[i] = f32(cutout.bottom - rowTop + 1)
					rowTop = f32(rowTop + buffBarRowAdjusts[i])
				end
				i += 1
				rowTop = f32(rowTop + 8)
			end
		end
	end

	local screentop = largeInsetTop
	if screentop == 0 and uiSize == 0 then
		screentop -= 1 -- on mobile UI, if we render in fullscreen, clip the top 1px;
	end

	self.menu = Class.make(J.MenuPane)
	self.menu._camera = uiCamera
	self.menu:setPos(menuBarMaxLeft, screentop)
	self:add(self.menu)

	local extraRight = f32(uiCamera.width - (menuBarMaxLeft + MENU_WIDTH))
	if extraRight > 0 then
		local bar = Class.make(J.SkinnedBlock, extraRight, 20, TextureCache.createSolid(0x88000000))
		bar.x = uiCamera.width - extraRight
		bar._camera = uiCamera
		self:add(bar)

		local blocker = Class.make(J.PointerArea, uiCamera.width - extraRight, 0, extraRight, 20)
		blocker._camera = uiCamera
		self:add(blocker)
	end

	self._status = Class.make(J.StatusPane, SPDSettings.interfaceSize() > 0)
	local StatusPane = J.StatusPane
	self._status._camera = uiCamera
	StatusPane.heroPaneExtraWidth = heroPaneExtraWidth
	StatusPane.hpBarMaxWidth = hpBarMaxWidth
	StatusPane.buffBarRowMaxWidths = buffBarRowLimits
	StatusPane.buffBarRowAdjusts = buffBarRowAdjusts
	self._status:setRect(
		insets.left,
		if uiSize > 0 then uiCamera.height - 39 - insets.bottom else screentop,
		uiCamera.width - insets.left - insets.right,
		0
	)
	self:add(self._status)

	if uiSize < 2 and largeInsetTop ~= 0 then
		local bar = Class.make(J.SkinnedBlock, uiCamera.width, largeInsetTop, TextureCache.createSolid(0x88000000))
		bar._camera = uiCamera
		self:add(bar)

		local blocker = Class.make(J.PointerArea, 0, 0, uiCamera.width, largeInsetTop)
		blocker._camera = uiCamera
		self:add(blocker)
	end

	self.boss = Class.make(J.BossHealthBar)
	local boss = self.boss
	boss._camera = uiCamera
	boss:setPos((uiCamera.width - boss:width()) / 2, screentop + (if PixelScene.landscape() then 7 else 26))
	if buffBarRowLimits[2] ~= 0 then
		-- if we potentially have a 3rd buff bar row, lower by 7px
		boss:setPos(boss:left(), boss:top() + 7)
	elseif buffBarRowAdjusts[2] ~= 0 then
		boss:setPos(boss:left(), boss:top() + buffBarRowAdjusts[2])
	end
	self:add(boss)

	self.resume = Class.make(J.ResumeIndicator)
	self.resume._camera = uiCamera
	self:add(self.resume)

	self.action = Class.make(J.ActionIndicator)
	self.action._camera = uiCamera
	self:add(self.action)

	self.loot = Class.make(J.LootIndicator)
	self.loot._camera = uiCamera
	self:add(self.loot)

	self.attack = Class.make(J.AttackIndicator)
	self.attack._camera = uiCamera
	self:add(self.attack)

	self.log = Class.make(J.GameLog)
	self.log._camera = uiCamera
	self.log:newLine()
	self:add(self.log)

	if uiSize > 0 then
		self:bringToFront(self._status)
	end

	self.toolbar = Class.make(J.Toolbar)
	local toolbar = self.toolbar
	toolbar._camera = uiCamera
	self:add(toolbar)

	if uiSize == 2 then
		self.inventory = Class.make(J.InventoryPane)
	end
	if self.inventory ~= nil then
		local inventory = self.inventory
		inventory._camera = uiCamera
		inventory:setPos(
			uiCamera.width - inventory:width() - insets.right,
			uiCamera.height - inventory:height() - insets.bottom
		)
		self:add(inventory)

		toolbar:setRect(
			insets.left,
			uiCamera.height - toolbar:height() - inventory:height() - insets.bottom,
			uiCamera.width - insets.right,
			toolbar:height()
		)
	else
		toolbar:setRect(
			insets.left,
			uiCamera.height - toolbar:height() - insets.bottom,
			uiCamera.width - insets.right,
			toolbar:height()
		)
	end

	if insets.bottom > 0 then
		local bar = Class.make(J.SkinnedBlock, uiCamera.width, insets.bottom, TextureCache.createSolid(0x88000000))
		bar._camera = uiCamera
		bar.y = uiCamera.height - insets.bottom
		self:add(bar)

		local blocker = Class.make(J.PointerArea, 0, uiCamera.height - insets.bottom, uiCamera.width, insets.bottom)
		blocker._camera = uiCamera
		self:add(blocker)
	end

	GameScene.layoutTags()
end

arrive = function(self: any)
	local Dungeon, SPDSettings, Camera, Messages, GLog = J.Dungeon, J.SPDSettings, J.Camera, J.Messages, J.GLog
	local InterlevelScene, Statistics = J.InterlevelScene, J.Statistics
	local Mode = InterlevelScene.Mode
	local hero = Dungeon.hero
	local mode = InterlevelScene.mode

	if mode == Mode.RESURRECT then
		J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
		J.ScrollOfTeleportation.appearVFX(hero)
		J.SpellSprite.show(hero, J.SpellSprite.ANKH)
		Class.make(J.Flare, 5, 16):color(0xFFFF00, true):show(self.hero, 4)
	elseif mode == Mode.RETURN then
		if Dungeon.level.pit[hero.pos] and not hero.flying then
			-- delay this so falling into the chasm processes properly
			J.ShatteredPixelDungeon.runOnRenderThread(function()
				J.ScrollOfTeleportation.appearVFX(Dungeon.hero)
			end)
		else
			J.ScrollOfTeleportation.appearVFX(hero)
		end
	elseif mode == Mode.DESCEND or mode == Mode.FALL then
		if hero:isAlive() then
			J.Badges.validateNoKilling()
		end
	end

	local dropped = Dungeon.droppedItems:get(Dungeon.depth)
	if dropped ~= nil then
		local Seed = J.Plant.Seed
		for _, item in dropped do
			local pos = Dungeon.level:randomRespawnCell(nil)
			if pos == -1 then
				pos = Dungeon.level:entrance()
			end
			if Class.isA(item, J.Potion) then
				item:shatter(pos)
			elseif Class.isA(item, Seed) and not Dungeon.isChallenged(J.Challenges.NO_HERBALISM) then
				Dungeon.level:plant(item, pos)
			elseif Class.isA(item, J.Honeypot) then
				Dungeon.level:drop(item:shatter(nil, pos), pos)
			else
				Dungeon.level:drop(item, pos)
			end
		end
		Dungeon.droppedItems:remove(Dungeon.depth)
	end

	hero:next()

	local center = self.hero:center()
	local tile = J.DungeonTilemap.SIZE
	if mode == Mode.FALL or mode == Mode.DESCEND or mode == Mode.CONTINUE then
		Camera.main:snapTo(center.x, f32(center.y - f32(tile * f32(PixelScene.defaultZoom / Camera.main:zoom()))))
	elseif mode == Mode.ASCEND then
		Camera.main:snapTo(center.x, f32(center.y + f32(tile * f32(PixelScene.defaultZoom / Camera.main:zoom()))))
	else
		Camera.main:snapTo(center.x, center.y)
	end
	Camera.main:panTo(self.hero:center(), f32(2.5))

	if mode ~= Mode.NONE then
		if Dungeon.depth == Statistics.deepestFloor and (mode == Mode.DESCEND or mode == Mode.FALL) then
			GLog.h(Messages.get(self, "descend"), Dungeon.depth)
			J.Sample.INSTANCE:play(J.Assets.Sounds.DESCEND)

			local GhostHero = J.DriedRose.GhostHero
			for _, ch in J.Actor.chars() do
				if Class.isA(ch, GhostHero) then
					ch:sayAppeared()
				end
			end

			local spawnersAbove = Statistics.spawnersAlive
			if spawnersAbove > 0 and Dungeon.depth <= 25 then
				local DemonSpawner = J.DemonSpawner
				for _, m in Dungeon.level.mobs do
					if Class.isA(m, DemonSpawner) and m.spawnRecorded then
						spawnersAbove -= 1
					end
				end

				if spawnersAbove > 0 then
					GLog.newLine()
					if Dungeon.bossLevel() then
						GLog.n(Messages.get(self, "spawner_warn_final"))
					else
						GLog.n(Messages.get(self, "spawner_warn"))
					end
				end
			end
		elseif mode == Mode.RESET then
			GLog.h(Messages.get(self, "warp"))
		elseif mode == Mode.RESURRECT then
			GLog.h(Messages.get(self, "resurrect"), Dungeon.depth)
		else
			GLog.h(Messages.get(self, "return"), Dungeon.depth)
		end

		local Talent = J.Talent
		if
			hero:hasTalent(Talent.ROGUES_FORESIGHT)
			and Class.isA(Dungeon.level, J.RegularLevel)
			and Dungeon.branch == 0
		then
			local reqSecrets = if Dungeon.level.feeling == J.Level.Feeling.SECRETS then 2 else 1
			for _, r in Dungeon.level:rooms() do
				if Class.isA(r, J.SecretRoom) then
					reqSecrets -= 1
				end
			end

			-- 75%/100% chance, use level's seed so that we get the same result for the same level
			-- offset seed slightly to avoid output patterns
			local Random, Long = J.Random, J.Long
			local seed = Dungeon.seedCurDepth()
			Random.pushGenerator(Long.box(Long.add(seed.hi, seed.lo, 0, 1)))
			if reqSecrets <= 0 and Random.Int(4) < 2 + hero:pointsInTalent(Talent.ROGUES_FORESIGHT) then
				GLog.p(Messages.get(self, "secret_hint"))
			end
			Random.popGenerator()
		end

		local unspentTalents = false
		for i = 1, hero.talents:size() do
			if hero:talentPointsAvailable(i) > 0 then
				unspentTalents = true
				break
			end
		end
		if unspentTalents then
			GLog.newLine()
			GLog.w(Messages.get(hero, "unspent"))
			J.StatusPane.talentBlink = 10
			J.WndHero.lastIdx = 1
		end

		local Feeling, Landmark, Notes = J.Level.Feeling, J.Notes.Landmark, J.Notes
		local feeling = Dungeon.level.feeling
		-- the original's switch: each of these feelings is told and noted
		local landmarks = {
			[Feeling.CHASM] = Landmark.CHASM_FLOOR,
			[Feeling.WATER] = Landmark.WATER_FLOOR,
			[Feeling.GRASS] = Landmark.GRASS_FLOOR,
			[Feeling.DARK] = Landmark.DARK_FLOOR,
			[Feeling.LARGE] = Landmark.LARGE_FLOOR,
			[Feeling.TRAPS] = Landmark.TRAPS_FLOOR,
			[Feeling.SECRETS] = Landmark.SECRETS_FLOOR,
		}
		if landmarks[feeling] ~= nil then
			GLog.w(feeling:desc())
			Notes.add(landmarks[feeling])
		end

		local ChampionEnemy = J.ChampionEnemy
		for _, mob in Dungeon.level.mobs do
			if not mob:buffs(ChampionEnemy):isEmpty() then
				GLog.w(Messages.get(ChampionEnemy, "warn"))
			end
		end

		local ascension = hero:buff(J.AscensionChallenge)
		if ascension ~= nil then
			ascension:saySwitch()
		end

		local DimensionalSundial = J.DimensionalSundial
		DimensionalSundial.sundialWarned = true
		if DimensionalSundial.spawnMultiplierAtCurrentTime() > 1 then
			GLog.w(Messages.get(DimensionalSundial, "warning"))
		else
			DimensionalSundial.sundialWarned = false
		end

		InterlevelScene.mode = Mode.NONE
	end

	-- Tutorial
	local Document = J.Document
	if SPDSettings.intro() then
		if Document.ADVENTURERS_GUIDE:isPageFound(Document.GUIDE_INTRO) then
			GameScene.flashForDocument(Document.ADVENTURERS_GUIDE, Document.GUIDE_INTRO)
		elseif J.ControllerHandler.isControllerConnected() then
			J.GameLog.wipe()
			GLog.p(Messages.get(GameScene, "tutorial_move_controller"))
		elseif SPDSettings.interfaceSize() == 0 then
			J.GameLog.wipe()
			GLog.p(Messages.get(GameScene, "tutorial_move_mobile"))
		else
			J.GameLog.wipe()
			GLog.p(Messages.get(GameScene, "tutorial_move_desktop"))
		end
		self.toolbar.visible = false
		self.toolbar.active = false
		self._status.visible = false
		self._status.active = false
		if self.inventory ~= nil then
			self.inventory.visible = false
			self.inventory.active = false
		end
	end

	if
		not SPDSettings.intro()
		and true
		and J.Rankings.INSTANCE.totalNumber > 0
		and not Document.ADVENTURERS_GUIDE:isPageRead(Document.GUIDE_DIEING)
	then
		GameScene.flashForDocument(Document.ADVENTURERS_GUIDE, Document.GUIDE_DIEING)
	end

	local cata = hero.belongings:getItem(J.TrinketCatalyst)
	if cata ~= nil and cata:hasRolledTrinkets() then
		self:addToFront(Class.make(J.TrinketCatalyst.wndTrinket(), cata))
	end

	if not GameScene.invVisible then
		GameScene.toggleInvPane()
	end
	self:fadeIn()

	-- re-show WndResurrect if needed
	if not hero:isAlive() then
		-- check if hero has an unblessed ankh
		local ankh = nil
		for _, i in hero.belongings:getAllItems(J.Ankh) do
			if not i:isBlessed() then
				ankh = i
			end
		end
		local GamesInProgress = J.GamesInProgress
		if ankh ~= nil and GamesInProgress.gameExists(GamesInProgress.curSlot) then
			local wnd = Class.make(J.WndResurrect, ankh)
			self:add(wnd)
		elseif not J.Revive.settleIfGone() then
			-- Roguelike Dungeon: a death that waited for a revive comes back with its offer, or ends
			-- now when the revive is no longer sold, and reallyDie shows the game over (src/shared/Revive)
			GameScene.gameOver()
		end
	end
end

function GameScene:destroy()
	-- tell the actor thread to finish, then wait for it to complete any actions it may be doing.
	if not self:waitForActorThread(4500, true) then
		error("timeout waiting for actor thread! ", 0)
	end

	J.Emitter.freezeEmitters = false

	GameScene.scene = nil
	J.Badges.saveGlobal()
	J.Journal.saveGlobal()

	PixelScene.destroy(self)
end

function GameScene.endActorThread()
	if actorThread ~= nil and J.Actor.threadAlive(actorThread) then
		J.Actor.keepActorThreadAlive = false
		J.Actor.threadInterrupt(actorThread)
	end
end

-- the thread is a coroutine: an interrupt runs it until it waits again, so there is no time to wait
function GameScene:waitForActorThread(_msToWait: number, interrupt: boolean): boolean
	local Actor = J.Actor
	if actorThread == nil or not Actor.threadAlive(actorThread) then
		return true
	end
	if interrupt then
		Actor.threadInterrupt(actorThread)
	end
	return not Actor.processing()
end

function GameScene:onPause()
	local ok, err = pcall(function()
		if not J.Dungeon.hero._ready then
			self:waitForActorThread(500, false)
		end
		J.Dungeon.saveAll()
		J.Badges.saveGlobal()
		J.Journal.saveGlobal()
	end)
	if not ok then
		if Jm.catches(err, "IOException") then
			J.ShatteredPixelDungeon.reportException(err)
		else
			error(err, 0)
		end
	end
end

function GameScene:update()
	lastOffset = nil
	local Dungeon, Actor, Game = J.Dungeon, J.Actor, J.Game

	if GameScene.updateItemDisplays then
		GameScene.updateItemDisplays = false
		J.QuickSlotButton.refresh()
		J.InventoryPane.refresh()
		local ActionIndicator = J.ActionIndicator
		if Class.isA(ActionIndicator.action, J.MeleeWeapon.Charger) then
			-- Champion weapon swap uses items, needs refreshing whenever item displays are updated
			ActionIndicator.refresh()
		end
	end

	if Dungeon.hero == nil or GameScene.scene == nil then
		return
	end

	PixelScene.update(self)

	if self.notifyDelay > 0 then
		self.notifyDelay = f32(self.notifyDelay - Game.elapsed)
	end

	if not J.Emitter.freezeEmitters then
		waterOfs = f32(waterOfs - f32(5 * Game.elapsed))
		self.water:offsetTo(0, waterOfs)
		waterOfs = self.water:offsetY() -- re-assign to account for auto adjust
	end

	if not Actor.processing() and Dungeon.hero:isAlive() then
		if actorThread == nil or not Actor.threadAlive(actorThread) then
			actorThread = Actor.newThread()
			Actor.keepActorThreadAlive = true
			Actor.threadNotify(actorThread :: thread)
		elseif self.notifyDelay <= 0 then
			self.notifyDelay = f32(self.notifyDelay + f32(1 / 60))
			Actor.threadNotify(actorThread :: thread)
		end
	end

	-- A thread waiting for a sprite wakes when the sprite stops moving (its notifyAll(), in the
	-- members' update above) and runs alongside the rest of the frame, so the check above still
	-- finds it processing: it is resumed after that check.
	if actorThread ~= nil then
		Actor.threadPoll(actorThread)
	end

	if Dungeon.hero._ready and Dungeon.hero.paralysed == 0 then
		self.log:newLine()
	end

	-- the tags once the HUD is ported
	local attack, loot, action, resume = self.attack, self.loot, self.action, self.resume
	local attackActive = attack ~= nil and attack.active
	local lootVisible = loot ~= nil and loot.visible
	local actionVisible = action ~= nil and action.visible
	local resumeVisible = resume ~= nil and resume.visible
	if GameScene.updateTags then
		self.tagAttack = attackActive
		self.tagLoot = lootVisible
		self.tagAction = actionVisible
		self.tagResume = resumeVisible

		GameScene.layoutTags()
	elseif
		self.tagAttack ~= attackActive
		or self.tagLoot ~= lootVisible
		or self.tagAction ~= actionVisible
		or self.tagResume ~= resumeVisible
	then
		local tagAppearing = (attackActive and not self.tagAttack)
			or (lootVisible and not self.tagLoot)
			or (actionVisible and not self.tagAction)
			or (resumeVisible and not self.tagResume)

		self.tagAttack = attackActive
		self.tagLoot = lootVisible
		self.tagAction = actionVisible
		self.tagResume = resumeVisible

		-- if a new tag appears, re-layout tags immediately
		-- otherwise, wait until the hero acts, so as to not suddenly change their position
		if tagAppearing then
			GameScene.layoutTags()
		else
			GameScene.tagDisappeared = true
		end
	end

	cellSelector:enable(Dungeon.hero._ready)

	if not self.toDestroy:isEmpty() then
		for _, g in self.toDestroy do
			g:destroy()
		end
		self.toDestroy:clear()
	end
end

function GameScene:erase(g: any): any
	local result = PixelScene.erase(self, g)
	if Class.isA(result, J.Window) then
		lastOffset = result:getOffset()
	end
	return result
end

function GameScene.layoutTags()
	GameScene.updateTags = false

	local scene = GameScene.scene
	if scene == nil then
		return
	end

	local Camera, SPDSettings, Game = J.Camera, J.SPDSettings, J.Game
	local uiCamera = PixelScene.uiCamera

	-- move the camera center up a bit if we're on full UI and it is taking up lots of space
	if scene.inventory ~= nil and scene.inventory.visible and (uiCamera.width < 460 and uiCamera.height < 300) then
		Camera.main:setCenterOffset(0, f32(math.min(300 - uiCamera.height, 460 - uiCamera.width) / Camera.main:zoom()))
	else
		Camera.main:setCenterOffset(0, 0)
	end

	-- adjust spacing for elements based on display cutouts
	-- We use ALL here as some elements can be a fair but up the side of the screen
	local insets = Game.platform:getSafeInsets(J.PlatformSupport.INSET_ALL)
	insets = insets:scale(f32(1 / uiCamera:zoom()))

	local tagsOnLeft = SPDSettings.flipTags()
	local Tag = J.Tag
	local tagWidth = f32(Tag.SIZE + (if tagsOnLeft then insets.left else insets.right))
	local tagLeft = if tagsOnLeft then 0 else uiCamera.width - tagWidth

	-- the log, the toolbar and the status pane once the HUD is ported
	local toolbar, status, log = scene.toolbar, scene._status, scene.log
	local bottomPane = if SPDSettings.interfaceSize() == 0 then toolbar else status
	if bottomPane ~= nil and log ~= nil then
		local y = bottomPane:top() - 2
		if SPDSettings.interfaceSize() == 0 then
			if tagsOnLeft then
				log:setRect(tagWidth, y, uiCamera.width - tagWidth - insets.right, 0)
			else
				log:setRect(insets.left, y, uiCamera.width - tagWidth - insets.left, 0)
			end
		else
			if tagsOnLeft then
				log:setRect(tagWidth, y, 160 - tagWidth, 0)
			else
				log:setRect(insets.left, y, 160 - insets.left, 0)
			end
		end
	end

	if toolbar == nil then
		return
	end
	local pos = toolbar:top()
	if tagsOnLeft and SPDSettings.interfaceSize() > 0 and status ~= nil then
		pos = status:top()
	end

	if scene.tagAttack then
		scene.attack:setRect(tagLeft, pos - Tag.SIZE, tagWidth, Tag.SIZE)
		scene.attack:flip(tagsOnLeft)
		pos = scene.attack:top()
	end

	if scene.tagLoot then
		scene.loot:setRect(tagLeft, pos - Tag.SIZE, tagWidth, Tag.SIZE)
		scene.loot:flip(tagsOnLeft)
		pos = scene.loot:top()
	end

	if scene.tagAction then
		scene.action:setRect(tagLeft, pos - Tag.SIZE, tagWidth, Tag.SIZE)
		scene.action:flip(tagsOnLeft)
		pos = scene.action:top()
	end

	if scene.tagResume then
		scene.resume:setRect(tagLeft, pos - Tag.SIZE, tagWidth, Tag.SIZE)
		scene.resume:flip(tagsOnLeft)
	end
end

function GameScene:onBackPressed()
	if not GameScene.cancel() then
		local wnd = Class.make(J.WndGame)
		self:add(wnd)
	end
end

function GameScene:addCustomTile(visual: any)
	local t = visual:create()
	self.customTiles:add(t)
	self.customTilemaps:add(t)
end

function GameScene:addCustomTerrain(visual: any)
	local t = visual:create()
	self.customTerrain:add(t)
	self.customTilemaps:add(t)
end

function GameScene:addCustomWall(visual: any)
	local t = visual:create()
	self.customWalls:add(t)
	self.customTilemaps:add(t)
end

function GameScene:addHeapSprite(heap: any)
	local sprite = self.heaps:recycle(J.ItemSprite)
	heap.sprite = sprite
	sprite:revive()
	sprite:link(heap)
	self.heaps:add(sprite)
end

function GameScene:addDiscardedSprite(heap: any)
	heap.sprite = self.heaps:recycle(J.DiscardedItemSprite)
	heap.sprite:revive()
	heap.sprite:link(heap)
	self.heaps:add(heap.sprite)
end

function GameScene:addBlobSprite(gas: any)
	if gas.emitter == nil then
		self.gases:add(Class.make(J.BlobEmitter, gas))
	end
end

function GameScene:addMobSprite(mob: any)
	local sprite = mob:sprite_()
	sprite.visible = sprite.visibleOutOfFFOV or J.Dungeon.level.heroFOV[mob.pos]
	self.mobs:add(sprite)
	sprite:link(mob)
	GameScene.sortMobSprites()
end

-- ensures that mob sprites are drawn from top to bottom, in case of overlap
function GameScene.sortMobSprites()
	local scene = GameScene.scene
	if scene ~= nil then
		local Visual = J.Visual
		scene.mobs:sort(function(a: any, b: any): number
			-- elements that aren't visual go to the end of the list
			local va, vb = Class.isA(a, Visual), Class.isA(b, Visual)
			if va and vb then
				local d = f32(f32(a.y + a:height()) - f32(b.y + b:height()))
				return if d > 0 then 1 elseif d < 0 then -1 else 0
			elseif va then
				return -1
			elseif vb then
				return 1
			else
				return 0
			end
		end)
	end
end

function GameScene:prompt(text: string?)
	if self._prompt ~= nil then
		self._prompt:killAndErase()
		self.toDestroy:add(self._prompt)
		self._prompt = nil
	end

	if text ~= nil then
		local uiCamera = PixelScene.uiCamera
		local prompt = Class.make(J.Toast, text)
		prompt.onClose = function()
			GameScene.cancel()
		end
		self._prompt = prompt
		prompt._camera = uiCamera
		prompt:setPos((uiCamera.width - prompt:width()) / 2, uiCamera.height - 60)

		local inventory = self.inventory
		if inventory ~= nil and inventory.visible and prompt:right() > inventory:left() - 10 then
			prompt:setPos(inventory:left() - prompt:width() - 10, prompt:top())
		end

		self:add(prompt)
	end
end

function GameScene:showBanner(banner: any)
	local uiCamera = PixelScene.uiCamera
	banner._camera = uiCamera

	local offset = J.Camera.main.centerOffset.y
	banner.x = PixelScene.align(uiCamera, (uiCamera.width - banner._width) / 2)
	banner.y = PixelScene.align(uiCamera, (uiCamera.height - banner._height) / 2 - 32 - offset)

	self:addToFront(banner)
end

-- the members of a group, as the original's for-each over `members` sees them (erased ones are null)
local function membersOf(group: any): { any }
	local out = {}
	local a = group.members._a
	for i = 1, group.length do
		if a[i] ~= nil then
			table.insert(out, a[i])
		end
	end
	return out
end

-- -------------------------------------------------------

-- The static add(Blob), add(Heap), add(Mob), add(Mob, float), add(EmoIcon),
-- add(CharHealthIndicator), add(CustomTilemap, boolean), and the instance's add(Gizmo) it shares a
-- name with (called on a GameScene).
function GameScene.add(a: any, b: any?): any
	if Class.isA(a, GameScene) then
		return PixelScene.add(a, b)
	end
	local scene = GameScene.scene
	if Class.isA(a, J.Blob) then
		J.Actor.add(a)
		if scene ~= nil then
			scene:addBlobSprite(a)
		end
	elseif Class.isA(a, J.Heap) then
		if scene ~= nil then
			-- heaps that aren't added as part of levelgen don't count for exploration bonus
			a.autoExplored = true
			scene:addHeapSprite(a)
		end
	elseif Class.isA(a, J.Mob) then
		local Actor, Dungeon = J.Actor, J.Dungeon
		local delay = b or 0
		Dungeon.level.mobs:add(a)
		-- mobs added on partial turns wait until next full turn to act
		delay = f32(f32(math.ceil(f32(Actor.now() + delay))) - Actor.now())
		if scene ~= nil then
			scene:addMobSprite(a)
			Actor.addDelayed(a, delay)
			a:spendToWhole()
		end
	elseif Class.isA(a, J.EmoIcon) then
		scene.emoicons:add(a)
	elseif Class.isA(a, J.CustomTilemap) then
		if scene == nil then
			return nil
		end
		if b then
			scene:addCustomWall(a)
		else
			scene:addCustomTile(a)
		end
	else
		-- CharHealthIndicator
		if scene ~= nil then
			scene.healthIndicators:add(a)
		end
	end
	return nil
end

function GameScene.discard(heap: any)
	if GameScene.scene ~= nil then
		GameScene.scene:addDiscardedSprite(heap)
	end
end

function GameScene.addSprite(mob: any)
	GameScene.scene:addMobSprite(mob)
end

function GameScene.effect(effect: any)
	if GameScene.scene ~= nil then
		GameScene.scene.effects:add(effect)
	end
end

function GameScene.effectOverFog(effect: any)
	if GameScene.scene ~= nil then
		GameScene.scene.overFogEffects:add(effect)
	end
end

function GameScene.checkedCell(pos: number, source: number): any
	if GameScene.scene ~= nil then
		local check = GameScene.scene.checkedCells:recycle(J.CheckedCell)
		check:reset(pos, source)
		return check
	else
		return nil
	end
end

-- targetedCell(pos, color, delay) and targetedCell(pos, delay)
function GameScene.targetedCell(pos: number, a: number, b: number?): any
	local delay = if b ~= nil then b else a
	local scene = GameScene.scene
	if scene ~= nil then
		local TargetedCell, Actor = J.TargetedCell, J.Actor
		local cell
		if TargetedCell.cells:containsKey(pos) then
			cell = TargetedCell.cells:get(pos)
			cell:reset(pos, f32(Actor.now() + delay))
			return cell
		end
		cell = scene.targetedCells:recycle(TargetedCell)
		cell:reset(pos, f32(Actor.now() + delay))
		return cell
	else
		return nil
	end
end

function GameScene.ripple(pos: number): any
	if GameScene.scene ~= nil then
		local ripple = GameScene.scene.ripples:recycle(J.Ripple)
		ripple:reset(pos)
		return ripple
	else
		return nil
	end
end

function GameScene.spellSprite(): any
	return GameScene.scene.spells:recycle(J.SpellSprite)
end

function GameScene.emitter(): any
	if GameScene.scene ~= nil then
		local emitter = GameScene.scene.emitters:recycle(J.Emitter)
		emitter:revive()
		return emitter
	else
		return nil
	end
end

function GameScene.floorEmitter(): any
	if GameScene.scene ~= nil then
		local emitter = GameScene.scene.floorEmitters:recycle(J.Emitter)
		emitter:revive()
		return emitter
	else
		return nil
	end
end

function GameScene.status(): any
	return if GameScene.scene ~= nil then GameScene.scene.statuses:recycle(J.FloatingText) else nil
end

function GameScene.pickUp(item: any, pos: number)
	if GameScene.scene ~= nil and GameScene.scene.toolbar ~= nil then
		GameScene.scene.toolbar:pickup(item, pos)
	end
end

function GameScene.pickUpJournal(item: any, pos: number)
	if GameScene.scene ~= nil and GameScene.scene.menu ~= nil then
		GameScene.scene.menu:pickup(item, pos)
	end
end

function GameScene.flashForDocument(doc: any, page: string)
	local scene = GameScene.scene
	if scene ~= nil then
		local Document, Messages, GLog = J.Document, J.Messages, J.GLog
		if doc == Document.ADVENTURERS_GUIDE then
			local Guidebook = J.Guidebook
			if page ~= Document.GUIDE_INTRO then
				if J.SPDSettings.interfaceSize() == 0 then
					GLog.p(Messages.get(Guidebook, "hint_mobile"))
				else
					local KeyBindings = J.KeyBindings
					GLog.p(
						Messages.get(
							Guidebook,
							"hint_desktop",
							KeyBindings.getKeyName(
								KeyBindings.getFirstKeyForAction(
									J.SPDAction.JOURNAL,
									J.ControllerHandler.isControllerConnected()
								)
							)
						)
					)
				end
			end
			J.Dungeon.hero.sprite:showStatus(J.CharSprite.POSITIVE, Messages.get(Guidebook, "hint_status"))
		end
		if scene.menu ~= nil then
			scene.menu:flashForPage(doc, page)
		end
	end
end

function GameScene.endIntro()
	local scene = GameScene.scene
	if scene ~= nil then
		local SPDSettings, Messages, GLog = J.SPDSettings, J.Messages, J.GLog
		SPDSettings.intro(false)
		local tween = Class.make(J.Tweener, scene, 2)
		tween.updateValues = function(_t: any, progress: number)
			local status, toolbar, inventory = scene._status, scene.toolbar, scene.inventory
			if progress <= 0.5 then
				if status ~= nil then
					status:alpha(f32(2 * progress))
					status.visible = true
					status.active = true
				end
				if toolbar ~= nil then
					toolbar.visible = false
					toolbar.active = false
				end
				if inventory ~= nil then
					inventory.visible = false
					inventory.active = false
				end
			else
				if status ~= nil then
					status:alpha(1)
					status.visible = true
					status.active = true
				end
				if toolbar ~= nil then
					toolbar:alpha(f32((progress - 0.5) * 2))
					toolbar.visible = true
					toolbar.active = true
				end
				if inventory ~= nil then
					inventory.visible = true
					inventory.active = true
					inventory:alpha(f32((progress - 0.5) * 2))
				end
			end
		end
		scene:add(tween)
		J.GameLog.wipe()
		if SPDSettings.interfaceSize() == 0 then
			GLog.p(Messages.get(GameScene, "tutorial_ui_mobile"))
		else
			local KeyBindings, SPDAction, connected =
				J.KeyBindings, J.SPDAction, J.ControllerHandler.isControllerConnected()
			GLog.p(
				Messages.get(
					GameScene,
					"tutorial_ui_desktop",
					KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(SPDAction.HERO_INFO, connected)),
					KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(SPDAction.INVENTORY, connected))
				)
			)
		end

		-- clear hidden doors, it's floor 1 so there are only the entrance ones
		local Dungeon, Terrain = J.Dungeon, J.Terrain
		for i = 0, Dungeon.level:length() - 1 do
			if Dungeon.level.map[i] == Terrain.SECRET_DOOR then
				Dungeon.level:discover(i)
				GameScene.discoverTile(i, Terrain.SECRET_DOOR)
			end
		end
	end
end

function GameScene.updateKeyDisplay()
	if GameScene.scene ~= nil and GameScene.scene.menu ~= nil then
		GameScene.scene.menu:updateKeys()
	end
end

function GameScene.showlevelUpStars()
	if GameScene.scene ~= nil and GameScene.scene._status ~= nil then
		GameScene.scene._status:showStarParticles()
	end
end

function GameScene.updateAvatar()
	if GameScene.scene ~= nil and GameScene.scene._status ~= nil then
		GameScene.scene._status:updateAvatar()
	end
end

function GameScene.resetMap()
	local scene = GameScene.scene
	if scene ~= nil then
		local level = J.Dungeon.level
		scene.tiles:map(level.map, level:width())
		scene.occlusion:map(level.map, level:width())
		scene.visualGrid:map(level.map, level:width())
		scene.terrainFeatures:map(level.map, level:width())
		scene.raisedTerrain:map(level.map, level:width())
		scene.walls:map(level.map, level:width())
	end
	GameScene.updateFog()
end

-- updateMap() updates the whole map; updateMap(cell) one cell and its neighbours
function GameScene.updateMap(cell: number?)
	local scene = GameScene.scene
	if scene == nil then
		return
	end
	if cell == nil then
		scene.tiles:updateMap()
		scene.occlusion:updateMap()
		scene.visualGrid:updateMap()
		scene.terrainFeatures:updateMap()
		scene.raisedTerrain:updateMap()
		scene.walls:updateMap()
		for _, cust in scene.customTilemaps do
			cust:updateMap()
		end
		GameScene.updateFog()
	else
		scene.tiles:updateMapCell(cell)
		scene.occlusion:updateMapCell(cell)
		scene.visualGrid:updateMapCell(cell)
		scene.terrainFeatures:updateMapCell(cell)
		scene.raisedTerrain:updateMapCell(cell)
		scene.walls:updateMapCell(cell)
		for _, cust in scene.customTilemaps do
			cust:updateMapCell(cell)
		end
		-- update adjacent cells too
		GameScene.updateFog(cell, 1)
	end
end

function GameScene.plantSeed(cell: number)
	if GameScene.scene ~= nil then
		GameScene.scene.terrainFeatures:growPlant(cell)
	end
end

function GameScene.discoverTile(pos: number, oldValue: number)
	if GameScene.scene ~= nil then
		GameScene.scene.tiles:discover(pos, oldValue)
	end
end

function GameScene.show(wnd: any)
	local scene = GameScene.scene
	if scene ~= nil then
		GameScene.cancel()

		-- If a window is already present (or was just present)
		-- then inherit the offset it had
		if scene.inventory ~= nil and scene.inventory.visible then
			local offsetToInherit = nil
			for _, g in membersOf(scene) do
				if Class.isA(g, J.Window) then
					offsetToInherit = g:getOffset()
				end
			end
			if lastOffset ~= nil then
				offsetToInherit = lastOffset
			end
			if offsetToInherit ~= nil and not offsetToInherit:isZero() then
				wnd:offset(offsetToInherit)
				wnd:boundOffsetWithMargin(3)
			end
		end

		scene:addToFront(wnd)
	end
end

function GameScene.showingWindow(): boolean
	local scene = GameScene.scene
	if scene == nil then
		return false
	end

	for _, g in membersOf(scene) do
		if Class.isA(g, J.Window) then
			return true
		end
	end

	return false
end

function GameScene.interfaceBlockingHero(): boolean
	local scene = GameScene.scene
	if scene == nil then
		return false
	end

	if GameScene.showingWindow() then
		return true
	end

	if scene.inventory ~= nil and scene.inventory:isSelecting() then
		return true
	end

	return false
end

function GameScene.toggleInvPane()
	local scene = GameScene.scene
	if scene ~= nil and scene.inventory ~= nil then
		local uiCamera = PixelScene.uiCamera
		if scene.inventory.visible then
			scene.inventory.visible = false
			scene.inventory.active = false
			GameScene.invVisible = false
			scene.toolbar:setPos(scene.toolbar:left(), uiCamera.height - scene.toolbar:height())
		else
			scene.inventory.visible = true
			scene.inventory.active = true
			GameScene.invVisible = true
			scene.toolbar:setPos(scene.toolbar:left(), scene.inventory:top() - scene.toolbar:height())
		end
		GameScene.layoutTags()
	end
end

function GameScene.centerNextWndOnInvPane()
	local scene = GameScene.scene
	if scene ~= nil and scene.inventory ~= nil and scene.inventory.visible then
		local uiCamera = PixelScene.uiCamera
		lastOffset = Class.make(
			J.Point,
			Jm.toInt(scene.inventory:centerX()) - Jm.idiv(uiCamera.width, 2),
			Jm.toInt(scene.inventory:centerY()) - Jm.idiv(uiCamera.height, 2)
		)
	end
end

function GameScene.nextWndOffset(ofs: any)
	if GameScene.scene ~= nil then
		lastOffset = ofs
	end
end

-- updateFog(), updateFog(x, y, w, h) and updateFog(cell, radius)
function GameScene.updateFog(a: number?, b: number?, w: number?, h: number?)
	local scene = GameScene.scene
	if scene == nil then
		return
	end
	if a == nil then
		scene.fog:updateFog()
		scene.wallBlocking:updateMap()
	elseif w ~= nil then
		scene.fog:updateFogArea(a, b, w, h)
		scene.wallBlocking:updateArea(a, b, w, h)
	else
		scene.fog:updateFog(a, b)
		scene.wallBlocking:updateArea(a, b)
	end
end

function GameScene.afterObserve()
	if GameScene.scene ~= nil then
		local Dungeon = J.Dungeon
		local Ghoul = J.Ghoul
		for _, mob in Dungeon.level.mobs:toArray() do
			if mob.sprite ~= nil then
				mob.sprite.visible = mob.sprite.visibleOutOfFFOV or Dungeon.level.heroFOV[mob.pos]
			end
			if Class.isA(mob, Ghoul) then
				for _, link in mob:buffs(Ghoul.GhoulLifeLink) do
					link:updateVisibility()
				end
			end
		end
	end
end

-- flash(color) and flash(color, lightmode)
function GameScene.flash(color: number, lightmode: boolean?)
	if lightmode == nil then
		lightmode = true
	end
	if GameScene.scene ~= nil then
		-- don't want to do this on the actor thread
		J.ShatteredPixelDungeon.runOnRenderThread(function()
			local scene = GameScene.scene
			-- greater than 0 to account for negative values (which have the first bit set to 1)
			if scene ~= nil then
				if color > 0 and color < 0x01000000 then
					scene:fadeIn(bit32.bor(0xFF000000, color), lightmode)
				else
					scene:fadeIn(color, lightmode)
				end
			end
		end)
	end
end

function GameScene.gameOver()
	local scene = GameScene.scene
	if scene == nil then
		return
	end
	local Messages, Icons, Camera, StyledButton, Chrome = J.Messages, J.Icons, J.Camera, J.StyledButton, J.Chrome
	local uiCamera = PixelScene.uiCamera
	local BannerSprites = J.BannerSprites

	local gameOver = Class.make(J.Banner, BannerSprites.get(BannerSprites.Type.GAME_OVER))
	gameOver:show(0x000000, 2)
	scene:showBanner(gameOver)

	local function fadeWithBanner(button: any)
		button.update = function(b: any)
			b:alpha(f32(gameOver.am ^ 2))
			StyledButton.update(b)
		end
	end

	-- Messages.get(StartScene.class, "new"): the key StartScene's lookup finds
	local restart = Class.make(StyledButton, Chrome.Type.GREY_BUTTON_TR, Messages.get(J.StartScene, "new"), 9)
	restart.onClick = function()
		-- Roguelike Dungeon: a death that waits for a revive ends first (src/shared/Revive)
		if not J.Revive.settle() then
			return
		end
		local GamesInProgress = J.GamesInProgress
		GamesInProgress.selectedClass = J.Dungeon.hero.heroClass
		GamesInProgress.curSlot = GamesInProgress.firstEmpty()
		J.ShatteredPixelDungeon.switchScene(J.HeroSelectScene)
	end
	fadeWithBanner(restart)
	restart:icon(Icons.get(Icons.ENTER))
	restart:alpha(0)
	restart._camera = uiCamera
	local offset = Camera.main.centerOffset.y
	restart:setSize(math.max(80, restart:reqWidth()), 20)
	restart:setPos(
		PixelScene.align(uiCamera, (restart._camera.width - restart:width()) / 2),
		PixelScene.align(uiCamera, (restart._camera.height - restart:height()) / 2 + 8 - offset)
	)
	scene:add(restart)

	-- Messages.get(WndKeyBindings.class, "menu"): the key WndKeyBindings' lookup finds
	local menu = Class.make(StyledButton, Chrome.Type.GREY_BUTTON_TR, Messages.get(J.WndKeyBindings, "menu"), 9)
	menu.onClick = function()
		-- Roguelike Dungeon: a death that waits for a revive ends first (src/shared/Revive)
		if not J.Revive.settle() then
			return
		end
		local wnd = Class.make(J.WndGame)
		GameScene.show(wnd)
	end
	fadeWithBanner(menu)
	menu:icon(Icons.get(Icons.PREFS))
	menu:alpha(0)
	menu._camera = uiCamera
	menu:setSize(math.max(80, menu:reqWidth()), 20)
	menu:setPos(PixelScene.align(uiCamera, (menu._camera.width - menu:width()) / 2), restart:bottom() + 2)
	scene:add(menu)

	-- Roguelike Dungeon: the revive for Robux under them while the death waits (src/shared/Revive)
	J.Revive.addButton(scene, gameOver, restart, menu)
end

function GameScene.bossSlain()
	if J.Dungeon.hero:isAlive() then
		local BannerSprites = J.BannerSprites
		local bossSlain = Class.make(J.Banner, BannerSprites.get(BannerSprites.Type.BOSS_SLAIN))
		bossSlain:show(0xFFFFFF, f32(0.3), 5)
		GameScene.scene:showBanner(bossSlain)

		J.Sample.INSTANCE:play(J.Assets.Sounds.BOSS)
	end
end

function GameScene.handleCell(cell: number)
	cellSelector:select(cell, J.PointerEvent.LEFT)
end

local defaultCellListener: any = nil

function GameScene.selectCell(listener: any)
	if cellSelector.listener ~= nil and cellSelector.listener ~= defaultCellListener then
		cellSelector.listener:onSelect(nil)
	end
	cellSelector.listener = listener
	cellSelector.enabled = J.Dungeon.hero._ready
	if GameScene.scene ~= nil then
		GameScene.scene:prompt(listener:prompt())
	end
end

function GameScene.cancelCellSelector(): boolean
	if cellSelector.listener ~= nil and cellSelector.listener ~= defaultCellListener then
		cellSelector:resetKeyHold()
		cellSelector:cancel()
		return true
	else
		return false
	end
end

function GameScene.selectItem(listener: any): any
	GameScene.cancel()

	local scene = GameScene.scene
	if scene ~= nil then
		-- TODO can the inventory pane work in these cases? bad to fallback to mobile window
		if scene.inventory ~= nil and scene.inventory.visible and not GameScene.showingWindow() then
			scene.inventory:setSelector(listener)
			return nil
		else
			local wnd = J.WndBag.getBag(listener)
			GameScene.show(wnd)
			return wnd
		end
	end

	return nil
end

-- the original's branches, kept apart
-- selene: allow(if_same_then_else)
function GameScene:saveWindows()
	if self.members == nil then
		return
	end

	PixelScene.saveWindows(self)
	local scene = GameScene.scene
	if scene ~= nil and scene.inventory ~= nil and scene.inventory:getSelector() ~= nil then
		savedSelector = scene.inventory:getSelector()
	else
		local WndBag, WndConfirmCancel, WndUpgrade = J.WndBag, J.InventoryScroll.WndConfirmCancel, J.WndUpgrade
		for _, g in self.members:toArray() do
			if Class.isA(g, WndBag) then
				savedSelector = g:getSelector()
			-- also keeps selector active over inventory scroll cancel and upgrade window
			elseif Class.isA(g, WndConfirmCancel) then
				savedSelector = g:getItemSelector()
			elseif Class.isA(g, WndUpgrade) then
				savedSelector = g:getItemSelector()
			end
		end
	end
end

function GameScene:restoreWindows()
	PixelScene.restoreWindows(self)
	if savedSelector ~= nil then
		local scene = GameScene.scene
		if scene ~= nil and scene.inventory ~= nil then
			scene.inventory:setSelector(savedSelector)
		else
			self:addToFront(Class.make(J.WndBag, J.Dungeon.hero.belongings.backpack, savedSelector))
		end
		savedSelector = nil
	end
end

function GameScene.cancel(): boolean
	cellSelector:resetKeyHold()
	local hero = J.Dungeon.hero
	if hero ~= nil and (hero.curAction ~= nil or hero.resting) then
		hero.curAction = nil
		hero.resting = false
		return true
	else
		return GameScene.cancelCellSelector()
	end
end

function GameScene.ready()
	GameScene.selectCell(defaultCellListener)
	J.QuickSlotButton.cancel()
	J.InventoryPane.cancelTargeting()
	local scene = GameScene.scene
	if scene ~= nil and scene.toolbar ~= nil then
		scene.toolbar.examining = false
	end
	if GameScene.tagDisappeared then
		GameScene.tagDisappeared = false
		GameScene.updateTags = true
	end
end

function GameScene.checkKeyHold()
	cellSelector:processKeyHold()
end

function GameScene.resetKeyHold()
	cellSelector:resetKeyHold()
end

local function getObjectsAtCell(cell: number): any
	local Dungeon, Actor, Char = J.Dungeon, J.Actor, J.Char
	local objects = Class.make(J.ArrayList)

	local ch = Actor.findChar(cell)
	if ch ~= nil and ch ~= Dungeon.hero then
		if Dungeon.level.heroFOV[cell] or Char.hasProp(ch, Char.Property.OBJECT) then
			objects:add(ch)
		end
	end

	local heap = Dungeon.level.heaps:get(cell)
	if heap ~= nil and heap.seen then
		objects:add(heap)
	end

	local plant = Dungeon.level.plants:get(cell)
	if plant ~= nil then
		objects:add(plant)
	end

	if cell == Dungeon.hero.pos then
		objects:add(Dungeon.hero)
	end

	local trap = Dungeon.level.traps:get(cell)
	if trap ~= nil and trap.visible then
		objects:add(trap)
	end

	return objects
end

-- the original's branches, kept apart
-- selene: allow(if_same_then_else)
local function getObjectNames(objects: any): any
	local Messages = J.Messages
	local names = Class.make(J.ArrayList)
	for _, obj in objects do
		if Class.isA(obj, J.Hero) then
			names:add(string.upper(obj:className()))
		elseif Class.isA(obj, J.Mob) then
			names:add(Messages.titleCase(obj:name()))
		elseif Class.isA(obj, J.Heap) then
			names:add(Messages.titleCase(obj:title()))
		elseif Class.isA(obj, J.Plant) then
			names:add(Messages.titleCase(obj:name()))
		elseif Class.isA(obj, J.Trap) then
			names:add(Messages.titleCase(obj:name()))
		end
	end
	return names
end

local function badCell(cell: number?): boolean
	local level = J.Dungeon.level
	return cell == nil or cell < 0 or cell > level:length() or (not level.visited[cell] and not level.mapped[cell])
end

function GameScene.examineCell(cell: number?)
	if badCell(cell) then
		return
	end

	local objects = getObjectsAtCell(cell :: number)

	if objects:isEmpty() then
		local wnd = Class.make(J.WndInfoCell, cell)
		GameScene.show(wnd)
	elseif objects:size() == 1 then
		GameScene.examineObject(objects:get(0))
	else
		-- String[] names = ...toArray(new String[0]), passed as WndOptions' varargs: one option each
		local names = getObjectNames(objects):toList()
		local Icons, Messages = J.Icons, J.Messages

		local wnd = Class.makeWith(
			J.WndOptions,
			{
				onSelect = function(_w: any, index: number)
					GameScene.examineObject(objects:get(index))
				end,
			},
			Icons.get(Icons.INFO),
			Messages.get(GameScene, "choose_examine"),
			Messages.get(GameScene, "multiple_examine"),
			table.unpack(names)
		)
		GameScene.show(wnd)
	end
end

function GameScene.examineObject(o: any)
	local Dungeon, Document, Messages = J.Dungeon, J.Document, J.Messages
	local wnd = nil
	if o == Dungeon.hero then
		wnd = Class.make(J.WndHero)
	elseif Class.isA(o, J.Mob) and o:isActive() then
		wnd = Class.make(J.WndInfoMob, o)
		GameScene.show(wnd)
		if Class.isA(o, J.Snake) and not Document.ADVENTURERS_GUIDE:isPageRead(Document.GUIDE_SURPRISE_ATKS) then
			GameScene.flashForDocument(Document.ADVENTURERS_GUIDE, Document.GUIDE_SURPRISE_ATKS)
		end
		return
	elseif Class.isA(o, J.Heap) and not o:isEmpty() then
		wnd = Class.make(J.WndInfoItem, o)
	elseif Class.isA(o, J.Plant) then
		wnd = Class.make(J.WndInfoPlant, o)
		GameScene.show(wnd)
		-- plants can be harmful to trample, so let the player ID just by examine
		J.Bestiary.setSeen(Class.of(o))
		return
	elseif Class.isA(o, J.Trap) then
		wnd = Class.make(J.WndInfoTrap, o)
		GameScene.show(wnd)
		-- traps are often harmful to trigger, so let the player ID just by examine
		J.Bestiary.setSeen(Class.of(o))
		return
	else
		wnd = Class.make(J.WndMessage, Messages.get(GameScene, "dont_know"))
	end
	if wnd ~= nil then
		GameScene.show(wnd)
	end
end

-- the right-click menu of defaultCellListener (desktop only); RightClickMenu and WndInfoCell are
-- other packages': nothing opens until both are ported
-- the original's branches, kept apart
-- selene: allow(if_same_then_else)
local function rightClickMenu(cell: number?)
	if badCell(cell) then
		return
	end
	local c = cell :: number
	local Dungeon, Messages, Icons, Char = J.Dungeon, J.Messages, J.Icons, J.Char

	local objects = getObjectsAtCell(c)
	local textLines = getObjectNames(objects)

	-- determine title and image
	local title, image = nil, nil
	local first = if objects:isEmpty() then nil else objects:get(0)
	if objects:isEmpty() then
		title = J.WndInfoCell.cellName(c)
		image = J.WndInfoCell.cellImage(c)
	elseif objects:size() > 1 then
		title = Messages.get(GameScene, "multiple")
		image = Icons.get(Icons.INFO)
	elseif Class.isA(first, J.Hero) then
		title = textLines:removeAt(0)
		image = J.HeroSprite.avatar(first)
	elseif Class.isA(first, J.Mob) then
		title = textLines:removeAt(0)
		image = first:sprite_()
	elseif Class.isA(first, J.Heap) then
		title = textLines:removeAt(0)
		image = Class.make(J.ItemSprite, first)
	elseif Class.isA(first, J.Plant) then
		title = textLines:removeAt(0)
		image = J.TerrainFeaturesTilemap.tile(c, Dungeon.level.map[c])
	elseif Class.isA(first, J.Trap) then
		title = textLines:removeAt(0)
		image = J.TerrainFeaturesTilemap.tile(c, Dungeon.level.map[c])
	end

	-- determine first text line
	if objects:isEmpty() then
		textLines:add(0, Messages.get(GameScene, "go_here"))
	elseif Class.isA(first, J.Hero) then
		textLines:add(0, Messages.get(GameScene, "cancel"))
	elseif Class.isA(first, J.Mob) then
		if first.alignment ~= Char.Alignment.ENEMY then
			textLines:add(0, Messages.get(GameScene, "interact"))
		else
			textLines:add(0, Messages.get(GameScene, "attack"))
		end
	elseif Class.isA(first, J.Heap) then
		local Type = J.Heap.Type
		if first.type == Type.HEAP then
			textLines:add(0, Messages.get(GameScene, "pick_up"))
		elseif first.type == Type.FOR_SALE then
			textLines:add(0, Messages.get(GameScene, "purchase"))
		else
			textLines:add(0, Messages.get(GameScene, "interact"))
		end
	elseif Class.isA(first, J.Plant) then
		textLines:add(0, Messages.get(GameScene, "trample"))
	elseif Class.isA(first, J.Trap) then
		textLines:add(0, Messages.get(GameScene, "interact"))
	end

	-- final text formatting
	if objects:size() > 1 then
		textLines:add(0, "_" .. textLines:removeAt(0) .. ":_ " .. textLines:get(0))
		for i = 1, textLines:size() - 1 do
			textLines:add(i, "_" .. Messages.get(GameScene, "examine") .. ":_ " .. textLines:removeAt(i))
		end
	else
		textLines:add(0, "_" .. textLines:removeAt(0) .. "_")
		textLines:add(1, "_" .. Messages.get(GameScene, "examine") .. "_")
	end

	local menu = Class.makeWith(J.RightClickMenu, {
		onSelect = function(_m: any, index: number)
			if index == 0 then
				GameScene.handleCell(c)
			else
				if objects:size() == 0 then
					GameScene.show(Class.make(J.WndInfoCell, c))
				else
					GameScene.examineObject(objects:get(index - 1))
				end
			end
		end,
	}, image, title, textLines:toArray())
	GameScene.scene:addToFront(menu)
	menu._camera = PixelScene.uiCamera
	local mousePos = J.PointerEvent.currentHoverPos()
	mousePos = menu._camera:screenToCamera(Jm.toInt(mousePos.x), Jm.toInt(mousePos.y))
	menu:setPos(mousePos.x - 3, mousePos.y - 3)
end

function GameScene.__clinit()
	local listener = Class.make(J.CellSelector.Listener)
	listener.onSelect = function(_l: any, cell: number?)
		local hero = J.Dungeon.hero
		if hero:handle(cell) then
			hero:next()
		end
	end
	listener.onRightClick = function(_l: any, cell: number?)
		rightClickMenu(cell)
	end
	listener.prompt = function(): string?
		return nil
	end
	defaultCellListener = listener
end

-- the private static defaultCellListener (for the specs)
function GameScene.defaultCellListener(): any
	return defaultCellListener
end

return GameScene
