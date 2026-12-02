-- The black box (docs/DECISIONS.md A12; roblox-game howto/blackbox.md; tools/blackbox/README.md is
-- the field reference): one record per live visit, join to leave, so any visit can be read back -
-- which screens he saw, which windows he opened, the run he started or continued, how deep he got,
-- what killed him, what he was offered for Robux, how the game ran on his device and the moment he
-- left. The game runs on the player's screen, so the screen reports (src/client/Platform/BlackBox,
-- BlackBoxTap): its device, a stats row a minute, events as they happen and the leave moment, kept
-- fresh. Every string it sends is checked here against a names-only pattern or a fixed list, every
-- number is made finite, and the reports are rate-limited (20 at once, then 5 a second).
--
-- Stored in the DataStore RLD_BlackBox_v1 under "<UTC day>/<userId>/<join>", SetAsync with the
-- userId for erasure, and indexed newest first in the OrderedDataStore RLD_BlackBox_recent_v1 (the
-- key with "/" as "_", valued by the join time). Written when the player leaves (or the server
-- shuts down) on a thread of its own, after the saves' request budget has room; it never holds the
-- leave. Studio writes nothing: with the workspace attribute BlackBoxStudio set to true it prints
-- the record in parts instead.
--
-- Everything Roblox is given to new(), so the record keeping runs in Lune
-- (tests/spec/black_box.spec.luau); start() wires it to the place.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared: any = ReplicatedStorage:WaitForChild("Shared")
local function shared(name: string): any
	return require(if typeof(Shared) == "Instance" then Shared:WaitForChild(name) else Shared[name]) :: any
end
local Format = shared("BlackBoxFormat")
local Version = shared("Version")

local BlackBox = {}
BlackBox.__index = BlackBox

BlackBox.STORE = "RLD_BlackBox_v1"
BlackBox.RECENT = "RLD_BlackBox_recent_v1"
-- the client's allowance: at most BURST reports at once, then RATE a second
BlackBox.BURST = 20
BlackBox.RATE = 5
-- a write waits (at most BUDGET_WAIT s) until this many write requests are left for the saves
BlackBox.BUDGET_FLOOR = 8
BlackBox.BUDGET_WAIT = 15
BlackBox.PING_SPIKE = 400
BlackBox.MAX_LAGS = 60
-- bytes of JSON at least one trail event and one stats row take: the trim cuts what the excess asks
-- for by these
local EV_B, ROW_B = 20, 60

local DEVICES = { phone = true, tablet = true, pc = true, console = true, vr = true }

-- new({ store?, recent?, studio?, studioPrint?, print?, encode, now?, clock?, budget?, spawn?,
-- wait?, log?, placeVersion? })
function BlackBox.new(opts: any): any
	local self = setmetatable({}, BlackBox)
	self.store = opts.store
	self.recent = opts.recent
	self.studio = opts.studio == true
	self.studioPrint = opts.studioPrint or function(): boolean
		return false
	end
	self.print = opts.print or print
	self.encode = opts.encode
	self.now = opts.now or os.time
	self.clock = opts.clock or os.clock
	self.budget = opts.budget or function(): number
		return 100
	end
	self.spawn = opts.spawn or function(fn: any, ...: any)
		fn(...)
	end
	self.wait = opts.wait or function(_s: number) end
	self.log = opts.log or print
	self.placeVersion = opts.placeVersion or 0
	self.sessions = {} :: { [number]: any }
	self.inflight = 0
	self.warned = false
	return self
end

-- ---------- the record ----------

-- info: { uid, acc, loc, prem, players }
function BlackBox:join(info: any): any
	local t = self.now()
	local rec = {
		v = Format.FORMAT,
		uid = info.uid,
		join = t,
		day = os.date("!%Y-%m-%d", t),
		ver = self.placeVersion,
		code = Version,
		acc = Format.num(info.acc),
		loc = Format.clean(info.loc),
		prem = info.prem == true,
		players = Format.num(info.players),
		sk = Format.SK,
		snap = {},
		fps = {},
		mem = {},
		ping = {},
		ev = {},
		drop = 0,
		first = {},
		deaths = {},
		len = 0,
	}
	self.sessions[info.uid] = {
		rec = rec,
		tokens = BlackBox.BURST,
		tokenAt = self.clock(),
		errors = 0,
		lags = 0,
		spikeAt = -math.huge,
	}
	self:push(info.uid, "join", nil, nil)
	return rec
end

-- the record of a visit still running (specs)
function BlackBox:record(uid: number): any
	local s = self.sessions[uid]
	return if s then s.rec else nil
end

local function since(self: any, rec: any): number
	return math.max(0, self.now() - rec.join)
end

-- An event { t, kind, detail ("" for none), number (false for none), repeats? }. The same kind and
-- detail again within 30 s, among the last 4 events, merges into one with a count when neither
-- has a number (or the kind's numbers add up, Format.SUM).
local function pushRec(self: any, rec: any, kind: string, detail: string?, n: number?)
	local t = since(self, rec)
	local d = detail or ""
	local ev = rec.ev
	local sum = Format.SUM[kind] == true
	for i = #ev, math.max(1, #ev - Format.MERGE_LOOKBACK + 1), -1 do
		local e = ev[i]
		if t - e[1] >= Format.MERGE_SECONDS then
			break
		end
		if e[2] == kind and e[3] == d and (sum or (n == nil and e[4] == false)) then
			e[5] = (e[5] or 1) + 1
			if sum and n ~= nil then
				e[4] = (if e[4] == false then 0 else e[4]) + n
			end
			return
		end
	end
	if #ev >= Format.MAX_EVENTS then
		table.remove(ev, Format.KEEP_FIRST + 1)
		rec.drop += 1
	end
	table.insert(ev, { t, kind, d, if n == nil then false else n })
end

-- a server event (not rate-limited, not checked: the server's own names)
function BlackBox:push(uid: number, kind: string, detail: string?, n: number?)
	local s = self.sessions[uid]
	if s then
		pushRec(self, s.rec, kind, detail, n)
	end
end

local function first(self: any, rec: any, name: string)
	if rec.first[name] == nil then
		rec.first[name] = since(self, rec)
		pushRec(self, rec, "first", name, nil)
	end
end

-- a stats row from the client, in Format.SK's order after "t"
local function row(self: any, rec: any, a: any): { number }?
	if type(a) ~= "table" then
		return nil
	end
	local r = { since(self, rec) }
	for k = 2, #Format.SK do
		r[k] = Format.num(a[k - 1]) or 0
	end
	return r
end

local function sample(list: { number }, v: any)
	local n = Format.num(v)
	if n ~= nil and #list < Format.MAX_SAMPLES then
		table.insert(list, n)
	end
end

-- the client's allowance: true when this report may go in
local function allowed(self: any, s: any): boolean
	local c = self.clock()
	s.tokens = math.min(BlackBox.BURST, s.tokens + (c - s.tokenAt) * BlackBox.RATE)
	s.tokenAt = c
	if s.tokens < 1 then
		return false
	end
	s.tokens -= 1
	return true
end

-- A report from the player's client. Anything malformed, too long, not a name or over the
-- allowance is dropped.
function BlackBox:report(uid: number, kind: any, a: any, b: any)
	local s = self.sessions[uid]
	if s == nil or not allowed(self, s) then
		return
	end
	local rec = s.rec
	if kind == "stats" then
		local r = row(self, rec, a)
		if r then
			if rec.s0 == nil then
				rec.s0 = r
			elseif #rec.snap < Format.MAX_SNAPS then
				table.insert(rec.snap, r)
			end
			rec.s1 = r
		end
	elseif kind == "perf" then
		if type(a) == "table" then
			sample(rec.fps, a.fps)
			sample(rec.mem, a.mem)
		end
	elseif kind == "dev" then
		if type(a) == "table" and rec.dev == nil then
			local k = Format.clean(a.k)
			rec.dev = {
				k = if k and DEVICES[k] then k else "?",
				w = Format.num(a.w),
				h = Format.num(a.h),
				touch = a.touch == true,
				mouse = a.mouse == true,
				kb = a.kb == true,
				pad = a.pad == true,
				vr = a.vr == true,
			}
			rec.lang = Format.clean(a.lang)
			rec.new = a.saved ~= true
			rec.slots = Format.num(a.slots)
		end
	elseif kind == "boot" then
		if type(a) == "table" and rec.boot == nil then
			local el = Format.num(a.el) or 0
			rec.boot = {
				scripts = math.max(0, since(self, rec) - el),
				files = Format.num(a.files),
				lang = Format.num(a.lang),
				create = Format.num(a.create),
			}
		end
	elseif kind == "last" then
		if type(a) == "table" then
			rec.last = {
				at = since(self, rec),
				scene = Format.clean(a.scene),
				wnd = Format.clean(a.wnd),
				depth = Format.num(a.depth),
				still = Format.num(a.still),
				menu = a.menu == true,
				focus = if a.focus == false then "lost" else nil,
				focusFor = Format.num(a.focusFor),
			}
		end
	elseif kind == "death" then
		if type(a) == "table" then
			local cause = Format.clean(a.cause) or "?"
			local depth = Format.num(a.depth)
			if #rec.deaths < Format.MAX_DEATHS then
				table.insert(rec.deaths, {
					t = since(self, rec),
					cause = cause,
					depth = depth,
					lvl = Format.num(a.lvl),
					turn = Format.num(a.turn),
					cls = Format.clean(a.cls),
				})
			end
			pushRec(self, rec, "death", cause, depth)
			first(self, rec, "death")
		end
	elseif kind == "first" then
		if type(a) == "string" and Format.FIRSTS[a] then
			first(self, rec, a)
		end
	elseif kind == "cerr" then
		local id = Format.clean(a)
		if id and string.match(id, "^[%w_]+:%d+$") and s.errors < Format.MAX_ERRORS then
			s.errors += 1
			pushRec(self, rec, "cerr", id, nil)
		end
	else
		local k = Format.kind(kind)
		if k and not Format.SERVER_KINDS[k] then
			pushRec(self, rec, k, Format.clean(a), Format.num(b))
		end
	end
end

-- once a minute: the player's ping in ms; a ping over PING_SPIKE is a lag event (20 s apart)
function BlackBox:sample(uid: number, pingMs: number)
	local s = self.sessions[uid]
	if s == nil then
		return
	end
	local ping = Format.num(math.floor(pingMs))
	if ping == nil then
		return
	end
	sample(s.rec.ping, ping)
	local c = self.clock()
	if ping >= BlackBox.PING_SPIKE and c - s.spikeAt > 20 and s.lags < BlackBox.MAX_LAGS then
		s.spikeAt = c
		s.lags += 1
		pushRec(self, s.rec, "lag", "ping", ping)
	end
end

-- ---------- writing ----------

-- Takes up to n items out of a list after its first `head`, never its last `tail`, in one block;
-- returns how many went.
local function cut(list: { any }, head: number, tail: number, n: number): number
	local len = #list
	n = math.min(n, len - head - tail)
	if n <= 0 then
		return 0
	end
	table.move(list, head + n + 1, len, head + 1)
	for i = len - n + 1, len do
		list[i] = nil
	end
	return n
end

-- Takes up to n items evenly out of a list's middle, keeping its first `head` and last `tail`.
local function thin(list: { any }, head: number, tail: number, n: number): number
	local len = #list
	local m = len - head - tail
	n = math.min(n, m)
	if n <= 0 then
		return 0
	end
	local keep = m - n
	local w = head
	for j = 1, keep do
		w += 1
		list[w] = list[head + math.ceil(j * m / keep)]
	end
	table.move(list, len - tail + 1, len, w + 1)
	for i = w + tail + 1, len do
		list[i] = nil
	end
	return n
end

-- The record as JSON, trimmed under Format.MAX_BYTES: the trail's middle goes first (its first
-- KEEP_FIRST and last KEEP_LAST events stay), then the stats rows thin. Nil when it cannot be encoded.
function BlackBox:fit(rec: any): string?
	local ok, json = pcall(self.encode, rec)
	for _ = 1, 6 do
		if not ok or #json <= Format.MAX_BYTES then
			break
		end
		local over = #json - Format.MAX_BYTES + 1000
		local n = cut(rec.ev, Format.KEEP_FIRST, Format.KEEP_LAST, math.ceil(over / EV_B))
		rec.drop += n
		over -= n * EV_B
		if over > 0 then
			thin(rec.snap, 10, 10, math.ceil(over / ROW_B))
		end
		ok, json = pcall(self.encode, rec)
	end
	if not ok then
		return nil
	end
	return json
end

function BlackBox.key(rec: any): string
	return string.format("%s/%d/%d", rec.day, rec.uid, rec.join)
end

-- Writes a finished record: in Studio it is printed (BlackBoxStudio) or dropped; live, on a thread
-- of its own, once the saves' budget has room, retried once.
function BlackBox:write(rec: any)
	local json = self:fit(rec)
	if json == nil then
		return
	end
	local key = BlackBox.key(rec)
	if self.studio then
		if self.studioPrint() then
			self.print(string.format("[blackbox] %s %d bytes", key, #json))
			for i = 1, #json, 3000 do
				self.print("[blackbox] " .. string.sub(json, i, i + 2999))
			end
		end
		return
	end
	local store = self.store
	if store == nil then
		return
	end
	self.inflight += 1
	self.spawn(function()
		for attempt = 1, 2 do
			-- the saves come first: leave them their requests, waiting a little if needed
			local waited = 0
			while self.budget() < BlackBox.BUDGET_FLOOR and waited < BlackBox.BUDGET_WAIT do
				self.wait(1)
				waited += 1
			end
			local done, err = pcall(function()
				store:SetAsync(key, rec, { rec.uid })
			end)
			if done then
				local recent = self.recent
				if recent ~= nil then
					pcall(function()
						recent:SetAsync((string.gsub(key, "/", "_")), rec.join)
					end)
				end
				break
			end
			if attempt == 2 and not self.warned then
				self.warned = true -- once per server
				self.log("[blackbox] not saved: " .. tostring(err))
			end
			self.wait(2)
		end
		self.inflight -= 1
	end)
end

-- The visit is over: how it ended ("left", "left:<Roblox's reason>", "shutdown"), its length,
-- written.
function BlackBox:leave(uid: number, how: string)
	local s = self.sessions[uid]
	self.sessions[uid] = nil
	if s == nil then
		return
	end
	local rec = s.rec
	rec.len = since(self, rec)
	rec.ended = how
	pushRec(self, rec, "left", how, nil)
	self:write(rec)
end

-- ---------- the place ----------

-- Wires the black box to the live place: its RemoteEvent in `remotes`, the players' joins and
-- leaves, the Robux prompts, a ping sample a minute and the shutdown. Roblox only.
function BlackBox.start(remotes: Instance): any
	local DataStoreService = game:GetService("DataStoreService")
	local HttpService = game:GetService("HttpService")
	local MarketplaceService = game:GetService("MarketplaceService")
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")

	local studio = RunService:IsStudio()
	local store, recent = nil, nil
	if not studio then
		pcall(function()
			store = DataStoreService:GetDataStore(BlackBox.STORE)
			recent = DataStoreService:GetOrderedDataStore(BlackBox.RECENT)
		end)
	end
	local box = BlackBox.new({
		store = store,
		recent = recent,
		studio = studio,
		studioPrint = function(): boolean
			return workspace:GetAttribute("BlackBoxStudio") == true
		end,
		encode = function(v: any): string
			return HttpService:JSONEncode(v)
		end,
		budget = function(): number
			local ok, n = pcall(
				DataStoreService.GetRequestBudgetForRequestType,
				DataStoreService,
				Enum.DataStoreRequestType.SetIncrementAsync
			)
			return if ok then n else 10
		end,
		spawn = task.spawn,
		wait = task.wait,
		log = warn,
		placeVersion = game.PlaceVersion,
	})

	local remote = Instance.new("RemoteEvent")
	remote.Name = "BlackBox"
	remote.OnServerEvent:Connect(function(player: Player, kind: any, a: any, b: any)
		pcall(box.report, box, player.UserId, kind, a, b)
	end)
	remote.Parent = remotes

	local function joined(player: Player)
		pcall(function()
			box:join({
				uid = player.UserId,
				acc = player.AccountAge,
				loc = player.LocaleId,
				prem = player.MembershipType == Enum.MembershipType.Premium,
				players = #Players:GetPlayers(),
			})
		end)
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in Players:GetPlayers() do
		task.spawn(joined, p)
	end

	local closing = false
	Players.PlayerRemoving:Connect(function(player: Player, reason: any)
		local how = if closing then "shutdown" else "left"
		-- Roblox's own reason when it gives one (Unknown covers a quit, a crash and a timeout alike)
		if how == "left" and typeof(reason) == "EnumItem" and reason.Name ~= "Unknown" then
			how = "left:" .. reason.Name
		end
		pcall(box.leave, box, player.UserId, how)
	end)
	game:BindToClose(function()
		closing = true
		for uid in box.sessions do
			pcall(box.leave, box, uid, "shutdown")
		end
		local t0 = os.clock()
		task.wait(0.2)
		while box.inflight > 0 and os.clock() - t0 < 20 do
			task.wait(0.25)
		end
	end)

	-- a Robux prompt closed, bought or not (the revives are products, the heroes passes)
	pcall(function()
		MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, id: number, bought: boolean)
			box:push(userId, if bought then "bought" else "cancel", "product:" .. tostring(id), nil)
		end)
		MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, id: number, bought: boolean)
			box:push(player.UserId, if bought then "bought" else "cancel", "pass:" .. tostring(id), nil)
		end)
	end)

	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				pcall(function()
					box:sample(player.UserId, player:GetNetworkPing() * 1000)
				end)
			end
		end
	end)
	return box
end

return BlackBox
