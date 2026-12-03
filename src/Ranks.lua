local addonName, ns = ...

local Ranks = {}
ns.Ranks = Ranks

Ranks.LIST = {
	{ min = 0, name = "Initiate" },
	{ min = 50, name = "Acolyte" },
	{ min = 250, name = "Soul Thief" },
	{ min = 1000, name = "Shardbinder" },
	{ min = 2500, name = "Reaper" },
	{ min = 5000, name = "Soul Harvester" },
	{ min = 10000, name = "Soul Tyrant" },
	{ min = 25000, name = "Lord of Souls" },
}

Ranks.ANNOUNCE_FROM = 5

function Ranks.emblem(index, theme)
	if type(index) ~= "number" or index ~= index then
		index = 1
	end
	index = math.min(math.max(math.floor(index), 1), #Ranks.LIST)
	local Themes = ns.Themes
	local dir = Themes and Themes.emblemDir(theme or Themes.current) or ""
	return "Interface\\AddOns\\" .. addonName .. "\\art\\" .. dir .. "rank" .. index .. ".tga"
end

function Ranks.of(score)
	if type(score) ~= "number" or score < 0 then
		score = 0
	end
	local list = Ranks.LIST
	local index = 1
	for i, rank in ipairs(list) do
		if score >= rank.min then
			index = i
		end
	end
	local rank, nextRank = list[index], list[index + 1]
	local out = {
		index = index, count = #list, name = rank.name, min = rank.min, score = score,
		progress = 1, emblem = Ranks.emblem(index),
	}
	if nextRank then
		out.nextName, out.nextMin = nextRank.name, nextRank.min
		out.toNext = nextRank.min - score
		out.progress = (score - rank.min) / (nextRank.min - rank.min)
	end
	return out
end

function Ranks.gained(before, after)
	local was, now = Ranks.of(before), Ranks.of(after)
	if now.index > was.index then
		return now
	end
	return nil
end
