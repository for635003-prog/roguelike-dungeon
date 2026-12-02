-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/TitleBackground.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The scrolling layers behind the menu scenes. Every draw is the original's, on the generator on
-- top of the stack, and the arithmetic that decides how many draws a frame makes (the do-while
-- spacing loops, the layer bottoms) is in Java's floats (Jm.f32). The private static layers and
-- lists are module locals; the private field `density` shares no name with a method.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Component = J.Component
local TitleBackground = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.TitleBackground", Component)

TitleBackground.SCROLL_SPEED = 15

-- Arch back layer
local ARCH_FILM: any = nil
local archLayer: any = nil
local archs: any = nil

-- Cluster far layer
local CLUSTER_FILM: any = nil
local clusters: any = nil
local clusterLayer: any = nil

local clustersFar: any = nil
local clustersFarLayer: any = nil

-- Small far layer
local SMALL_FILM: any = nil
local smallFars: any = nil
local smallFarLayer: any = nil

-- Mixed Item middle layer 1
local MID_FILM: any = nil
local mids1: any = nil
local mids1Layer: any = nil
-- Mixed Item middle layer 2
local mids2: any = nil
local mids2Layer: any = nil

-- Small Item front layer
local smallCloses: any = nil
local smallCloseLayer: any = nil

-- Java's float literals that are not exact in binary
local F1_33 = f32(1.33)
local F33_334 = f32(33.334)

local wasLandscape = false
local oldBaseScale = 1
local oldWidth = 0

local INIT_ARCH_CHANCES: any = nil
local arch_chances: any = nil
local INIT_CLUSTER_CHANCES: any = nil
local cluster_chances: any = nil
local INIT_MID_CHANCES: any = nil
local mid_chances: any = nil
local lastMids: any = nil
local INIT_SMALL_CHANCES: any = nil
local small_chances: any = nil
local lastSmalls: any = nil

function TitleBackground.__clinit()
	local TextureFilm, Title, JArray = J.TextureFilm, J.Assets.Splashes.Title, J.JArray
	ARCH_FILM = Class.make(TextureFilm, Title.ARCHS, 333, 100)
	CLUSTER_FILM = Class.make(TextureFilm, Title.BACK_CLUSTERS, 450, 250)
	SMALL_FILM = Class.make(TextureFilm, Title.FRONT_SMALL, 112, 116)
	MID_FILM = Class.make(TextureFilm, Title.MID_MIXED, 273, 242)

	INIT_ARCH_CHANCES = JArray.of(5, 5, 2, 2, 2, 2)
	arch_chances = JArray.clone(INIT_ARCH_CHANCES)
	INIT_CLUSTER_CHANCES = JArray.of(2, 2)
	cluster_chances = JArray.clone(INIT_CLUSTER_CHANCES)
	INIT_MID_CHANCES = JArray.new(24, 1)
	mid_chances = JArray.clone(INIT_MID_CHANCES)
	lastMids = Class.make(J.ArrayList)
	INIT_SMALL_CHANCES = JArray.new(20, 1)
	small_chances = JArray.clone(INIT_SMALL_CHANCES)
	lastSmalls = Class.make(J.ArrayList)
end

function TitleBackground.reset()
	archs = nil
	clusters = nil
	clustersFar = nil
	smallFars = nil
	mids1 = nil
	mids2 = nil
	smallCloses = nil
end

-- new TitleBackground(width, height)
function TitleBackground:init(width: number, height: number)
	self.density = 1
	Component.init(self)
	self.toMove = Class.make(J.ArrayList)
	self.x, self.y = 0, 0
	self._width = width
	self._height = height
	self:setupObjects()
end

function TitleBackground:setupObjects()
	local ArrayList, Group = J.ArrayList, J.Group
	local width, height = self._width, self._height

	local landscape = width > height

	local scale = f32(height / 450)

	-- we reset in this case as scale changes
	if archs ~= nil and landscape ~= wasLandscape then
		archs = nil
		clustersFar = nil
		clusters = nil
		smallFarLayer = nil
		mids1 = nil
		mids2 = nil
		smallCloses = nil
	end
	wasLandscape = landscape

	archLayer = Class.make(Group)
	if archs == nil then
		archs = Class.make(ArrayList)
	else
		self:convertArchLayer(archs, archLayer, scale)
	end
	self:add(archLayer)

	local darkness = Class.make(
		J.Image,
		J.TextureCache.createGradient(0x00000000, 0x11000000, 0x22000000, 0x33000000, 0x44000000, 0x88000000)
	)
	darkness.angle = 90
	darkness.x = width
	darkness.scale.x = f32(height / 6)
	darkness.scale.y = width
	self:add(darkness)

	if not landscape then
		scale = f32(scale / 1.5)
		oldBaseScale = f32(oldBaseScale / 1.5)
	end

	self.density = f32(width / f32(800 * scale))
	self.density = f32(f32(self.density + 0.5) / 1.5) -- pull density 33% of the way toward 1 if it is beyond it

	clustersFarLayer = Class.make(Group)
	if clustersFar == nil then
		clustersFar = Class.make(ArrayList)
	else
		self:convertFloatingLayer(clustersFar, clustersFarLayer, scale, oldWidth)
	end
	self:add(clustersFarLayer)

	clusterLayer = Class.make(Group)
	if clusters == nil then
		clusters = Class.make(ArrayList)
	else
		self:convertFloatingLayer(clusters, clusterLayer, scale, oldWidth)
	end
	self:add(clusterLayer)

	smallFarLayer = Class.make(Group)
	if smallFars == nil then
		smallFars = Class.make(ArrayList)
	else
		self:convertFloatingLayer(smallFars, smallFarLayer, scale, oldWidth)
	end
	self:add(smallFarLayer)

	mids1Layer = Class.make(Group)
	if mids1 == nil then
		mids1 = Class.make(ArrayList)
	else
		self:convertFloatingLayer(mids1, mids1Layer, scale, oldWidth)
	end
	self:add(mids1Layer)

	mids2Layer = Class.make(Group)
	if mids2 == nil then
		mids2 = Class.make(ArrayList)
	else
		self:convertFloatingLayer(mids2, mids2Layer, scale, oldWidth)
	end
	self:add(mids2Layer)

	smallCloseLayer = Class.make(Group)
	if smallCloses == nil then
		smallCloses = Class.make(ArrayList)
	else
		self:convertFloatingLayer(smallCloses, smallCloseLayer, scale, oldWidth)
	end
	self:add(smallCloseLayer)

	oldWidth = f32(width / scale)
	if not landscape then
		scale = f32(scale * 1.5)
	end
	oldBaseScale = scale
end

-- *** Logic for converting images between scene resets. ***

-- creates a new instance of a disposed of image, for recreation of this component after scene transition
function TitleBackground:convertImage(oldImg: any, newBaseScale: number): any
	local newImg = Class.make(J.Image, oldImg._texture)
	newImg:frame(oldImg:frame())
	local oldScale = f32(oldImg.scale.x / oldBaseScale)
	newImg.scale:set(f32(newBaseScale * oldScale))
	newImg:brightness(oldImg.rm)
	local scaleDiff = f32(newImg.scale.y / oldImg.scale.y)
	newImg.x = f32(oldImg.x * scaleDiff)
	newImg.y = f32(oldImg.y * scaleDiff)
	newImg.angle = oldImg.angle
	return newImg
end

function TitleBackground:convertArchLayer(layerList: any, layerGroup: any, newBaseScale: number)
	local oldImages = Class.make(J.ArrayList, layerList)
	layerList:clear()
	local i = 0
	while i < oldImages:size() do
		local oldArch = oldImages:get(i)
		local newArch = self:convertImage(oldArch, newBaseScale)
		layerList:add(newArch)
		layerGroup:add(newArch)
		-- if we're at the end of a row and haven't hit the end yet, add more archs!
		while
			f32(newArch.x + f32(newArch:width())) < self._width
			and (i == oldImages:size() - 1 or oldImages:get(i + 1).y ~= oldArch.y)
		do
			local extraArch = Class.make(J.Image, J.Assets.Splashes.Title.ARCHS)
			extraArch:frame(self:getArchFrame())
			extraArch.scale:set(newBaseScale)
			extraArch.x = f32(newArch.x + f32(newArch:width()))
			extraArch.x = f32(extraArch.x - f32(9 * newArch.scale.x)) -- still want to inset here
			extraArch.y = newArch.y -- y inset already done
			layerList:add(extraArch)
			layerGroup:add(extraArch)
			newArch = extraArch
		end
		i += 1
	end
end

function TitleBackground:convertFloatingLayer(layerList: any, layerGroup: any, newBaseScale: number, oldW: number)
	local oldImages = Class.make(J.ArrayList, layerList)
	layerList:clear()

	local xShift = f32(f32(self:width() / newBaseScale) / oldW)
	for i = 0, oldImages:size() - 1 do
		local oldImage = oldImages:get(i)
		local newImage = self:convertImage(oldImage, newBaseScale)
		if newImage.x > 0 then
			newImage.x = f32(newImage.x * xShift)
		end
		layerList:add(newImage)
		layerGroup:add(newImage)
	end
end

function TitleBackground:update()
	Component.update(self)

	local width, height = self._width, self._height
	local scale = f32(height / 450)
	local shift = f32(f32(J.Game.elapsed * TitleBackground.SCROLL_SPEED) * scale)

	if width <= height then
		shift = f32(shift / 1.5)
	end
	self:updateArchLayer(scale, shift)
	if width <= height then
		scale = f32(scale / 1.5)
	end
	shift = f32(shift * F1_33)
	self:updateClusterFarLayer(scale, shift)
	shift = f32(shift * 1.5)
	self:updateClusterLayer(scale, shift)
	shift = f32(shift * F1_33)
	self:updateFarSmallLayer(scale, shift)
	shift = f32(shift * F1_33)
	self:updateMid1Layer(scale, shift)
	shift = f32(shift * F1_33)
	self:updateMid2Layer(scale, shift)
	shift = f32(shift * F1_33)
	self:updateFrontSmallLayer(scale, shift)
end

-- Visual.width() and height() are floats in Java
local function W(img: any): number
	return f32(img:width())
end

local function H(img: any): number
	return f32(img:height())
end

-- *** Arch layer logic ***

function TitleBackground:getArchFrame(): any
	local Random = J.Random
	local tile = Random.chances(arch_chances)
	if tile == -1 then
		arch_chances = J.JArray.clone(INIT_ARCH_CHANCES)
		tile = Random.chances(arch_chances)
	end
	arch_chances[tile] -= 1

	return ARCH_FILM:get(tile)
end

function TitleBackground:updateArchLayer(scale: number, shift: number)
	local Random = J.Random
	local toMove = self.toMove
	local bottom = 0

	-- pass over existing archs, raise them
	for _, arch in archs do
		arch.y = f32(arch.y - shift)
		if f32(arch.y + H(arch)) < 0 then
			toMove:add(arch)
		elseif f32(arch.y + H(arch)) > bottom then
			bottom = f32(arch.y + H(arch))
		end
	end

	-- move any archs that scrolled off camera to the bottom
	if not toMove:isEmpty() then
		-- we know it'll be one row
		for _, arch in toMove do
			arch:frame(self:getArchFrame())
			arch.y = f32(bottom - f32(5 * scale))
		end
		bottom = f32(bottom + f32(100 * scale)) -- arch height
		toMove:clear()
	end

	-- if we aren't low enough, add more arch layers
	while bottom < self._height do
		local left = f32(-5 + f32(f32(-F33_334 * Random.Int(1, 9)) * scale))
		while left < self._width do
			local arch = Class.make(J.Image, J.Assets.Splashes.Title.ARCHS)
			arch:frame(self:getArchFrame())
			arch.scale:set(scale)
			arch.x = left
			arch.y = f32(bottom - f32(5 * scale))
			archLayer:add(arch)
			archs:add(arch)
			left = f32(left + f32(W(arch) - f32(9 * scale)))
		end
		bottom = f32(bottom + f32(100 * scale)) -- arch height
	end
end

-- *** Cluster layer logic ***

function TitleBackground:getClusterFrame(): any
	local Random = J.Random
	local tile = Random.chances(cluster_chances)
	if tile == -1 then
		cluster_chances = J.JArray.clone(INIT_CLUSTER_CHANCES)
		tile = Random.chances(cluster_chances)
	end
	cluster_chances[tile] -= 1

	return CLUSTER_FILM:get(tile)
end

-- the shared do-while of the floating layers: x in [lo, hi) until it is far enough from lastX
local function placeX(img: any, lo: number, hi: number, lastX: number, density: number, reach: () -> number)
	local Random = J.Random
	local flex = 0
	repeat
		img.x = Random.Float(lo, hi)
		flex += 1
	until not (math.abs(f32(img.x - lastX)) < f32(density * f32(reach() - flex)))
end

function TitleBackground:updateClusterFarLayer(scale: number, shift: number)
	local Random = J.Random
	local toMove, density, width = self.toMove, self.density, self._width
	local bottom = 0
	local lastX = 0

	for _, cluster in clustersFar do
		cluster.y = f32(cluster.y - shift)
		if f32(cluster.y + H(cluster)) < -20 then
			toMove:add(cluster)
		elseif f32(cluster.y + H(cluster)) > bottom then
			bottom = f32(cluster.y + H(cluster))
			lastX = cluster.x
		end
	end

	if not toMove:isEmpty() then
		for _, cluster in toMove do
			cluster:frame(self:getClusterFrame())
			placeX(cluster, f32(-W(cluster) / 3), f32(width - f32(f32(2 * W(cluster)) / 3)), lastX, density, function()
				return f32(W(cluster) / 2)
			end)
			cluster.y = f32(f32(bottom - H(cluster)) + f32(Random.Float(f32(H(cluster) / 2), H(cluster)) / density))
			cluster.angle = Random.Float(-20, 20)
			bottom = f32(cluster.y + H(cluster))
			lastX = cluster.x
		end
		toMove:clear()
	end

	-- clusters are 250 tall, add a bit for safety
	local padding = f32(300 - f32(f32(300 / 2) / density))
	while bottom < f32(self._height + padding) do
		local cluster = Class.make(J.Image, J.Assets.Splashes.Title.BACK_CLUSTERS)
		cluster:frame(self:getClusterFrame())
		cluster.scale:set(f32(scale * 0.5))

		placeX(cluster, f32(-W(cluster) / 3), f32(width - f32(f32(2 * W(cluster)) / 3)), lastX, density, function()
			return f32(W(cluster) / 2)
		end)
		cluster.y = f32(f32(bottom - H(cluster)) + f32(Random.Float(f32(H(cluster) / 2), H(cluster)) / density))
		cluster.angle = Random.Float(-20, 20)

		cluster:brightness(0.5)

		clustersFar:add(cluster)
		clustersFarLayer:add(cluster)

		bottom = f32(cluster.y + H(cluster))
		lastX = cluster.x
	end
end

function TitleBackground:updateClusterLayer(scale: number, shift: number)
	local Random = J.Random
	local toMove, density, width = self.toMove, self.density, self._width
	local bottom = 0
	local lastX = 0

	for _, cluster in clusters do
		cluster.y = f32(cluster.y - shift)
		if f32(cluster.y + H(cluster)) < -20 then
			toMove:add(cluster)
		elseif f32(cluster.y + H(cluster)) > bottom then
			bottom = f32(cluster.y + H(cluster))
			lastX = cluster.x
		end
	end

	if not toMove:isEmpty() then
		for _, cluster in toMove do
			cluster:frame(self:getClusterFrame())
			placeX(cluster, f32(-W(cluster) / 3), f32(width - f32(f32(2 * W(cluster)) / 3)), lastX, density, function()
				return f32(W(cluster) / 2)
			end)
			cluster.y = f32(f32(bottom - H(cluster)) + f32(Random.Float(f32(H(cluster) / 2), H(cluster)) / density))
			cluster.angle = Random.Float(-20, 20)
			bottom = f32(cluster.y + H(cluster))
			lastX = cluster.x
		end
		toMove:clear()
	end

	-- clusters are 250 tall, add a bit for safety
	local padding = f32(300 - f32(f32(300 / 2) / density))
	while bottom < f32(self._height + padding) do
		local cluster = Class.make(J.Image, J.Assets.Splashes.Title.BACK_CLUSTERS)
		cluster:frame(self:getClusterFrame())
		cluster.scale:set(scale)

		placeX(cluster, f32(-W(cluster) / 3), f32(width - f32(f32(2 * W(cluster)) / 3)), lastX, density, function()
			return f32(W(cluster) / 2)
		end)
		cluster.y = f32(f32(bottom - H(cluster)) + f32(Random.Float(f32(H(cluster) / 2), H(cluster)) / density))
		cluster.angle = Random.Float(-20, 20)

		cluster:brightness(0.75)

		clusters:add(cluster)
		clusterLayer:add(cluster)

		bottom = f32(cluster.y + H(cluster))
		lastX = cluster.x
	end
end

-- *** Mid layer (1 and 2) logic ***

function TitleBackground:getMidFrame(): any
	local Random = J.Random
	local tile = -1
	repeat
		tile = Random.chances(mid_chances)
		if tile == -1 then
			mid_chances = J.JArray.clone(INIT_MID_CHANCES)
			tile = Random.chances(mid_chances)
		end
	until not lastMids:contains(tile)
	mid_chances[tile] -= 1

	lastMids:add(0, tile)
	if lastMids:size() >= 20 then
		lastMids:removeAt(19)
	end

	return MID_FILM:get(tile)
end

function TitleBackground:updateMid1Layer(scale: number, shift: number)
	local Random = J.Random
	local toMove, density, width = self.toMove, self.density, self._width
	local bottom = 0
	local lastX = 0

	for _, mid in mids1 do
		mid.y = f32(mid.y - shift)
		if f32(mid.y + H(mid)) < -20 then
			toMove:add(mid)
		elseif f32(mid.y + H(mid)) > bottom then
			bottom = f32(mid.y + H(mid))
			lastX = mid.x
		end
	end

	if not toMove:isEmpty() then
		for _, mid in toMove do
			mid:frame(self:getMidFrame())
			mid.scale:set(f32(scale * Random.Float(0.75, 1.25)))
			placeX(mid, f32(-W(mid) / 3), f32(width - f32(f32(2 * W(mid)) / 3)), lastX, density, function()
				return f32(W(mid) * 0.75)
			end)
			mid.y = f32(f32(bottom - H(mid)) + f32(Random.Float(f32(H(mid) * 0.75), H(mid)) / density))
			mid.angle = Random.Float(-20, 20)
			bottom = f32(mid.y + H(mid))
			lastX = mid.x
		end
		toMove:clear()
	end

	-- mids are ~250 tall, add a bit for safety
	local padding = f32(300 - f32(f32(300 / 2) / density))
	while bottom < f32(self._height + padding) do
		local mid = Class.make(J.Image, J.Assets.Splashes.Title.MID_MIXED)
		mid:frame(self:getMidFrame())
		mid.scale:set(f32(scale * Random.Float(0.75, 1.25)))
		mid:brightness(0.9)

		placeX(mid, f32(-W(mid) / 3), f32(width - f32(f32(2 * W(mid)) / 3)), lastX, density, function()
			return f32(W(mid) * 0.75)
		end)
		mid.y = f32(f32(bottom - H(mid)) + f32(Random.Float(f32(H(mid) / 2), H(mid)) / density))
		mid.angle = Random.Float(-20, 20)

		mids1:add(mid)
		mids1Layer:add(mid)

		bottom = f32(mid.y + H(mid))
		lastX = mid.x
	end
end

function TitleBackground:updateMid2Layer(scale: number, shift: number)
	local Random = J.Random
	local toMove, density, width = self.toMove, self.density, self._width
	local bottom = 0
	local lastX = 0

	for _, mid in mids2 do
		mid.y = f32(mid.y - shift)
		if f32(mid.y + H(mid)) < -20 then
			toMove:add(mid)
		elseif f32(mid.y + H(mid)) > bottom then
			bottom = f32(mid.y + H(mid))
			lastX = mid.x
		end
	end

	if not toMove:isEmpty() then
		for _, mid in toMove do
			mid:frame(self:getMidFrame())
			mid.scale:set(f32(scale * Random.Float(1.25, 1.75)))
			placeX(mid, f32(-W(mid) / 3), f32(width - f32(f32(2 * W(mid)) / 3)), lastX, density, function()
				return f32(W(mid) * 0.75)
			end)
			mid.y = f32(f32(bottom - H(mid)) + f32(Random.Float(f32(H(mid) / 2), H(mid)) / density))
			mid.angle = Random.Float(-20, 20)
			bottom = f32(mid.y + H(mid))
			lastX = mid.x
		end
		toMove:clear()
	end

	-- mids are ~250 tall, add a bit for safety
	local padding = f32(300 - f32(f32(300 / 2) / density))
	while bottom < f32(self._height + padding) do
		local mid = Class.make(J.Image, J.Assets.Splashes.Title.MID_MIXED)
		mid:frame(self:getMidFrame())
		mid.scale:set(f32(scale * Random.Float(1.25, 1.75)))

		placeX(mid, f32(-W(mid) / 3), f32(width - f32(f32(2 * W(mid)) / 3)), lastX, density, function()
			return f32(W(mid) * 0.75)
		end)
		mid.y = f32(f32(bottom - H(mid)) + f32(Random.Float(f32(H(mid) / 2), H(mid)) / density))
		mid.angle = Random.Float(-20, 20)

		mids2:add(mid)
		mids2Layer:add(mid)

		bottom = f32(mid.y + H(mid))
		lastX = mid.x
	end
end

-- *** Small front layer logic ***

function TitleBackground:getSmallFrame(): any
	local Random = J.Random
	local tile = -1
	repeat
		tile = Random.chances(small_chances)
		if tile == -1 then
			small_chances = J.JArray.clone(INIT_SMALL_CHANCES)
			tile = Random.chances(small_chances)
		end
	until not lastSmalls:contains(tile)
	small_chances[tile] -= 1

	lastSmalls:add(0, tile)
	if lastSmalls:size() >= 15 then
		lastSmalls:removeAt(14)
	end

	return SMALL_FILM:get(tile)
end

function TitleBackground:updateFarSmallLayer(scale: number, shift: number)
	local Random = J.Random
	local toMove, density, width = self.toMove, self.density, self._width
	local bottom = 0
	local lastX = 0

	for _, small in smallFars do
		small.y = f32(small.y - shift)
		if f32(small.y + H(small)) < -20 then
			toMove:add(small)
		elseif f32(small.y + H(small)) > bottom then
			bottom = f32(small.y + H(small))
			lastX = small.x
		end
	end

	if not toMove:isEmpty() then
		for _, small in toMove do
			small:frame(self:getSmallFrame())
			small.scale:set(f32(scale * Random.Float(0.75, 1.25)))
			placeX(small, f32(W(small) / 3), f32(width - f32(f32(4 * W(small)) / 3)), lastX, density, function()
				return W(small)
			end)
			small.y = f32(f32(bottom - f32(H(small) / 2)) + f32(Random.Float(f32(H(small) / 2), H(small)) / density))
			small.angle = Random.Float(-20, 20)
			bottom = f32(small.y + H(small))
			lastX = small.x
		end
		toMove:clear()
	end

	-- smalls are ~115 tall, add a bit for safety
	local padding = f32(150 - f32(f32(150 / 2) / density))
	while bottom < f32(self._height + padding) do
		local small = Class.make(J.Image, J.Assets.Splashes.Title.FRONT_SMALL)
		small:frame(self:getSmallFrame())
		small.scale:set(f32(scale * Random.Float(0.75, 1.25)))
		small:brightness(0.8)

		placeX(small, f32(W(small) / 3), f32(width - f32(f32(4 * W(small)) / 3)), lastX, density, function()
			return W(small)
		end)
		small.y = f32(f32(bottom - f32(H(small) / 2)) + f32(Random.Float(f32(H(small) / 2), H(small)) / density))
		small.angle = Random.Float(-20, 20)

		smallFars:add(small)
		smallFarLayer:add(small)

		bottom = f32(small.y + H(small))
		lastX = small.x
	end
end

function TitleBackground:updateFrontSmallLayer(scale: number, shift: number)
	local Random = J.Random
	local toMove, density, width = self.toMove, self.density, self._width
	local bottom = 0
	local lastX = 0

	for _, small in smallCloses do
		small.y = f32(small.y - shift)
		if f32(small.y + H(small)) < -20 then
			toMove:add(small)
		elseif f32(small.y + H(small)) > bottom then
			bottom = f32(small.y + H(small))
			lastX = small.x
		end
	end

	if not toMove:isEmpty() then
		for _, small in toMove do
			small:frame(self:getSmallFrame())
			small.scale:set(f32(scale * Random.Float(2, 2.5)))
			placeX(small, f32(-W(small) / 3), f32(width - f32(f32(2 * W(small)) / 3)), lastX, density, function()
				return W(small)
			end)
			small.y = f32(f32(bottom - H(small)) + f32(Random.Float(f32(H(small) / 2), H(small)) / density))
			small.angle = Random.Float(-20, 20)
			bottom = f32(small.y + H(small))
			lastX = small.x
		end
		toMove:clear()
	end

	-- smalls are ~115 tall, add a bit for safety
	local padding = f32(150 - f32(f32(150 / 2) / density))
	while bottom < f32(self._height + padding) do
		local small = Class.make(J.Image, J.Assets.Splashes.Title.FRONT_SMALL)
		small:frame(self:getSmallFrame())
		small.scale:set(f32(scale * Random.Float(2, 2.5)))

		placeX(small, f32(-W(small) / 3), f32(width - f32(f32(2 * W(small)) / 3)), lastX, density, function()
			return W(small)
		end)
		small.y = f32(f32(bottom - H(small)) + f32(Random.Float(f32(H(small) / 2), H(small)) / density))
		small.angle = Random.Float(-20, 20)

		smallCloses:add(small)
		smallCloseLayer:add(small)

		bottom = f32(small.y + H(small))
		lastX = small.x
	end
end

return TitleBackground
