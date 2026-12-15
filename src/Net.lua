local _, ns = ...

local Net = {}
ns.Net = Net

local SUMMARY_GAP = 30
local HEARTBEAT = 300
local NEWCOMER_AFTER = HEARTBEAT + 60
local DEX_REPLY_GAP = 30
local DEX_ANY_GAP = 10
local SUMMARY_REPLY_GAP = 10
local POLL_EVERY = 60
local LOGIN_DELAY = 5
local ANSWER_WAIT = 60
local REQUEST_TTL = 90
local TRANSFER_RATE = 200
local TRANSFER_MARGIN = 30
local TRANSFER_MAX = 600
local NOT_FOUND_WINDOW = 5
local OWED_TTL = 300

local GROUP_CHANNELS = { GUILD = true, PARTY = true, RAID = true }

function Net.channels(inGuild, inRaid, inGroup)
	local out = {}
	if inGuild then
		out[#out + 1] = "GUILD"
	end
	if inRaid then
		out[#out + 1] = "RAID"
	elseif inGroup then
		out[#out + 1] = "PARTY"
	end
	return out
end

function Net.wait(last, now, gap)
	if last == nil then
		return 0
	end
	return math.max(0, last + gap - now)
end

function Net.allowed(last, now, gap)
	return Net.wait(last, now, gap) <= 0
end

local LIKE_SUMMARY = { S = true, B = true, C = true, H = true, U = true, X = true, V = true }

function Net.accepts(kind, distribution, added, requested, asked, answered)
	if kind == "B" and distribution == "WHISPER" and asked == true then
		return true
	elseif kind == "C" and distribution == "WHISPER" and answered == true then
		return true
	elseif LIKE_SUMMARY[kind] then
		return GROUP_CHANNELS[distribution] == true or (distribution == "WHISPER" and added == true)
	elseif kind == "Q" or kind == "R" or kind == "A" then
		return distribution == "WHISPER"
	elseif kind == "D" or kind == "W" then
		return distribution == "WHISPER" and requested == true
	end
	return false
end

function Net.isMe(sender, myName, second)
	local a = ns.Friends.normalise(sender)
	if a == nil then
		return false
	end
	return a == ns.Friends.normalise(ns.Friends.fullName(myName, second))
end

function Net.isNewcomer(entry, now)
	return not entry or not entry.seen or now - entry.seen > NEWCOMER_AFTER
end

function Net.dueQueries(store, now, gap)
	local out = {}
	for name, entry in pairs(store) do
		if entry.added and (not entry.seen or now - entry.seen >= gap) then
			out[#out + 1] = name
		end
	end
	table.sort(out)
	return out
end

function Net.cleanName(text)
	if type(text) ~= "string" then
		return nil
	end
	text = text:match("^%s*(.-)%s*$"):gsub("%s+", " ")
	local _, spaces = text:gsub(" ", "")
	if spaces > 1 or text:find("%d") then
		return nil
	end
	return ns.Friends.normalise(text)
end

function Net.notFoundName(msg, fmt)
	if type(msg) ~= "string" or type(fmt) ~= "string" then
		return nil
	end
	local pattern = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
	pattern = pattern:gsub("%%%%s", "(.+)")
	return msg:match("^" .. pattern .. "$")
end

function Net.browseStage(asked, now, deadline, receiving)
	if not asked or now > (deadline or asked + REQUEST_TTL) then
		return "expired"
	elseif receiving then
		return "receiving"
	elseif now - asked > ANSWER_WAIT then
		return "retrying"
	end
	return "asking"
end

function Net.transferTime(bytes)
	if type(bytes) ~= "number" or bytes < 0 then
		bytes = 0
	end
	return math.min(TRANSFER_MAX, math.ceil(bytes / TRANSFER_RATE) + TRANSFER_MARGIN)
end

local MARKS = { ["\001"] = "first", ["\002"] = "next", ["\003"] = "last" }

function Net.tallyPiece(tally, text)
	tally = tally or { first = 0, next = 0, last = 0, single = 0, bytes = 0 }
	if type(text) == "string" and text ~= "" then
		local mark = MARKS[text:sub(1, 1)] or "single"
		tally[mark] = tally[mark] + 1
		if mark ~= "single" then
			tally.bytes = tally.bytes + #text - 1
		end
	end
	return tally
end

function Net.extendDeadline(deadline, now, bytes)
	return math.max(deadline or 0, now + Net.transferTime(bytes))
end

function Net.receiveLeft(comingAt, bytes, now)
	return math.max(0, comingAt + Net.transferTime(bytes) - TRANSFER_MARGIN - now)
end

function Net.browseStatus(name, stage, left)
	if stage == "receiving" then
		local text = "Receiving " .. name .. "'s dex..."
		if type(left) ~= "number" then
			return text
		elseif left <= 60 then
			return text .. " <1 min"
		end
		return text .. " ~" .. math.ceil(left / 60) .. " min"
	elseif stage == "asking" then
		return "Asking " .. name .. "..."
	end
	return "Asking " .. name .. " again..."
end

function Net.sendCeiling(bytes)
	return 2 * Net.transferTime(bytes)
end

function Net.maySendDex(now, lastToThem, lastToAnyone, flight)
	if flight and now - flight.started < flight.ceiling then
		return false
	end
	return Net.allowed(lastToThem, now, DEX_REPLY_GAP) and Net.allowed(lastToAnyone, now, DEX_ANY_GAP)
end

function Net.cleanUpSafe(inGuild, guildSize, namesOk)
	if not namesOk then
		return false
	elseif inGuild == false then
		return true
	elseif inGuild ~= true then
		return false
	end
	return type(guildSize) == "number" and guildSize > 0
end

function Net.versionNotice(theirs, mine, told)
	local Version = ns.Version
	if told or not Version or not Version.isNewer(theirs, mine) then
		return nil
	end
	return "A newer SoulDex is out: " .. Version.display(theirs) .. ". You have " .. Version.display(mine) .. "."
end

function Net.sendOutcome(sent, total, result)
	if result == false or (type(result) == "number" and result ~= 0) then
		return "failed"
	end
	if type(sent) == "number" and type(total) == "number" and sent >= total then
		return "ok"
	end
	return nil
end

function Net.announceDue(last, now, refused)
	return refused == true or Net.allowed(last, now, HEARTBEAT)
end

function Net.forgetOlder(t, now, age)
	for key, at in pairs(t) do
		if now - at > age then
			t[key] = nil
		end
	end
end

function Net.showSelf(rows)
	for _, r in ipairs(rows) do
		if not r.isMe and r.heard then
			return true
		end
	end
	return false
end

function Net.leaderRows(rows, selected)
	local C = ns.UIFormat.COLORS
	local out = {}
	if not Net.showSelf(rows) then
		local others = {}
		for _, r in ipairs(rows) do
			if not r.isMe then
				others[#others + 1] = r
			end
		end
		rows = others
	end
	for i, r in ipairs(rows) do
		local color = C.TEXT
		if r.isMe then
			color = C.TITLE
		elseif not r.online then
			color = C.DIM
		end
		out[#out + 1] = {
			text = i .. ". " .. r.name .. (r.isMe and " (you)" or ""),
			color = color,
			right = ns.View.thousands(r.ranked or r.score),
			rightColor = r.online and C.MUTED or C.DIM,
			value = (not r.isMe) and r.name or nil,
			selected = (not r.isMe) and r.name == selected,
		}
	end
	if #rows == 0 then
		out[#out + 1] = {
			text = "Guild and group members with SoulDex appear here.",
			color = C.MUTED,
			wrap = true,
		}
		out[#out + 1] = { text = "/souldex add <name>", color = C.MUTED }
	end
	return out
end

function Net.bountyRows(hunters, me, selected, total)
	local C = ns.UIFormat.COLORS
	local out = { { text = "BOUNTY HUNTERS", color = C.HEADER, header = true, right = (total or 0) .. " claimed" } }
	for i, h in ipairs(hunters) do
		local mine = h.name == me
		out[#out + 1] = {
			text = i .. ". " .. h.name .. (mine and " (you)" or ""),
			color = mine and C.TITLE or C.TEXT,
			right = "\195\151" .. h.count,
			rightColor = C.MUTED,
			value = h.name,
			selected = h.name == selected,
		}
	end
	if #hunters == 0 then
		out[2] = { text = "No bounty claimed yet. The first name crossed out could be yours.", color = C.TEXT, wrap = true }
		out[3] = ns.UIFormat.note("A warlock appears here after taking the soul of a player in the Black Book.")
	end
	return out
end

function Net.personLines(row, entry, fmt)
	local F = ns.UIFormat
	local C = F.COLORS
	local status, statusColor = "online", C.GOOD
	if not row.online then
		status, statusColor = "offline", C.DIM
	end
	local function kv(label, value)
		return { text = label, color = C.MUTED, right = value, rightColor = C.TEXT }
	end
	local lines = {
		{ text = row.name, color = C.WHITE, right = status, rightColor = statusColor, big = true },
		{ hr = true },
		{ text = "Rank", color = C.MUTED, right = ns.Ranks.of(row.score).name, rightColor = C.ACCENT },
		{ text = "Score", color = C.MUTED, right = ns.View.thousands(row.score) .. " pts", rightColor = C.GOOD },
		kv("Unique mobs", tostring(row.mobs)),
		kv("Players", tostring(row.players)),
		kv("Raids completed", tostring(row.raids)),
	}
	if entry and entry.summary then
		if not row.online then
			lines[#lines + 1] = kv("Last seen", F.dateText(entry.seen, fmt) or F.DASH)
		end
	else
		lines[#lines + 1] = { hr = true }
		lines[#lines + 1] = { text = "Not heard from yet.", color = C.MUTED }
	end
	if entry and type(entry.dex) == "string" then
		local saved = ns.Friends.dexCurrent(entry) and "up to date" or F.dateText(entry.dexAt, fmt) or F.DASH
		lines[#lines + 1] = kv("Dex saved", saved)
	end
	return lines
end

function Net.browsePlan(hasCopy, online, current)
	if not hasCopy then
		return { copy = false, ask = true, quiet = false }
	end
	return { copy = true, ask = online == true and current ~= true, quiet = true }
end

local Friends, Comm, Capture = ns.Friends, ns.Comm, ns.Capture

local state = {
	enabled = false,
	lastBroadcast = nil,
	queued = false,
	refused = false,
	owedAnswers = {},
	summaryReplies = {},
	dexReplies = {},
	lastDexSend = nil,
	dexFlight = nil,
	request = nil,
	whispered = {},
	asking = nil,
	noAnswer = nil,
	noAnswerText = nil,
	versions = {},
	versionWhispered = {},
	versionTold = false,
	selected = nil,
	classes = {},
	expected = {},
	expectedClaims = {},
	long = {},
	short = 0,
	piece = false,
}

local function log(msg, fields)
	if ns.log then
		ns.log("net", msg, fields)
	end
end

Net.hooks = { announce = {}, unlocked = {}, tick = {}, answered = {} }

local function runHooks(list, ...)
	for _, fn in ipairs(list) do
		local ok, err = pcall(fn, ...)
		if not ok then
			log("hook failed", { err = err })
		end
	end
end

local function locked()
	return Capture.chatLocked() == true
end

local function isTrue(v)
	return Capture.readable(v) and v == true
end

local function yes(fn)
	return isTrue(Capture.call(fn))
end

local function myParts()
	local first, second = Capture.call(UnitName, "player")
	return Capture.plainString(first) and first or nil, Capture.plainString(second) and second or nil
end

local function myName()
	return Friends.normalise(Friends.fullName(myParts()))
end

local function classToken(unit)
	local _, token = Capture.call(UnitClass, unit)
	return Capture.plainString(token) and token or nil
end

local function iAmWarlock()
	return not Friends.notWarlock(classToken("player"))
end

local function rosterClasses()
	local plain, out = Capture.plainString, {}
	local members = Capture.call(GetNumGroupMembers)
	local prefix = yes(IsInRaid) and "raid" or "party"
	for i = 1, Capture.plainNumber(members) and members or 0 do
		local name, second = Capture.call(UnitName, prefix .. i)
		local key = plain(name) and Friends.normalise(Friends.fullName(name, plain(second) and second or nil))
		local class = classToken(prefix .. i)
		if key and class then
			out[key] = class
		end
	end
	local guildSize = Capture.call(GetNumGuildMembers)
	for i = 1, Capture.plainNumber(guildSize) and guildSize or 0 do
		local info = { Capture.call(GetGuildRosterInfo, i) }
		local key = plain(info[1]) and Friends.normalise(info[1])
		local class = plain(info[11]) and info[11] or nil
		if key and class then
			out[key] = class
		end
	end
	return out
end

local function classOf(name, target)
	return state.classes[name] or classToken(target)
end

function Net.me(dex)
	return Friends.me(dex, myName())
end

local function refreshFriends()
	local UI = ns.UI
	if UI and UI.currentTab() == "Friends" then
		UI.refresh()
	end
end

local function requestTo(name)
	local req = state.request
	return req and req.name == name and req or nil
end

local pump

local function longPieceSent(job, didSend)
	state.piece = false
	job.bytes = job.bytes + #job.pieces[job.at] - 1
	local last = job.at == #job.pieces
	if didSend == false or last then
		table.remove(state.long, 1)
	end
	job.done(job.arg, job.bytes, job.total, didSend)
	pump()
end

pump = function()
	if state.piece or state.short > 0 then
		return
	end
	local job = state.long[1]
	if not job then
		return
	end
	if locked() then
		table.remove(state.long, 1)
		log("send cut", { kind = job.kind, to = job.distribution, target = job.target, sent = job.bytes, bytes = job.total })
		job.done(job.arg, job.bytes, job.total, false)
		return pump()
	end
	job.at = job.at + 1
	state.piece = true
	local ok = pcall(ChatThrottleLib.SendAddonMessage, ChatThrottleLib,
		job.prio, Comm.PREFIX, job.pieces[job.at], job.distribution, job.target, Comm.PREFIX, longPieceSent, job
	)
	if not ok and state.piece then
		longPieceSent(job, false)
	end
end

local function send(msg, distribution, target, prio, callback, arg)
	if not (state.enabled and msg) then
		return
	end
	if not iAmWarlock() then
		log("send skipped", { kind = msg:sub(1, 1), to = distribution, target = target, class = classToken("player") })
		return
	end
	local kind = msg:sub(1, 1)
	local pieces = Comm.pieces(msg)
	log("send", {
		kind = kind, to = distribution, target = target, bytes = #msg, pieces = pieces and #pieces or 1,
		locked = locked(),
	})
	local function pieceDone(a, sent, total, result)
		local outcome = Net.sendOutcome(sent, total, result)
		if outcome then
			log("sent", {
				kind = kind, to = distribution, target = target, result = outcome, code = result, locked = locked(),
				sent = sent, bytes = total,
			})
		end
		if callback then
			callback(a, sent, total, result)
		end
	end
	if pieces then
		state.long[#state.long + 1] = {
			pieces = pieces, at = 0, bytes = 0, total = #msg, kind = kind, prio = prio or "NORMAL",
			distribution = distribution, target = target, done = pieceDone, arg = arg,
		}
		pump()
		return
	end
	state.short = state.short + 1
	local counted = true
	Net:SendCommMessage(Comm.PREFIX, msg, distribution, target, prio, function(a, sent, total, result)
		if counted and Net.sendOutcome(sent, total, result) then
			counted = false
			state.short = math.max(0, state.short - 1)
		end
		pieceDone(a, sent, total, result)
		pump()
	end, arg)
end

local function whisper(msg, target, prio, callback, arg)
	if not msg then
		return
	end
	local key = Friends.normalise(target)
	if key then
		state.whispered[key] = GetTime()
	end
	local function pieceSent(a, sent, total, result)
		if key then
			state.whispered[key] = GetTime()
		end
		if callback then
			callback(a, sent, total, result)
		end
	end
	send(msg, "WHISPER", target, prio, pieceSent, arg)
end

function Net.enabled()
	return state.enabled
end

function Net.locked()
	return locked()
end

function Net.myName()
	return myName()
end

local function openWindow(windows, name, seconds)
	if type(name) == "string" and type(seconds) == "number" then
		windows[name] = GetTime() + seconds
	end
end

local function isOpen(windows, name)
	local deadline = windows[name]
	return deadline ~= nil and GetTime() <= deadline
end

function Net.expect(name, seconds)
	openWindow(state.expected, name, seconds)
end

function Net.expectClaim(name, seconds)
	openWindow(state.expectedClaims, name, seconds)
end

function Net.sendTo(msg, distribution, target, callback)
	if distribution == "WHISPER" then
		whisper(msg, target, nil, callback)
	else
		send(msg, distribution, nil, nil, callback)
	end
end

function Net.broadcast(msg, callback)
	local channels = Net.channels(yes(IsInGuild), yes(IsInRaid), yes(IsInGroup))
	for _, channel in ipairs(channels) do
		send(msg, channel, nil, nil, callback)
	end
	return #channels
end

local function summaryMessage()
	return Comm.encodeSummary(Friends.summaryOf(ns.dex))
end

local function broadcastSent(_, sent, total, result)
	if Net.sendOutcome(sent, total, result) == "failed" then
		state.refused = true
	end
end

local function broadcastNow(why)
	if locked() then
		state.refused = true
		log("announce held", { why = why })
		return
	end
	state.lastBroadcast = GetTime()
	state.refused = false
	local msg = summaryMessage()
	local inGuild, inRaid, inGroup = Capture.call(IsInGuild), Capture.call(IsInRaid), Capture.call(IsInGroup)
	local channels = Net.channels(isTrue(inGuild), isTrue(inRaid), isTrue(inGroup))
	log("announce", { why = why, inGuild = inGuild, inRaid = inRaid, inGroup = inGroup, channels = channels })
	local version = Comm.encodeVersion(ns.version)
	for _, channel in ipairs(channels) do
		send(msg, channel, nil, nil, broadcastSent)
		send(version, channel, nil, nil, broadcastSent)
	end
	runHooks(Net.hooks.announce, why)
end

local function requestBroadcast(why)
	if not state.enabled or state.queued then
		return
	end
	local wait = Net.wait(state.lastBroadcast, GetTime(), SUMMARY_GAP)
	if wait <= 0 then
		broadcastNow(why)
	else
		state.queued = true
		C_Timer.After(wait, function()
			state.queued = false
			broadcastNow(why)
		end)
	end
end

local function askForSummaries()
	if not state.enabled or locked() then
		return
	end
	local request = Comm.encodeRequest("Q")
	for _, name in ipairs(Net.dueQueries(ns.db.friends, time(), POLL_EVERY)) do
		whisper(request, name)
	end
end

local function owe(name, target)
	if not state.owedAnswers[name] then
		log("answer owed", { name = name })
	end
	state.owedAnswers[name] = { target = target, at = GetTime() }
end

local function answer(name, target)
	if locked() then
		owe(name, target)
		return
	end
	state.owedAnswers[name] = nil
	state.summaryReplies[name] = GetTime()
	whisper(summaryMessage(), target, nil, function(_, sent, total, result)
		if Net.sendOutcome(sent, total, result) == "failed" then
			state.summaryReplies[name] = nil
			owe(name, target)
		end
	end)
	runHooks(Net.hooks.answered, name, target)
end

local function payOwed()
	if locked() then
		return
	end
	local now, owedAnswers = GetTime(), state.owedAnswers
	state.owedAnswers = {}
	for name, owed in pairs(owedAnswers) do
		if now - owed.at <= OWED_TTL then
			answer(name, owed.target)
		end
	end
end

local function tick()
	local now = GetTime()
	Net.forgetOlder(state.summaryReplies, now, SUMMARY_REPLY_GAP)
	Net.forgetOlder(state.dexReplies, now, DEX_REPLY_GAP)
	Net.forgetOlder(state.whispered, now, NOT_FOUND_WINDOW)
	Net.forgetOlder(state.expected, now, 0)
	Net.forgetOlder(state.expectedClaims, now, 0)
	askForSummaries()
	payOwed()
	if state.enabled and Net.announceDue(state.lastBroadcast, GetTime(), state.refused) then
		requestBroadcast(state.refused and "retry" or "heartbeat")
	end
	runHooks(Net.hooks.tick)
	refreshFriends()
end

local handlers = {}

function Net.handle(kind, fn)
	handlers[kind] = fn
end

function handlers.S(name, _, summary, distribution)
	local store, now = ns.db.friends, time()
	local newcomer = Net.isNewcomer(store[name], now)
	local isNew = store[name] == nil
	if Friends.merge(store, name, summary, now, true) then
		if isNew then
			log("listed", { name = name, via = distribution })
		end
		if newcomer and GROUP_CHANNELS[distribution] then
			requestBroadcast("newcomer")
		end
		refreshFriends()
	end
end

function handlers.Q(name, target)
	local now = GetTime()
	if Net.allowed(state.summaryReplies[name], now, SUMMARY_REPLY_GAP) then
		answer(name, target)
		if state.owedAnswers[name] then
			return
		end
		if not state.versionWhispered[name] then
			state.versionWhispered[name] = true
			whisper(Comm.encodeVersion(ns.version), target, nil, function(_, sent, total, result)
				if Net.sendOutcome(sent, total, result) == "failed" then
					state.versionWhispered[name] = nil
				end
			end)
		end
	end
end

local function dexSent(flight, sent, total, result)
	if state.dexFlight ~= flight then
		return
	end
	local outcome = Net.sendOutcome(sent, total, result)
	if outcome == "failed" then
		state.dexFlight = nil
		state.dexReplies[flight.name] = nil
		state.lastDexSend = nil
	elseif outcome == "ok" then
		state.dexFlight = nil
	end
end

function handlers.R(name, target)
	local now = GetTime()
	if locked() then
		log("dex held", { name = name })
		return
	end
	if not Net.maySendDex(now, state.dexReplies[name], state.lastDexSend, state.dexFlight) then
		return
	end
	local msg = Comm.encodeDex(ns.db)
	local flight = { name = name, started = now, ceiling = Net.sendCeiling(#msg) }
	state.dexReplies[name] = now
	state.lastDexSend = now
	state.dexFlight = flight
	whisper(Comm.encodeComing(#msg), target)
	whisper(msg, target, "BULK", dexSent, flight)
end

function handlers.W(name, _, bytes)
	local req = requestTo(name)
	if not req or req.comingAt then
		return
	end
	local now = GetTime()
	req.comingAt, req.bytes = now, bytes
	req.deadline = Net.extendDeadline(req.deadline, now, bytes)
	refreshFriends()
end

function handlers.V(_, _, version)
	local text = Net.versionNotice(version, ns.version, state.versionTold)
	if text then
		state.versionTold = true
		ns.Print(text)
	end
end

local function openDex(db, name, savedAt)
	local UI = ns.UI
	if UI then
		UI.showDex(ns.Dex.new(db), name, savedAt)
		UI.setCompare(ns.dex)
		if UI.currentTab() == "Friends" then
			UI.selectTab("Me")
		end
	end
end

function handlers.D(name, _, db, _, message)
	local req = requestTo(name)
	local quiet = req ~= nil and req.quiet
	if req then
		state.request = nil
	end
	if state.asking == name then
		state.asking = nil
	end
	if not db then
		if not quiet then
			ns.Print("Couldn't read " .. name .. "'s dex.")
		end
		refreshFriends()
		return
	end
	local entry = ns.db.friends[name]
	Friends.keepDex(ns.db.friends, name, message, time(), entry and entry.summary)
	refreshFriends()
	local UI = ns.UI
	if quiet then
		if UI and UI.isShown() and UI.owner() == name then
			openDex(db, name, nil)
		end
		return
	end
	if UI and not UI.isShown() then
		ns.Print(name .. "'s dex arrived while SoulDex was closed. It's saved: press Browse dex to see it.")
		return
	end
	openDex(db, name, nil)
end

local function knownVersion(name)
	local entry = ns.db.friends[name]
	local saved = entry and entry.version
	return state.versions[name] or (type(saved) == "string" and saved or nil)
end

local function rememberVersion(name, version)
	state.versions[name] = version
	local entry = ns.db.friends[name]
	if entry then
		entry.version = version
	end
end

function Net.OnCommReceived(_, prefix, message, distribution, sender)
	if prefix ~= Comm.PREFIX or not ns.db then
		return
	end
	if not Capture.plainString(message) or not Capture.plainString(sender)
		or not Capture.plainString(distribution) then
		log("recv", { via = distribution, result = "bad message" })
		return
	end
	local kind = message:sub(1, 1)
	local heard = { kind = kind, via = distribution, from = sender, bytes = #message }
	local function heardResult(result)
		heard.result = result
		log("recv", heard)
	end
	local target = Capture.call(Ambiguate, sender, "none")
	if not Capture.plainString(target) then
		return heardResult("bad sender")
	end
	if Net.isMe(target, myParts()) then
		return heardResult("own")
	end
	local name = Friends.normalise(target)
	if not name then
		return heardResult("bad sender")
	end
	heard.version = knownVersion(name)
	local class = classOf(name, target)
	if Friends.notWarlock(class) then
		heard.class = class
		heardResult("not warlock")
		if ns.db.friends[name] then
			ns.db.friends[name] = nil
			refreshFriends()
		end
		return
	end
	local entry = ns.db.friends[name]
	local req = requestTo(name)
	local requested = req ~= nil and GetTime() <= req.deadline
	if kind == "D" and req then
		heard.announced = req.bytes
		if req.tally then
			heard.pieces = req.tally.first + req.tally.next + req.tally.last
			heard.restarts = math.max(0, req.tally.first - 1)
		end
		if req.comingAt then
			heard.seconds = GetTime() - req.comingAt
		end
	end
	local added = entry ~= nil and entry.added == true
	local asked = isOpen(state.expected, name)
	local answered = entry ~= nil and isOpen(state.expectedClaims, name)
	if not handlers[kind] or not Net.accepts(kind, distribution, added, requested, asked, answered) then
		heard.added, heard.requested, heard.asked, heard.answered = added, requested, asked, answered
		return heardResult("not accepted")
	end
	local decoded, payload = Comm.decode(message)
	if decoded == kind then
		if kind == "V" then
			rememberVersion(name, payload)
			heard.version = payload
		end
		heardResult("ok")
		handlers[kind](name, target, payload, distribution, message)
	else
		local why = Comm.whyUnreadable(message)
		if why then
			heard.line, heard.lines, heard.record, heard.fields, heard.broken =
				why.line, why.lines, why.record, why.fields, why.broken
		end
		heardResult("unreadable")
		if kind == "D" then
			handlers.D(name, target, nil)
		end
	end
end

local function heardPiece(prefix, text, distribution, sender)
	if not state.request then
		return
	end
	local plain = Capture.plainString
	if not (plain(prefix) and plain(text) and plain(distribution) and plain(sender)) then
		return
	end
	if prefix ~= Comm.PREFIX or distribution ~= "WHISPER" then
		return
	end
	local target = Capture.call(Ambiguate, sender, "none")
	local name = Capture.plainString(target) and Friends.normalise(target)
	local req = name and requestTo(name)
	if req then
		req.tally = Net.tallyPiece(req.tally, text)
	end
end

local function loaded()
	if ns.db and ns.db.friends then
		return true
	end
	ns.Print("SoulDex is still loading.")
	return false
end

function Net.addFriend(text)
	if not loaded() then
		return
	end
	local name = Net.cleanName(text)
	if not name then
		ns.Print("That isn't a character name.")
		return
	end
	if name == myName() then
		ns.Print("That's you.")
		return
	end
	if Friends.notWarlock(classOf(name, name)) then
		log("add", { name = name, result = "not warlock" })
		ns.Print(name .. " isn't a warlock.")
		return
	end
	Friends.add(ns.db.friends, name)
	log("add", { name = name, result = "added" })
	state.selected = name
	if state.enabled then
		whisper(Comm.encodeRequest("Q"), name)
		ns.Print("Added " .. name .. ". Their score shows when they're online.")
	else
		ns.Print("Added " .. name .. ".")
	end
	refreshFriends()
end

function Net.removeFriend(text)
	if not loaded() then
		return
	end
	local name = Net.cleanName(text)
	local entry = name and ns.db.friends[name]
	if not entry then
		ns.Print((name or tostring(text)) .. " isn't on your friends list.")
		return
	end
	Friends.remove(ns.db.friends, name, time())
	log("remove", { name = name, stillListed = ns.db.friends[name] ~= nil })
	ns.Print("Removed " .. name .. ".")
	refreshFriends()
end

local function presentNames()
	local plain = Capture.plainString
	local keep, namesOk = {}, true
	local function note(name, second)
		if not Capture.readable(name) then
			namesOk = false
			return false
		end
		local key = plain(name) and Friends.normalise(Friends.fullName(name, plain(second) and second or nil))
		if key then
			keep[key] = true
		end
		return key ~= nil
	end
	local members = Capture.call(GetNumGroupMembers)
	local prefix = yes(IsInRaid) and "raid" or "party"
	for i = 1, Capture.plainNumber(members) and members or 0 do
		note(Capture.call(UnitName, prefix .. i))
	end
	local guildSize = Capture.call(GetNumGuildMembers)
	guildSize = Capture.plainNumber(guildSize) and guildSize or nil
	for i = 1, guildSize or 0 do
		local name = Capture.call(GetGuildRosterInfo, i)
		if not note(name) then
			namesOk = false
		end
	end
	return keep, namesOk, guildSize
end

function Net.cleanUp()
	if not loaded() then
		return
	end
	local inGuild = Capture.call(IsInGuild)
	if not Capture.readable(inGuild) or type(inGuild) ~= "boolean" then
		inGuild = nil
	end
	local keep, namesOk, guildSize = presentNames()
	if not Net.cleanUpSafe(inGuild, guildSize, namesOk) then
		if C_GuildInfo and C_GuildInfo.GuildRoster then
			Capture.call(C_GuildInfo.GuildRoster)
		end
		ns.Print("Can't read your guild and group right now, so nobody was removed. Try Clean up again in a moment.")
		return
	end
	local removed = Friends.purge(ns.db.friends, keep)
	ns.Print(removed == 1 and "Removed 1 person." or ("Removed " .. removed .. " people."))
	refreshFriends()
end

function Net.browse(name)
	if not state.enabled then
		ns.Print("Friends need AceComm-3.0 (a packaged build).")
		return
	end
	local store = ns.db and ns.db.friends or {}
	local saved, savedAt = Friends.savedDex(store, name)
	local copy = saved and Comm.decodeDex(saved)
	if saved and not copy then
		Friends.dropDex(store, name)
	end
	local upToDate = Friends.dexCurrent(store[name])
	local plan = Net.browsePlan(copy ~= nil and copy ~= false, Friends.isOnline(store[name], time()), upToDate)
	if plan.copy then
		openDex(copy, name, not upToDate and savedAt or nil)
	end
	if not plan.ask then
		refreshFriends()
		return
	end
	local asked = GetTime()
	local current = requestTo(name)
	if current and current.comingAt and asked <= current.deadline
		and Net.receiveLeft(current.comingAt, current.bytes, asked) > 0 then
		refreshFriends()
		return
	end
	local quiet = plan.quiet
	local req = { name = name, asked = asked, deadline = asked + REQUEST_TTL, quiet = quiet }
	state.request = req
	state.asking = name
	state.noAnswer = nil
	local request = Comm.encodeRequest("R")
	whisper(request, name)
	refreshFriends()
	local function stillAsking()
		return state.asking == name and state.request == req
	end
	C_Timer.After(ANSWER_WAIT, function()
		if stillAsking() and not req.comingAt then
			if not quiet then
				ns.Print("No answer from " .. name .. " yet, asking again...")
			end
			whisper(request, name)
			refreshFriends()
		end
	end)
	local function giveUp()
		if not stillAsking() then
			return
		end
		local left = req.deadline - GetTime()
		if left > 0 then
			C_Timer.After(left, giveUp)
			return
		end
		local tally = req.tally
		log("dex late", {
			name = name, announced = req.bytes, coming = req.comingAt ~= nil,
			pieces = tally and (tally.first + tally.next + tally.last) or 0, bytes = tally and tally.bytes or 0,
			restarts = tally and math.max(0, tally.first - 1) or 0,
		})
		local text = req.comingAt and (name .. "'s dex didn't arrive in time.") or ("No answer from " .. name .. ".")
		if quiet then
			text = text .. " Showing the copy saved " .. (ns.UIFormat.dateText(savedAt) or "earlier") .. "."
		else
			ns.Print(text)
		end
		state.request = nil
		state.asking = nil
		state.noAnswer, state.noAnswerText = name, text
		refreshFriends()
	end
	C_Timer.After(REQUEST_TTL, giveUp)
end

local ROW_H, LINE_H, BOX_H, BUTTON_H = 16, 15, 16, 16

local CLEANUP_W = 58
local CLEANUP_POPUP = "SOULDEX_CLEANUP"

local tab = {}
local removeButtons = {}
local removable = {}

local function onRowEnter(row)
	if removable[row] then
		row.right:Hide()
		removeButtons[row]:Show()
		if not GameTooltip then
			return
		end
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(row.value)
		GameTooltip:Show()
	end
end

local function onRowLeave(row)
	if not row:IsMouseOver() then
		removeButtons[row]:Hide()
		row.right:Show()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end
end

local function decorateRows(canRemove)
	local UI = ns.UI
	for _, row in ipairs(tab.list.rows) do
		local remove = removeButtons[row]
		if not remove then
			remove = UI.textButton(row, "\195\151", 12)
			remove:SetPoint("RIGHT", -2, 0)
			remove:SetScript("OnClick", function()
				Net.removeFriend(row.value)
			end)
			remove:SetScript("OnLeave", function(self)
				UI.textColor(self.label, "TITLE")
				onRowLeave(row)
			end)
			row:SetScript("OnEnter", onRowEnter)
			row:SetScript("OnLeave", onRowLeave)
			removeButtons[row] = remove
		end
		removable[row] = canRemove and row.value ~= nil
		remove:Hide()
		if removable[row] and row.IsMouseOver and row:IsShown() and row:IsMouseOver() then
			onRowEnter(row)
		end
	end
end

local function buildTab(left, right)
	local UI = ns.UI
	local leftW, rightW, h = UI.FRIENDS_LEFT_W, UI.FRIENDS_RIGHT_W, UI.FRIENDS_H

	tab.list = UI.newList(left, leftW, h - BOX_H - 4, ROW_H, false)
	tab.list.frame:SetPoint("TOPLEFT", 0, 0)

	local box = CreateFrame("EditBox", nil, left, "BackdropTemplate")
	box:SetSize(leftW - CLEANUP_W - 4, BOX_H)
	box:SetPoint("BOTTOMLEFT", 0, 0)
	box:SetAutoFocus(false)
	box:SetMaxLetters(48)
	box:SetFontObject(GameFontHighlightSmall)
	box:SetTextInsets(4, 4, 0, 0)
	UI.backdrop(box, "PANE_BG", "DIVIDER")
	local hint = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("LEFT", 4, 0)
	hint:SetText("Add...")
	UI.textColor(hint, "MUTED")
	local function boxText(self)
		local text = self:GetText()
		return Capture.plainString(text) and text or ""
	end
	local function showHint(self)
		ns.UIList.setShown(hint, boxText(self) == "" and not self:HasFocus())
	end
	box:SetScript("OnEnterPressed", function(self)
		local text = boxText(self)
		self:SetText("")
		self:ClearFocus()
		if text:match("%S") then
			Net.addFriend(text)
		end
	end)
	box:SetScript("OnEscapePressed", function(self)
		self:SetText("")
		self:ClearFocus()
	end)
	box:SetScript("OnEditFocusGained", showHint)
	box:SetScript("OnEditFocusLost", showHint)
	box:SetScript("OnTextChanged", showHint)
	tab.box = box

	StaticPopupDialogs[CLEANUP_POPUP] = {
		text = "Remove everyone you haven't added who isn't in your guild or group right now?\n\n"
			.. "They come back if they send their score again.",
		button1 = "Remove",
		button2 = "Cancel",
		OnAccept = Net.cleanUp,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
	}
	tab.cleanUp = UI.button(left, "Clean up", CLEANUP_W, BUTTON_H)
	tab.cleanUp:SetPoint("BOTTOMRIGHT", 0, 0)
	tab.cleanUp:SetScript("OnClick", function()
		if C_GuildInfo and C_GuildInfo.GuildRoster then
			Capture.call(C_GuildInfo.GuildRoster)
		end
		StaticPopup_Show(CLEANUP_POPUP)
	end)

	tab.info = UI.newList(right, rightW, h - BUTTON_H - 6, LINE_H, true)
	tab.info.frame:SetPoint("TOPLEFT", 0, 0)

	tab.browse = UI.button(right, "Browse dex", 76, BUTTON_H)
	tab.browse:SetPoint("BOTTOMLEFT", 4, 2)
	tab.browse:SetScript("OnClick", function()
		if state.selected then
			Net.browse(state.selected)
		end
	end)
	local top = CreateFrame("Frame", nil, right)
	top:SetPoint("TOPLEFT", 0, 0)
	top:SetWidth(rightW)
	top:Hide()
	tab.top = top
	tab.back = UI.button(top, "", 60, BUTTON_H, function()
		state.soul = nil
		ns.UI.refresh()
	end)
	tab.back:SetPoint("TOPLEFT", 4, -2)
	top.status = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	top.status:SetPoint("RIGHT", -4, 0)
	top.status:SetJustifyH("RIGHT")
	tab.status = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	tab.status:SetPoint("LEFT", tab.browse, "RIGHT", 6, 0)
	tab.status:SetPoint("RIGHT", right, "RIGHT", -4, 0)
	tab.status:SetJustifyH("LEFT")
	tab.status:SetWordWrap(false)
	UI.textColor(tab.status, "MUTED")
end

local function selectPerson(name)
	state.selected = name
	state.noAnswer = nil
	ns.UI.refresh()
end

local function statusText(name)
	if state.asking == name then
		local req, now = requestTo(name) or {}, GetTime()
		local stage = Net.browseStage(req.asked, now, req.deadline, req.comingAt ~= nil)
		return Net.browseStatus(name, stage, req.comingAt and Net.receiveLeft(req.comingAt, req.bytes, now))
	elseif state.noAnswer == name then
		return state.noAnswerText or ("No answer from " .. name .. ".")
	end
	return ""
end

local function placeInfo(story, bounties)
	local UI = ns.UI
	local h, top = UI.FRIENDS_H, story and ns.BookView.TOP_H or 0
	if story then
		tab.top:SetHeight(top)
	end
	ns.UIList.setShown(tab.top, story)
	ns.UIList.setShown(tab.back, story)
	tab.info.frame:ClearAllPoints()
	tab.info.frame:SetPoint("TOPLEFT", 0, -top)
	tab.info:setHeight(h - top - (bounties and 0 or BUTTON_H + 6))
	tab.list:setHeight(bounties and h or h - BOX_H - 4)
end

local function selectHunter(name)
	state.hunter, state.soul = name, nil
	ns.UI.refresh()
end

local function selectSoul(key)
	state.soul = key
	ns.UI.refresh()
end

local function drawBounties(db)
	local book, V, B = db.blackBook, ns.BookView, ns.BlackBook
	local hunters = (book and V) and V.hunters(book) or {}
	local me = myName()
	local picked
	for _, h in ipairs(hunters) do
		if h.name == state.hunter then
			picked = h.name
		end
	end
	state.hunter = picked
	local total = (book and B) and #B.claimed(book) or 0
	tab.list:set(Net.bountyRows(hunters, me, picked, total), selectHunter, true)
	decorateRows(false)
	local dex = picked and B.dexEntries(db)
	local claims = picked and V.claims(book, dex)
	local claim = picked and state.soul and V.claim(book, state.soul, claims) or nil
	if claim and claim.claimer ~= picked then
		claim = nil
	end
	state.soul = claim and claim.key or nil
	local lines = {}
	if claim then
		lines = V.storyLines(claim, me, dex[claim.target], nil, RAID_CLASS_COLORS, LOCALIZED_CLASS_NAMES_MALE, true)
		tab.back.label:SetText("\194\171 " .. picked)
		tab.back:SetWidth(math.ceil(tab.back.label:GetStringWidth() or 0) + 16)
		local status, statusColor = V.status(claim)
		tab.top.status:SetText(status)
		ns.UI.textColor(tab.top.status, statusColor)
	elseif picked then
		lines = V.hunterLines(book, picked, me, claims, nil, RAID_CLASS_COLORS)
	elseif V then
		lines = { V.hunterNote(#hunters > 0) }
	end
	placeInfo(claim ~= nil, true)
	tab.info:set(lines, selectSoul, false)
	ns.UIList.setShown(tab.browse, false)
	tab.status:SetText("")
end

local function drawTab(left, right)
	if not tab.list then
		buildTab(left, right)
	end
	local dex, db = ns.dex, ns.db
	if not dex or not db or not db.friends then
		return
	end
	local me = Net.me(dex)
	local view = ns.UI and ns.UI.friendsView and ns.UI.friendsView() or nil
	local bounties = view == "bounties"
	ns.UIList.setShown(tab.box, not bounties)
	ns.UIList.setShown(tab.cleanUp, not bounties)
	if bounties then
		drawBounties(db)
		return
	end
	placeInfo(false, false)
	local rows, others, byName = Friends.leaderboard(db.friends, me, time(), view), {}, {}
	for _, r in ipairs(rows) do
		if not r.isMe then
			others[#others + 1] = r
			byName[r.name] = r
		end
	end
	local selectedRow = byName[state.selected] or others[1]
	state.selected = selectedRow and selectedRow.name
	tab.list:set(Net.leaderRows(rows, state.selected), selectPerson, true)
	decorateRows(true)
	tab.info:set(selectedRow and Net.personLines(selectedRow, db.friends[selectedRow.name]) or {}, nil, false)
	ns.UIList.setShown(tab.browse, selectedRow ~= nil)
	tab.status:SetText(selectedRow and statusText(selectedRow.name) or "")
end

local function refreshClasses()
	if not (ns.db and ns.db.friends) then
		return
	end
	state.classes = rosterClasses()
	local dropped = Friends.dropNonWarlocks(ns.db.friends, state.classes)
	if dropped > 0 then
		log("dropped", { count = dropped, why = "not a warlock" })
		refreshFriends()
	end
end

local function start(db)
	db.friends = type(db.friends) == "table" and db.friends or {}
	Friends.tidy(db.friends, myName(), time())
	refreshClasses()
	if ns.UI then
		ns.UI.setFriendsTab(drawTab)
	end

	local friends = 0
	for _ in pairs(db.friends) do
		friends = friends + 1
	end
	local AceComm = LibStub and LibStub("AceComm-3.0", true)
	log("start", {
		aceComm = AceComm ~= nil, inGuild = Capture.call(IsInGuild), guild = Capture.call(GetGuildInfo, "player"),
		class = classToken("player"), friends = friends,
	})
	if not AceComm then
		ns.Print("Friends are offline: AceComm-3.0 is missing (install a packaged build).")
		return
	end
	AceComm:Embed(Net)
	Net:RegisterComm(Comm.PREFIX)
	state.enabled = true

	local entered = false
	local frame = CreateFrame("Frame")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("GROUP_ROSTER_UPDATE")
	frame:RegisterEvent("GUILD_ROSTER_UPDATE")
	pcall(frame.RegisterEvent, frame, "PLAYER_GUILD_UPDATE")
	local UNLOCKED = { ADDON_RESTRICTION_STATE_CHANGED = true, ENCOUNTER_END = true, PLAYER_REGEN_ENABLED = true }
	for event in pairs(UNLOCKED) do
		pcall(frame.RegisterEvent, frame, event)
	end
	pcall(frame.RegisterEvent, frame, "CHAT_MSG_ADDON")
	frame:SetScript("OnEvent", function(_, event, ...)
		if event == "CHAT_MSG_ADDON" then
			heardPiece(...)
		elseif event == "GUILD_ROSTER_UPDATE" then
			refreshClasses()
		elseif UNLOCKED[event] then
			payOwed()
			if state.refused then
				requestBroadcast("retry")
			end
			runHooks(Net.hooks.unlocked)
		elseif event == "PLAYER_GUILD_UPDATE" then
			log("guild update", { inGuild = Capture.call(IsInGuild), guild = Capture.call(GetGuildInfo, "player") })
		elseif event == "PLAYER_ENTERING_WORLD" then
			if not entered then
				entered = true
				C_Timer.After(LOGIN_DELAY, function()
					requestBroadcast("login")
					askForSummaries()
				end)
			end
		else
			refreshClasses()
			if yes(IsInGroup) then
				requestBroadcast("group")
			end
		end
	end)
	C_Timer.NewTicker(POLL_EVERY, tick)

	local addFilter = Capture.chatFilterAdder()
	if addFilter then
		addFilter("CHAT_MSG_SYSTEM", function(_, _, msg)
			if not Capture.plainString(msg) then
				return false
			end
			local name = Friends.normalise(Net.notFoundName(msg, ERR_CHAT_PLAYER_NOT_FOUND_S))
			local at = name and state.whispered[name]
			return at ~= nil and GetTime() - at <= NOT_FOUND_WINDOW
		end)
	end

	ns.onCatch = ns.onCatch or {}
	table.insert(ns.onCatch, function()
		requestBroadcast("claim")
	end)
end

ns.onLoaded = ns.onLoaded or {}
table.insert(ns.onLoaded, start)
