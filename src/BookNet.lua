local _, ns = ...

local BookNet = {}
ns.BookNet = BookNet

ns.onLoaded = ns.onLoaded or {}
ns.onCatch = ns.onCatch or {}
ns.onBounty = ns.onBounty or {}
ns.onKilled = ns.onKilled or {}
ns.onSeen = ns.onSeen or {}

local B, V, Comm, Friends, Capture, Net = ns.BlackBook, ns.BookView, ns.Comm, ns.Friends, ns.Capture, ns.Net

local DIRTY_GAP = 300
local ASK_GAP = 60
local ASK_WINDOW = 600
local CLAIM_WINDOW = 120
local ANSWER_GAP = 30
local STRANGER_GAP = 10
local GOSSIP_GAP = 300
local GOSSIP_SPREAD = 5
local HEARD_GAP = GOSSIP_SPREAD + 1
local OWED_MAX = 50
local NEAR_GAP = 300
local WANTED_GAP = 10
local NEAR_SOUND = 8959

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
	gossiped = {},
	owed = {},
	heard = {},
	settled = {},
	asked = {},
	askedFor = {},
	answered = {},
	answering = {},
	strangerFlight = nil,
	lastStranger = nil,
	near = {},
	filled = {},
	wantedAt = {},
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

local function autoOn()
	local settings = ns.db and ns.db.settings
	return not (type(settings) == "table" and settings.bookAuto == false)
end

local function nearOn()
	local settings = ns.db and ns.db.settings
	return not (type(settings) == "table" and settings.bookNear == false)
end

local function refresh()
	local UI = ns.UI
	local tab = UI and UI.refresh and UI.currentTab and UI.currentTab()
	if tab == "Friends" or tab == "Black Book" then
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

local function fire(bounty, role, wanted)
	local fresh = type(bounty.claimedAt) == "number" and math.abs(now() - bounty.claimedAt) <= B.FRESH
	if role == "witness" and not fresh then
		wanted = false
	end
	log("bounty hook", {
		target = bounty.target, poster = bounty.poster, by = bounty.claimedBy, role = role, wanted = wanted == true,
	})
	Capture.runHooks(ns.onBounty, hookFailed, bounty, role, wanted == true)
end

local function wasWanted(store, target)
	target = B.cleanName(target)
	if not target then
		return false
	end
	local at = state.wantedAt[target]
	return (at and GetTime() - at <= WANTED_GAP) or B.isWanted(store, target)
end

local function remember(target)
	target = B.cleanName(target)
	if target then
		state.wantedAt[target] = GetTime()
	end
end

local function sendDirty(why)
	local mine = me()
	if not (state.dirty and Net.enabled() and book() and mine) or Net.locked() then
		return
	end
	if not Net.allowed(state.lastBook, GetTime(), DIRTY_GAP) then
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

local function sendChange(msg, what, bounty)
	refresh()
	if not (msg and Net.enabled()) then
		return
	end
	local fields = { what = what, target = bounty.target, id = bounty.id }
	if Net.locked() then
		state.dirty = true
		log("row held", fields)
		return
	end
	fields.channels = Net.broadcast(msg, function(_, sent, total, result)
		if Net.sendOutcome(sent, total, result) == "failed" then
			state.dirty = true
			log("row refused", { what = what, target = bounty.target, code = result })
		end
	end)
	log("row sent", fields)
end

local function changedRow(bounty, what)
	sendChange(Comm.encodeRow(bounty), what, bounty)
end

local function hashMessage(mine)
	return Comm.encodeHash(Comm.bookHash(B.openRows(book(), mine)))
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

local function learned(bounty, wasOpen, wanted)
	if not news(bounty, wasOpen) then
		return
	end
	if wanted then
		remember(bounty.target)
	end
	local role = V.role(bounty, me())
	if chatOn() then
		ns.Print(V.claimedLine(bounty, role))
	end
	fire(bounty, role, wanted)
end

local function onBook(name, target, rows, distribution)
	local store = book()
	if not store then
		return
	end
	local wanted = {}
	for _, row in ipairs(rows) do
		local key = B.cleanName(row.target)
		if row.claimedBy ~= nil and key and wanted[key] == nil then
			wanted[key] = wasWanted(store, key)
		end
	end
	local result = B.mergeBook(store, name, rows, now())
	if not result then
		log("merge", { from = name, result = "refused" })
		return
	end
	local askedFor = state.askedFor[name]
	if distribution == "WHISPER" and askedFor then
		state.settled[name] = askedFor.value
	elseif state.heard[name] then
		state.settled[name] = state.heard[name]
	end
	state.askedFor[name] = nil
	log("merge", {
		from = name, via = distribution, rows = #rows, added = #result.added, updated = result.updated,
		claimed = #result.claimed, withdrawn = result.withdrawn, stale = #result.stale, ignored = result.ignored,
		replaced = result.replaced,
	})
	local at, fresh = now(), {}
	for _, bounty in ipairs(result.added) do
		if not bounty.auto and math.abs(at - bounty.posted) <= B.FRESH then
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
		local key = B.cleanName(bounty.target)
		if key and wanted[key] then
			remember(key)
		end
		fire(bounty, V.role(bounty, me()), key ~= nil and wanted[key] == true)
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
	local wanted = wasWanted(store, claim.target)
	local how, bounty, wasOpen = B.applyClaim(store, claim, true)
	log("claim heard", {
		from = name, via = via, on = distribution, result = how or "refused", target = claim.target, poster = claim.poster,
	})
	if not how then
		return
	end
	quiet(key, HEARD_GAP)
	if how == "claimed" then
		learned(bounty, wasOpen, wanted)
		B.retain(store, mine)
	end
	if how ~= "known" then
		refresh()
	end
end

local function onRow(name, target, row, distribution)
	local store = book()
	if not store then
		return
	end
	local how, bounty = B.mergeRow(store, name, row, now())
	log("row heard", { from = name, via = distribution, id = row.id, target = row.target, result = how or "refused" })
	if how == "added" and not bounty.auto and math.abs(now() - bounty.posted) <= B.FRESH and chatOn() then
		ns.Print(V.friendPosted({ bounty }))
	elseif how == "stale" then
		gossip(bounty, distribution, target)
	end
	if how and how ~= "same" then
		refresh()
	end
end

local function onGone(name, _, id, distribution)
	local store = book()
	if not store then
		return
	end
	local bounty = B.removeRow(store, name, id)
	log("gone heard", { from = name, via = distribution, id = id, result = bounty and "removed" or "not held" })
	if bounty then
		refresh()
	end
end

local function onHash(name, target, hash, distribution)
	local store = book()
	if not store then
		return
	end
	local value = hash.count .. ":" .. hash.sum
	state.heard[name] = value
	local count, sum = Comm.bookHash(B.openRows(store, name))
	local result
	if count == hash.count and sum == hash.sum then
		result = "same"
	elseif state.settled[name] == value then
		result = "settled"
	elseif not Net.allowed(state.asked[name], GetTime(), ASK_GAP) then
		result = "asked lately"
	elseif Net.locked() then
		result = "locked"
	else
		result = "ask"
		state.asked[name] = GetTime()
		state.askedFor[name] = { value = value, at = GetTime() }
		Net.expect(name, ASK_WINDOW)
		Net.sendTo(Comm.encodeRequest("A"), "WHISPER", target)
	end
	log("hash heard", { from = name, via = distribution, count = hash.count, held = count, result = result })
end

local function inFlight(flight, clock)
	return flight ~= nil and clock - flight.started < flight.ceiling
end

local function mayAnswer(name, clock, stranger)
	if inFlight(state.answering[name], clock) then
		return false, "in flight"
	end
	state.answering[name] = nil
	if not Net.allowed(state.answered[name], clock, ANSWER_GAP) then
		return false, "answered lately"
	end
	if stranger then
		if inFlight(state.strangerFlight, clock) then
			return false, "busy"
		end
		state.strangerFlight = nil
		if not Net.allowed(state.lastStranger, clock, STRANGER_GAP) then
			return false, "busy"
		end
	end
	return true
end

local function onAsk(name, target)
	local store, mine = book(), me()
	if not (store and mine) or Net.locked() then
		log("ask heard", { from = name, result = "held" })
		return
	end
	local clock = GetTime()
	local stranger = not (ns.db.friends and ns.db.friends[name])
	local ok, why = mayAnswer(name, clock, stranger)
	if not ok then
		log("ask heard", { from = name, result = why })
		return
	end
	local rows = B.ownRows(store, mine, now())
	local msg = Comm.encodeBook(rows)
	local flight = { started = clock, ceiling = Net.sendCeiling(#msg) }
	state.answering[name] = flight
	if stranger then
		state.strangerFlight, state.lastStranger = flight, clock
	end
	log("book whispered", { to = name, rows = #rows, bytes = #msg })
	Net.sendTo(msg, "WHISPER", target, function(_, sent, size, result)
		local outcome = Net.sendOutcome(sent, size, result)
		if not outcome or state.answering[name] ~= flight then
			return
		end
		state.answering[name] = nil
		if state.strangerFlight == flight then
			state.strangerFlight = nil
		end
		if outcome == "ok" then
			state.answered[name] = GetTime()
			Net.expectClaim(name, CLAIM_WINDOW)
		elseif state.lastStranger == flight.started then
			state.lastStranger = nil
		end
	end)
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
	local wanted = wasWanted(store, B.cleanName(name) or name)
	local bounties = B.claim(store, name, mine, at)
	if #bounties == 0 then
		return
	end
	if wanted then
		remember(name)
	end
	for _, bounty in ipairs(bounties) do
		bounty.told = true
		log("claim", { target = bounty.target, poster = bounty.poster, at = at })
	end
	B.retain(store, mine)
	ns.Print(V.youClaimed(bounties, mine))
	for _, bounty in ipairs(bounties) do
		sendClaim(bounty)
	end
	refresh()
	for _, bounty in ipairs(bounties) do
		fire(bounty, "claimer", wanted)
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

local function onKilled(killer, at, openWorld)
	local store, mine = book(), me()
	if not (openWorld == true and autoOn() and store and mine) or type(killer) ~= "table" then
		return
	end
	local target = B.cleanName(killer.name)
	if not target then
		return
	end
	local when = now()
	if type(at) == "number" then
		when = when - math.max(0, time() - at)
	end
	local details = BookNet.details(target, nil)
	details.class = details.class or killer.class
	local bounty, how, dropped = B.killed(store, mine, target, when, details)
	log("killed", { target = target, result = how, dropped = dropped and dropped.target or nil })
	if dropped then
		sendChange(Comm.encodeGone(dropped.id), "drop", dropped)
	end
	if not bounty then
		return
	end
	if how == "added" then
		ns.Print(V.autoAdded(bounty))
	end
	changedRow(bounty, how)
end

BookNet.onKilled = onKilled

local function enemy(unit)
	local can = Capture.call(UnitCanAttack, "player", unit)
	return Capture.readable(can) and can and Capture.otherFaction(unit) and true or false
end

local function playNear()
	local settings = ns.db and ns.db.settings
	if type(settings) == "table" and settings.sound then
		pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or NEAR_SOUND)
	end
end

local function raise(target, unit, store, mine)
	if not nearOn() or not Capture.openWorld() or not enemy(unit) then
		return false
	end
	if not Net.allowed(state.near[target], GetTime(), NEAR_GAP) then
		return false
	end
	for _, g in ipairs(V.targets(store, mine, ns.db)) do
		if g.target == target then
			state.near[target] = GetTime()
			log("near", { name = target, unit = unit, result = "alert" })
			ns.Print(V.nearLine(g, mine))
			playNear()
			return true
		end
	end
	return false
end

local function lacksDetails(b)
	return b.class == nil or b.level == nil or b.race == nil or b.guild == nil
end

local function fillOwn(rows, target, unit, store, mine)
	local own
	for _, b in ipairs(rows) do
		if b.poster == mine then
			own = b
			break
		end
	end
	if not (own and lacksDetails(own)) then
		return
	end
	local key = B.key(mine, own.id)
	if not Net.allowed(state.filled[key], GetTime(), NEAR_GAP) or not enemy(unit) then
		return
	end
	state.filled[key] = GetTime()
	local info = Capture.readUnit(unit)
	if info.unknown or not info.isPlayer or B.cleanName(info.name) ~= target then
		return
	end
	local bounty = B.fill(store, mine, target, {
		class = info.class, level = info.level, race = info.race, guild = info.guild,
	})
	if bounty then
		log("filled", { target = target, id = bounty.id })
		changedRow(bounty, "fill")
	end
end

function BookNet.near(name, unit)
	local store, mine = book(), me()
	local target = B.cleanName(name)
	if not (store and mine and target) or not B.hasOpen(store, target) then
		return false
	end
	fillOwn(B.openFor(store, target), target, unit, store, mine)
	return raise(target, unit, store, mine)
end

local function onSeen(row, unit)
	if type(row) == "table" then
		BookNet.near(row.name, unit)
	end
end

BookNet.onSeen = onSeen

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
	changedRow(bounty, "post")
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
	sendChange(Comm.encodeGone(bounty.id), "withdraw", bounty)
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
	changedRow(bounty, "reason")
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
	state.dirty, state.lastBook = false, nil
	state.gossiped, state.owed, state.heard, state.settled, state.asked, state.answered = {}, {}, {}, {}, {}, {}
	state.askedFor, state.answering, state.strangerFlight, state.lastStranger = {}, {}, nil, nil
	state.near, state.filled, state.wantedAt = {}, {}, {}
	tidy(db)
	local poster = me()
	if db.blackBook.backfilled ~= true and poster then
		db.blackBook.backfilled = true
		local updated = B.backfill(db.blackBook, poster, db, now())
		state.dirty = updated > 0
		log("backfill", { updated = updated })
	end
	local open, total = 0, 0
	for _, bounty in pairs(db.blackBook.list) do
		total = total + 1
		open = open + (bounty.claimedBy == nil and 1 or 0)
	end
	log("start", { bounties = total, open = open })

	Net.handle("B", onBook)
	Net.handle("C", onClaim)
	Net.handle("U", onRow)
	Net.handle("X", onGone)
	Net.handle("H", onHash)
	Net.handle("A", onAsk)
	table.insert(Net.hooks.announce, function(why)
		local mine = me()
		if not (mine and book()) then
			return
		end
		sendDirty(why)
		if state.dirty then
			log("hash held", { why = why })
			return
		end
		local msg = hashMessage(mine)
		local channels = Net.broadcast(msg)
		log("hash sent", { why = why, hash = msg, channels = channels })
	end)
	table.insert(Net.hooks.unlocked, function()
		payOwed()
		sendDirty("retry")
	end)
	table.insert(Net.hooks.tick, function()
		local clock = GetTime()
		Net.forgetOlder(state.gossiped, clock, GOSSIP_GAP)
		Net.forgetOlder(state.asked, clock, ASK_GAP)
		Net.forgetOlder(state.answered, clock, ANSWER_GAP)
		for name, asked in pairs(state.askedFor) do
			if clock - asked.at > ASK_WINDOW then
				state.askedFor[name] = nil
			end
		end
		Net.forgetOlder(state.near, clock, NEAR_GAP)
		Net.forgetOlder(state.filled, clock, NEAR_GAP)
		Net.forgetOlder(state.wantedAt, clock, WANTED_GAP)
		tidy(db)
		payOwed()
		sendDirty("retry")
	end)
	table.insert(Net.hooks.answered, function(name, target)
		local mine = me()
		if not (mine and book()) then
			return
		end
		log("hash whispered", { to = name })
		Net.sendTo(hashMessage(mine), "WHISPER", target)
	end)
	table.insert(ns.onCatch, onCatch)
	table.insert(ns.onKilled, onKilled)
	table.insert(ns.onSeen, onSeen)
end

table.insert(ns.onLoaded, start)
