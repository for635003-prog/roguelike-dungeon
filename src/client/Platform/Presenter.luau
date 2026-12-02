--!native
-- Shows noosa's draw list with Roblox GUI (docs/DECISIONS.md A3). Every quad of a frame becomes
-- an ImageLabel over its texture's EditableImage, ZIndex in draw order, so the GPU does the
-- filling. Labels are pooled and only changed properties are written. Words in the smooth font
-- are TextLabels in Roblox's own font (issue #143; "text" below).
--
-- What maps exactly: position, size, rotation and mirroring from the model and camera matrices;
-- sub-rectangles of a texture; nearest or linear sampling; the colour multiplier (tex * M) and
-- alpha. What is approximated: the colour-add term A (drawn as a silhouette of the texture over
-- it, exact for solid colours and for tints of opaque texels) and additive blending (drawn as
-- normal blending). Mirrored and silhouette copies of a texture are made when first needed.

local AssetService = game:GetService("AssetService")

local Presenter = {}

local root: Frame
local pool: { ImageLabel } = {}
local state: { [ImageLabel]: { [string]: any } } = {}
local overlays: { ImageLabel } = {}
local overlayUsed = 0
local clipFrames: { [any]: Frame } = {}
local gameW, gameH = 1, 1

local abs, atan2, sqrt, deg, floor = math.abs, math.atan2, math.sqrt, math.deg, math.floor

-- ---------- textures ----------

-- Roblox makes no EditableImage larger than 1024 on a side, and the title's mid_mixed.png is
-- 2048 x 1024, so a texture is kept as tiles of at most TILE x TILE texels (one tile for every
-- texture up to that size). A quad that crosses a tile edge is drawn as one piece per tile.
local TILE = 1024

-- a tile's pixels in one of twelve variants: plain, mirrored in x, in y, or both, each also as a
-- silhouette (`silhouette` true: every pixel white, keeping its alpha) or inverted ("invert": each
-- colour channel c becomes 1 - c, keeping alpha, for Visual.invert). A mirrored tile is the tile's
-- own region mirrored, so the tiles of a mirrored texture stay where the plain ones are.
local function pixelsOf(
	pixmap: any,
	flipX: boolean,
	flipY: boolean,
	silhouette: any,
	ox: number,
	oy: number,
	w: number,
	h: number
): buffer
	local pw = pixmap.width
	local src = pixmap.pixels
	if not (flipX or flipY or silhouette) and ox == 0 and oy == 0 and w == pw and h == pixmap.height then
		return src
	end
	local out = buffer.create(w * h * 4)
	for y = 0, h - 1 do
		local sy = oy + (if flipY then h - 1 - y else y)
		for x = 0, w - 1 do
			local sx = ox + (if flipX then w - 1 - x else x)
			local px = buffer.readu32(src, (sy * pw + sx) * 4)
			if silhouette == "invert" then
				px = bit32.bor(bit32.band(px, 0xFF000000), bit32.bxor(bit32.band(px, 0x00FFFFFF), 0x00FFFFFF))
			elseif silhouette then
				px = bit32.bor(bit32.band(px, 0xFF000000), 0x00FFFFFF)
			end
			buffer.writeu32(out, (y * w + x) * 4, px)
		end
	end
	return out
end

-- variant bits 0-3 (mirror x, mirror y, then 0 plain, 1 silhouette, 2 inverted), then the tile's
-- column and row
local function variantKey(flipX: boolean, flipY: boolean, silhouette: any, ti: number, tj: number): number
	local mode = if silhouette == "invert" then 2 elseif silhouette then 1 else 0
	return (if flipX then 1 else 0) + (if flipY then 2 else 0) + 4 * mode + 16 * (ti + 64 * tj)
end

local function destroyVariants(gpu: any)
	for _, v in gpu.variants do
		v.img:Destroy()
	end
	table.clear(gpu.variants)
end

local function writeTile(img: EditableImage, pixmap: any, key: number)
	local mode = (key // 4) % 4
	local fx, fy = key % 2 == 1, (key // 2) % 2 == 1
	local sil: any = if mode == 2 then "invert" else mode == 1
	local t = key // 16
	local ox, oy = (t % 64) * TILE, (t // 64) * TILE
	local w, h = math.min(TILE, pixmap.width - ox), math.min(TILE, pixmap.height - oy)
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), pixelsOf(pixmap, fx, fy, sil, ox, oy, w, h))
end

local function gpuOf(tex: any, flipX: boolean, flipY: boolean, silhouette: any, ti: number, tj: number): any
	local gpu = tex.gpu
	local pixmap = tex._bitmap
	if gpu ~= nil and (gpu.pixmap ~= pixmap or gpu.w ~= pixmap.width or gpu.h ~= pixmap.height) then
		-- a new pixmap or a new size: the old images go
		destroyVariants(gpu)
		gpu = nil
	end
	if gpu == nil then
		gpu = { pixmap = pixmap, version = pixmap.version, w = pixmap.width, h = pixmap.height, variants = {} }
		gpu.destroy = function()
			destroyVariants(gpu)
		end
		tex.gpu = gpu
	elseif gpu.version ~= pixmap.version then
		-- the same pixmap drawn into: write the new pixels into the images it already has
		gpu.version = pixmap.version
		for key, v in gpu.variants do
			writeTile(v.img, pixmap, key)
		end
	end
	local key = variantKey(flipX, flipY, silhouette, ti, tj)
	local v = gpu.variants[key]
	if v == nil then
		local ox, oy = ti * TILE, tj * TILE
		local size = Vector2.new(math.min(TILE, pixmap.width - ox), math.min(TILE, pixmap.height - oy))
		local img = AssetService:CreateEditableImage({ Size = size })
		writeTile(img, pixmap, key)
		v = { img = img, content = Content.fromObject(img) }
		gpu.variants[key] = v
	end
	return v
end

-- The pieces of a quad, one per texture tile it covers. Noosa's quads map x to u and y to v, so a
-- quad is cut where u or v crosses a tile edge. Returns the quad itself when it needs no cut.
local onePiece = {}
local function piecesOf(c: any): ({ any }, number)
	local tex = c.tex
	local tw, th = tex.width, tex.height
	if tw <= TILE and th <= TILE then
		onePiece[1] = c
		return onePiece, 1
	end
	local function cuts(a: number, b: number, size: number): { number }
		local lo, hi = math.min(a, b) * size, math.max(a, b) * size
		local s = { 0 }
		local k = floor(lo / TILE) + 1
		while k * TILE < hi - 1e-6 do
			if k * TILE > lo + 1e-6 then
				table.insert(s, (k * TILE / size - a) / (b - a))
			end
			k += 1
		end
		table.insert(s, 1)
		table.sort(s)
		return s
	end
	local sx, sy = cuts(c.u0, c.u1, tw), cuts(c.v0, c.v1, th)
	if #sx == 2 and #sy == 2 then
		onePiece[1] = c
		return onePiece, 1
	end
	local out = {}
	for i = 1, #sx - 1 do
		local a, b = sx[i], sx[i + 1]
		for j = 1, #sy - 1 do
			local e, f = sy[j], sy[j + 1]
			local p = table.clone(c)
			p.x0, p.x1 = c.x0 + (c.x1 - c.x0) * a, c.x0 + (c.x1 - c.x0) * b
			p.u0, p.u1 = c.u0 + (c.u1 - c.u0) * a, c.u0 + (c.u1 - c.u0) * b
			p.y0, p.y1 = c.y0 + (c.y1 - c.y0) * e, c.y0 + (c.y1 - c.y0) * f
			p.v0, p.v1 = c.v0 + (c.v1 - c.v0) * e, c.v0 + (c.v1 - c.v0) * f
			table.insert(out, p)
		end
	end
	return out, #out
end

-- ---------- labels ----------

local function newLabel(): ImageLabel
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	-- placed by its top-left corner; Rotation still turns it about its centre
	l.AnchorPoint = Vector2.zero
	l.ResampleMode = Enum.ResamplerMode.Pixelated
	l.Visible = false
	l.Parent = root
	state[l] = {}
	return l
end

local function set(l: ImageLabel, prop: string, value: any)
	local s = state[l]
	if s[prop] ~= value then
		s[prop] = value
		local inst: any = l
		inst[prop] = value
	end
end

local function clamp01(x: number): number
	return if x < 0 then 0 elseif x > 1 then 1 else x
end

local function clipFor(cam: any): Instance
	if cam == nil or cam.fullScreen then
		return root
	end
	local f = clipFrames[cam]
	if f == nil then
		f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.ClipsDescendants = true
		f.ZIndex = 0
		f.Parent = root
		clipFrames[cam] = f
	end
	f.Position = UDim2.fromOffset(cam.x, cam.y)
	f.Size = UDim2.fromOffset(cam._screenWidth, cam._screenHeight)
	f.Visible = true
	return f
end

-- One quad on one label. Returns false when the quad has nothing to show.
local function place(
	l: ImageLabel,
	c: any,
	z: number,
	parent: Instance,
	silhouette: any,
	r: number,
	g: number,
	b: number,
	alpha: number
): boolean
	local tex = c.tex
	local cam = c.cam
	local m = cam.matrix
	local cm0, cm5, cm12, cm13 = m[0], m[5], m[12], m[13]
	local hw, hh = gameW / 2, gameH / 2
	-- model -> device: x' = A x + C y + TX, y' = B x + D y + TY
	local A, C = hw * cm0 * c.a, hw * cm0 * c.c
	local B, D = -hh * cm5 * c.b, -hh * cm5 * c.d
	local TX = hw * (cm0 * c.tx + cm12 + 1)
	local TY = hh * (1 - (cm5 * c.ty + cm13))

	local qw, qh = c.x1 - c.x0, c.y1 - c.y0
	local mx, my = (c.x0 + c.x1) / 2, (c.y0 + c.y1) / 2
	local cx, cy = A * mx + C * my + TX, B * mx + D * my + TY
	local sx = sqrt(A * A + B * B) * abs(qw)
	local sy = sqrt(C * C + D * D) * abs(qh)
	if sx < 0.01 or sy < 0.01 then
		return false
	end
	local det = A * D - B * C
	local rot = deg(atan2(B, A))

	local u0, u1, v0, v1 = c.u0, c.u1, c.v0, c.v1
	local flipX = ((u0 > u1) ~= (det < 0)) ~= (qw < 0)
	local flipY = (v0 > v1) ~= (qh < 0)
	local tw, th = tex.width, tex.height
	local ux0, ux1 = math.min(u0, u1) * tw, math.max(u0, u1) * tw
	local vy0, vy1 = math.min(v0, v1) * th, math.max(v0, v1) * th
	-- the tile the quad lies in (piecesOf cut it so that it lies in one), by its middle
	local ti, tj = math.max(0, floor((ux0 + ux1) / 2 / TILE)), math.max(0, floor((vy0 + vy1) / 2 / TILE))
	local ox, oy = ti * TILE, tj * TILE
	local tileW, tileH = math.min(TILE, tw - ox), math.min(TILE, th - oy)
	ux0, ux1 = math.clamp(ux0 - ox, 0, tileW), math.clamp(ux1 - ox, 0, tileW)
	vy0, vy1 = math.clamp(vy0 - oy, 0, tileH), math.clamp(vy1 - oy, 0, tileH)
	if flipX then
		ux0, ux1 = tileW - ux1, tileW - ux0
	end
	if flipY then
		vy0, vy1 = tileH - vy1, tileH - vy0
	end

	local gpu = gpuOf(tex, flipX, flipY, silhouette, ti, tj)
	set(l, "ImageContent", gpu.content)
	set(l, "ImageRectOffset", Vector2.new(ux0, vy0))
	set(l, "ImageRectSize", Vector2.new(ux1 - ux0, vy1 - vy0))
	set(l, "ResampleMode", if tex.fModeMax == 0x2601 then Enum.ResamplerMode.Default else Enum.ResamplerMode.Pixelated)
	if parent ~= root then
		local f = parent :: Frame
		cx -= f.Position.X.Offset
		cy -= f.Position.Y.Offset
	end
	-- UDim offsets are integers and Roblox truncates them, so a 47.99-wide tile became 47 and left a
	-- one-pixel seam. Round each edge instead: neighbouring quads share their edges exactly.
	local left, right = floor(cx - sx / 2 + 0.5), floor(cx + sx / 2 + 0.5)
	local top, bottom = floor(cy - sy / 2 + 0.5), floor(cy + sy / 2 + 0.5)
	if right <= left or bottom <= top then
		return false
	end
	set(l, "Parent", parent)
	set(l, "Position", UDim2.fromOffset(left, top))
	set(l, "Size", UDim2.fromOffset(right - left, bottom - top))
	set(l, "Rotation", rot)
	set(l, "ImageColor3", Color3.new(r, g, b))
	set(l, "ImageTransparency", 1 - alpha)
	set(l, "ZIndex", z)
	set(l, "Visible", true)
	return true
end

local function overlay(): ImageLabel
	overlayUsed += 1
	local l = overlays[overlayUsed]
	if not l then
		l = newLabel()
		overlays[overlayUsed] = l
	end
	return l
end

-- ---------- text ----------

-- Text in the smooth font (RenderedText, issue #143) is a TextLabel in Roblox's own font: the box
-- the draw list gives, its size scaled as the quad is, white times the colour multiplier plus the
-- colour-add term, a black border (the original's fonts all have one: getFont(.., border true)).
-- Roblox's automatic translation is off for it, as for the whole GUI. Arabic arrives already
-- shaped and in display order (ArabicUtils): a left-to-right override keeps a renderer that
-- applies the bidirectional algorithm from reversing it again.
local TEXT_FONT = Enum.Font.SourceSans
local textPool: { TextLabel } = {}
local textUsed = 0

local function newTextLabel(): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.AnchorPoint = Vector2.zero
	l.Font = TEXT_FONT
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextStrokeColor3 = Color3.new(0, 0, 0)
	l.TextWrapped = false
	l.RichText = false
	l.AutoLocalize = false
	l.Visible = false
	l.Parent = root
	state[l :: any] = {}
	return l
end

local function arabic(text: string): boolean
	for _, c in utf8.codes(text) do
		if (c >= 0x0600 and c <= 0x06FF) or (c >= 0xFE70 and c <= 0xFEFF) then
			return true
		end
	end
	return false
end
Presenter.arabic = arabic

-- The text a TextLabel shows for a word.
function Presenter.shown(text: string): string
	if arabic(text) then
		return "\u{202D}" .. text .. "\u{202C}"
	end
	return text
end

-- Text's width at a size in Roblox's font (Fonts.measureText on Roblox), in pixels.
function Presenter.measureText(textService: TextService, text: string, size: number): number
	local bounds = textService:GetTextSize(Presenter.shown(text), size, TEXT_FONT, Vector2.new(100000, 100000))
	return math.ceil(bounds.X)
end

local function placeText(c: any, z: number, parent: Instance): boolean
	local cam = c.cam
	local m = cam.matrix
	local cm0, cm5, cm12, cm13 = m[0], m[5], m[12], m[13]
	local hw, hh = gameW / 2, gameH / 2
	local A, C = hw * cm0 * c.a, hw * cm0 * c.c
	local B, D = -hh * cm5 * c.b, -hh * cm5 * c.d
	local TX = hw * (cm0 * c.tx + cm12 + 1)
	local TY = hh * (1 - (cm5 * c.ty + cm13))
	local qw, qh = c.x1 - c.x0, c.y1 - c.y0
	local mx, my = (c.x0 + c.x1) / 2, (c.y0 + c.y1) / 2
	local cx, cy = A * mx + C * my + TX, B * mx + D * my + TY
	local sx = sqrt(A * A + B * B) * abs(qw)
	local sy = sqrt(C * C + D * D) * abs(qh)
	local textSize = floor(c.textSize * sy / abs(qh) + 0.5)
	if sx < 0.01 or sy < 0.01 or textSize < 1 then
		return false
	end
	textUsed += 1
	local l = textPool[textUsed]
	if l == nil then
		l = newTextLabel()
		textPool[textUsed] = l
	end
	if parent ~= root then
		local f = parent :: Frame
		cx -= f.Position.X.Offset
		cy -= f.Position.Y.Offset
	end
	local left, top = floor(cx - sx / 2 + 0.5), floor(cy - sy / 2 + 0.5)
	local alpha = clamp01(c.am)
	local inst = l :: any
	set(inst, "Parent", parent)
	set(inst, "Text", Presenter.shown(c.text))
	set(inst, "TextSize", textSize)
	set(inst, "Position", UDim2.fromOffset(left, top))
	set(inst, "Size", UDim2.fromOffset(math.max(1, floor(sx + 0.5)), math.max(1, floor(sy + 0.5))))
	set(inst, "Rotation", deg(atan2(B, A)))
	set(inst, "TextColor3", Color3.new(clamp01(c.rm + c.ra), clamp01(c.gm + c.ga), clamp01(c.bm + c.ba)))
	set(inst, "TextTransparency", 1 - alpha)
	set(inst, "TextStrokeTransparency", 1 - alpha)
	set(inst, "ZIndex", z)
	set(inst, "Visible", true)
	return true
end

-- ---------- frames ----------

function Presenter.mount(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.Name = "Noosa"
	f.Size = UDim2.fromScale(1, 1)
	-- the original clears to black every frame
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Parent = parent
	root = f
	return f
end

-- present(list, count, width, height): the frame's draw list and Game.width/height
function Presenter.present(list: { any }, count: number, width: number, height: number)
	gameW, gameH = width, height
	for _, f in clipFrames do
		f.Visible = false
	end
	overlayUsed = 0
	textUsed = 0
	local used = 0
	local z = 0
	for i = 1, count do
		local c = list[i]
		if c.text ~= nil and c.cam ~= nil then
			z += 2
			placeText(c, z, clipFor(c.cam))
			continue
		end
		local tex = c.tex
		if tex == nil or tex._bitmap == nil or c.cam == nil then
			continue
		end
		local parent = clipFor(c.cam)
		local maxM = math.max(c.rm, c.gm, c.bm)
		local maxA = math.max(c.ra, c.ga, c.ba)
		local alpha = clamp01(c.am)
		z += 2
		local pieces, n = piecesOf(c)
		for pi = 1, n do
			local p = pieces[pi]
			if maxM < 0.004 and maxA > 0 then
				-- a solid colour: the silhouette in A; with a negative multiplier (Visual.invert, M -1 and
				-- A 1, as WndStory draws dark text on parchment) the texture inverted, 1 - texel, tinted by A:
				-- the silhouette made the guide's pages read blank (white text), owner's phone 2026-12-02
				used += 1
				local l = pool[used] or newLabel()
				pool[used] = l
				local mode: any = if math.min(c.rm, c.gm, c.bm) < -0.004 then "invert" else true
				if not place(l, p, z, parent, mode, clamp01(c.ra), clamp01(c.ga), clamp01(c.ba), alpha) then
					used -= 1
				end
			else
				used += 1
				local l = pool[used] or newLabel()
				pool[used] = l
				local k = if maxA > 0.004 then 1 - math.min(maxA, 0.999) else 1
				if
					not place(l, p, z, parent, false, clamp01(c.rm / k), clamp01(c.gm / k), clamp01(c.bm / k), alpha)
				then
					used -= 1
				elseif maxA > 0.004 then
					-- a tint: the colour over the texture at the tint's strength
					local o = overlay()
					place(
						o,
						p,
						z + 1,
						parent,
						true,
						clamp01(c.ra / maxA),
						clamp01(c.ga / maxA),
						clamp01(c.ba / maxA),
						alpha * maxA
					)
				end
			end
		end
	end
	for i = used + 1, #pool do
		set(pool[i], "Visible", false)
	end
	for i = overlayUsed + 1, #overlays do
		set(overlays[i], "Visible", false)
	end
	for i = textUsed + 1, #textPool do
		set(textPool[i] :: any, "Visible", false)
	end
end

-- How many labels the last frame used (for the frame-cost readout).
function Presenter.stats(): (number, number)
	local n = 0
	for _, l in pool do
		if state[l].Visible then
			n += 1
		end
	end
	return n, overlayUsed
end

return Presenter
