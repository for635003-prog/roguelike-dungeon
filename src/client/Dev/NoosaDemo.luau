-- A test scene for the noosa core in Studio (#9): the original's sewer tiles, an animated rat
-- facing both ways, a spinning item, a tint flash, solid colours, and a second camera clipped to
-- a window, all at zoom 3 with the main camera drifting. Not part of the game.

return function(J: any)
	local Class = J.Class
	local Scene = J.Scene

	local Demo = Class.new("dev.NoosaDemo", Scene)

	local ZOOM = 3

	function Demo:create()
		Scene.create(self)
		local Camera = J.Camera
		Camera.reset(Camera.createFullscreen(ZOOM))
		self.t = 0

		-- a 12 x 8 floor of the sewer tileset (16 px tiles), walls on the top row
		for ty = 0, 7 do
			for tx = 0, 11 do
				local tile = if ty == 0 then 4 * 16 + 1 else (if (tx + ty) % 5 == 0 then 2 else 0)
				local img =
					Class.make(J.Image, "environment/tiles_sewers.png", (tile % 16) * 16, (tile // 16) * 16, 16, 16)
				img.x, img.y = tx * 16, ty * 16
				self:add(img)
			end
		end

		-- rats: frames 0-1 idle, 6-10 running (rat.png, 16x15 cells)
		self.rats = {}
		for i = 0, 1 do
			local rat = Class.make(J.Image, "sprites/rat.png", 0, 0, 16, 15)
			rat.x, rat.y = 40 + i * 40, 50
			rat.flipHorizontal = i == 1
			rat:updateFrame()
			self:add(rat)
			table.insert(self.rats, rat)
		end

		-- an item from items.png (16 x 16 cells) spinning about its centre
		self.item = Class.make(J.Image, "sprites/items.png", 16 * 3, 16, 16, 16)
		self.item.x, self.item.y = 130, 45
		self.item:originToCenter()
		self:add(self.item)

		-- the warrior, flashing white every second (CharSprite.flash uses lightness)
		self.hero = Class.make(J.Image, "sprites/warrior.png", 0, 0, 12, 15)
		self.hero.x, self.hero.y = 100, 80
		self:add(self.hero)

		-- solid colours: a translucent panel and two pseudo-pixels
		local panel = Class.make(J.ColorBlock, 60, 20, 0x80000000)
		panel.x, panel.y = 10, 100
		self:add(panel)
		local px = Class.make(J.PseudoPixel, 15, 105, 0xFF4444)
		px:size(4)
		self:add(px)
		local px2 = Class.make(J.PseudoPixel, 25, 105, 0x44FF44)
		px2:size(4)
		self:add(px2)

		-- a clipped second camera, as every Window has: chrome.png larger than its view
		local Game = J.Game
		local winCam = Class.make(Camera, Game.width - 70 * ZOOM - 20, 20, 70, 40, ZOOM)
		Camera.add(winCam)
		local win = Class.make(J.Image, "interfaces/chrome.png")
		win._camera = winCam
		win.x, win.y = -10, -10
		self:add(win)
		self.win = win
	end

	function Demo:update()
		Scene.update(self)
		local dt = J.Game.elapsed
		self.t += dt
		local t = self.t
		-- running animation at 10 fps
		local f = 6 + math.floor(t * 10) % 5
		for _, rat in self.rats do
			rat:frame(rat._texture:uvRect(f * 16, 0, f * 16 + 16, 15))
		end
		self.item.angle = (t * 90) % 360
		if (t % 1) < 0.15 then
			self.hero:lightness(1)
		else
			self.hero:resetColor()
		end
		local cam = J.Camera.main
		cam.scroll:set(math.sin(t * 0.5) * 20 - 10, math.cos(t * 0.4) * 10 - 5)
		self.win.x = -10 + math.sin(t) * 8
	end

	return Demo
end
