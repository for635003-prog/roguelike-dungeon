-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/AlchemyScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static arrays `inputs`, `combines` and `outputs` are JArrays kept as module locals
-- and exposed as AlchemyScene.inputs/combines/outputs; the other private statics (lastIngredients,
-- lastRecipe, splitAlchGuide, centerW, toolkit) are fields of the class. The private inner classes
-- InputButton, CombineButton and OutputSlot are `AlchemyScene.InputButton` and so on, marked inner:
-- their constructors take the scene first (`outer`, Java's AlchemyScene.this). The anonymous
-- buttons, slots, RadialMenus, the anonymous Window of the guide and the IconTitles of showIdentify
-- are objects of their classes with their overrides assigned (docs/PORTING.md section 3). The field
-- `repeat` is `repeat_` (a Luau keyword). `synchronized (inputs)` disappears (section 7).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local AlchemyScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.AlchemyScene", PixelScene)

local P = "com.shatteredpixel.shatteredpixeldungeon.scenes.AlchemyScene$"

--max of 3 inputs, and 3 potential recipe outputs
local inputs = J.JArray.new(3, nil)
local combines = J.JArray.new(3, nil)
local outputs = J.JArray.new(3, nil)
AlchemyScene.inputs = inputs
AlchemyScene.combines = combines
AlchemyScene.outputs = outputs

AlchemyScene.lastIngredients = nil :: any
AlchemyScene.lastRecipe = nil :: any

AlchemyScene.splitAlchGuide = false
AlchemyScene.centerW = 0

local BTN_SIZE = 28

AlchemyScene.toolkit = nil :: any

function AlchemyScene.__clinit()
	AlchemyScene.lastIngredients = Class.make(J.ArrayList)
end

local InputButton = Class.inner(Class.new(P .. "InputButton", J.Component))
AlchemyScene.InputButton = InputButton
local CombineButton = Class.inner(Class.new(P .. "CombineButton", J.Component))
AlchemyScene.CombineButton = CombineButton
local OutputSlot = Class.inner(Class.new(P .. "OutputSlot", J.Component))
AlchemyScene.OutputSlot = OutputSlot

local function sample(sound: string)
	J.Sample.INSTANCE:play(sound)
end

-- Dungeon.saveAll(), Badges.saveGlobal() and Journal.saveGlobal() in the original's try
local function saveAll()
	local ok, err = pcall(function()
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

-- "Energy: n" with the toolkit's energy after a plus
local function energyText(): string
	local text = J.Messages.get(AlchemyScene, "energy") .. " " .. J.Dungeon.energy
	if AlchemyScene.toolkit ~= nil then
		text ..= "+" .. AlchemyScene.toolkit:availableEnergy()
	end
	return text
end

-- what the two RadialMenus say about the keys: select and cancel
local function radialInfo(selectKey: string, cancelKey: string): string
	local KeyBindings, GameAction, Messages, Toolbar = J.KeyBindings, J.GameAction, J.Messages, J.Toolbar
	local info = ""
	if J.ControllerHandler.controllerActive then
		info ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.LEFT_CLICK, true)) .. ": " .. Messages.get(
			Toolbar,
			selectKey
		) .. "\n"
		info ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.BACK, true)) .. ": " .. Messages.get(
			Toolbar,
			cancelKey
		)
	else
		info ..= Messages.get(J.WndKeyBindings, J.SPDAction.LEFT_CLICK:name()) .. ": " .. Messages.get(
			Toolbar,
			selectKey
		) .. "\n"
		info ..= KeyBindings.getKeyName(KeyBindings.getFirstKeyForAction(GameAction.BACK, false)) .. ": " .. Messages.get(
			Toolbar,
			cancelKey
		)
	end
	return info
end

-- an item put into the first empty input, as the item selector and the radial menu do
local function putInFirstEmpty(scene: any, item: any)
	if item ~= nil and inputs[0] ~= nil then
		local Dungeon = J.Dungeon
		for i = 0, inputs.length - 1 do
			if inputs[i]:item() == nil then
				if Class.isA(item, J.LiquidMetal) or Class.isA(item, J.MissileWeapon) then
					inputs[i]:item(item:detachAll(Dungeon.hero.belongings.backpack))
				else
					inputs[i]:item(item:detach(Dungeon.hero.belongings.backpack))
				end
				break
			end
		end
		scene:updateState()
	end
end

function AlchemyScene:init()
	PixelScene.init(self)
	self.cancel = nil
	self.repeat_ = nil

	self.smokeEmitter = nil
	self.bubbleEmitter = nil
	self.sparkEmitter = nil

	self.lowerBubbles = nil
	self.water = nil

	self.energyIcon = nil
	self.energyLeft = nil
	self.energyAdd = nil
	self.energyAddBlinking = false

	self.alchGuide = nil

	self.inGameScene = true

	local scene = self
	local itemSelector = Class.make(J.WndBag.ItemSelector)
	function itemSelector.textPrompt(_s: any): string
		return J.Messages.get(AlchemyScene, "select")
	end
	function itemSelector.itemSelectable(_s: any, item: any): boolean
		return J.Recipe.usableInRecipe(item)
	end
	function itemSelector.onSelect(_s: any, item: any)
		putInFirstEmpty(scene, item)
	end
	self.itemSelector = itemSelector

	self.saveNeeded = false
end

function AlchemyScene:create()
	PixelScene.create(self)

	local Camera, Dungeon, Messages, Game = J.Camera, J.Dungeon, J.Messages, J.Game
	local Icons, IconButton, Chrome, SPDAction = J.Icons, J.IconButton, J.Chrome, J.SPDAction
	local align = PixelScene.align
	local scene = self

	local w = Camera.main.width
	local h = Camera.main.height
	local insets = self:getCommonInsets()

	self.water = Class.make(J.SkinnedBlock, w, h, Dungeon.level:waterTex())
	self.water.autoAdjust = true
	self:add(self.water)

	local im =
		Class.make(J.Image, J.TextureCache.createGradient(0x66000000, 0x88000000, 0xAA000000, 0xCC000000, 0xFF000000))
	im.angle = 90
	im.x = w
	im.scale.x = f32(h / 5)
	im.scale.y = w
	self:add(im)

	w = Jm.toInt(w - (insets.left + insets.right))
	h = Jm.toInt(h - (insets.top + insets.bottom))

	local btnExit = Class.make(J.ExitButton)
	btnExit.onClick = function(_b: any)
		Game.switchScene(J.GameScene)
	end
	btnExit:setPos(f32(f32(insets.left + w) - btnExit:width()), insets.top)
	self:add(btnExit)

	self.bubbleEmitter = Class.make(J.Emitter)
	self:add(self.bubbleEmitter)

	self.lowerBubbles = Class.make(J.Emitter)
	self:add(self.lowerBubbles)

	local title = Class.make(J.IconTitle, Icons.ALCHEMY:get(), Messages.get(self, "title"))
	title:setSize(200, 0)
	title:setPos(
		f32(insets.left + f32(f32(w - title:reqWidth()) / 2)),
		f32(insets.top + f32(f32(20 - title:height()) / 2))
	)
	align(title)
	self:add(title)

	local pw = math.min(50 + w // 2, 150)
	local left = Jm.toInt(insets.left) + (w - pw) // 2

	AlchemyScene.centerW = left + pw // 2

	local pos = Jm.toInt(insets.top) + Jm.idiv(h - 120, 2)

	if AlchemyScene.splitAlchGuide and w >= 300 and h >= PixelScene.MIN_HEIGHT_FULL then
		pw = math.min(150, w // 2)
		left = (w // 2 - pw)
		AlchemyScene.centerW = left + pw // 2

		local guideBG = Chrome.get(Chrome.Type.TOAST)
		guideBG:size(126 + guideBG:marginHor(), math.min(Camera.main.height - 18, 191 + guideBG:marginVer()))
		guideBG.y = math.max(17, f32(insets.top + f32(f32(h - guideBG:height()) / 2)))
		guideBG.x = f32(f32(f32(insets.left + w) - left) - guideBG:width())
		self:add(guideBG)

		self.alchGuide = Class.make(J.WndJournal.AlchemyTab)
		self:add(self.alchGuide)
		self.alchGuide:setRect(
			f32(guideBG.x + guideBG:marginLeft()),
			f32(guideBG.y + guideBG:marginTop()),
			f32(guideBG:width() - guideBG:marginHor()),
			f32(guideBG:height() - guideBG:marginVer())
		)
	else
		AlchemyScene.splitAlchGuide = false
	end

	local desc = PixelScene.renderTextBlock(6)
	desc:maxWidth(pw)
	desc:text(Messages.get(AlchemyScene, "text"))
	desc:setPos(f32(left + f32((pw - desc:width()) / 2)), pos)
	self:add(desc)

	pos = Jm.toInt(pos + f32(desc:height() + 6))

	local inputBG = Chrome.get(Chrome.Type.TOAST_TR)
	inputBG.x = left + 6
	inputBG.y = pos
	inputBG:size(BTN_SIZE + 8, 3 * BTN_SIZE + 4 + 8)
	self:add(inputBG)

	pos += 4

	for i = 0, inputs.length - 1 do
		if inputs[i] == nil then
			inputs[i] = Class.make(InputButton, self)
		else
			--in case the scene was reset without calling destroy() for some reason
			local item = inputs[i]:item()
			inputs[i] = Class.make(InputButton, self)
			if item ~= nil then
				inputs[i]:item(item)
			end
		end
		inputs[i]:setRect(left + 10, pos, BTN_SIZE, BTN_SIZE)
		self:add(inputs[i])
		pos += BTN_SIZE + 2
	end

	local invSelector = Class.make(J.Button)
	invSelector.onClick = function(_b: any)
		if Dungeon.hero ~= nil then
			local bags = Dungeon.hero.belongings:getBags()

			local names = J.JArray.new(bags:size(), nil)
			local images = J.JArray.new(bags:size(), nil)
			for i = 0, bags:size() - 1 do
				names[i] = Messages.titleCase(bags:get(i):name())
				images[i] = Class.make(J.ItemSprite, bags:get(i))
			end
			local info = radialInfo("container_select", "container_cancel")

			local RadialMenu, Toolbar = J.RadialMenu, J.Toolbar
			local bagMenu = Class.make(RadialMenu, Messages.get(Toolbar, "container_prompt"), info, names, images)
			bagMenu.onSelect = function(m: any, idx: number, alt: boolean)
				RadialMenu.onSelect(m, idx, alt)
				local bag = bags:get(idx)
				local items = bag.items:clone()

				for _, i in bag.items do
					if Dungeon.hero.belongings:lostInventory() and not i:keptThroughLostInventory() then
						items:remove(i)
					end
					if not J.Recipe.usableInRecipe(i) then
						items:remove(i)
					end
				end

				if items:size() == 0 then
					J.ShatteredPixelDungeon
						.scene()
						:addToFront(Class.make(J.WndMessage, Messages.get(AlchemyScene, "no_items")))
					return
				end

				local itemNames = J.JArray.new(items:size(), nil)
				local itemIcons = J.JArray.new(items:size(), nil)
				for i = 0, items:size() - 1 do
					itemNames[i] = Messages.titleCase(items:get(i):name())
					itemIcons[i] = Class.make(J.ItemSprite, items:get(i))
				end

				local itemInfo = radialInfo("item_select", "item_cancel")

				local itemMenu =
					Class.make(RadialMenu, Messages.get(Toolbar, "item_prompt"), itemInfo, itemNames, itemIcons)
				itemMenu.onSelect = function(m2: any, idx2: number, alt2: boolean)
					RadialMenu.onSelect(m2, idx2, alt2)
					putInFirstEmpty(scene, items:get(idx2))
				end
				Game.scene():addToFront(itemMenu)
			end
			Game.scene():addToFront(bagMenu)
		end
	end
	invSelector.keyAction = function(_b: any): any
		return SPDAction.INVENTORY_SELECTOR
	end
	self:add(invSelector)

	self.cancel = Class.make(IconButton, Icons.CLOSE:get())
	self.cancel.onClick = function(b: any)
		IconButton.onClick(b)
		scene:clearSlots()
		scene:updateState()
	end
	self.cancel.keyAction = function(_b: any): any
		return SPDAction.BACK
	end
	self.cancel.hoverText = function(_b: any): string?
		return Messages.get(AlchemyScene, "cancel")
	end
	self.cancel:setRect(left + 8, pos + 2, 16, 16)
	self.cancel:enable(false)
	self:add(self.cancel)

	self.repeat_ = Class.make(IconButton, Icons.REPEAT:get())
	self.repeat_.onClick = function(b: any)
		IconButton.onClick(b)
		if AlchemyScene.lastRecipe ~= nil then
			scene:populate(AlchemyScene.lastIngredients, Dungeon.hero.belongings)
		end
	end
	self.repeat_.keyAction = function(_b: any): any
		return SPDAction.TAG_RESUME
	end
	self.repeat_.hoverText = function(_b: any): string?
		return Messages.get(AlchemyScene, "repeat")
	end
	self.repeat_:setRect(left + 24, pos + 2, 16, 16)
	self.repeat_:enable(false)
	self:add(self.repeat_)

	AlchemyScene.lastIngredients:clear()
	AlchemyScene.lastRecipe = nil

	for i = 0, inputs.length - 1 do
		combines[i] = Class.make(CombineButton, self, i)
		combines[i]:enable(false)

		outputs[i] = Class.make(OutputSlot, self)
		outputs[i]:item(nil)

		if i == 0 then
			--first ones are always visible
			combines[i]:setRect(f32(left + f32((pw - 30) / 2)), inputs[1]:top() + 5, 30, inputs[1]:height() - 10)
			outputs[i]:setRect(left + pw - BTN_SIZE - 10, inputs[1]:top(), BTN_SIZE, BTN_SIZE)
		else
			combines[i].visible = false
			outputs[i].visible = false
		end

		self:add(combines[i])
		self:add(outputs[i])
	end

	self.smokeEmitter = Class.make(J.Emitter)
	self.smokeEmitter:pos(
		f32(outputs[0]:left() + f32((BTN_SIZE - 16) / 2)),
		f32(outputs[0]:top() + f32((BTN_SIZE - 16) / 2)),
		16,
		16
	)
	self.smokeEmitter.autoKill = false
	self:add(self.smokeEmitter)

	pos += 10

	if Camera.main.height >= 280 then
		--last elements get centered even with a split alch guide UI, as long as there's enough height
		AlchemyScene.centerW = Jm.toInt(insets.left) + w // 2
	end

	local centerW = AlchemyScene.centerW
	self.bubbleEmitter:pos(0, 0, 2 * centerW, Camera.main.height)
	self.bubbleEmitter.autoKill = false

	self.lowerBubbles:pos(0, pos, 2 * centerW, math.max(0, h - pos))
	self.lowerBubbles:pour(J.Speck.factory(J.Speck.BUBBLE), f32(0.1))

	local energyLeft = PixelScene.renderTextBlock(energyText(), 9)
	self.energyLeft = energyLeft
	energyLeft:setPos(
		f32(centerW - f32(energyLeft:width() / 2)),
		f32(f32(f32(insets.top + h) - 8) - energyLeft:height())
	)
	energyLeft:hardlight(0x44CCFF)
	self:add(energyLeft)

	local ItemSpriteSheet = J.ItemSpriteSheet
	local energyIcon = Class.make(
		J.ItemSprite,
		if AlchemyScene.toolkit ~= nil then ItemSpriteSheet.ARTIFACT_TOOLKIT else ItemSpriteSheet.ENERGY
	)
	self.energyIcon = energyIcon
	energyIcon.x = f32(energyLeft:left() - energyIcon:width())
	energyIcon.y = f32(energyLeft:top() - f32(f32(energyIcon:height() - energyLeft:height()) / 2))
	align(energyIcon)
	self:add(energyIcon)

	local energyAdd = Class.make(IconButton, Icons.get(Icons.PLUS))
	local time = 0
	energyAdd.update = function(b: any)
		IconButton.update(b)
		if scene.energyAddBlinking then
			time = f32(time + Game.elapsed)
			b._icon:brightness(f32(0.5 + f32(math.abs(math.cos(J.StatusPane.FLASH_RATE * time)))))
		else
			if time > 0 then
				b._icon:resetColor()
			end
			time = 0
		end
	end
	energyAdd.onClick = function(_b: any)
		J.WndEnergizeItem.openItemSelector()
	end
	energyAdd.keyAction = function(_b: any): any
		return SPDAction.TAG_ACTION
	end
	energyAdd.hoverText = function(_b: any): string?
		return Messages.get(AlchemyScene, "energize")
	end
	self.energyAdd = energyAdd
	energyAdd:setRect(energyLeft:right(), f32(energyLeft:top() - f32(f32(16 - energyLeft:height()) / 2)), 16, 16)
	align(energyAdd)
	self:add(energyAdd)

	self.sparkEmitter = Class.make(J.Emitter)
	self.sparkEmitter:pos(energyLeft:left(), energyLeft:top(), energyLeft:width(), energyLeft:height())
	self.sparkEmitter.autoKill = false
	self:add(self.sparkEmitter)

	local StyledButton = J.StyledButton
	local btnGuide = Class.make(StyledButton, Chrome.Type.TOAST_TR, Messages.get(AlchemyScene, "guide"))
	btnGuide.onClick = function(b: any)
		StyledButton.onClick(b)
		if Camera.main.width >= 300 and Camera.main.height >= PixelScene.MIN_HEIGHT_FULL then
			AlchemyScene.splitAlchGuide = not AlchemyScene.splitAlchGuide
			J.ShatteredPixelDungeon.seamlessResetScene()
		else
			scene:clearSlots()
			scene:updateState()
			local WndJournal = J.WndJournal
			local wnd = Class.make(J.Window)
			do
				local t = Class.make(WndJournal.AlchemyTab)
				local ww, wh
				if PixelScene.landscape() then
					ww = WndJournal.WIDTH_L
					wh = WndJournal.HEIGHT_L + 8
				else
					ww = WndJournal.WIDTH_P
					wh = WndJournal.HEIGHT_P + 10
				end
				wnd:resize(ww, wh)
				wnd:add(t)
				t:setRect(0, 0, ww, wh)
			end
			scene:addToFront(wnd)
		end
	end
	btnGuide.keyAction = function(_b: any): any
		return SPDAction.JOURNAL
	end
	btnGuide.hoverText = function(_b: any): string?
		return Messages.titleCase(J.Document.ALCHEMY_GUIDE:title())
	end
	btnGuide:icon(Class.make(J.ItemSprite, ItemSpriteSheet.ALCH_PAGE))
	btnGuide:setSize(btnGuide:reqWidth() + 4, 18)
	btnGuide:setPos(f32(centerW - f32(btnGuide:width() / 2)), f32(f32(energyAdd:top() - btnGuide:height()) - 2))
	align(btnGuide)
	self:add(btnGuide)

	local cata = Dungeon.hero.belongings:getItem(J.TrinketCatalyst)
	if cata ~= nil and cata:hasRolledTrinkets() then
		self:addToFront(Class.make(J.TrinketCatalyst.wndTrinket(), cata))
	end

	self:fadeIn()

	self.saveNeeded = false
	saveAll()
end

function AlchemyScene:update()
	PixelScene.update(self)
	self.water:offset(0, f32(-5 * J.Game.elapsed))
end

function AlchemyScene:onBackPressed()
	J.Game.switchScene(J.GameScene)
end

-- filterInput(Class itemClass): the inputs' items of that class
function AlchemyScene:filterInput(itemClass: any): any
	local filtered = Class.make(J.ArrayList)
	for i = 0, inputs.length - 1 do
		local item = inputs[i]:item()
		if item ~= nil and Class.isA(item, itemClass) then
			filtered:add(item)
		end
	end
	return filtered
end

function AlchemyScene:updateState()
	self.repeat_:enable(false)

	local ingredients = self:filterInput(J.Item)
	local recipes = J.Recipe.findRecipes(ingredients)

	--disables / hides unneeded buttons
	for i = recipes:size(), combines.length - 1 do
		combines[i]:enable(false)
		outputs[i]:item(nil)

		if i ~= 0 then
			combines[i].visible = false
			outputs[i].visible = false
		end
	end

	self.cancel:enable(not ingredients:isEmpty())

	if recipes:isEmpty() then
		combines[0]:setPos(combines[0]:left(), inputs[1]:top() + 5)
		outputs[0]:setPos(outputs[0]:left(), inputs[1]:top())
		self.energyAddBlinking = false
		return
	end

	--positions active buttons
	local gap = if recipes:size() == 2 then 6 else 2

	local height = f32(inputs[2]:bottom() - inputs[0]:top())
	height = f32(height - (recipes:size() * BTN_SIZE + (recipes:size() - 1) * gap))
	local top = f32(inputs[0]:top() + f32(height / 2))

	--positions and enables active buttons
	local promptToAddEnergy = false
	for i = 0, recipes:size() - 1 do
		local recipe = recipes:get(i)

		local cost = recipe:cost(ingredients)

		outputs[i].visible = true
		outputs[i]:setRect(outputs[0]:left(), top, BTN_SIZE, BTN_SIZE)
		outputs[i]:item(recipe:sampleOutput(ingredients))
		top = f32(top + (BTN_SIZE + gap))

		local availableEnergy = J.Dungeon.energy
		if AlchemyScene.toolkit ~= nil then
			availableEnergy += AlchemyScene.toolkit:availableEnergy()
		end

		combines[i].visible = true
		combines[i]:setRect(combines[0]:left(), outputs[i]:top() + 5, 30, 20)
		combines[i]:enable(cost <= availableEnergy, cost)

		if cost > availableEnergy and Class.isA(recipe, J.TrinketCatalyst.Recipe) then
			promptToAddEnergy = true
		end
	end

	self.energyAddBlinking = promptToAddEnergy

	if self.alchGuide ~= nil then
		self.alchGuide:updateList()
	end
end

-- the energy text, icon and button after the energy changed
local function relayoutEnergy(scene: any)
	local energyLeft, energyIcon, energyAdd = scene.energyLeft, scene.energyIcon, scene.energyAdd
	energyLeft:text(energyText())
	energyLeft:setPos(f32(AlchemyScene.centerW - f32(energyLeft:width() / 2)), energyLeft:top())

	energyIcon.x = f32(energyLeft:left() - energyIcon:width())
	PixelScene.align(energyIcon)

	energyAdd:setPos(energyLeft:right(), energyAdd:top())
	PixelScene.align(energyAdd)
end

function AlchemyScene:combine(slot: number)
	local Dungeon = J.Dungeon
	local ingredients = self:filterInput(J.Item)
	if ingredients:isEmpty() then
		return
	end

	AlchemyScene.lastIngredients:clear()
	for _, i in ingredients do
		AlchemyScene.lastIngredients:add(i:duplicate())
	end

	local recipes = J.Recipe.findRecipes(ingredients)
	if recipes:size() <= slot then
		return
	end

	local recipe = recipes:get(slot)

	local result = nil

	if recipe ~= nil then
		local cost = recipe:cost(ingredients)
		if AlchemyScene.toolkit ~= nil then
			cost = AlchemyScene.toolkit:consumeEnergy(cost)
		end
		J.Catalog.countUses(J.EnergyCrystal, cost)
		Dungeon.energy -= cost

		relayoutEnergy(self)

		result = recipe:brew(ingredients)
	end

	if result ~= nil then
		self:craftItem(ingredients, result)
	end

	local foundItems = true
	for _, i in AlchemyScene.lastIngredients do
		local found = Dungeon.hero.belongings:getSimilar(i)
		if found == nil then --atm no quantity check as items are always loaded individually
			--currently found can be true if we need, say, 3x of an item but only have 2x of it
			foundItems = false
		end
	end

	AlchemyScene.lastRecipe = recipe
	self.repeat_:enable(foundItems)

	self.cancel:enable(false)
	for i = 0, inputs.length - 1 do
		if inputs[i] ~= nil and inputs[i]:item() ~= nil then
			self.cancel:enable(true)
			break
		end
	end

	if self.alchGuide ~= nil then
		self.alchGuide:updateList()
	end
end

function AlchemyScene:craftItem(_ingredients: any, result: any)
	local Dungeon, Speck = J.Dungeon, J.Speck
	self.bubbleEmitter:start(Speck.factory(Speck.BUBBLE), f32(0.01), 100)
	self.smokeEmitter:burst(Speck.factory(Speck.WOOL), 10)
	sample(J.Assets.Sounds.PUFF)

	local resultQuantity = result:quantity()
	if not result:collect() then
		Dungeon.level:drop(result, Dungeon.hero.pos)
	end

	J.Statistics.itemsCrafted += 1
	J.Badges.validateItemsCrafted()

	self.saveNeeded = false
	saveAll()

	for i = 0, inputs.length - 1 do
		if inputs[i] ~= nil and inputs[i]:item() ~= nil then
			local item = inputs[i]:item()
			if item:quantity() <= 0 then
				inputs[i]:item(nil)
			else
				inputs[i].slot:updateText()
			end
		end
	end

	self:updateState()
	--we reset the quantity in case the result was merged into another stack in the backpack
	result:quantity(resultQuantity)
	outputs[0]:item(result)
end

function AlchemyScene:populate(toFind: any, inventory: any)
	self:clearSlots()

	local curslot = 0
	for _, finding in toFind do
		local needed = finding:quantity()
		local found = inventory:getAllSimilar(finding)
		while not found:isEmpty() and needed > 0 do
			local detached
			if Class.isA(finding, J.LiquidMetal) or Class.isA(finding, J.MissileWeapon) then
				detached = found:get(0):detachAll(inventory.backpack)
			else
				detached = found:get(0):detach(inventory.backpack)
			end
			inputs[curslot]:item(detached)
			curslot += 1
			needed -= detached:quantity()
			if detached == found:get(0) then
				found:removeAt(0)
			end
		end
	end
	self:updateState()
end

function AlchemyScene:onPause()
	if self.saveNeeded then
		self.saveNeeded = false
		self:clearSlots()
		self:updateState()
		saveAll()
	end
end

function AlchemyScene:destroy()
	self:clearSlots()
	for i = 0, inputs.length - 1 do
		inputs[i] = nil
	end

	self.saveNeeded = false
	saveAll()
	PixelScene.destroy(self)
end

function AlchemyScene:clearSlots()
	local Dungeon = J.Dungeon
	for i = 0, inputs.length - 1 do
		if inputs[i] ~= nil and inputs[i]:item() ~= nil then
			local item = inputs[i]:item()
			if not item:collect() then
				Dungeon.level:drop(item, Dungeon.hero.pos)
			end
			inputs[i]:item(nil)
		end
	end
	self.cancel:enable(false)
	self.repeat_:enable(AlchemyScene.lastRecipe ~= nil)
	if self.alchGuide ~= nil then
		self.alchGuide:updateList()
	end
end

function AlchemyScene:createEnergy()
	relayoutEnergy(self)

	local Speck = J.Speck
	self.bubbleEmitter:start(Speck.factory(Speck.BUBBLE), f32(0.01), 100)
	self.sparkEmitter:burst(J.SparkParticle.FACTORY, 20)
	sample(J.Assets.Sounds.LIGHTNING)

	--queue a save here, as items may be in the input windows and we don't want to clear them
	-- but if the game becomes paused we do this to prevent exploits
	self.saveNeeded = true
	self:updateState()
end

function AlchemyScene:showIdentify(item: any)
	if item:isIdentified() then
		return
	end

	local Chrome, IconTitle, Game = J.Chrome, J.IconTitle, J.Game
	local BG = Chrome.get(Chrome.Type.TOAST)

	local oldName = Class.make(IconTitle, item)
	oldName.update = function(t: any)
		IconTitle.update(t)
		t:alpha(f32(t:alpha() - Game.elapsed))
		if t:alpha() <= 0 then
			t:killAndErase()
		end
	end
	item:identify()
	local newName = Class.make(IconTitle, item)
	local fading = false
	newName.update = function(t: any)
		IconTitle.update(t)
		if not fading then
			t:alpha(f32(t:alpha() + Game.elapsed))
			if t:alpha() >= 1 then
				fading = true
			end
		else
			t:alpha(f32(t:alpha() - Game.elapsed))
			BG:alpha(t:alpha())
			if t:alpha() <= 0 then
				t:killAndErase()
				BG:killAndErase()
			end
		end
	end
	newName:alpha(-0.5)

	oldName:setSize(200, oldName:height())
	newName:setSize(200, newName:height())

	local w = Jm.toInt(math.ceil(f32(math.max(oldName:reqWidth(), newName:reqWidth()) + 5)))

	local centerW = AlchemyScene.centerW
	oldName:setSize(w, oldName:height())
	oldName:setPos(f32(centerW - f32(oldName:width() / 2)), self.energyAdd:top())
	PixelScene.align(oldName)

	newName:setSize(w, oldName:height())
	newName:setPos(f32(centerW - f32(newName:width() / 2)), self.energyAdd:top())
	PixelScene.align(newName)

	BG.x = f32(oldName:left() - 2)
	BG.y = f32(oldName:top() - 2)
	BG:size(f32(oldName:width() + 4), f32(oldName:height() + 4))

	self:add(BG)
	self:add(oldName)
	self:add(newName)
end

-- ---------------- InputButton ----------------

local Component = J.Component

function InputButton:init(outer: any)
	self.outer = outer
	Component.init(self)
	self._item = nil
end

function InputButton:createChildren()
	Component.createChildren(self)

	local Chrome, ItemSlot, SPDAction, Messages = J.Chrome, J.ItemSlot, J.SPDAction, J.Messages
	local button = self
	local scene = self.outer

	self.bg = Chrome.get(Chrome.Type.RED_BUTTON)
	self:add(self.bg)

	local slot = Class.make(ItemSlot)
	slot.onPointerDown = function(_s: any)
		button.bg:brightness(1.2)
		sample(J.Assets.Sounds.CLICK)
	end
	slot.onPointerUp = function(_s: any)
		button.bg:resetColor()
	end
	slot.onClick = function(s: any)
		ItemSlot.onClick(s)
		local item = button._item
		if item ~= nil then
			local Dungeon = J.Dungeon
			if not item:collect() then
				Dungeon.level:drop(item, Dungeon.hero.pos)
			end
			button:item(nil)
			scene:updateState()
		end
		scene:addToFront(J.WndBag.getBag(scene.itemSelector))
	end
	slot.onLongClick = function(_s: any): boolean
		local item = button._item
		if item ~= nil then
			scene:addToFront(Class.make(J.WndInfoItem, item))
			return true
		end
		return false
	end
	--only the first empty button accepts key input
	slot.keyAction = function(s: any): any
		for _, i in inputs do
			if i ~= nil and (i._item == nil or Class.isA(i._item, J.WndBag.Placeholder)) then
				if i == button then
					return SPDAction.INVENTORY
				else
					return ItemSlot.keyAction(s)
				end
			end
		end
		return ItemSlot.keyAction(s)
	end
	slot.hoverText = function(s: any): string?
		if s._item == nil or Class.isA(s._item, J.WndBag.Placeholder) then
			return Messages.get(AlchemyScene, "add")
		end
		return ItemSlot.hoverText(s)
	end
	slot.secondaryTooltipAction = function(_s: any): any
		return SPDAction.INVENTORY_SELECTOR
	end
	self.slot = slot
	slot:enable(true)
	self:add(slot)
end

function InputButton:layout()
	Component.layout(self)

	local bg = self.bg
	bg.x = self.x
	bg.y = self.y
	bg:size(self._width, self._height)

	self.slot:setRect(self.x + 2, self.y + 2, self._width - 4, self._height - 4)
end

-- item() reads the button's item; item(Item) sets it
function InputButton:item(...: any): any
	if select("#", ...) == 0 then
		return self._item
	end
	local item = ...
	if item == nil then
		self._item = nil
		self.slot:item(Class.make(J.WndBag.Placeholder, J.ItemSpriteSheet.SOMETHING))
	else
		self._item = item
		self.slot:item(item)
	end
	return nil
end

-- ---------------- CombineButton ----------------

function CombineButton:init(outer: any, slot: number)
	self.outer = outer
	Component.init(self)

	self.slot = slot
end

function CombineButton:createChildren()
	Component.createChildren(self)

	local RedButton, Messages, SPDAction = J.RedButton, J.Messages, J.SPDAction
	local cb = self

	local button = Class.make(RedButton, "")
	button.onClick = function(b: any)
		RedButton.onClick(b)
		cb.outer:combine(cb.slot)
	end
	button.hoverText = function(_b: any): string?
		return Messages.get(AlchemyScene, "craft")
	end
	button.keyAction = function(b: any): any
		if cb.slot == 0 and not combines[1].active and not combines[2].active then
			return SPDAction.TAG_LOOT
		end
		return RedButton.keyAction(b)
	end
	button:icon(J.Icons.get(J.Icons.ARROW))
	self.button = button
	self:add(button)

	self.costText = PixelScene.renderTextBlock(6)
	self:add(self.costText)
end

function CombineButton:layout()
	Component.layout(self)

	self.button:setRect(self.x, self.y, self:width(), self:height())

	local costText = self.costText
	costText:setPos(f32(self:left() + f32((self:width() - costText:width()) / 2)), f32(self:top() - costText:height()))
end

-- enable(boolean enabled) and enable(boolean enabled, int cost)
function CombineButton:enable(enabled: boolean, costArg: number?)
	local cost: number = costArg or 0
	local button, costText = self.button, self.costText
	button:enable(enabled)
	if enabled then
		button:icon():tint(1, 1, 0, 1)
		button:alpha(1)
		costText:hardlight(0x44CCFF)
	else
		button:icon():color(0, 0, 0)
		button:alpha(f32(0.6))
		costText:hardlight(0xFF0000)
	end

	if cost == 0 then
		costText.visible = false
	else
		costText.visible = true
		costText:text(J.Messages.get(AlchemyScene, "energy") .. " " .. cost)
	end

	self:layout()
	self.active = enabled
end

-- ---------------- OutputSlot ----------------

function OutputSlot:init(outer: any)
	self.outer = outer
	Component.init(self)
end

function OutputSlot:createChildren()
	local Chrome, ItemSlot = J.Chrome, J.ItemSlot
	local scene = self.outer

	self.bg = Chrome.get(Chrome.Type.TOAST_TR)
	self:add(self.bg)

	local slot = Class.make(ItemSlot)
	slot.onClick = function(s: any)
		ItemSlot.onClick(s)
		if s.visible and s._item ~= nil and s._item:trueName() ~= nil then
			scene:addToFront(Class.make(J.WndInfoItem, s._item))
		end
	end
	self.slot = slot
	slot:item(nil)
	self:add(slot)
end

function OutputSlot:layout()
	Component.layout(self)

	local bg = self.bg
	bg.x = self.x
	bg.y = self.y
	bg:size(self:width(), self:height())

	self.slot:setRect(self.x + 2, self.y + 2, self:width() - 4, self:height() - 4)
end

function OutputSlot:item(item: any)
	self.slot:item(item)
end

-- ---------------- the toolkit ----------------

function AlchemyScene.assignToolkit(toolkit: any)
	AlchemyScene.toolkit = toolkit
end

function AlchemyScene.clearToolkit()
	AlchemyScene.toolkit = nil
end

return AlchemyScene
