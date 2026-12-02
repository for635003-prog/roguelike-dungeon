-- Studio only: commands that set up game frames for screenshots and checks (issue #177). A
-- BindableFunction ReplicatedStorage.RDShot, made only when RunService:IsStudio(), runs a command in
-- the game's own VM, so a script run through the Studio bridge can reach the game's state:
--   node tools/studio/st.mjs lua <file> Client, the file doing
--   ReplicatedStorage.RDShot:Invoke("new", "WARRIOR")
-- Commands:
--   state                    scene, depth, hero class and position, the boss if there is one
--   new <CLASS>              a new run in slot 1 (use with the workspace attribute StudioNoSaves)
--   depth <n>                the hero goes down to floor n (a new floor, as stairs make one)
--   put <x> <y>              the hero put on a cell, as a teleport does
--   boss                     on a boss floor: the boss's fight started and the hero put near it
--   act <cell> | <x> <y>     the hero acts on a cell, as a tap does (moves, attacks)
--   armor <ClassName> <tier> the hero wears that armor (its look), upgraded `tier` times
--   lang <code>              the game's language (en, ru...), as the settings window sets it
--   chrome on|off            Roblox's own top bar and core UI shown or hidden
--   reveal                   the floor mapped, as a scroll of magic mapping maps it
--   zoom <n>                 the camera's zoom step, as the settings set it
--   wipe                     the game log emptied
--   wnd <ClassName>          a window of the game opened over the scene
--   strong [lvl]             the hero raised to a level (20), full health
-- On a live server nothing is made.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShotHook = {}

function ShotHook.start(J: any)
	if not RunService:IsStudio() then
		return
	end
	local Class = J.Class

	local function bossOf(): any
		local level = J.Dungeon.level
		if level == nil then
			return nil
		end
		for _, m in level.mobs do
			if m:isAlive() and J.Char.hasProp(m, J.Char.Property.BOSS) then
				return m
			end
		end
		return nil
	end

	local function put(cell: number)
		local hero, level = J.Dungeon.hero, J.Dungeon.level
		if not J.ScrollOfTeleportation.teleportToLocation(hero, cell) then
			J.ScrollOfTeleportation.appear(hero, cell)
			level:occupyCell(hero)
			J.Dungeon.observe()
			J.GameScene.updateFog()
		end
	end

	-- the free passable cell nearest to `cell` at distance at least `minD`
	local function near(cell: number, minD: number): number
		local level = J.Dungeon.level
		local best, bestD = -1, math.huge
		for c = 0, level:length() - 1 do
			local d = level:distance(c, cell)
			if d >= minD and d < bestD and level.passable[c] and not level.pit[c] and J.Actor.findChar(c) == nil then
				best, bestD = c, d
			end
		end
		return best
	end

	local commands = {}

	function commands.state(): string
		local s = J.Game.scene()
		local hero = J.Dungeon.hero
		local boss = bossOf()
		return string.format(
			"scene=%s depth=%s hero=%s pos=%s level=%s w=%s boss=%s",
			if s then Class.simpleName(Class.of(s)) else "nil",
			tostring(J.Dungeon.depth),
			if hero then hero.heroClass:name() else "nil",
			if hero then tostring(hero.pos) else "nil",
			if J.Dungeon.level then Class.simpleName(Class.of(J.Dungeon.level)) else "nil",
			if J.Dungeon.level then tostring(J.Dungeon.level:width()) else "-",
			if boss then Class.simpleName(Class.of(boss)) .. "@" .. boss.pos else "none"
		)
	end

	function commands.new(cls: string): string
		local GamesInProgress, Dungeon = J.GamesInProgress, J.Dungeon
		-- no favourite prompt over the frames (src/client/Platform/SocialPrompts)
		J.GameSettings.put("roguelike_fav_asked", true)
		-- the original's first-run tutorial hides the interface: off, as after a first run
		J.SPDSettings.intro(false)
		GamesInProgress.curSlot = 1
		GamesInProgress.selectedClass = J.HeroClass[cls or "WARRIOR"]
		GamesInProgress.randomizedClass = false
		Dungeon.hero = nil
		Dungeon.daily = false
		Dungeon.dailyReplay = false
		Dungeon.customSeedText = ""
		Dungeon.initSeed()
		J.ActionIndicator.clearAction()
		J.InterlevelScene.mode = J.InterlevelScene.Mode.DESCEND
		J.Game.switchScene(J.InterlevelScene)
		return "starting " .. tostring(cls)
	end

	function commands.depth(n: string): string
		-- the floor's story first: wait for the dungeon
		for _ = 1, 60 do
			local scene = J.Game.scene()
			if scene ~= nil and Class.simpleName(Class.of(scene)) == "GameScene" and not J.Game.switchingScene() then
				break
			end
			task.wait(0.5)
		end
		local level = J.Dungeon.level
		local t = level:getTransition(J.LevelTransition.Type.REGULAR_EXIT)
		t.destDepth = tonumber(n)
		t.destBranch = 0
		J.InterlevelScene.curTransition = t
		J.InterlevelScene.mode = J.InterlevelScene.Mode.DESCEND
		J.Game.switchScene(J.InterlevelScene)
		return "going to " .. n
	end

	function commands.put(x: string, y: string): string
		put(J.Dungeon.level:pointToCell(Class.make(J.Point, tonumber(x), tonumber(y))))
		return commands.state()
	end

	function commands.boss(): string
		local level = J.Dungeon.level
		local name = Class.simpleName(Class.of(level))
		if bossOf() == nil then
			local trigger = -1
			if name == "PrisonBossLevel" then
				trigger = level:pointToCell(Class.make(J.Point, 10, 27)) + level:width()
			elseif name == "CavesBossLevel" then
				trigger = J.CavesBossLevel.pylonPositions[0]
			elseif name == "CityBossLevel" then
				trigger = 7 + 34 * level:width()
			elseif name == "HallsBossLevel" then
				trigger = near(level:entrance(), 3)
			end
			if trigger ~= -1 then
				put(trigger)
			end
		end
		local boss = bossOf()
		if boss ~= nil and level:distance(J.Dungeon.hero.pos, boss.pos) > 4 then
			put(near(boss.pos, 3))
		end
		return commands.state()
	end

	-- `act <cell>` or `act <x> <y>`
	function commands.act(x: string, y: string?): string
		local level = J.Dungeon.level
		local cell = if y == nil then tonumber(x) else level:pointToCell(Class.make(J.Point, tonumber(x), tonumber(y)))
		J.GameScene.handleCell(cell)
		return commands.state()
	end

	function commands.armor(name: string, tier: string): string
		local hero = J.Dungeon.hero
		local armor = Class.make(J[name])
		armor:identify()
		for _ = 1, tonumber(tier) or 0 do
			armor:upgrade()
		end
		hero.belongings._armor = armor
		armor:activate(hero)
		hero.sprite:updateArmor()
		return "wearing " .. name
	end

	-- the floor mapped, as a scroll of magic mapping maps it (no secrets found)
	function commands.reveal(): string
		local level = J.Dungeon.level
		for i = 0, level:length() - 1 do
			if level.discoverable[i] then
				level.mapped[i] = true
			end
		end
		J.GameScene.updateFog()
		J.Dungeon.observe()
		return "mapped"
	end

	-- the camera's zoom step (the settings' zoom), the scene made again
	function commands.zoom(n: string): string
		J.SPDSettings.zoom(tonumber(n))
		J.ShatteredPixelDungeon.seamlessResetScene()
		return "zoom " .. n
	end

	-- every page of the adventurer's guide found, as picking up its torn pages does
	function commands.pages(): string
		local doc = J.Document.ADVENTURERS_GUIDE
		local n = 0
		for _, page in doc:pageNames() do
			if doc:findPage(page) then
				n += 1
			end
		end
		return "found " .. n
	end

	-- a window of the game opened over the scene, by class name (WndJournal, WndHeroInfo...)
	function commands.wnd(name: string): string
		local scene = J.Game.scene()
		scene:addToFront(Class.make(J[name]))
		return "opened " .. name
	end

	-- the game log emptied (the setup's own lines gone before a frame)
	function commands.wipe(): string
		J.GameLog.wipe()
		local scene = J.Game.scene()
		if scene ~= nil and scene.log ~= nil and scene.log.newLine ~= nil then
			pcall(function()
				scene.log:clear()
				scene.log:newLine()
			end)
		end
		return "log wiped"
	end

	-- the hero at a level where a boss does not end the frame at once
	function commands.strong(lvl: string): string
		local hero = J.Dungeon.hero
		hero.lvl = tonumber(lvl) or 20
		hero.STR = 18
		hero:updateHT(true)
		hero.HP = hero.HT
		return "level " .. hero.lvl .. " hp " .. hero.HP
	end

	-- Roblox's own buttons and prompts hidden, for clean frames
	function commands.chrome(on: string): string
		local StarterGui = game:GetService("StarterGui")
		local show = on == "on"
		pcall(function()
			StarterGui:SetCore("TopbarEnabled", show)
		end)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, show)
		return "roblox ui " .. (if show then "on" else "off")
	end

	-- the game's language, as the settings window changes it
	function commands.lang(code: string): string
		local lang = J.Languages.matchCode(code)
		J.SPDSettings.language(lang)
		J.Messages.setup(lang)
		J.ShatteredPixelDungeon.seamlessResetScene()
		return "language " .. lang:code()
	end

	local fn = Instance.new("BindableFunction")
	fn.Name = "RDShot"
	fn.OnInvoke = function(cmd: string, ...: any): string
		local f = commands[cmd]
		if f == nil then
			return "unknown command " .. tostring(cmd)
		end
		local ok, result = pcall(f, ...)
		return if ok then tostring(result) else "error: " .. tostring(result)
	end
	fn.Parent = ReplicatedStorage
end

return ShotHook
