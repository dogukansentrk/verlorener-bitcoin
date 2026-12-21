extends Node

# Creative German USB catalog: Comedy duds, altcoin wallets, viruses, encrypted vaults,
# landfill clue sticks, and the ONE true Lost Bitcoin USB!

const DUD_FILES: Array[Dictionary] = [
	{
		"file": "Omas_Kartoffelsalat_GEHEIM.docx",
		"note": "Geheime Zutat: 3 EL Gurkenwasser. Lecker, aber 0 BTC.",
		"scrap": 8,
		"special": "",
	},
	{
		"file": "Mein_Mixtape_2009_FEUER.mp3",
		"note": "Schrecklicher 2009-Eurodance! Der Laptop-Lüfter schreit um Hilfe!",
		"scrap": 12,
		"special": "mixtape",
	},
	{
		"file": "Steuer_2011_FINAL_v7_ECHT.xlsx",
		"note": "Laut Tabelle schuldest du dem Finanzamt 14 Euro.",
		"scrap": 6,
		"special": "",
	},
	{
		"file": "Urlaub_Mallorca_2008_412_Fotos.zip",
		"note": "411 verwackelte Daumen vor der Linse, 1 wütende Möwe.",
		"scrap": 9,
		"special": "",
	},
	{
		"file": "Passwoerter_NICHT_OEFFNEN.txt",
		"note": "Inhalt: 'Passwort123', 'admin', 'qwertz'. Alles wertlos.",
		"scrap": 11,
		"special": "",
	},
	{
		"file": "Schulreferat_Vulkane_Klasse7.ppt",
		"note": "Comic Sans in Neongrün + 47 Stern-Animationen.",
		"scrap": 7,
		"special": "",
	},
	{
		"file": "Klingelton_Verrueckter_Frosch.mp3",
		"note": "Ring-ding-ding-da-a-baa! Sofort formatiert.",
		"scrap": 10,
		"special": "mixtape",
	},
	{
		"file": "Kaputter_Toaster_Anleitung.pdf",
		"note": "Seite 1: 'Nicht in der Badewanne verwenden.'",
		"scrap": 5,
		"special": "",
	},
	{
		"file": "Beweis_Bielefeld_Existiert.zip",
		"note": "Das Archiv ist exakt 0 Bytes groß. Verdächtig.",
		"scrap": 14,
		"special": "",
	},
	{
		"file": "Rezept_Mettigel_Deluxe.txt",
		"note": "Deutsches Kulturgut, aber leider keine Blockchain.",
		"scrap": 9,
		"special": "",
	},
	{
		"file": "Einkaufsliste_Dienstag_2012.txt",
		"note": "Milch, Brot, USB-Stick NICHT WEGWERFEN (zu spät).",
		"scrap": 15,
		"special": "",
	},
	{
		"file": "Katzen_Compilation_240p.avi",
		"note": "14 Minuten pixelige Katzen, die von Tischen fallen.",
		"scrap": 10,
		"special": "",
	},
	{
		"file": "Bewerbung_Raumfahrt_2010.doc",
		"note": "Qualifikation: 'Habe mal eine Rakete an Silvester gezündet.'",
		"scrap": 8,
		"special": "",
	},
	{
		"file": "LAN_Party_Sitzplan_FINAL.png",
		"note": "Kevin sitzt wieder direkt neben dem warmen Netzteil.",
		"scrap": 11,
		"special": "",
	},
	{
		"file": "Wie_Wird_Man_Millionaer.pdf",
		"note": "Kapitel 1: 'Wirf deine Festplatte nicht auf die Müllkippe.'",
		"scrap": 16,
		"special": "",
	},
	{
		"file": "Druckertreiber_Win98_Setup.exe",
		"note": "Wollte 18 Disketten einlegen. Abgebrochen.",
		"scrap": 7,
		"special": "",
	},
]

const WALLET_FILES: Array[Dictionary] = [
	{
		"file": "DogeMuell_Sparschwein.wallet",
		"note": "Alte Meme-Coins aus einer WG-Kasse erfolgreich verkauft!",
		"min_val": 45,
		"max_val": 110,
		"tier": 0,
	},
	{
		"file": "BananenCoin_Airdrop_2017.key",
		"note": "Kleiner Krypto-Restposten — immerhin echtes Gold wert!",
		"min_val": 60,
		"max_val": 160,
		"tier": 0,
	},
	{
		"file": "KaffeeAutomaten_Token.dat",
		"note": "38 vergessene Firmen-Token in Schrottgold getauscht.",
		"min_val": 90,
		"max_val": 240,
		"tier": 1,
	},
	{
		"file": "LAN_Party_Preisgeld_2013.wallet",
		"note": "2. Platz Counter-Strike Turnier — endlich ausgezahlt!",
		"min_val": 180,
		"max_val": 420,
		"tier": 1,
	},
	{
		"file": "Startup_Pitchdeck_Wallet.key",
		"note": "Das Startup ging pleite, aber die Test-Wallet lebt noch!",
		"min_val": 320,
		"max_val": 780,
		"tier": 2,
	},
	{
		"file": "RGB_Gamer_Mining_2015.wallet",
		"note": "Mit einer Grafikkarte im Dachboden geschürft!",
		"min_val": 520,
		"max_val": 1250,
		"tier": 2,
	},
	{
		"file": "Chef_Geheimbonus_2014.dat",
		"note": "Aus einer alten Büro-Schublade — saftige Auszahlung!",
		"min_val": 950,
		"max_val": 2400,
		"tier": 3,
	},
	{
		"file": "Pizzeria_Restgeld_BTC.wallet",
		"note": "Wechselgeld von zwei Pizzen aus dem Jahr 2010!",
		"min_val": 1600,
		"max_val": 3800,
		"tier": 3,
	},
]

const VIRUS_POPUPS: Array[Dictionary] = [
	{
		"file": "GRATIS_16GB_RAM_2008.exe",
		"title": "TRASH-OS WARNUNG #999",
		"body": "GLÜCKWUNSCH! Du bist der 1.000.000. Müllwühler! Jetzt 16 GB Gratis-RAM herunterladen?!",
		"btn": "NEIN DANKE, WEG DAMIT!",
	},
	{
		"file": "NOT_A_VIRUS_VERSPROCHEN.bat",
		"title": "SYSTEM-ALARM!",
		"body": "Dein Toaster hat 47 ungelesene Nachrichten! Jetzt für 999 Gold updaten?",
		"btn": "SOFORT SCHLIESSEN!",
	},
	{
		"file": "HUNGRIGE_WASCHBAEREN.exe",
		"title": "DEPONIE-POPUP 3000",
		"body": "WARNUNG: 5 hungrige Waschbären warten in deiner Müllhalde auf dich!",
		"btn": "BLOCKIEREN!",
	},
	{
		"file": "MUELL_LOTTO_GEWINN.scr",
		"title": "MÜLL-LOTTO JACKPOT!",
		"body": "Du hast 0,000001 MüllCoin gewonnen! Gib deine Schuhgröße ein!",
		"btn": "ABBRECHEN!",
	},
]

const VAULT_FILES: Array[Dictionary] = [
	{
		"file": "Kanzlei_Tresor_Backup.vault",
		"note": "Verschlüsselte Kanzlei-Wallet erfolgreich geknackt!",
		"min_val": 480,
		"max_val": 1100,
	},
	{
		"file": "ColdStorage_Sektor7.vault",
		"note": "Geheimer Cold-Storage-Schlüssel entschlüsselt!",
		"min_val": 900,
		"max_val": 2200,
	},
	{
		"file": "Wal_SeedPhrase_2012.vault",
		"note": "Fetter Krypto-Wal-Tresor geöffnet — Goldregen!",
		"min_val": 1800,
		"max_val": 4500,
	},
]

const CLUE_FILES: Array[Dictionary] = [
	{
		"file": "Deponie_Lieferschein_2010.csv",
		"note": "Spur #1 gefunden! Der Lieferschein verrät den Sektor des verlorenen Bitcoin-Sticks!",
		"bonus": 220,
	},
	{
		"file": "Muellwagen_GPS_Log_7.bin",
		"note": "Spur #2 gefunden! Das GPS-Log grenzt die genaue Himmelsrichtung ein!",
		"bonus": 550,
	},
	{
		"file": "James_Notiz_2013_FINAL.txt",
		"note": "Spur #3 gefunden! Der Tiefen-Pinger empfängt jetzt das Signal des echten Sticks!",
		"bonus": 1100,
	},
]

const BITCOIN_FILE: Dictionary = {
	"file": "SATOSHI_GENESIS_2010.wallet",
	"note": "7.500 BITCOIN WIEDERHERGESTELLT!! DU HAST DEN VERLORENEN USB-STICK GEFUNDEN!",
	"payout": 500000000,
}

func get_sector_name(sector: int) -> String:
	match sector:
		0:
			return "Sektor 1: Hausmüll-Rand"
		1:
			return "Sektor 2: Sperrmüll-Hügel"
		2:
			return "Sektor 3: Elektroschrott-Grube"
		_:
			return "Sektor 4: Tiefe Deponie 2010"

func get_usb_color(kind: String, sector: int) -> Color:
	match kind:
		"bitcoin":
			return Color(1.0, 0.82, 0.15)
		"clue":
			return Color(0.18, 0.92, 0.85)
		"vault":
			return Color(0.98, 0.52, 0.14)
		"virus":
			return Color(0.95, 0.25, 0.30)
		"wallet":
			if sector >= 2:
				return Color(0.75, 0.35, 0.98)
			return Color(0.24, 0.72, 0.98)
		_:
			return Color(0.68, 0.74, 0.82)

func roll_decoy_usb(sector: int, rng: RandomNumberGenerator) -> Dictionary:
	# Choose decoy category weighted by landfill sector
	var roll: float = rng.randf()
	var kind: String = "dud"
	if sector <= 0:
		if roll < 0.56:
			kind = "dud"
		elif roll < 0.88:
			kind = "wallet"
		elif roll < 0.96:
			kind = "virus"
		else:
			kind = "vault"
	elif sector == 1:
		if roll < 0.42:
			kind = "dud"
		elif roll < 0.78:
			kind = "wallet"
		elif roll < 0.90:
			kind = "virus"
		else:
			kind = "vault"
	elif sector == 2:
		if roll < 0.30:
			kind = "dud"
		elif roll < 0.68:
			kind = "wallet"
		elif roll < 0.82:
			kind = "virus"
		else:
			kind = "vault"
	else:
		if roll < 0.22:
			kind = "dud"
		elif roll < 0.62:
			kind = "wallet"
		elif roll < 0.76:
			kind = "virus"
		else:
			kind = "vault"

	return {
		"kind": kind,
		"sector": sector,
		"color": get_usb_color(kind, sector),
		"label": _label_for_kind(kind, sector),
	}

func make_clue_usb(sector: int) -> Dictionary:
	return {
		"kind": "clue",
		"sector": sector,
		"color": get_usb_color("clue", sector),
		"label": "Verdächtiger Archiv-Stick",
	}

func make_bitcoin_usb(sector: int) -> Dictionary:
	# Looks like a weathered golden/dark stick in the trash so it blends subtly until scanned!
	return {
		"kind": "bitcoin",
		"sector": sector,
		"color": get_usb_color("bitcoin", sector),
		"label": "Alter Schwerer Metall-Stick",
	}

func _label_for_kind(kind: String, sector: int) -> String:
	match kind:
		"vault":
			return "Verschlüsselter Tresor-Stick"
		"virus":
			return "Verdächtiger Gratis-Stick"
		"wallet":
			if sector >= 2:
				return "RGB-Krypto-Stick"
			return "Alter Büro-Stick"
		"clue":
			return "Deponie-Archiv-Stick"
		"bitcoin":
			return "Alter Schwerer Metall-Stick"
		_:
			return "Werbegeschenk-Stick"

func resolve_usb_scan(usb: Dictionary, clues_found: int, payout_mult: float) -> Dictionary:
	var kind: String = str(usb.get("kind", "dud"))
	var sector: int = int(usb.get("sector", 0))

	if kind == "bitcoin":
		return {
			"kind": "bitcoin",
			"file": str(BITCOIN_FILE["file"]),
			"note": str(BITCOIN_FILE["note"]),
			"payout": int(BITCOIN_FILE["payout"]),
			"special": "victory",
		}

	if kind == "clue":
		var idx: int = clampi(clues_found, 0, CLUE_FILES.size() - 1)
		var entry: Dictionary = CLUE_FILES[idx]
		return {
			"kind": "clue",
			"file": str(entry["file"]),
			"note": str(entry["note"]),
			"payout": int(round(float(entry["bonus"]) * payout_mult)),
			"special": "clue",
		}

	if kind == "vault":
		var idx: int = clampi(sector - 1 + randi_range(0, 1), 0, VAULT_FILES.size() - 1)
		var entry: Dictionary = VAULT_FILES[idx]
		var base_val: float = randf_range(float(entry["min_val"]), float(entry["max_val"]))
		return {
			"kind": "vault",
			"file": str(entry["file"]),
			"note": str(entry["note"]),
			"payout": int(round(base_val * payout_mult)),
			"special": "vault",
		}

	if kind == "virus":
		var entry: Dictionary = VIRUS_POPUPS[randi() % VIRUS_POPUPS.size()]
		return {
			"kind": "virus",
			"file": str(entry["file"]),
			"title": str(entry["title"]),
			"note": str(entry["body"]),
			"btn": str(entry["btn"]),
			"payout": int(round(15.0 * payout_mult)),
			"special": "virus",
		}

	if kind == "wallet":
		var candidates: Array[Dictionary] = []
		for w in WALLET_FILES:
			if int(w["tier"]) <= sector:
				candidates.append(w)
		if candidates.is_empty():
			candidates.append(WALLET_FILES[0])
		# Favor higher-tier wallets in deeper sectors
		var chosen: Dictionary = candidates[randi() % candidates.size()]
		if candidates.size() > 1 and randf() < 0.6:
			chosen = candidates[candidates.size() - 1]
		var base_val: float = randf_range(float(chosen["min_val"]), float(chosen["max_val"]))
		return {
			"kind": "wallet",
			"file": str(chosen["file"]),
			"note": str(chosen["note"]),
			"payout": int(round(base_val * payout_mult)),
			"special": "wallet",
		}

	# Comedy dud
	var dud: Dictionary = DUD_FILES[randi() % DUD_FILES.size()]
	var scrap: int = int(round(float(dud["scrap"]) * (1.0 + float(sector) * 0.4) * payout_mult))
	return {
		"kind": "dud",
		"file": str(dud["file"]),
		"note": str(dud["note"]),
		"payout": scrap,
		"special": str(dud["special"]),
	}
