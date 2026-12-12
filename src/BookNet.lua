local _, ns = ...

local BookNet = {}
ns.BookNet = BookNet

ns.onLoaded = ns.onLoaded or {}
ns.onCatch = ns.onCatch or {}
ns.onBounty = ns.onBounty or {}

local B, V, Comm, Friends, Capture, Net = ns.BlackBook, ns.BookView, ns.Comm, ns.Friends, ns.Capture, ns.Net

local BOOK_GAP = 30
local BOOK_HEARTBEAT = 900
local GROUP_GAP = 300
local WHISPER_GAP = 900
local GOSSIP_GAP = 300
local GOSSIP_SPREAD = 5
local HEARD_GAP = GOSSIP_SPREAD + 1
local NEWCOMER_SPREAD = 10
local OWED_MAX = 50

local ALWAYS = { login = true, newcomer = true, change = true }

function BookNet.bookDue(why, dirty, last, now)
	if dirty or ALWAYS[why] or last == nil then
		return true
	end
	return now - last >= (why == "group" and GROUP_GAP or BOOK_HEARTBEAT)
end

function BookNet.whisperDue(sent, rev, now)
	if not sent then
		return true
	end
	return sent.rev ~= rev or now - sent.at >= WHISPER_GAP
end

local function nameSum(name)
	local sum = 0
	for i = 1, #(name or "") do
		sum = sum + name:byte(i)
	end
	return sum
end

function BookNet.gossipDelay(name)
	return 1 + nameSum(name) % GOSSIP_SPREAD
end

function BookNet.newcomerDelay(name)
	return nameSum(name) % (NEWCOMER_SPREAD + 1)
end

function BookNet.trusts(claim, sender, me, friends, known)
	if known then
		return true
	end
	if claim.poster == me then
		return false
	end
	return claim.poster == sender or friends[claim.poster] ~= nil
end

local state = {
	dirty = false,
	lastBook = nil,
	queued = false,
	answering = false,
	rev = 0,
	whispered = {},
	gossiped = {},
	owed = {},
}

local function log(msg, fields)
	if ns.log then
		ns.log("book", msg, fields)
	end
end

local function now()
	local server = Capture.call(GetServerTime)
	if Capture.plainNumber(server) and server > 0 then
		return server
	end
	return time()
end

BookNet.now = now

local function book()
	return ns.db and ns.db.blackBook
end

local function me()
	return Net.myName()
end

BookNet.me = me

local function chatOn()
	local settings = ns.db and ns.db.settings
	return not (type(settings) == "table" and settings.bookChat == false)
end

local function refresh()
	local UI = ns.UI
	if UI and UI.refresh and UI.currentTab and UI.currentTab() == "Friends" then
		UI.refresh()
	end
end

local function hookFailed(err)
	log("hook failed", { err = err })
	local handler = Capture.call(geterrorhandler)
	if type(handler) == "function" then
		handler(err)
	end
end

local function fire(bounty, role)
	log("bounty hook", { target = bounty.target, poster = bounty.poster, by = bounty.claimedBy, role = role })
	Capture.runHooks(ns.onBounty, hookFailed, bounty, role)
end

local function sendBook(why)
	local mine = me()
	if not (Net.enabled() and book() and mine) then
		return
	end
	if Net.locked() then
		state.dirty = true
		log("book held", { why = why })
		return
	end
	local rows = B.ownRows(book(), mine, now())
	local msg = Comm.encodeBook(rows)
	state.lastBook = GetTime()
	state.dirty = false
	local channels = Net.broadcast(msg, function(_, sent, total, result)
		if Net.sendOutcome(sent, total, result) == "failed" then
			state.dirty = true
			log("book refused", { code = result })
		end
	end)
	log("book sent", { why = why, rows = #rows, bytes = #msg, channels = channels })
end

local function requestBook(why)
	if not Net.enabled() or state.queued then
		return
	end
	local wait = Net.wait(state.lastBook, GetTime(), BOOK_GAP)
	if wait <= 0 then
		sendBook(why)
	else
		state.queued = true
		C_Timer.After(wait, function()
			state.queued = false
			sendBook(why)
		end)
	end
end

local function changed(why)
	state.rev = state.rev + 1
	state.dirty = true
	requestBook(why or "change")
	refresh()
end

local function oweClaim(bounty)
	local key = B.key(bounty.poster, bounty.id)
	if not state.owed[key] then
		local n = 0
		for _ in pairs(state.owed) do
			n = n + 1
		end
		if n >= OWED_MAX then
			return
		end
		log("claim owed", { target = bounty.target, poster = bounty.poster })
	end
	state.owed[key] = bounty
end

local function quiet(key, seconds)
	local stamp = GetTime() - GOSSIP_GAP + seconds
	if not state.gossiped[key] or state.gossiped[key] < stamp then
		state.gossiped[key] = stamp
	end
end

local function sendClaim(bounty)
	local msg = Comm.encodeClaim(bounty)
	if not msg then
		log("claim not sent", { target = bounty.target, poster = bounty.poster, why = "can't encode" })
		return
	end
	if not Net.enabled() then
		return
	end
	local key = B.key(bounty.poster, bounty.id)
	if Net.locked() then
		oweClaim(bounty)
		return
	end
	state.owed[key] = nil
	quiet(key, HEARD_GAP)
	local function sent(_, done, total, result)
		if Net.sendOutcome(done, total, result) == "failed" then
			oweClaim(bounty)
		end
	end
	local channels = Net.broadcast(msg, sent)
	local whispers = 0
	local wall = time()
	for name, entry in pairs(ns.db.friends or {}) do
		if entry.added and Friends.isOnline(entry, wall) then
			Net.sendTo(msg, "WHISPER", name, sent)
			whispers = whispers + 1
		end
	end
	log("claim sent", { target = bounty.target, poster = bounty.poster, channels = channels, whispers = whispers })
end

local function payOwed()
	if Net.locked() then
		return
	end
	local owed = state.owed
	state.owed = {}
	for _, bounty in pairs(owed) do
		sendClaim(bounty)
	end
end

local function gossip(bounty, distribution, target)
	local key = B.key(bounty.poster, bounty.id)
	if not Net.allowed(state.gossiped[key], GetTime(), GOSSIP_GAP) then
		return
	end
	local msg = Comm.encodeClaim(bounty)
	if not msg then
		return
	end
	C_Timer.After(BookNet.gossipDelay(me()), function()
		if not Net.allowed(state.gossiped[key], GetTime(), GOSSIP_GAP) or Net.locked() then
			return
		end
		state.gossiped[key] = GetTime()
		log("gossip", { target = bounty.target, poster = bounty.poster, by = bounty.claimedBy, to = distribution })
		Net.sendTo(msg, distribution, target)
	end)
end

local function news(bounty, wasOpen)
	if bounty.told then
		return false
	end
	bounty.told = true
	return (wasOpen or math.abs(now() - bounty.claimedAt) <= B.FRESH) and bounty.claimedBy ~= me()
end

local function learned(bounty, wasOpen)
	if not news(bounty, wasOpen) then
		return
	end
	local role = V.role(bounty, me())
	if chatOn() then
		ns.Print(V.claimedLine(bounty, role))
	end
	fire(bounty, role)
end

local function onBook(name, target, rows, distribution)
	local store = book()
	if not store then
		return
	end
	local result = B.mergeBook(store, name, rows, now())
	if not result then
		log("merge", { from = name, result = "refused" })
		return
	end
	log("merge", {
		from = name, via = distribution, rows = #rows, added = #result.added, claimed = #result.claimed,
		withdrawn = result.withdrawn, stale = #result.stale, ignored = result.ignored, replaced = result.replaced,
	})
	local at, fresh = now(), {}
	for _, bounty in ipairs(result.added) do
		if math.abs(at - bounty.posted) <= B.FRESH then
			fresh[#fresh + 1] = bounty
		end
	end
	if #fresh > 0 and chatOn() then
		ns.Print(V.friendPosted(fresh))
	end
	local told = {}
	for _, item in ipairs(result.claimed) do
		if news(item.bounty, item.wasOpen) then
			told[#told + 1] = item.bounty
		end
	end
	if #told > 0 and chatOn() then
		ns.Print(#told == 1 and V.claimedLine(told[1], V.role(told[1], me())) or V.friendsClaimed(told))
	end
	for _, bounty in ipairs(told) do
		fire(bounty, V.role(bounty, me()))
	end
	for _, bounty in ipairs(result.stale) do
		gossip(bounty, distribution, target)
	end
	if #result.claimed > 0 then
		B.retain(store, me())
	end
	refresh()
end

local function onClaim(name, _, claim, distribution)
	local store, mine = book(), me()
	if not store then
		return
	end
	claim.poster, claim.claimedBy = B.cleanName(claim.poster), B.cleanName(claim.claimedBy)
	if not (claim.poster and claim.claimedBy) then
		log("claim heard", { from = name, on = distribution, result = "bad name" })
		return
	end
	local key = B.key(claim.poster, claim.id)
	local known = store.list[key] ~= nil
	local via = claim.claimedBy == name and "claim" or "gossip"
	if B.ahead(claim, now()) then
		log("claim heard", { from = name, via = via, on = distribution, result = "from the future", poster = claim.poster })
		return
	end
	if claim.claimedBy == mine then
		local own = known and store.list[key].claimedBy == mine
		if own then
			quiet(key, HEARD_GAP)
		end
		log("claim heard", {
			from = name, via = via, on = distribution, result = own and "known" or "not your claim", poster = claim.poster,
		})
		return
	end
	if not BookNet.trusts(claim, name, mine, ns.db.friends or {}, known) then
		log("claim heard", { from = name, via = via, on = distribution, result = "not trusted", poster = claim.poster })
		return
	end
	local how, bounty, wasOpen = B.applyClaim(store, claim, true)
	log("claim heard", {
		from = name, via = via, on = distribution, result = how or "refused", target = claim.target, poster = claim.poster,
	})
	if not how then
		return
	end
	quiet(key, HEARD_GAP)
	if how == "claimed" then
		learned(bounty, wasOpen)
		B.retain(store, mine)
	end
	if how ~= "known" then
		if bounty.poster == mine then
			state.rev = state.rev + 1
			state.dirty = true
		end
		refresh()
	end
end

local function onCatch(_, entry)
	local store, mine = book(), me()
	if not (store and mine) or type(entry) ~= "table" or entry.kind ~= "player" or type(entry.info) ~= "table" then
		return
	end
	local name = entry.info.name
	if type(name) ~= "string" then
		return
	end
	local at = now()
	local ctx = entry.ctx
	if type(ctx) == "table" and type(ctx.time) == "number" then
		at = at - math.max(0, time() - ctx.time)
	end
	local bounties = B.claim(store, name, mine, at)
	if #bounties == 0 then
		return
	end
	local ownBook = false
	for _, bounty in ipairs(bounties) do
		bounty.told = true
		ownBook = ownBook or bounty.poster == mine
		log("claim", { target = bounty.target, poster = bounty.poster, at = at })
	end
	B.retain(store, mine)
	ns.Print(V.youClaimed(bounties, mine))
	for _, bounty in ipairs(bounties) do
		sendClaim(bounty)
	end
	if ownBook then
		changed("claim")
	else
		refresh()
	end
	for _, bounty in ipairs(bounties) do
		fire(bounty, "claimer")
	end
end

BookNet.onCatch = onCatch

local function ready()
	if book() and me() then
		return true
	end
	ns.Print("SoulDex is still loading.")
	return false
end

function BookNet.details(target, info)
	local out = {}
	if type(target) ~= "string" then
		return out
	end
	local entry = B.dexEntry(ns.db, target)
	if type(info) == "table" and not info.unknown then
		out.class, out.level, out.race, out.guild = info.class, info.level, info.race, info.guild
	elseif entry then
		out.class, out.level, out.race, out.guild = entry.class, entry.lastLevel, entry.race, entry.guild
	end
	out.kills, out.last = B.killsOn(ns.db, target)
	return B.cleanDetails(out)
end

local function postWith(text, reason, extra, info)
	if not ready() then
		return nil
	end
	local details = {}
	local target = B.cleanName(text)
	if target then
		details = BookNet.details(target, info)
	end
	for field, value in pairs(type(extra) == "table" and extra or {}) do
		if details[field] == nil then
			details[field] = value
		end
	end
	local bounty, why = B.post(book(), me(), text, now(), reason, details)
	if not bounty then
		log("post", { result = why })
		ns.Print(V.refused(why, B.cleanName(text)))
		return nil
	end
	log("post", { result = "ok", target = bounty.target, id = bounty.id, reason = bounty.reason ~= nil })
	ns.Print(V.posted(bounty))
	changed()
	return bounty
end

function BookNet.targetInfo()
	local isPlayer = Capture.call(UnitIsPlayer, "target")
	local hostile = Capture.call(UnitCanAttack, "player", "target")
	if not (Capture.readable(isPlayer) and isPlayer) or not (Capture.readable(hostile) and hostile) then
		return nil
	end
	local info = Capture.readUnit("target")
	if info.unknown or not info.isPlayer or not Capture.plainString(info.name) then
		return nil
	end
	return info
end

function BookNet.post(text, reason, extra)
	return postWith(text, reason, extra, nil)
end

function BookNet.postTarget(reason)
	if not ready() then
		return nil
	end
	local info = BookNet.targetInfo()
	if not info then
		log("post target", { result = "no enemy player with a readable name" })
		ns.Print("Type a name, or target an enemy player whose name you can read first.")
		return nil
	end
	return postWith(info.name, reason, nil, info)
end

function BookNet.withdraw(key)
	if not ready() then
		return nil
	end
	local bounty = B.withdraw(book(), me(), key)
	if not bounty then
		log("withdraw", { result = "not yours or not open" })
		return nil
	end
	log("withdraw", { result = "ok", target = bounty.target, id = bounty.id })
	ns.Print(V.withdrawn(bounty))
	changed()
	return bounty
end

function BookNet.setReason(key, text)
	if not ready() then
		return nil
	end
	local bounty = B.setReason(book(), me(), key, text)
	if not bounty then
		log("reason", { result = "not yours, not open or unchanged" })
		return nil
	end
	log("reason", { result = "ok", target = bounty.target, id = bounty.id, reason = bounty.reason ~= nil })
	ns.Print(V.reasonChanged(bounty))
	changed()
	return bounty
end

function BookNet.suggestions()
	if not (book() and me()) then
		return {}
	end
	return B.suggestions(book(), me(), { db = ns.db })
end

function BookNet.state()
	return state
end

local function tidy(db)
	local mine = me()
	if not mine then
		return
	end
	local strangers = B.dropStrangers(db.blackBook, mine, type(db.friends) == "table" and db.friends or {})
	local old = B.retain(db.blackBook, mine)
	if strangers > 0 or old > 0 then
		log("tidy", { strangers = strangers, trophies = old })
		refresh()
	end
end

local function start(db)
	db.blackBook = B.normalise(db.blackBook)
	state.dirty, state.lastBook, state.queued, state.answering, state.rev = false, nil, false, false, 0
	state.whispered, state.gossiped, state.owed = {}, {}, {}
	tidy(db)
	local open, total = 0, 0
	for _, bounty in pairs(db.blackBook.list) do
		total = total + 1
		open = open + (bounty.claimedBy == nil and 1 or 0)
	end
	log("start", { bounties = total, open = open })

	Net.handle("B", onBook)
	Net.handle("C", onClaim)
	table.insert(Net.hooks.announce, function(why)
		if why == "newcomer" then
			local mine = me()
			if state.answering or not mine or #B.ownRows(db.blackBook, mine, now()) == 0 then
				return
			end
			state.answering = true
			C_Timer.After(BookNet.newcomerDelay(mine), function()
				state.answering = false
				requestBook(why)
			end)
		elseif BookNet.bookDue(why, state.dirty, state.lastBook, GetTime()) then
			requestBook(why)
		end
	end)
	table.insert(Net.hooks.unlocked, function()
		payOwed()
		if state.dirty then
			requestBook("retry")
		end
	end)
	table.insert(Net.hooks.tick, function()
		Net.forgetOlder(state.gossiped, GetTime(), GOSSIP_GAP)
		tidy(db)
		payOwed()
		if state.dirty then
			requestBook("retry")
		end
	end)
	table.insert(Net.hooks.answered, function(name, target)
		local mine = me()
		if not mine then
			return
		end
		local rows = B.ownRows(db.blackBook, mine, now())
		local clock = GetTime()
		if not BookNet.whisperDue(state.whispered[name], state.rev, clock) then
			return
		end
		state.whispered[name] = { rev = state.rev, at = clock }
		log("book whispered", { to = name, rows = #rows })
		Net.sendTo(Comm.encodeBook(rows), "WHISPER", target, function(_, sent, size, result)
			if Net.sendOutcome(sent, size, result) == "failed" then
				state.whispered[name] = nil
			end
		end)
	end)
	table.insert(ns.onCatch, onCatch)
end

table.insert(ns.onLoaded, start)
