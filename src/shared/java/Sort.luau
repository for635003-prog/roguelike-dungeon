-- Java's sorts are stable (TimSort for objects); Luau's table.sort is not and errors on comparators
-- that disagree with themselves. This is a stable merge sort over a 1-based Luau list, taking a
-- Java Comparator (compare(a, b) -> negative, zero or positive) or natural order.

local Sort = {}

-- Natural order: numbers and strings by value, objects through compareTo.
function Sort.natural(a: any, b: any): number
	local ta = type(a)
	if ta == "number" or ta == "string" then
		return if a < b then -1 elseif a > b then 1 else 0
	elseif ta == "boolean" then
		return if a == b then 0 elseif a then 1 else -1
	end
	return a:compareTo(b)
end

-- Sorts list[lo..hi] (1-based, inclusive) in place, stably.
function Sort.sort(list: { any }, cmp: ((any, any) -> number)?, lo: number?, hi: number?)
	local c = cmp or Sort.natural
	local first, last = lo or 1, hi or #list
	local n = last - first + 1
	if n < 2 then
		return
	end
	-- already sorted is common (Group.sort checks first, but most callers do not)
	local sorted = true
	for i = first, last - 1 do
		if c(list[i], list[i + 1]) > 0 then
			sorted = false
			break
		end
	end
	if sorted then
		return
	end
	-- insertion sort for short runs, then bottom-up merges
	local RUN = 16
	for s = first, last, RUN do
		local e = math.min(s + RUN - 1, last)
		for i = s + 1, e do
			local v = list[i]
			local j = i - 1
			while j >= s and c(list[j], v) > 0 do
				list[j + 1] = list[j]
				j -= 1
			end
			list[j + 1] = v
		end
	end
	local tmp = table.create(n)
	local width = RUN
	while width < n do
		for s = first, last, 2 * width do
			local mid = s + width - 1
			if mid >= last then
				break
			end
			local e = math.min(s + 2 * width - 1, last)
			local i, j, k = s, mid + 1, 1
			while i <= mid and j <= e do
				-- take from the left on ties: that is what keeps it stable
				if c(list[j], list[i]) < 0 then
					tmp[k] = list[j]
					j += 1
				else
					tmp[k] = list[i]
					i += 1
				end
				k += 1
			end
			while i <= mid do
				tmp[k] = list[i]
				i += 1
				k += 1
			end
			while j <= e do
				tmp[k] = list[j]
				j += 1
				k += 1
			end
			for m = 1, k - 1 do
				list[s + m - 1] = tmp[m]
			end
		end
		width *= 2
	end
end

return Sort
