--!native
-- Decodes the original game's PNG files (baked as base64 by tools/assets/bake.py) into RGBA pixel
-- buffers, the byte order EditableImage uses (R, G, B, A in memory; a pixel read as a u32 is
-- r | g << 8 | b << 16 | a << 24). Handles what the original's files use: 1, 2, 4 and 8-bit
-- depths; greyscale, RGB, palette and RGBA; tRNS transparency; no interlacing.

local Png = {}

local readu8, writeu8 = buffer.readu8, buffer.writeu8
local writeu32 = buffer.writeu32
local band, bor, lshift, rshift = bit32.band, bit32.bor, bit32.lshift, bit32.rshift

-- ---------- base64 ----------

local B64 = {}
do
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, 64 do
		B64[string.byte(alphabet, i)] = i - 1
	end
end

function Png.base64(s: string): buffer
	local n = #s
	local pad = 0
	if string.byte(s, n) == 61 then
		pad += 1
	end
	if string.byte(s, n - 1) == 61 then
		pad += 1
	end
	local out = buffer.create(n // 4 * 3 - pad)
	local o = 0
	local outLen = buffer.len(out)
	for i = 1, n, 4 do
		local a = B64[string.byte(s, i)] or 0
		local b = B64[string.byte(s, i + 1)] or 0
		local c = B64[string.byte(s, i + 2)] or 0
		local d = B64[string.byte(s, i + 3)] or 0
		local v = a * 262144 + b * 4096 + c * 64 + d
		if o < outLen then
			writeu8(out, o, v // 65536)
		end
		if o + 1 < outLen then
			writeu8(out, o + 1, (v // 256) % 256)
		end
		if o + 2 < outLen then
			writeu8(out, o + 2, v % 256)
		end
		o += 3
	end
	return out
end

-- ---------- inflate (RFC 1951) ----------

local LEN_BASE = {
	3,
	4,
	5,
	6,
	7,
	8,
	9,
	10,
	11,
	13,
	15,
	17,
	19,
	23,
	27,
	31,
	35,
	43,
	51,
	59,
	67,
	83,
	99,
	115,
	131,
	163,
	195,
	227,
	258,
}
local LEN_EXTRA = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 }
local DIST_BASE = {
	1,
	2,
	3,
	4,
	5,
	7,
	9,
	13,
	17,
	25,
	33,
	49,
	65,
	97,
	129,
	193,
	257,
	385,
	513,
	769,
	1025,
	1537,
	2049,
	3073,
	4097,
	6145,
	8193,
	12289,
	16385,
	24577,
}
local DIST_EXTRA = { 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 }
local CL_ORDER = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }

-- A Huffman table from code lengths: counts per length and symbols in canonical order.
local function huffman(lengths: { number }, n: number)
	local counts = table.create(16, 0)
	for i = 1, n do
		local l = lengths[i]
		counts[l + 1] += 1
	end
	counts[1] = 0
	local offs = table.create(16, 0)
	for l = 1, 15 do
		offs[l + 1] = offs[l] + counts[l]
	end
	local symbols = table.create(n, 0)
	for i = 1, n do
		local l = lengths[i]
		if l ~= 0 then
			-- (offs[l + 1] is where the codes of length l start)
			offs[l + 1] += 1
			symbols[offs[l + 1]] = i - 1
		end
	end
	return { counts = counts, symbols = symbols }
end

-- Inflates zlib data (2-byte header, deflate blocks; the Adler-32 check is not verified).
function Png.inflate(src: buffer, start: number, size: number): buffer
	local pos = start + 2
	local limit = start + size
	local bitbuf, bitcnt = 0, 0
	local out = buffer.create(math.max(1024, size * 4))
	local o = 0

	local function need(n: number)
		while bitcnt < n do
			local byte = if pos < limit then readu8(src, pos) else 0
			pos += 1
			bitbuf += lshift(byte, bitcnt)
			bitcnt += 8
		end
	end
	local function bits(n: number): number
		if n == 0 then
			return 0
		end
		need(n)
		local v = band(bitbuf, lshift(1, n) - 1)
		bitbuf = rshift(bitbuf, n)
		bitcnt -= n
		return v
	end
	local function decode(h): number
		-- canonical Huffman, one bit at a time (codes are stored most significant bit first)
		local code, first, index = 0, 0, 0
		local counts, symbols = h.counts, h.symbols
		for len = 1, 15 do
			code = bor(code, bits(1))
			local count = counts[len + 1]
			if code - count < first then
				return symbols[index + (code - first) + 1]
			end
			index += count
			first += count
			first = lshift(first, 1)
			code = lshift(code, 1)
		end
		error("bad huffman code")
	end
	local function ensure(extra: number)
		if o + extra > buffer.len(out) then
			local nb = buffer.create(math.max(buffer.len(out) * 2, o + extra))
			buffer.copy(nb, 0, out, 0, o)
			out = nb
		end
	end

	local fixedLit, fixedDist
	repeat
		local final = bits(1)
		local kind = bits(2)
		if kind == 0 then
			-- stored: to the byte boundary, length, its complement, the bytes
			bitbuf, bitcnt = 0, 0
			local len = readu8(src, pos) + readu8(src, pos + 1) * 256
			pos += 4
			ensure(len)
			buffer.copy(out, o, src, pos, len)
			o += len
			pos += len
		else
			local lit, dist
			if kind == 1 then
				if not fixedLit then
					local l = table.create(288, 0)
					for i = 1, 144 do
						l[i] = 8
					end
					for i = 145, 256 do
						l[i] = 9
					end
					for i = 257, 280 do
						l[i] = 7
					end
					for i = 281, 288 do
						l[i] = 8
					end
					fixedLit = huffman(l, 288)
					local d = table.create(30, 5)
					fixedDist = huffman(d, 30)
				end
				lit, dist = fixedLit, fixedDist
			elseif kind == 2 then
				local hlit = bits(5) + 257
				local hdist = bits(5) + 1
				local hclen = bits(4) + 4
				local cl = table.create(19, 0)
				for i = 1, hclen do
					cl[CL_ORDER[i] + 1] = bits(3)
				end
				local clh = huffman(cl, 19)
				local lengths = table.create(hlit + hdist, 0)
				local i = 1
				while i <= hlit + hdist do
					local sym = decode(clh)
					if sym < 16 then
						lengths[i] = sym
						i += 1
					else
						local rep, val = 0, 0
						if sym == 16 then
							val = lengths[i - 1]
							rep = 3 + bits(2)
						elseif sym == 17 then
							rep = 3 + bits(3)
						else
							rep = 11 + bits(7)
						end
						for _ = 1, rep do
							lengths[i] = val
							i += 1
						end
					end
				end
				local ll = table.create(hlit, 0)
				for k = 1, hlit do
					ll[k] = lengths[k]
				end
				local dl = table.create(hdist, 0)
				for k = 1, hdist do
					dl[k] = lengths[hlit + k]
				end
				lit, dist = huffman(ll, hlit), huffman(dl, hdist)
			else
				error("bad deflate block")
			end
			while true do
				local sym = decode(lit)
				if sym < 256 then
					ensure(1)
					writeu8(out, o, sym)
					o += 1
				elseif sym == 256 then
					break
				else
					sym -= 257
					local len = LEN_BASE[sym + 1] + bits(LEN_EXTRA[sym + 1])
					local ds = decode(dist)
					local d = DIST_BASE[ds + 1] + bits(DIST_EXTRA[ds + 1])
					ensure(len)
					-- byte by byte: the copy may overlap what it writes
					for _ = 1, len do
						writeu8(out, o, readu8(out, o - d))
						o += 1
					end
				end
			end
		end
	until final == 1
	local res = buffer.create(o)
	buffer.copy(res, 0, out, 0, o)
	return res
end

-- ---------- PNG ----------

local function u32be(b: buffer, p: number): number
	return readu8(b, p) * 16777216 + readu8(b, p + 1) * 65536 + readu8(b, p + 2) * 256 + readu8(b, p + 3)
end

export type Image = { w: number, h: number, buf: buffer }

-- Decodes PNG bytes into an RGBA image.
function Png.decode(png: buffer): Image
	local w, h, depth, ctype = 0, 0, 8, 6
	local palette: { number } = {}
	local trns: buffer? = nil
	-- the IDAT chunks, joined
	local idatParts = {}
	local idatLen = 0
	local p = 8
	local n = buffer.len(png)
	while p < n do
		local len = u32be(png, p)
		local t = buffer.readstring(png, p + 4, 4)
		local d = p + 8
		if t == "IHDR" then
			w = u32be(png, d)
			h = u32be(png, d + 4)
			depth = readu8(png, d + 8)
			ctype = readu8(png, d + 9)
			if readu8(png, d + 12) ~= 0 then
				error("interlaced PNG not supported")
			end
		elseif t == "PLTE" then
			for i = 0, len // 3 - 1 do
				palette[i + 1] = bor(
					readu8(png, d + i * 3),
					lshift(readu8(png, d + i * 3 + 1), 8),
					lshift(readu8(png, d + i * 3 + 2), 16)
				)
			end
		elseif t == "tRNS" then
			local t2 = buffer.create(len)
			buffer.copy(t2, 0, png, d, len)
			trns = t2
		elseif t == "IDAT" then
			table.insert(idatParts, { d, len })
			idatLen += len
		elseif t == "IEND" then
			break
		end
		p = d + len + 4
	end
	local z = buffer.create(idatLen)
	local zo = 0
	for _, part in idatParts do
		buffer.copy(z, zo, png, part[1], part[2])
		zo += part[2]
	end
	local raw = Png.inflate(z, 0, idatLen)

	local channels = if ctype == 0 then 1 elseif ctype == 2 then 3 elseif ctype == 3 then 1 elseif ctype == 4 then 2 else 4
	local bpp = math.max(1, channels * depth // 8) -- bytes per pixel for filtering
	local stride = (w * channels * depth + 7) // 8
	-- unfilter in place into rows
	local rows = buffer.create(stride * h)
	local prev = -1
	for y = 0, h - 1 do
		local f = readu8(raw, y * (stride + 1))
		local srcRow = y * (stride + 1) + 1
		local dstRow = y * stride
		for x = 0, stride - 1 do
			local v = readu8(raw, srcRow + x)
			local a = if x >= bpp then readu8(rows, dstRow + x - bpp) else 0
			local b = if prev >= 0 then readu8(rows, prev + x) else 0
			if f == 1 then
				v += a
			elseif f == 2 then
				v += b
			elseif f == 3 then
				v += (a + b) // 2
			elseif f == 4 then
				local c = if prev >= 0 and x >= bpp then readu8(rows, prev + x - bpp) else 0
				local pp = a + b - c
				local pa, pb, pc = math.abs(pp - a), math.abs(pp - b), math.abs(pp - c)
				if pa <= pb and pa <= pc then
					v += a
				elseif pb <= pc then
					v += b
				else
					v += c
				end
			end
			writeu8(rows, dstRow + x, v % 256)
		end
		prev = dstRow
	end

	local out = buffer.create(w * h * 4)
	local maxv = lshift(1, depth) - 1
	local function sample(row: number, x: number): number
		-- the x-th sample of a row at sub-byte depths
		if depth == 8 then
			return readu8(rows, row + x)
		end
		local bit = x * depth
		local byte = readu8(rows, row + bit // 8)
		return band(rshift(byte, 8 - depth - bit % 8), maxv)
	end
	local trnsLen = if trns then buffer.len(trns) else 0
	for y = 0, h - 1 do
		local row = y * stride
		for x = 0, w - 1 do
			local r, g, b, a
			if ctype == 3 then
				local idx = sample(row, x)
				local c = palette[idx + 1] or 0
				r, g, b = band(c, 255), band(rshift(c, 8), 255), band(rshift(c, 16), 255)
				a = if trns and idx < trnsLen then readu8(trns, idx) else 255
			elseif ctype == 0 then
				local v = sample(row, x)
				local s = v * 255 // maxv
				r, g, b = s, s, s
				a = 255
				if trns and trnsLen >= 2 and v == readu8(trns, 1) + readu8(trns, 0) * 256 then
					a = 0
				end
			elseif ctype == 2 then
				local o = row + x * 3
				r, g, b = readu8(rows, o), readu8(rows, o + 1), readu8(rows, o + 2)
				a = 255
				if trns and trnsLen >= 6 and r == readu8(trns, 1) and g == readu8(trns, 3) and b == readu8(trns, 5) then
					a = 0
				end
			elseif ctype == 4 then
				local o = row + x * 2
				local v = readu8(rows, o)
				r, g, b, a = v, v, v, readu8(rows, o + 1)
			else
				local o = row + x * 4
				r, g, b, a = readu8(rows, o), readu8(rows, o + 1), readu8(rows, o + 2), readu8(rows, o + 3)
			end
			writeu32(out, (y * w + x) * 4, bor(r, lshift(g, 8), lshift(b, 16), lshift(a, 24)))
		end
	end
	return { w = w, h = h, buf = out }
end

return Png
