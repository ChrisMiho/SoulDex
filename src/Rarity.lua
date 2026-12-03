local _, ns = ...

local Rarity = {}
ns.Rarity = Rarity

Rarity.ELITE = "ffd25a"
Rarity.RARE = "c0c0c0"
Rarity.BOSS = "ff9a5a"

local STYLES = {
	elite = { color = Rarity.ELITE, label = "Elite" },
	rareelite = { color = Rarity.RARE, label = "Rare Elite" },
	rare = { color = Rarity.RARE, label = "Rare" },
	worldboss = { color = Rarity.BOSS, label = "Boss" },
}

function Rarity.color(classification)
	local style = STYLES[classification]
	return style and style.color
end

function Rarity.label(classification)
	local style = STYLES[classification]
	return style and style.label
end

function Rarity.classHex(class, classColors)
	local c = class and classColors and classColors[class]
	if not c then
		return nil
	end
	local function byte(v)
		return math.floor(v * 255 + 0.5)
	end
	return string.format("%02x%02x%02x", byte(c.r), byte(c.g), byte(c.b))
end
