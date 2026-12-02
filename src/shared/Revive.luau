-- Roguelike Dungeon: a revive for Robux (docs/DECISIONS.md D9; docs/PORTING.md section 9). Not a
-- port of the original, which sells nothing; the revive itself is the original's blessed ankh
-- (Hero.die), with full health as the owner asked.
-- GPL-3.0-or-later: see LICENSE.
--
-- When the hero dies with no ankh and a revive can be offered (its product is made and its price is
-- known), Hero.die hands the death here instead of ending the run: the run waits, as it waits for
-- the original's WndResurrect. Nothing of the death happens yet: the run is not deleted, the
-- rankings are not written (Dungeon.fail is held, as WndResurrect's instance holds it), no bones
-- are left, nothing is dropped. The original's game over screen comes up at once (GameScene.gameOver
-- and the death sound, as Hero.reallyDie queues them), with one more fixed button under its two:
-- "Revive — <price> R$".
--
-- - Revive: the purchase prompt opens; while it is open the death cannot end. Once a credit is
--   bought and taken, the hero rises where it fell as with a blessed ankh, at full health, every
--   item kept, and the game over screen goes away.
-- - Declined: the original's New game or Menu (or the menu's new game, rankings and main menu).
--   The death is then what the original does at the moment of death: Actor.fixTime, Char.die,
--   Hero.reallyDie (the map revealed, bones, the backpack dropped, the run deleted) and the held
--   Dungeon.fail calls in their order, so the rankings get the same record. Only the game over
--   screen and the death sound are not made twice. Then the button does what it does.
--
-- The n-th revive of a run costs the n-th step's product (src/shared/Products). The number of
-- revives in the run, and a death that waits, are kept in the run's save (game.dat), so a player who
-- leaves at the game over screen finds it again with the same price step, and a run cannot be
-- escaped from death by leaving. Neither key is written while it has its default value, so a run
-- that never died saves exactly what the original saves.
--
-- The store is the client's (src/client/Platform/RobuxRevive), set as Revive.platform:
--   platform:price(n) -> number?   the cached price of the n-th revive, nil when its product is not
--                                  made or its price is not known
--   platform:enabled(n) -> boolean whether the n-th revive's product is made
--   platform:refresh(n)            reads that price again, in the background
--   platform:buy(n, done)          opens the purchase; done(true) once a credit was taken
--   platform:take(done)            takes a credit bought earlier and not used, if there is one
-- Its callbacks come on the game's frame (Game.runOnRenderThread). Without a platform (Lune, a
-- place with no products) nothing is offered and every death is the original's.

local J = require(script.Parent.J)
local Class = J.Class

local Revive = {}

-- the store's side, set by the client
Revive.platform = nil :: any

-- revives bought in this run
Revive.count = 0
-- the death that waits: { cause, fails = { causes Dungeon.fail was called with }, shown, screen }
Revive.pending = nil :: any
-- a purchase prompt is open (or its credit is being taken)
Revive.prompting = false
-- reallyDie is running for a death whose game over screen is already up
Revive.finishing = false

local BUTTON = "roguelike.revive.button"
-- the Revive button's glow: gold, its pulse in radians a second
local GLOW_COLOR = 0xFFC83C
local GLOW_SPEED = 4
local REVIVED = "roguelike.revive.revived"

-- ---------- the price ----------

-- the n of the next revive
function Revive.step(): number
	return Revive.count + 1
end

-- the price of the next revive, or nil when none can be offered
function Revive.price(): number?
	local p = Revive.platform
	if p == nil then
		return nil
	end
	local price = p:price(Revive.step())
	if type(price) ~= "number" or price <= 0 then
		return nil
	end
	return price
end

local function refresh()
	local p = Revive.platform
	if p ~= nil then
		p:refresh(Revive.step())
	end
end

-- ---------- the death ----------

-- Hero.die, for a hero with no ankh: true when the death waits for a revive (the caller returns, as
-- for an ankh), false when it goes on as the original's.
function Revive.offer(hero: any, cause: any): boolean
	-- a hero hurt again while its death waits (the rest of the turn that killed it) is dead already
	if Revive.pending ~= nil then
		return true
	end
	-- the price shown at the next death is read again now, whatever happens to this one
	local price = Revive.price()
	refresh()
	if price == nil then
		return false
	end
	hero:interrupt()
	Revive.prompting = false
	Revive.pending = { cause = cause, fails = {}, shown = true, screen = nil }
	-- the original's game over, as reallyDie queues it
	J.Game.runOnRenderThread(function()
		J.GameScene.gameOver()
		J.Sample.INSTANCE:play(J.Assets.Sounds.DEATH)
	end)
	return true
end

-- Dungeon.fail: true when the call is held for the death that waits
function Revive.holdFail(cause: any): boolean
	local p = Revive.pending
	if p == nil then
		return false
	end
	table.insert(p.fails, cause)
	return true
end

local function removeButton(p: any)
	local screen = p.screen
	if screen ~= nil and screen.revive ~= nil then
		screen.revive:killAndErase()
		screen.revive = nil
		if screen.glow ~= nil then
			screen.glow:killAndErase()
			screen.glow = nil
		end
		-- New game and Menu back where the original puts them
		if screen.arrange ~= nil then
			screen.arrange(false)
		end
	end
end

-- The player declined: the death the original had at the moment of death. Returns false while a
-- purchase is open (the death cannot end then), true otherwise.
function Revive.settle(): boolean
	local p = Revive.pending
	if p == nil then
		return true
	end
	if Revive.prompting then
		return false
	end
	Revive.pending = nil
	removeButton(p)
	local hero = J.Dungeon.hero
	Revive.finishing = p.shown
	local ok, err = pcall(function()
		J.Actor.fixTime()
		J.Char.die(hero, p.cause)
		J.Hero.reallyDie(p.cause)
	end)
	Revive.finishing = false
	if not ok then
		error(err, 0)
	end
	for _, cause in p.fails do
		J.Dungeon.fail(cause)
	end
	return true
end

-- GameScene.create, for a dead hero with no unblessed ankh: a death that waits and can no longer be
-- offered (its product is gone) ends now, and reallyDie shows the game over. True when it did.
function Revive.settleIfGone(): boolean
	local p = Revive.pending
	if p == nil then
		return false
	end
	local platform = Revive.platform
	if platform ~= nil and platform:enabled(Revive.step()) then
		refresh()
		return false
	end
	p.shown = false
	Revive.prompting = false
	Revive.settle()
	return true
end

-- The revive: Hero.die's blessed ankh, at full health (the owner's word: "with full health, every
-- item kept"; the blessed ankh gives a quarter), and the game over screen taken away. The ankh is
-- not counted (Statistics.ankhsUsed, Catalog.countUse): none was used.
function Revive.revive(): boolean
	local p = Revive.pending
	local Dungeon = J.Dungeon
	local hero = Dungeon.hero
	if p == nil or hero == nil then
		return false
	end
	Revive.pending = nil
	Revive.prompting = false
	Revive.count += 1

	hero.HP = hero.HT

	J.PotionOfHealing.cure(hero)
	local Invulnerability = J.Invulnerability
	J.Buff.prolong(hero, Invulnerability, Invulnerability.DURATION)

	local SpellSprite = J.SpellSprite
	SpellSprite.show(hero, SpellSprite.ANKH)
	J.GameScene.flash(0x80FFFF40)
	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
	J.GLog.w(J.Messages.get(REVIVED))

	local screen = p.screen
	if screen ~= nil then
		for _, g in { screen.banner, screen.restart, screen.menu, screen.revive, screen.glow } do
			if g ~= nil then
				g:killAndErase()
			end
		end
	end

	-- the revive is paid for: it is saved now, with the run's new revive count
	local ok, err = pcall(Dungeon.saveAll)
	if not ok then
		if J.Jm.catches(err, "IOException") then
			J.ShatteredPixelDungeon.reportException(err)
		else
			error(err, 0)
		end
	end
	refresh()
	return true
end

-- the Revive button: the purchase opens
function Revive.buy()
	local platform = Revive.platform
	if Revive.pending == nil or Revive.prompting or platform == nil or Revive.price() == nil then
		return
	end
	Revive.prompting = true
	platform:buy(Revive.step(), function(bought: boolean)
		Revive.prompting = false
		if bought then
			Revive.revive()
		end
	end)
end

-- ---------- the game over screen ----------

-- GameScene.gameOver, after its New game and Menu buttons: the Revive button first, above them,
-- while a death waits (the owner asked for it first and glowing, 2026-12-02), with a golden glow
-- pulsing behind it and its face pulsing gold. New game and Menu move
-- down under it, and back to the original's places while it is hidden (no price known) or gone.
-- Its text follows the price as it is read again.
function Revive.addButton(scene: any, gameOver: any, restart: any, menu: any)
	local p = Revive.pending
	if p == nil then
		return
	end
	p.shown = true
	local StyledButton, Chrome, PixelScene = J.StyledButton, J.Chrome, J.PixelScene
	local uiCamera = PixelScene.uiCamera
	local f32 = J.Jm.f32

	local btn = Class.make(StyledButton, Chrome.Type.GREY_BUTTON_TR, "", 9)
	btn:icon(Class.make(J.ItemSprite, J.ItemSpriteSheet.ANKH, nil))
	btn:textColor(J.Window.TITLE_COLOR)
	btn._camera = uiCamera
	btn:alpha(0)

	-- the glow: a golden halo behind the button, flattened to its shape
	local glow = Class.make(J.Halo, 64, GLOW_COLOR, 0)
	glow._camera = uiCamera

	-- where GameScene.gameOver put New game; the Revive button takes that place when shown
	local top = restart.y
	local arranged: boolean? = nil
	local function arrange(shown: boolean)
		if arranged == shown then
			return
		end
		arranged = shown
		local y = top
		if shown then
			btn:setPos(PixelScene.align(uiCamera, (uiCamera.width - btn:width()) / 2), y)
			y = btn:bottom() + 2
		end
		restart:setPos(restart.x, y)
		menu:setPos(menu.x, restart:bottom() + 2)
	end
	local shownPrice: number? = nil
	local function place()
		btn:setSize(math.max(80, btn:reqWidth()), 20)
		arranged = nil
		arrange(btn.visible)
	end
	local t = 0
	btn.update = function(b: any)
		local price = if Revive.pending == p then Revive.price() else nil
		b.visible = price ~= nil
		if price ~= nil and price ~= shownPrice then
			shownPrice = price
			b:text(J.Messages.get(BUTTON, price))
			place()
		end
		arrange(b.visible)
		local fade = if Revive.prompting then 0.3 else f32(gameOver.am ^ 2)
		b:alpha(fade)
		StyledButton.update(b)
		-- the pulse: twice a second between a faint and a bright gold
		t += J.Game.elapsed
		local pulse = 0.5 + 0.5 * math.sin(t * GLOW_SPEED)
		b.bg:tint(GLOW_COLOR, f32(0.15 + 0.3 * pulse))
		glow.visible = b.visible
		glow:alpha(f32(fade * (0.35 + 0.4 * pulse)))
		glow:radius(math.max(b:width(), 40) * 0.75)
		glow.scale.y = glow.scale.x * 0.45
		glow.x = b.x + b:width() / 2 - glow:width() / 2
		glow.y = b.y + b:height() / 2 - glow:height() / 2
	end
	btn.onClick = function(_b: any)
		Revive.buy()
	end
	btn.visible = false
	place()
	scene:add(glow)
	scene:add(btn)
	p.screen = { banner = gameOver, restart = restart, menu = menu, revive = btn, glow = glow, arrange = arrange }

	-- a revive bought earlier and never used (the game closed before its credit was taken) is used
	-- now; otherwise the price is read again for this screen
	local platform = Revive.platform
	if platform ~= nil and not Revive.prompting then
		Revive.prompting = true
		platform:take(function(taken: boolean)
			Revive.prompting = false
			if taken and Revive.pending == p then
				Revive.revive()
			end
		end)
	end
	refresh()
end

-- ---------- the run's save ----------

local COUNT = "roguelike_revives"
local DEATH = "roguelike_death"
local FAILS = "roguelike_death_fails"

-- a cause of death as text: "class <name>" for a class given as the cause, the object's class name
-- for an object, "" for anything else
local function causeName(cause: any): string
	if type(cause) == "table" then
		if rawget(cause, "__fullName") ~= nil then
			return "class " .. cause.__fullName
		end
		local cls = Class.of(cause)
		if cls ~= nil then
			return cls.__fullName
		end
	end
	return ""
end

-- the cause again: a class as a class; an object of a Hero.Doom class as a new object of it (its
-- onDeath writes the rankings and badges, as the original's does); any other object as its class,
-- which is all the rankings keep of it
local function causeOf(name: string): any
	if name == "" then
		return nil
	end
	local isClass = string.sub(name, 1, 6) == "class "
	local cls = Class.byName(if isClass then string.sub(name, 7) else name)
	if cls == nil or isClass then
		return cls
	end
	if Class.extends(cls, J.Hero.Doom) then
		local ok, obj = pcall(Class.instantiate, cls)
		if ok then
			return obj
		end
	end
	return cls
end

-- Dungeon.saveGame, beside Statistics
function Revive.storeInBundle(bundle: any)
	if Revive.count > 0 then
		bundle:put(COUNT, Revive.count)
	end
	local p = Revive.pending
	if p ~= nil then
		bundle:put(DEATH, causeName(p.cause))
		local names = {}
		for _, cause in p.fails do
			table.insert(names, causeName(cause))
		end
		bundle:put(FAILS, table.concat(names, ","))
	end
end

-- Dungeon.loadGame, beside Statistics
function Revive.restoreFromBundle(bundle: any)
	Revive.reset()
	Revive.count = bundle:getInt(COUNT)
	if bundle:contains(DEATH) then
		local fails = {}
		for name in string.gmatch(bundle:getString(FAILS), "[^,]+") do
			table.insert(fails, causeOf(name))
		end
		Revive.pending = { cause = causeOf(bundle:getString(DEATH)), fails = fails, shown = false, screen = nil }
	end
end

-- Dungeon.init: a new run
function Revive.reset()
	Revive.count = 0
	Revive.pending = nil
	Revive.prompting = false
	Revive.finishing = false
end

return Revive
