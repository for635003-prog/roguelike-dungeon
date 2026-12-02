-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ShatteredPixelDungeon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The game's Game. Statics it inherits from Game (width, elapsed, reportException, scene(),
-- switchScene) are read through it as the original does.

local J = require(script.Parent.Parent.J)
local Class = J.Class

local Game = J.Game
local ShatteredPixelDungeon = Class.new("com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon", Game)

-- rankings from v1.2.3 and older use a different score formula, so this reference is kept
ShatteredPixelDungeon.v1_2_3 = 628

-- savegames from versions older than v3.1.1 are no longer supported, and data from them is ignored
ShatteredPixelDungeon.v3_1_1 = 850
ShatteredPixelDungeon.v3_2_1 = 861 -- last version for Android 4.4- and Java 8
ShatteredPixelDungeon.v3_2_5 = 877
ShatteredPixelDungeon.v3_3_0 = 883

-- starting here we are doing 2 version codes per public update, so use code-1 to get both
ShatteredPixelDungeon.v4_0_0 = 911

-- new ShatteredPixelDungeon(platform)
function ShatteredPixelDungeon:init(platform: any)
	Game.init(self, if Game.sceneClass == nil then J.WelcomeScene else Game.sceneClass, platform)

	-- pre-v3.3.0
	J.Bundle.addAlias(J.WornKey, "com.shatteredpixel.shatteredpixeldungeon.items.keys.SkeletonKey")
end

function ShatteredPixelDungeon:create()
	Game.create(self)

	ShatteredPixelDungeon.updateSystemUI()
	J.SPDAction.loadBindings()

	local SPDSettings = J.SPDSettings
	local Music, Sample = J.Music, J.Sample
	Music.INSTANCE:enable(SPDSettings.music())
	Music.INSTANCE:volume(SPDSettings.musicVol() * SPDSettings.musicVol() / 100)
	Sample.INSTANCE:enable(SPDSettings.soundFx())
	Sample.INSTANCE:volume(SPDSettings.SFXVol() * SPDSettings.SFXVol() / 100)

	Sample.INSTANCE:load(J.Assets.Sounds.all)
end

function ShatteredPixelDungeon:finish()
	if not J.DeviceCompat.isiOS() then
		Game.finish(self)
	else
		-- can't exit on iOS (Apple guidelines), so just go to title screen
		Game.switchScene(J.TitleScene)
	end
end

-- switchNoFade(c) and switchNoFade(c, callback)
function ShatteredPixelDungeon.switchNoFade(c: any, callback: any?)
	J.PixelScene.noFade = true
	Game.switchScene(c, callback)
end

-- seamlessResetScene() and seamlessResetScene(callback)
function ShatteredPixelDungeon.seamlessResetScene(callback: any?)
	local scene = Game.scene()
	if Class.isA(scene, J.PixelScene) then
		scene:saveWindows()
		ShatteredPixelDungeon.switchNoFade(Game.sceneClass, callback)
	else
		Game.resetScene()
	end
end

function ShatteredPixelDungeon:switchScene_()
	Game.switchScene_(self)
	if Class.isA(self._scene, J.PixelScene) then
		self._scene:restoreWindows()
	end
end

function ShatteredPixelDungeon:resize(width: number, height: number)
	if width == 0 or height == 0 then
		return
	end
	if Class.isA(self._scene, J.PixelScene) and (height ~= Game.height or width ~= Game.width) then
		J.PixelScene.noFade = true
		self._scene:saveWindows()
	end
	Game.resize(self, width, height)
	self:updateDisplaySize()
end

function ShatteredPixelDungeon:destroy()
	Game.destroy(self)
	J.GameScene.endActorThread()
end

function ShatteredPixelDungeon:updateDisplaySize()
	local platform = Game.platform
	if platform ~= nil and platform.updateDisplaySize then
		platform:updateDisplaySize()
	end
end

function ShatteredPixelDungeon.updateSystemUI()
	local platform = Game.platform
	if platform ~= nil and platform.updateSystemUI then
		platform:updateSystemUI()
	end
end

return ShatteredPixelDungeon
