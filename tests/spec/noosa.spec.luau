-- The noosa core: a frame is drawn into NoosaScript's list in the original's order, with the
-- original's transforms, UVs and colours (docs/DECISIONS.md A3).
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local Game = J.Game
local function frame(scene: any)
	local NoosaScript = J.NoosaScript
	NoosaScript.beginFrame()
	scene:draw()
	return NoosaScript.list, NoosaScript.count
end

local function setup(w: number, h: number)
	Game.width, Game.height = w, h
	J.Camera.reset()
end

return {
	["a destroyed group can still be killed, as RightClickMenu closes (#199)"] = function()
		setup(480, 320)
		local scene = Class.make(J.Scene)
		local menu = Class.make(J.Group)
		menu:add(Class.make(J.ColorBlock, 2, 2, 0xFF0000FF))
		scene:add(menu)
		menu:destroy()
		menu:killAndErase()
		check(menu.members == nil and menu.length == 0, "destroy empties the group")
		check(not menu.exists and not menu.alive, "kill still marks it dead")
		-- Java: destroy() cleared the parent, so killAndErase() leaves it in the scene's list,
		-- where update and draw skip it
		check(scene.members:get(0) == menu, "left in the parent's list")
		scene:update()
		frame(scene)
	end,
	["a fullscreen camera centres a zoomed view and truncates like Java"] = function()
		setup(1001, 600)
		local c = J.Camera.createFullscreen(3)
		check(c.width == 334 and c.height == 200, "size rounds up: " .. c.width .. "x" .. c.height)
		-- (int)(1001 - 334*3) / 2 = (int)(-1) / 2 = 0 in Java; flooring would give -1
		check(c.x == 0 and c.y == 0, "offset " .. c.x .. "," .. c.y)
		check(c:hitTest(0, 0) and not c:hitTest(1002, 0), "hit test")
		local p = c:screenToCamera(30, 60)
		check(p.x == 10 and p.y == 20, "screen to camera")
	end,
	["images draw in group order, holes are skipped and filled"] = function()
		setup(480, 320)
		local scene = Class.make(J.Scene)
		local red = Class.make(J.ColorBlock, 10, 5, 0xFFFF0000)
		local green = Class.make(J.ColorBlock, 4, 4, 0xFF00FF00)
		local blue = Class.make(J.ColorBlock, 2, 2, 0xFF0000FF)
		scene:add(red)
		scene:add(green)
		scene:add(blue)
		green:killAndErase()
		check(scene.length == 3 and scene.members:get(1) == nil, "erase leaves a hole")
		local list, n = frame(scene)
		check(n == 2 and list[1].tex == red._texture and list[2].tex == blue._texture, "the hole is skipped")
		local white = Class.make(J.PseudoPixel, 7, 8, 0x123456)
		scene:add(white)
		check(scene.members:get(1) == white and scene.length == 3, "add fills the first hole")
		list, n = frame(scene)
		check(n == 3 and list[2].tex == white._texture, "drawn in the hole's place")
		-- PseudoPixel.color(int) is M = 0, A = the colour
		local c = list[2]
		check(
			c.rm == 0 and math.abs(c.ra - 0x12 / 255) < 1e-9 and math.abs(c.ba - 0x56 / 255) < 1e-9,
			"colour as M and A"
		)
		check(c.tx == 7 and c.ty == 8, "position in the model matrix")
		-- ColorBlock is a 1x1 texture scaled to its size
		check(list[1].a == 10 and list[1].d == 5 and list[1].x1 == 1 and list[1].y1 == 1, "scaled unit quad")
	end,
	["an image of an asset has the original's frame, flip and rotation"] = function()
		setup(480, 320)
		local scene = Class.make(J.Scene)
		local rat = Class.make(J.Image, "sprites/rat.png", 16, 0, 16, 15)
		check(rat._texture.width == 256 and rat._texture.height == 64, "rat.png is 256x64")
		check(rat._width == 16 and rat._height == 15, "frame size in texels")
		rat.flipHorizontal = true
		rat:updateFrame()
		rat.x, rat.y = 20, 30
		rat.origin:set(8, 7.5)
		rat.angle = 90
		scene:add(rat)
		local list, n = frame(scene)
		check(n == 1, "one quad")
		local q = list[1]
		check(q.u0 == 32 / 256 and q.u1 == 16 / 256, "flipped: u runs right to left")
		check(q.v0 == 0 and math.abs(q.v1 - 15 / 64) < 1e-12, "v of the frame")
		-- rotation by 90 about the origin: (0,0) of the model lands at (20+8+7.5, 30+7.5-8)
		local x = q.a * 0 + q.c * 0 + q.tx
		local y = q.b * 0 + q.d * 0 + q.ty
		check(math.abs(x - 35.5) < 1e-6 and math.abs(y - 29.5) < 1e-6, string.format("rotated corner %.3f,%.3f", x, y))
		check(q.cam == J.Camera.main, "drawn with the scene's camera")
	end,
	["sort reorders only when needed and keeps ties stable"] = function()
		local g = Class.make(J.Group)
		local items = {}
		for i, y in { 3, 1, 3, 2, 1 } do
			local v = Class.make(J.Visual, 0, y, 1, 1)
			v.tag = i
			items[i] = v
			g:add(v)
		end
		g:sort(function(a, b)
			return J.Jm.signum(a.y - b.y)
		end)
		local tags = {}
		for i = 0, g.length - 1 do
			table.insert(tags, g.members:get(i).tag)
		end
		check(table.concat(tags, ",") == "2,5,4,1,3", "stable by y: " .. table.concat(tags, ","))
	end,
	["a frame's realTime is the wall clock in epoch milliseconds, as TimeUtils.millis()"] = function()
		-- Game.java: realTime = TimeUtils.millis() (System.currentTimeMillis). The daily run, the
		-- rankings' record date and the saves' "last played" compare it with dates since 1970.
		local saved = { Game.elapsed, Game.timeTotal, Game.timeScale, Game.realTime, Game.inputHandler }
		Game.inputHandler = nil
		local g = setmetatable({ dt = 0, _scene = nil }, Game)
		local before = os.time() * 1000
		g:update()
		local after = os.time() * 1000
		local first = Game.realTime
		check(first >= before - 1000 and first <= after + 1000, "realTime " .. first .. " near " .. before)
		check(first == math.floor(first), "whole milliseconds")
		g:update()
		check(Game.realTime >= first, "never runs back")
		Game.elapsed, Game.timeTotal, Game.timeScale, Game.realTime, Game.inputHandler = table.unpack(saved, 1, 5)
	end,
}
