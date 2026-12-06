-- Generates src/DungeonData.lua from Questie's Classic Era NPC database.
--
-- Usage:  luajit scripts/gen_dungeons.lua <path-to-classicNpcDB.lua>
--
-- Source: Questie tag v11.38.0, Database/Classic/classicNpcDB.lua (GPL-3).
-- Only NPC ids and names are taken from it; its spawns check that a hand-kept
-- boss really is in its dungeon. The source file is untrusted code:
-- scripts/npcdb.lua reads it as text and never executes it.
--
-- Which NPCs are bosses was checked against two boss sources, and nothing is
-- copied from them:
--   AtlasLootClassic (Hoizame/AtlasLootClassic, commit 8e99341),
--     AtlasLootClassic_DungeonsAndRaids/data.lua: each boss's npcID.
--   Atlas Classic WoW v1.55.00 (arith, Atlas Team; Data-ClassicEra.lua and
--     Data-ClassicForever.lua, the same for the vanilla dungeons): the map keys.
-- A creature both sources list is a boss (atlasloot and atlas are set). An
-- entry needs a reason when only one source lists it, or when Questie has no
-- spawn for it in its dungeon's area (summoned and scripted bosses). Every
-- creature a source lists that is left off is in EXCLUDED, with a reason.
-- Rare spawns stay off: the game's classification scores them. Names come
-- from Questie; an entry Questie lacks carries its own name.
--
-- Record field order (confirmed against the file's npcKeys table):
--   1 name, 4 minLevel, 5 maxLevel, 6 rank,
--   7 spawns {[areaID] = {{x, y}, ...}}, 9 zoneID.

local DATE = "2026-12-03"
local SOURCE = "Questie v11.38.0, Database/Classic/classicNpcDB.lua"
local CHECKED = "AtlasLootClassic (commit 8e99341) and Atlas Classic WoW v1.55.00"

-- Display order. zone is the zone text the game shows inside (GetRealZoneText),
-- which is what a soul's claims are saved under. areaID is the area the NPC
-- database files the dungeon's spawns under (Blackrock Depths: 1585, not 1584).
local DUNGEONS = {
	{ key = "RFC", name = "Ragefire Chasm", zone = "Ragefire Chasm", instanceID = 389, areaID = 2437 },
	{ key = "WC", name = "Wailing Caverns", zone = "Wailing Caverns", instanceID = 43, areaID = 718 },
	{ key = "DM", name = "The Deadmines", zone = "The Deadmines", instanceID = 36, areaID = 1581 },
	{ key = "SFK", name = "Shadowfang Keep", zone = "Shadowfang Keep", instanceID = 33, areaID = 209 },
	{ key = "BFD", name = "Blackfathom Deeps", zone = "Blackfathom Deeps", instanceID = 48, areaID = 719 },
	{ key = "Stocks", name = "The Stockade", zone = "The Stockade", instanceID = 34, areaID = 717 },
	{ key = "Gnomer", name = "Gnomeregan", zone = "Gnomeregan", instanceID = 90, areaID = 721 },
	{ key = "RFK", name = "Razorfen Kraul", zone = "Razorfen Kraul", instanceID = 47, areaID = 491 },
	{ key = "SM", name = "Scarlet Monastery", zone = "Scarlet Monastery", instanceID = 189, areaID = 796 },
	{ key = "RFD", name = "Razorfen Downs", zone = "Razorfen Downs", instanceID = 129, areaID = 722 },
	{ key = "Uld", name = "Uldaman", zone = "Uldaman", instanceID = 70, areaID = 1337 },
	{ key = "ZF", name = "Zul'Farrak", zone = "Zul'Farrak", instanceID = 209, areaID = 1176 },
	{ key = "Mara", name = "Maraudon", zone = "Maraudon", instanceID = 349, areaID = 2100 },
	{
		key = "ST",
		name = "The Temple of Atal'Hakkar",
		zone = "The Temple of Atal'Hakkar",
		instanceID = 109,
		areaID = 1477,
	},
	{ key = "BRD", name = "Blackrock Depths", zone = "Blackrock Depths", instanceID = 230, areaID = 1585 },
	{ key = "BRS", name = "Blackrock Spire", zone = "Blackrock Spire", instanceID = 229, areaID = 1583 },
	{ key = "DireMaul", name = "Dire Maul", zone = "Dire Maul", instanceID = 429, areaID = 2557 },
	{ key = "Scholo", name = "Scholomance", zone = "Scholomance", instanceID = 289, areaID = 2057 },
	{ key = "Strat", name = "Stratholme", zone = "Stratholme", instanceID = 329, areaID = 2017 },
}

-- The bosses. atlasloot / atlas: the sources that list the creature. Every
-- creature of a multi-creature encounter is its own entry.
local BOSSES = {
	-- RFC
	{ id = 11517, dungeon = "RFC", atlas = true, reason = "journal boss, Atlas only" }, -- Oggleflint
	{ id = 11518, dungeon = "RFC", atlasloot = true, atlas = true }, -- Jergosh the Invoker
	{ id = 11519, dungeon = "RFC", atlas = true, reason = "journal boss, Atlas only" }, -- Bazzalan
	{ id = 11520, dungeon = "RFC", atlasloot = true, atlas = true }, -- Taragaman the Hungerer
	-- WC
	{ id = 3653, dungeon = "WC", atlasloot = true, atlas = true }, -- Kresh
	-- Mutanus the Devourer
	{ id = 3654, dungeon = "WC", atlasloot = true, atlas = true, reason = "appears at the end of the Naralex event" },
	{ id = 3669, dungeon = "WC", atlasloot = true, atlas = true }, -- Lord Cobrahn
	{ id = 3670, dungeon = "WC", atlasloot = true, atlas = true }, -- Lord Pythas
	-- Lady Anacondra
	{ id = 3671, dungeon = "WC", atlasloot = true, atlas = true, reason = "Questie has no spawn for her" },
	{ id = 3673, dungeon = "WC", atlasloot = true, atlas = true }, -- Lord Serpentis
	{ id = 3674, dungeon = "WC", atlasloot = true, atlas = true }, -- Skum
	{ id = 5775, dungeon = "WC", atlasloot = true, atlas = true }, -- Verdan the Everliving
	-- DM
	{ id = 639, dungeon = "DM", atlasloot = true, atlas = true }, -- Edwin VanCleef
	{ id = 642, dungeon = "DM", atlasloot = true, atlas = true }, -- Sneed's Shredder
	-- Sneed
	{ id = 643, dungeon = "DM", atlasloot = true, atlas = true,
		reason = "climbs out of Sneed's Shredder when it dies",
	},
	{ id = 644, dungeon = "DM", atlasloot = true, atlas = true }, -- Rhahk'Zor
	{ id = 645, dungeon = "DM", atlasloot = true, atlas = true }, -- Cookie
	{ id = 646, dungeon = "DM", atlasloot = true, atlas = true }, -- Mr. Smite
	{ id = 647, dungeon = "DM", atlasloot = true, atlas = true }, -- Captain Greenskin
	{ id = 1763, dungeon = "DM", atlasloot = true, atlas = true }, -- Gilnid
	-- SFK
	{ id = 3886, dungeon = "SFK", atlasloot = true, atlas = true }, -- Razorclaw the Butcher
	{ id = 3887, dungeon = "SFK", atlasloot = true, atlas = true }, -- Baron Silverlaine
	{ id = 3914, dungeon = "SFK", atlasloot = true, atlas = true }, -- Rethilgore
	{ id = 3927, dungeon = "SFK", atlasloot = true, atlas = true }, -- Wolf Master Nandos
	{ id = 4274, dungeon = "SFK", atlasloot = true, atlas = true }, -- Fenrus the Devourer
	{ id = 4275, dungeon = "SFK", atlasloot = true, atlas = true }, -- Archmage Arugal
	{ id = 4278, dungeon = "SFK", atlasloot = true, atlas = true }, -- Commander Springvale
	{ id = 4279, dungeon = "SFK", atlasloot = true, atlas = true }, -- Odo the Blindwatcher
	-- BFD
	{ id = 4829, dungeon = "BFD", atlasloot = true, atlas = true }, -- Aku'mai
	{ id = 4830, dungeon = "BFD", atlasloot = true, atlas = true }, -- Old Serra'kis
	{ id = 4831, dungeon = "BFD", atlasloot = true, atlas = true }, -- Lady Sarevess
	{ id = 4832, dungeon = "BFD", atlasloot = true, atlas = true }, -- Twilight Lord Kelris
	{ id = 4887, dungeon = "BFD", atlasloot = true, atlas = true }, -- Ghamoo-ra
	{ id = 6243, dungeon = "BFD", atlasloot = true, atlas = true }, -- Gelihast
	-- Baron Aquanis
	{ id = 12876, dungeon = "BFD", atlasloot = true, atlas = true, reason = "summoned at the fountain" },
	{ id = 12902, dungeon = "BFD", atlas = true, reason = "journal boss, Atlas only" }, -- Lorgus Jett
	-- Stocks
	{ id = 1663, dungeon = "Stocks", atlas = true, reason = "journal boss, Atlas only" }, -- Dextren Ward
	{ id = 1666, dungeon = "Stocks", atlasloot = true, atlas = true }, -- Kam Deepfury
	{ id = 1696, dungeon = "Stocks", atlas = true, reason = "journal boss, Atlas only" }, -- Targorr the Dread
	{ id = 1716, dungeon = "Stocks", atlas = true, reason = "journal boss, Atlas only" }, -- Bazil Thredd
	{ id = 1717, dungeon = "Stocks", atlas = true, reason = "journal boss, Atlas only" }, -- Hamhock
	-- Gnomer
	{ id = 6229, dungeon = "Gnomer", atlasloot = true, atlas = true }, -- Crowd Pummeler 9-60
	{ id = 6235, dungeon = "Gnomer", atlasloot = true, atlas = true }, -- Electrocutioner 6000
	{ id = 7079, dungeon = "Gnomer", atlasloot = true, atlas = true }, -- Viscous Fallout
	-- Grubbis
	{ id = 7361, dungeon = "Gnomer", atlasloot = true, atlas = true, reason = "comes with the Emi Shortfuse event" },
	{ id = 7800, dungeon = "Gnomer", atlasloot = true, atlas = true }, -- Mekgineer Thermaplugg
	-- RFK
	{ id = 4420, dungeon = "RFK", atlasloot = true, atlas = true }, -- Overlord Ramtusk
	{ id = 4421, dungeon = "RFK", atlasloot = true, atlas = true }, -- Charlga Razorflank
	{ id = 4422, dungeon = "RFK", atlasloot = true, atlas = true }, -- Agathelos the Raging
	{ id = 4424, dungeon = "RFK", atlasloot = true, atlas = true }, -- Aggem Thorncurse
	{ id = 4428, dungeon = "RFK", atlasloot = true, atlas = true }, -- Death Speaker Jargba
	{ id = 6168, dungeon = "RFK", atlas = true, reason = "journal boss, Atlas only" }, -- Roogug
	-- SM
	{ id = 3974, dungeon = "SM", atlasloot = true, atlas = true }, -- Houndmaster Loksey
	{ id = 3975, dungeon = "SM", atlasloot = true, atlas = true }, -- Herod
	{ id = 3976, dungeon = "SM", atlasloot = true, atlas = true }, -- Scarlet Commander Mograine
	{ id = 3977, dungeon = "SM", atlasloot = true, atlas = true }, -- High Inquisitor Whitemane
	{ id = 3983, dungeon = "SM", atlasloot = true, atlas = true }, -- Interrogator Vishas
	{ id = 4542, dungeon = "SM", atlasloot = true, atlas = true }, -- High Inquisitor Fairbanks
	{ id = 4543, dungeon = "SM", atlasloot = true, atlas = true }, -- Bloodmage Thalnos
	{ id = 6487, dungeon = "SM", atlasloot = true, atlas = true }, -- Arcanist Doan
	-- RFD
	{ id = 7355, dungeon = "RFD", atlasloot = true, atlas = true, reason = "summoned by the gong" }, -- Tuten'kash
	-- Plaguemaw the Rotting
	{ id = 7356, dungeon = "RFD", atlasloot = true, atlas = true, reason = "Questie has no spawn for it" },
	{ id = 7357, dungeon = "RFD", atlasloot = true, atlas = true }, -- Mordresh Fire Eye
	{ id = 7358, dungeon = "RFD", atlasloot = true, atlas = true }, -- Amnennar the Coldbringer
	{ id = 8567, dungeon = "RFD", atlasloot = true, atlas = true }, -- Glutton
	-- Uld
	{ id = 2748, dungeon = "Uld", atlasloot = true, atlas = true }, -- Archaedas
	{ id = 4854, dungeon = "Uld", atlasloot = true, atlas = true }, -- Grimlok
	{ id = 6906, dungeon = "Uld", atlasloot = true, atlas = true }, -- Baelog
	-- Eric "The Swift"
	{ id = 6907, dungeon = "Uld", atlasloot = true,
		reason = "third of the Lost Dwarves, same fight as Baelog and Olaf",
	},
	{ id = 6908, dungeon = "Uld", atlasloot = true, atlas = true }, -- Olaf
	{ id = 6910, dungeon = "Uld", atlasloot = true, atlas = true }, -- Revelosh
	{ id = 7023, dungeon = "Uld", atlasloot = true, atlas = true }, -- Obsidian Sentinel
	{ id = 7206, dungeon = "Uld", atlasloot = true, atlas = true }, -- Ancient Stone Keeper
	{ id = 7228, dungeon = "Uld", atlasloot = true, atlas = true, reason = "woken by the Ironaya event" }, -- Ironaya
	{ id = 7291, dungeon = "Uld", atlasloot = true, atlas = true }, -- Galgann Firehammer
	-- ZF
	{ id = 7267, dungeon = "ZF", atlasloot = true, atlas = true }, -- Chief Ukorz Sandscalp
	{ id = 7271, dungeon = "ZF", atlasloot = true, atlas = true }, -- Witch Doctor Zum'rah
	{ id = 7272, dungeon = "ZF", atlasloot = true, atlas = true }, -- Theka the Martyr
	-- Gahz'rilla
	{ id = 7273, dungeon = "ZF", atlasloot = true, atlas = true, reason = "summoned by the mallet at the pool" },
	{ id = 7274, dungeon = "ZF", atlasloot = true, atlas = true }, -- Sandfury Executioner
	-- Shadowpriest Sezz'ziz
	{ id = 7275, dungeon = "ZF", atlasloot = true, atlas = true, reason = "comes down in the pyramid event" },
	{ id = 7604, dungeon = "ZF", atlasloot = true, atlas = true }, -- Sergeant Bly
	{ id = 7605, dungeon = "ZF", atlas = true, reason = "Bly's crew, same fight" }, -- Raven
	{ id = 7606, dungeon = "ZF", atlas = true, reason = "Bly's crew, same fight" }, -- Oro Eyegouge
	{ id = 7607, dungeon = "ZF", atlas = true, reason = "Bly's crew, same fight when he turns" }, -- Weegli Blastfuse
	{ id = 7608, dungeon = "ZF", atlas = true, reason = "Bly's crew, same fight" }, -- Murta Grimgut
	{ id = 7795, dungeon = "ZF", atlasloot = true, atlas = true }, -- Hydromancer Velratha
	-- Nekrum Gutchewer
	{ id = 7796, dungeon = "ZF", atlasloot = true, atlas = true, reason = "comes down in the pyramid event" },
	{ id = 7797, dungeon = "ZF", atlas = true, reason = "Chief Ukorz Sandscalp's partner, same fight" }, -- Ruuzlu
	{ id = 8127, dungeon = "ZF", atlasloot = true, atlas = true }, -- Antu'sul
	-- Mara
	{ id = 12201, dungeon = "Mara", atlasloot = true, atlas = true }, -- Princess Theradras
	{ id = 12203, dungeon = "Mara", atlasloot = true, atlas = true }, -- Landslide
	{ id = 12225, dungeon = "Mara", atlasloot = true, atlas = true }, -- Celebras the Cursed
	{ id = 12236, dungeon = "Mara", atlasloot = true, atlas = true }, -- Lord Vyletongue
	{ id = 12258, dungeon = "Mara", atlasloot = true, atlas = true }, -- Razorlash
	{ id = 13282, dungeon = "Mara", atlasloot = true, atlas = true }, -- Noxxion
	{ id = 13596, dungeon = "Mara", atlasloot = true, atlas = true }, -- Rotgrip
	{ id = 13601, dungeon = "Mara", atlasloot = true, atlas = true }, -- Tinkerer Gizlock
	{ id = 13738, dungeon = "Mara", atlasloot = true, atlas = true, reason = "Khan spirit, scripted spawn" }, -- Veng
	-- Maraudos
	{ id = 13739, dungeon = "Mara", atlasloot = true, atlas = true, reason = "Khan spirit, scripted spawn" },
	-- ST
	{ id = 5709, dungeon = "ST", atlasloot = true, atlas = true }, -- Shade of Eranikus
	{ id = 5710, dungeon = "ST", atlasloot = true, atlas = true }, -- Jammal'an the Prophet
	{ id = 5711, dungeon = "ST", atlasloot = true, atlas = true }, -- Ogom the Wretched
	{ id = 5712, dungeon = "ST", atlasloot = true, reason = "balcony miniboss before Jammal'an" }, -- Zolo
	{ id = 5713, dungeon = "ST", atlasloot = true, reason = "balcony miniboss before Jammal'an" }, -- Gasher
	{ id = 5714, dungeon = "ST", atlasloot = true, reason = "balcony miniboss before Jammal'an" }, -- Loro
	{ id = 5715, dungeon = "ST", atlasloot = true, reason = "balcony miniboss before Jammal'an" }, -- Hukku
	{ id = 5716, dungeon = "ST", atlasloot = true, reason = "balcony miniboss before Jammal'an" }, -- Zul'Lor
	{ id = 5717, dungeon = "ST", atlasloot = true, reason = "balcony miniboss before Jammal'an" }, -- Mijan
	{ id = 5719, dungeon = "ST", atlasloot = true, atlas = true }, -- Morphaz
	-- Weaver
	{ id = 5720, dungeon = "ST", atlasloot = true, atlas = true, reason = "dragon spawned in the temple event" },
	-- Dreamscythe
	{ id = 5721, dungeon = "ST", atlasloot = true, atlas = true, reason = "dragon spawned in the temple event" },
	{ id = 5722, dungeon = "ST", atlasloot = true, atlas = true }, -- Hazzas
	-- Avatar of Hakkar
	{ id = 8443, dungeon = "ST", atlasloot = true, atlas = true, reason = "summoned in the Avatar of Hakkar event" },
	{ id = 8580, dungeon = "ST", atlasloot = true, atlas = true, reason = "summoned at the altar" }, -- Atal'alarion
	-- BRD
	{ id = 8929, dungeon = "BRD", atlasloot = true, atlas = true }, -- Princess Moira Bronzebeard
	{ id = 8983, dungeon = "BRD", atlasloot = true, atlas = true }, -- Golem Lord Argelmach
	{ id = 9016, dungeon = "BRD", atlasloot = true, atlas = true }, -- Bael'Gar
	{ id = 9017, dungeon = "BRD", atlasloot = true, atlas = true }, -- Lord Incendius
	{ id = 9018, dungeon = "BRD", atlasloot = true, atlas = true }, -- High Interrogator Gerstahn
	{ id = 9019, dungeon = "BRD", atlasloot = true, atlas = true }, -- Emperor Dagran Thaurissan
	{ id = 9025, dungeon = "BRD", atlasloot = true, atlas = true }, -- Lord Roccor
	-- Gorosh the Dervish
	{ id = 9027, dungeon = "BRD", atlasloot = true, atlas = true, reason = "Ring of Law, one at random" },
	{ id = 9028, dungeon = "BRD", atlasloot = true, atlas = true, reason = "Ring of Law, one at random" }, -- Grizzle
	-- Eviscerator
	{ id = 9029, dungeon = "BRD", atlasloot = true, atlas = true, reason = "Ring of Law, one at random" },
	-- Ok'thor the Breaker
	{ id = 9030, dungeon = "BRD", atlasloot = true, atlas = true, reason = "Ring of Law, one at random" },
	{ id = 9031, dungeon = "BRD", atlasloot = true, atlas = true, reason = "Ring of Law, one at random" }, -- Anub'shiah
	-- Hedrum the Creeper
	{ id = 9032, dungeon = "BRD", atlasloot = true, atlas = true, reason = "Ring of Law, one at random" },
	{ id = 9033, dungeon = "BRD", atlasloot = true, atlas = true }, -- General Angerforge
	{ id = 9034, dungeon = "BRD", atlasloot = true, reason = "one of The Seven" }, -- Hate'rel
	{ id = 9035, dungeon = "BRD", atlasloot = true, reason = "one of The Seven" }, -- Anger'rel
	{ id = 9036, dungeon = "BRD", atlasloot = true, reason = "one of The Seven" }, -- Vile'rel
	{ id = 9037, dungeon = "BRD", atlasloot = true, reason = "one of The Seven" }, -- Gloom'rel
	{ id = 9038, dungeon = "BRD", atlasloot = true, reason = "one of The Seven" }, -- Seeth'rel
	{ id = 9039, dungeon = "BRD", atlasloot = true, reason = "one of The Seven" }, -- Doom'rel
	{ id = 9040, dungeon = "BRD", atlasloot = true, reason = "one of The Seven" }, -- Dope'rel
	{ id = 9041, dungeon = "BRD", atlasloot = true, atlas = true }, -- Warder Stilgiss
	{ id = 9042, dungeon = "BRD", atlasloot = true, atlas = true }, -- Verek
	{ id = 9056, dungeon = "BRD", atlasloot = true, atlas = true }, -- Fineous Darkvire
	{ id = 9156, dungeon = "BRD", atlasloot = true, atlas = true }, -- Ambassador Flamelash
	{ id = 9319, dungeon = "BRD", atlasloot = true, atlas = true }, -- Houndmaster Grebmar
	-- Watchman Doomgrip
	{ id = 9476, dungeon = "BRD", atlasloot = true, atlas = true, reason = "appears when the vault is opened" },
	{ id = 9499, dungeon = "BRD", atlasloot = true, atlas = true }, -- Plugger Spazzring
	{ id = 9502, dungeon = "BRD", atlasloot = true, atlas = true }, -- Phalanx
	-- Hurley Blackbreath
	{ id = 9537, dungeon = "BRD", atlasloot = true, atlas = true, reason = "comes when the Dark Iron Ale is stolen" },
	{ id = 9543, dungeon = "BRD", atlasloot = true, atlas = true }, -- Ribbly Screwspigot
	{ id = 9938, dungeon = "BRD", atlasloot = true, atlas = true }, -- Magmus
	-- Lefty
	{ id = 16049, dungeon = "BRD", atlas = true,
		reason = "Theldren's group, Tier 0.5 banner summon in the Ring of Law",
	},
	-- Rotfang
	{ id = 16050, dungeon = "BRD", atlas = true,
		reason = "Theldren's group, Tier 0.5 banner summon in the Ring of Law",
	},
	-- Malgen Longspear
	{ id = 16052, dungeon = "BRD", atlas = true,
		reason = "Theldren's group, Tier 0.5 banner summon in the Ring of Law; Atlas gives Gnashjaw's id",
	},
	-- Va'jashni
	{ id = 16055, dungeon = "BRD", atlas = true,
		reason = "Theldren's group, Tier 0.5 banner summon in the Ring of Law",
	},
	{ id = 16059, dungeon = "BRD", atlas = true, reason = "Tier 0.5 banner summon in the Ring of Law" }, -- Theldren
	-- Gnashjaw
	{ id = 16095, dungeon = "BRD", atlas = true,
		reason = "Theldren's group, Tier 0.5 banner summon in the Ring of Law",
	},
	-- BRS
	{ id = 9196, dungeon = "BRS", atlasloot = true, atlas = true }, -- Highlord Omokk
	{ id = 9236, dungeon = "BRS", atlasloot = true, atlas = true }, -- Shadow Hunter Vosh'gajin
	{ id = 9237, dungeon = "BRS", atlasloot = true, atlas = true }, -- War Master Voone
	{ id = 9568, dungeon = "BRS", atlasloot = true, atlas = true }, -- Overlord Wyrmthalak
	{ id = 9736, dungeon = "BRS", atlasloot = true, atlas = true }, -- Quartermaster Zigris
	{ id = 9816, dungeon = "BRS", atlasloot = true, atlas = true }, -- Pyroguard Emberseer
	{ id = 10220, dungeon = "BRS", atlasloot = true, atlas = true }, -- Halycon
	-- Solakar Flamewreath
	{ id = 10264, dungeon = "BRS", atlasloot = true, atlas = true, reason = "summoned at the hatchery" },
	-- Gizrul the Slavener
	{ id = 10268, dungeon = "BRS", atlasloot = true, atlas = true, reason = "comes after Halycon dies" },
	-- Gyth
	{ id = 10339, dungeon = "BRS", atlasloot = true, atlas = true,
		reason = "Rend Blackhand's mount in the arena event",
	},
	{ id = 10363, dungeon = "BRS", atlasloot = true, atlas = true }, -- General Drakkisath
	-- Warchief Rend Blackhand
	{ id = 10429, dungeon = "BRS", atlasloot = true, atlas = true, reason = "comes in the arena event" },
	{ id = 10430, dungeon = "BRS", atlasloot = true, atlas = true }, -- The Beast
	-- Urok Doomhowl
	{ id = 10584, dungeon = "BRS", atlasloot = true, atlas = true, reason = "summoned at Urok's Tribute Pile" },
	{ id = 10596, dungeon = "BRS", atlasloot = true, atlas = true }, -- Mother Smolderweb
	{ id = 10899, dungeon = "BRS", atlasloot = true, atlas = true }, -- Goraluk Anvilcrack
	-- Lord Valthalak
	{ id = 16042, dungeon = "BRS", atlasloot = true, atlas = true,
		reason = "summoned by the Tier 0.5 quest inside the dungeon",
	},
	-- Mor Grayhoof
	{ id = 16080, dungeon = "BRS", atlasloot = true, atlas = true,
		reason = "summoned by the Tier 0.5 quest inside the dungeon",
	},
	-- DireMaul
	{ id = 11486, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Prince Tortheldrin
	{ id = 11487, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Magister Kalendris
	{ id = 11488, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Illyanna Ravenoak
	{ id = 11489, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Tendris Warpwood
	{ id = 11490, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Zevrim Thornhoof
	{ id = 11492, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Alzzin the Wildshaper
	{ id = 11496, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Immol'thar
	{ id = 11501, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- King Gordok
	{ id = 13280, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Hydrospawn
	{ id = 14321, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Guard Fengus
	{ id = 14322, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Stomper Kreeg
	{ id = 14323, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Guard Slip'kik
	{ id = 14324, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Cho'Rush the Observer
	{ id = 14325, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Captain Kromcrush
	{ id = 14326, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Guard Mol'dar
	{ id = 14327, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Lethtendris
	{ id = 14349, dungeon = "DireMaul", atlas = true, reason = "Lethtendris's imp, same fight" }, -- Pimgib
	{ id = 14354, dungeon = "DireMaul", atlasloot = true, atlas = true }, -- Pusillin
	-- Lord Hel'nurath
	{ id = 14506, dungeon = "DireMaul", atlasloot = true, atlas = true,
		reason = "summoned by the warlock Dreadsteed quest",
	},
	-- Isalien
	{ id = 16097, dungeon = "DireMaul", atlasloot = true, atlas = true,
		reason = "summoned by the Tier 0.5 quest inside the dungeon",
	},
	-- Scholo
	{ id = 1853, dungeon = "Scholo", atlasloot = true, atlas = true, reason = "scripted spawn" }, -- Darkmaster Gandling
	{ id = 10432, dungeon = "Scholo", atlasloot = true, atlas = true }, -- Vectus
	{ id = 10433, dungeon = "Scholo", atlasloot = true, atlas = true }, -- Marduk Blackpool
	{ id = 10502, dungeon = "Scholo", atlasloot = true, atlas = true }, -- Lady Illucia Barov
	{ id = 10503, dungeon = "Scholo", atlasloot = true, atlas = true }, -- Jandice Barov
	{ id = 10504, dungeon = "Scholo", atlasloot = true, atlas = true }, -- Lord Alexei Barov
	{ id = 10505, dungeon = "Scholo", atlasloot = true, atlas = true }, -- Instructor Malicia
	-- Kirtonos the Herald
	{ id = 10506, dungeon = "Scholo", atlasloot = true, atlas = true, reason = "summoned with the Blood of Innocents" },
	{ id = 10507, dungeon = "Scholo", atlasloot = true, atlas = true }, -- The Ravenian
	{ id = 10508, dungeon = "Scholo", atlasloot = true, atlas = true }, -- Ras Frostwhisper
	{ id = 10901, dungeon = "Scholo", atlasloot = true, atlas = true }, -- Lorekeeper Polkelt
	{ id = 11261, dungeon = "Scholo", atlasloot = true, atlas = true }, -- Doctor Theolen Krastinov
	{ id = 11622, dungeon = "Scholo", atlasloot = true, atlas = true }, -- Rattlegore
	-- Death Knight Darkreaver
	{ id = 14516, dungeon = "Scholo", atlasloot = true, atlas = true, reason = "summoned for the Darkreaver quest" },
	{ id = 14861, dungeon = "Scholo", atlasloot = true, atlas = true }, -- Blood Steward of Kirtonos
	-- Kormok
	{ id = 16118, dungeon = "Scholo", atlasloot = true, atlas = true,
		reason = "summoned by the Tier 0.5 quest inside the dungeon",
	},
	-- Strat
	{ id = 10435, dungeon = "Strat", atlasloot = true, atlas = true }, -- Magistrate Barthilas
	{ id = 10436, dungeon = "Strat", atlasloot = true, atlas = true }, -- Baroness Anastari
	{ id = 10437, dungeon = "Strat", atlasloot = true, atlas = true }, -- Nerub'enkan
	{ id = 10438, dungeon = "Strat", atlasloot = true, atlas = true }, -- Maleki the Pallid
	-- Ramstein the Gorger
	{ id = 10439, dungeon = "Strat", atlasloot = true, atlas = true, reason = "comes after the ziggurats fall" },
	{ id = 10440, dungeon = "Strat", atlasloot = true, atlas = true }, -- Baron Rivendare
	{ id = 10516, dungeon = "Strat", atlasloot = true, atlas = true }, -- The Unforgiven
	-- Timmy the Cruel
	{ id = 10808, dungeon = "Strat", atlasloot = true, atlas = true, reason = "comes when the square is cleared" },
	{ id = 10811, dungeon = "Strat", atlasloot = true, atlas = true }, -- Archivist Galford
	{ id = 10812, dungeon = "Strat", atlasloot = true, atlas = true }, -- Grand Crusader Dathrohan
	-- Balnazzar
	{ id = 10813, dungeon = "Strat", atlasloot = true, atlas = true,
		reason = "Grand Crusader Dathrohan turns into him",
	},
	{ id = 10997, dungeon = "Strat", atlasloot = true, atlas = true }, -- Cannon Master Willey
	{ id = 11032, dungeon = "Strat", atlasloot = true, atlas = true }, -- Malor the Zealous
	{ id = 11082, dungeon = "Strat", atlasloot = true, atlas = true }, -- Stratholme Courier
	-- Crimson Hammersmith
	{ id = 11120, dungeon = "Strat", atlasloot = true, atlas = true, reason = "summoned for the plans quest" },
	-- Black Guard Swordsmith
	{ id = 11121, dungeon = "Strat", atlasloot = true, atlas = true, reason = "summoned for the plans quest" },
	-- Postmaster Malown
	{ id = 11143, dungeon = "Strat", atlasloot = true, atlas = true, reason = "summoned by the mailboxes" },
	-- Jarien
	{ id = 16101, dungeon = "Strat", atlas = true, reason = "summoned by the Tier 0.5 quest inside the dungeon" },
	-- Sothos
	{ id = 16102, dungeon = "Strat", atlas = true, reason = "summoned by the Tier 0.5 quest inside the dungeon" },
}

-- Creatures a source lists that are left off, with reasons.
local EXCLUDED = {
	-- WC
	{ id = 3678, dungeon = "WC", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Disciple of Naralex
	{ id = 3679, dungeon = "WC", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Naralex
	-- SFK
	{ id = 3849, dungeon = "SFK", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Deathstalker Adamant
	{ id = 3850, dungeon = "SFK", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Sorcerer Ashcrombe
	-- Fel Steed
	{ id = 3864, dungeon = "SFK", atlasloot = true, atlas = true, reason = "trash mount with many spawns" },
	{ id = 3865, dungeon = "SFK", atlasloot = true, reason = "trash mount" }, -- Shadow Charger
	{ id = 4627, dungeon = "SFK", atlasloot = true, reason = "summoned trash" }, -- Arugal's Voidwalker
	{ id = 36296, dungeon = "SFK", atlasloot = true,
		reason = "Love is in the Air boss from later expansions",
		name = "Apothecary Hummel",
	},
	-- Gnomer
	{ id = 6215, dungeon = "Gnomer", atlas = true, reason = "named mob, not a boss" }, -- Chomper
	{ id = 6228, dungeon = "Gnomer", atlas = true, reason = "rare spawn (AtlasLoot: rare)" }, -- Dark Iron Ambassador
	{ id = 6231, dungeon = "Gnomer", atlasloot = true, reason = "outside the instance, in Dun Morogh" }, -- Techbot
	{ id = 7850, dungeon = "Gnomer", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Kernobee
	-- Tink Sprocketwhistle
	{ id = 9676, dungeon = "Gnomer", atlas = true, reason = "friendly or quest NPC, not a fight" },
	-- RFK
	{ id = 4438, dungeon = "RFK", atlasloot = true, reason = "rare elite spawn" }, -- Razorfen Spearhide
	{ id = 4508, dungeon = "RFK", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Willix the Importer
	{ id = 4510, dungeon = "RFK", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Heralath Fallowbrook
	-- SM
	{ id = 3981, dungeon = "SM", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Vorrel Sengutz
	{ id = 23682, dungeon = "SM", atlasloot = true,
		reason = "Hallow's End boss from later expansions",
		name = "Headless Horseman",
	},
	-- RFD
	{ id = 8516, dungeon = "RFD", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Belnistrasz
	-- Henry Stern
	{ id = 8696, dungeon = "RFD", atlasloot = true, atlas = true, reason = "friendly or quest NPC, not a fight" },
	{ id = 14686, dungeon = "RFD", atlasloot = true, reason = "Scourge Invasion event" }, -- Lady Falther'ess
	-- Uld
	{ id = 6912, dungeon = "Uld", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Remains of a Paladin
	{ id = 11073, dungeon = "Uld", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Annora
	-- ZF
	{ id = 7276, dungeon = "ZF", atlas = true, reason = "event trash" }, -- Zul'Farrak Dead Hero
	{ id = 15578, dungeon = "ZF", atlas = true, reason = "Lunar Festival elder, not a fight" }, -- Elder Wildmane
	-- Mara
	-- The Nameless Prophet
	{ id = 13718, dungeon = "Mara", atlasloot = true, reason = "outside the instance, in Desolace" },
	{ id = 13740, dungeon = "Mara", atlasloot = true, reason = "outside the instance, in Desolace" }, -- Magra
	{ id = 13741, dungeon = "Mara", atlasloot = true, reason = "outside the instance, in Desolace" }, -- Gelk
	{ id = 13742, dungeon = "Mara", atlasloot = true, reason = "outside the instance, in Desolace" }, -- Kolk
	{ id = 15556, dungeon = "Mara", atlas = true, reason = "Lunar Festival elder, not a fight" }, -- Elder Splitrock
	-- ST
	{ id = 5708, dungeon = "ST", atlasloot = true, reason = "rare spawn (Atlas: rare)" }, -- Spawn of Hakkar
	{ id = 15593, dungeon = "ST", atlas = true, reason = "Lunar Festival elder, not a fight" }, -- Elder Starsong
	-- BRD
	{ id = 9020, dungeon = "BRD", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Commander Gor'shak
	{ id = 9021, dungeon = "BRD", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Kharan Mighthammer
	{ id = 9024, dungeon = "BRD", atlas = true, reason = "rare spawn (AtlasLoot: rare)" }, -- Pyromancer Loregrain
	-- Overmaster Pyron
	{ id = 9026, dungeon = "BRD", atlas = true, reason = "outside the instance, in Blackrock Mountain" },
	-- Dark Keeper Vorfalk
	{ id = 9437, dungeon = "BRD", atlasloot = true, reason = "Dark Coffer key holder, one of six at random" },
	-- Dark Keeper Bethek
	{ id = 9438, dungeon = "BRD", atlasloot = true, reason = "Dark Coffer key holder, one of six at random" },
	-- Dark Keeper Uggel
	{ id = 9439, dungeon = "BRD", atlasloot = true, reason = "Dark Coffer key holder, one of six at random" },
	-- Dark Keeper Zimrel
	{ id = 9441, dungeon = "BRD", atlasloot = true, reason = "Dark Coffer key holder, one of six at random" },
	-- Dark Keeper Ofgut
	{ id = 9442, dungeon = "BRD", atlasloot = true, reason = "Dark Coffer key holder, one of six at random" },
	-- Dark Keeper Pelver
	{ id = 9443, dungeon = "BRD", atlasloot = true, reason = "Dark Coffer key holder, one of six at random" },
	{ id = 9500, dungeon = "BRD", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Mistress Nagmara
	{ id = 9503, dungeon = "BRD", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Private Rocknot
	{ id = 10096, dungeon = "BRD", atlas = true, reason = "Ring of Law announcer" }, -- High Justice Grimstone
	-- Lokhtos Darkbargainer
	{ id = 12944, dungeon = "BRD", atlasloot = true, atlas = true,
		reason = "friendly Thorium Brotherhood vendor, not a fight",
	},
	{ id = 15549, dungeon = "BRD", atlas = true, reason = "Lunar Festival elder, not a fight" }, -- Elder Morndeep
	{ id = 23872, dungeon = "BRD", atlasloot = true,
		reason = "Brewfest boss from later expansions",
		name = "Coren Direbrew",
	},
	{ id = 67326, dungeon = "BRD", atlas = true, reason = "an object, not a creature", name = "The Black Anvil" },
	-- BRS
	{ id = 10257, dungeon = "BRS", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Bijou
	{ id = 10296, dungeon = "BRS", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Vaelan
	{ id = 10740, dungeon = "BRS", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Awbee
	{ id = 10799, dungeon = "BRS", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Warosh
	-- DireMaul
	{ id = 11491, dungeon = "DireMaul", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Old Ironbark
	-- Ironbark the Redeemed
	{ id = 14241, dungeon = "DireMaul", atlas = true, reason = "friendly or quest NPC, not a fight" },
	-- Knot Thimblejack
	{ id = 14338, dungeon = "DireMaul", atlasloot = true, atlas = true,
		reason = "friendly gnome you free, not a fight",
	},
	-- Lorekeeper Lydros
	{ id = 14368, dungeon = "DireMaul", atlas = true, reason = "friendly or quest NPC, not a fight" },
	-- Shen'dralar Provisioner
	{ id = 14371, dungeon = "DireMaul", atlasloot = true, atlas = true, reason = "friendly or quest NPC, not a fight" },
	-- Lorekeeper Javon
	{ id = 14381, dungeon = "DireMaul", atlas = true, reason = "friendly or quest NPC, not a fight" },
	-- Lorekeeper Mykos
	{ id = 14382, dungeon = "DireMaul", atlas = true, reason = "friendly or quest NPC, not a fight" },
	-- Lorekeeper Kildrath
	{ id = 14383, dungeon = "DireMaul", atlas = true, reason = "friendly or quest NPC, not a fight" },
	{ id = 14690, dungeon = "DireMaul", atlasloot = true, reason = "Scourge Invasion event" }, -- Revanchion
	-- Falrin Treeshaper
	{ id = 16032, dungeon = "DireMaul", atlas = true, reason = "friendly or quest NPC, not a fight" },
	-- Scholo
	{ id = 14695, dungeon = "Scholo", atlasloot = true, reason = "Scourge Invasion event" }, -- Lord Blackwood
	-- Strat
	{ id = 10558, dungeon = "Strat", atlas = true, reason = "rare spawn (AtlasLoot: rare)" }, -- Hearthsinger Forresten
	{ id = 10917, dungeon = "Strat", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Aurius
	{ id = 14684, dungeon = "Strat", atlasloot = true, reason = "Scourge Invasion event" }, -- Balzaphon
	{ id = 16031, dungeon = "Strat", atlas = true, reason = "friendly or quest NPC, not a fight" }, -- Ysida Harmon
	-- Atiesh
	{ id = 16387, dungeon = "Strat", atlas = true, reason = "summoned for the Atiesh raid quest, not a dungeon boss" },
}

local npcdb = dofile("scripts/npcdb.lua")

local function q(s)
	return string.format("%q", s)
end

local path = arg[1]
assert(path, "usage: luajit scripts/gen_dungeons.lua <path-to-classicNpcDB.lua>")
local npcs = npcdb.loadNpcs(path)

-- Field order check: Edwin VanCleef is a level 21 NPC with a Deadmines spawn.
local sample = npcs[639]
assert(sample and sample[1] == "Edwin VanCleef" and sample[4] == 21 and sample[7] and sample[7][1581],
	"unexpected field order")

local byKey = {}
for _, dungeon in ipairs(DUNGEONS) do
	assert(not byKey[dungeon.key], "duplicate dungeon key " .. dungeon.key)
	byKey[dungeon.key] = dungeon
	dungeon.bosses = {}
	local spawns = 0
	for _, rec in pairs(npcs) do
		if type(rec[7]) == "table" and rec[7][dungeon.areaID] then
			spawns = spawns + 1
		end
	end
	assert(spawns > 0, "no spawns in area " .. dungeon.areaID .. " for " .. dungeon.key)
end

local function sources(b)
	if b.atlasloot and b.atlas then
		return "both"
	end
	return b.atlasloot and "AtlasLoot" or "Atlas"
end

local function check(b, what)
	local dungeon = assert(byKey[b.dungeon], "unknown dungeon " .. tostring(b.dungeon))
	assert(b.atlasloot or b.atlas, what .. " has no source: " .. b.id)
	local rec = npcs[b.id]
	local name = rec and rec[1] or b.name
	assert(name, what .. " missing from database needs a name: " .. b.id)
	assert(not (rec and b.name), what .. " is in the database, its name comes from there: " .. b.id)
	local spawned = rec ~= nil and type(rec[7]) == "table" and rec[7][dungeon.areaID] ~= nil
	return dungeon, name, spawned
end

local listed = {}
local hand = {}
for _, b in ipairs(BOSSES) do
	local dungeon, name, spawned = check(b, "boss")
	assert(not listed[b.id], "boss listed twice: " .. b.id)
	listed[b.id] = true
	if not (b.atlasloot and b.atlas) then
		assert(b.reason, "one-source boss needs a reason: " .. b.id .. " " .. name)
	end
	if not spawned then
		assert(b.reason, "boss with no spawn in its dungeon needs a reason: " .. b.id .. " " .. name)
	end
	if b.reason then
		hand[#hand + 1] = ("%-8s %6d %-28s %-9s %-8s %s"):format(
			b.dungeon, b.id, name, sources(b), spawned and "" or "no spawn", b.reason)
	end
	dungeon.bosses[#dungeon.bosses + 1] = { id = b.id, name = name }
end

local excluded = {}
for _, b in ipairs(EXCLUDED) do
	local _, name = check(b, "excluded creature")
	assert(b.reason, "excluded creature needs a reason: " .. b.id .. " " .. name)
	assert(not listed[b.id], "excluded creature is also a boss: " .. b.id .. " " .. name)
	excluded[#excluded + 1] = ("%-8s %6d %-28s %-9s %s"):format(b.dungeon, b.id, name, sources(b), b.reason)
end

for _, dungeon in ipairs(DUNGEONS) do
	table.sort(dungeon.bosses, function(a, b)
		return a.id < b.id
	end)
	local names = {}
	for _, boss in ipairs(dungeon.bosses) do
		assert(not names[boss.name], "name listed twice in " .. dungeon.key .. ": " .. boss.name)
		names[boss.name] = true
	end
	assert(#dungeon.bosses > 0, "no bosses in " .. dungeon.key)
end

local out = {}
local function w(s)
	out[#out + 1] = s
end

w("-- Dungeon boss lists: ids and names only.")
w("-- Source: " .. SOURCE .. " (GPL-3). Date: " .. DATE .. ".")
w("-- Bosses checked against " .. CHECKED .. ".")
w("-- Generated by scripts/gen_dungeons.lua \226\128\148 do not edit by hand.")
w("local _, ns = ...")
w("")
w("ns.DungeonData = {")
for _, dungeon in ipairs(DUNGEONS) do
	w("\t{")
	w(("\t\tkey = %s,"):format(q(dungeon.key)))
	w(("\t\tname = %s,"):format(q(dungeon.name)))
	w(("\t\tzone = %s,"):format(q(dungeon.zone)))
	w(("\t\tinstanceID = %d,"):format(dungeon.instanceID))
	w("\t\tbosses = {")
	for _, boss in ipairs(dungeon.bosses) do
		w(("\t\t\t{ id = %d, name = %s },"):format(boss.id, q(boss.name)))
	end
	w("\t\t},")
	w("\t},")
end
w("}")
w("")

local f = assert(io.open("src/DungeonData.lua", "wb"))
f:write(table.concat(out, "\n"))
f:close()

for _, dungeon in ipairs(DUNGEONS) do
	print(("%-8s bosses=%d"):format(dungeon.key, #dungeon.bosses))
end
print(("hand-kept bosses (one source or no spawn): %d"):format(#hand))
for _, line in ipairs(hand) do
	print("  " .. line)
end
print(("excluded (a source lists them, left off): %d"):format(#excluded))
for _, line in ipairs(excluded) do
	print("  " .. line)
end
