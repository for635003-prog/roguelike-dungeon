-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/messages/Languages.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Every language the original lists, each with the original's text (tools/messages/convert.py;
-- every language but English reaches the client from the server, issue #143). Java's fields code, status,
-- reviewers and translators are stored as _code, _status, _reviewers and _translators, because a
-- Luau field would hide the method of the same name (docs/PORTING.md section 3). The field name
-- is _nativeName, after its getter: _name is where JEnum keeps the constant's own name (section
-- 9). A Locale is its Locale.toString() form ("en", "pt_BR", "zh_TW_#Hant").

local JArray = require(script.Parent.Parent.Parent.java.JArray)
local JEnum = require(script.Parent.Parent.Parent.java.JEnum)
local Rebrand = require(script.Parent.Parent.Parent.Rebrand)

local Status = JEnum.new("com.shatteredpixel.shatteredpixeldungeon.messages.Languages$Status", {
	--below 80% translated languages are not added or removed
	"X_UNFINISH", --unfinished, ~80-99% translated
	"__UNREVIEW", --unreviewed, but 100% translated
	"O_COMPLETE", --complete, 100% reviewed
})

local Languages = JEnum.new("com.shatteredpixel.shatteredpixeldungeon.messages.Languages", {
	{ "ENGLISH", "english", "en", Status.O_COMPLETE, false, false },
	{
		"CHI_SMPL",
		"简体中文",
		"zh",
		Status.O_COMPLETE,
		JArray.of("Chronie_Lynn_Iwa", "Jinkeloid(zdx00793)", "endlesssolitude"),
		JArray.of(
			"931451545",
			"Budding",
			"DM_216",
			"Fatir",
			"Fishbone",
			"Hcat",
			"HoofBumpBlurryface",
			"Horr_lski",
			"Lery",
			"Lyn_0401",
			"Lyx0527",
			"Ooooscar",
			"RainSlide",
			"ShatteredFlameBlast",
			"SpaceAnchor",
			"SunsetGlowTheDOGE",
			"Teller",
			"hmdzl001",
			"leo",
			"tempest102",
			"tequilasunset",
			"户方狸奴"
		),
	},
	{
		"KOREAN",
		"한국어",
		"ko",
		Status.X_UNFINISH,
		JArray.of("Cocoa", "Flameblast12", "GameConqueror", "Korean2017"),
		JArray.of(
			"AFS",
			"N8fall",
			"WondarRabb1t",
			"benepaper",
			"chlrhwnstkd",
			"ddojin0115",
			"eeeei",
			"enjuxx",
			"hancyel",
			"linterpreteur",
			"lemonam",
			"lsiebnie",
			"sora0430"
		),
	},
	{
		"RUSSIAN",
		"русский",
		"ru",
		Status.X_UNFINISH,
		JArray.of(
			"AprilRain(Vadzim Navumaû)",
			"ConsideredHamster",
			"Dominowood371",
			"Inevielle",
			"apxwn",
			"yarikonline"
		),
		JArray.of(
			"5r",
			"Alternative15",
			"AngryPotato",
			"AttHawk46",
			"BlueberryShortcake",
			"CatGirlSasha",
			"Enwviun",
			"HerrGotlieb",
			"HoloTheWise",
			"Ilbko",
			"JleHuBbluKoT",
			"KirStaLong",
			"MrXantar",
			"Nikets",
			"OneDuo",
			"Originalej0name",
			"Provitia",
			"Raymundo",
			"Roycce",
			"Shamahan",
			"Thomasg63",
			"XAutumn",
			"Ya6lo4ko",
			"chelikchelik",
			"dasfan123",
			"ifritdiezel",
			"katyp2005",
			"kirusyaga",
			"kptmx",
			"leondorus",
			"long_live_the_9",
			"pancreper1",
			"perefrazz",
			"ponfertato",
			"roman.yagodin",
			"tibby",
			"un_logic",
			"vivatimperia",
			"wntrau",
			"xenrun",
			"Вoвa"
		),
	},
	{
		"SPANISH",
		"español",
		"es",
		Status.X_UNFINISH,
		JArray.of("KeyKai", "Kiroto", "Kohru", "airman12", "grayscales"),
		JArray.of(
			"2001sergiobr",
			"AdventurerKilly",
			"Alesxanderk",
			"Bryan092",
			"CorvosUtopy",
			"D0n.Kak0",
			"Dewstend",
			"Dyrran",
			"Enddox",
			"Fervoreking",
			"Illyatwo2",
			"Fuwn",
			"JPCHZ",
			"LastCry",
			"Marquezo_577_284",
			"NAVI1237",
			"No_se145",
			"STKmonoqui",
			"Sh4rkill3r",
			"Uri2523",
			"alfongad",
			"alquimistamyl",
			"anauta",
			"benzarr410",
			"chepe567.jc",
			"ctrijueque",
			"damc0616",
			"desen90",
			"dhg121",
			"javifs",
			"jonismack1",
			"magmax",
			"rechebeltran",
			"saadhabibi077",
			"tres.14159"
		),
	},
	{
		"PORTUGUESE",
		"português",
		"pt",
		Status.__UNREVIEW,
		JArray.of("NicholasPainek", "TDF2001", "matheus208"),
		JArray.of(
			"14NGiestas",
			"Aetheryll",
			"Andrew_px1",
			"Arthur_Mastriaga",
			"Bigode935",
			"Bionic64",
			"Chacal.Ex",
			"ChainedFreaK",
			"DAVICCOSTA",
			"DRACOnicus",
			"Derik",
			"DredgenVale",
			"ElefanteFome",
			"Helen0903",
			"JST",
			"Kotaroo05",
			"MadHorus",
			"Maria_João",
			"MarkusCoisa",
			"Matie",
			"Ninguem.EXE",
			"OtávioMoraes",
			"PingasOwner",
			"Piraldo",
			"Sr.BaconDelicioso",
			"Tete_Teli",
			"Tio_P_(Krampus)",
			"Zukkine",
			"ancientorange",
			"danypr23",
			"denis.gnl",
			"efverick",
			"gBiazon",
			"ismael.henriques12",
			"juniorsilve33",
			"mfcord",
			"nattlegal",
			"owenreilly",
			"phobos445",
			"rafazago",
			"renan408",
			"try31"
		),
	},
	{
		"FRENCH",
		"français",
		"fr",
		Status.O_COMPLETE,
		JArray.of(
			"Emether",
			"TheKappaDuWeb",
			"Weende_Bellet",
			"Xalofar",
			"canc42",
			"kultissim",
			"minikrob",
			"Lucasgstar"
		),
		JArray.of(
			"3raven",
			"Alsydis",
			"Anonyme48",
			"Axce",
			"Az_zahr",
			"Bastien72",
			"Basttee",
			"Coco_EC",
			"Dekadisk",
			"Draal",
			"Eragem",
			"Karnot",
			"L.E.V.",
			"Lama",
			"Le_Valla",
			"Leandre",
			"Louson",
			"Martin.Bellet",
			"Neopolitan",
			"NoGi",
			"Nyrnx",
			"Opidox",
			"Pandaman516",
			"Petit_Chat",
			"RomTheMareep",
			"RunningColours",
			"STPayoube",
			"Soeiz",
			"SpeagleZNT",
			"Teddywestside",
			"Tronche2Cake",
			"VRad",
			"Ygdrazil",
			"_nim_",
			"adamch",
			"adeb",
			"antoine9298",
			"clexanis",
			"eloiseflo",
			"fricht",
			"gdavid2",
			"go11um",
			"hydrasho",
			"jan.",
			"jazzzz",
			"levilbatard",
			"linterpreteur",
			"luffah",
			"maeltur70",
			"marmous",
			"mcbaba29000",
			"mluzarreta",
			"panopano",
			"solthaar",
			"speagle",
			"tkf_",
			"typhr80",
			"vavavoum",
			"whereisfelix",
			"willi3725",
			"zM_"
		),
	},
	{
		"GERMAN",
		"deutsch",
		"de",
		Status.X_UNFINISH,
		JArray.of("Dallukas", "KrystalCroft", "Wuzzy", "Zap0", "apxwn", "bernhardreiter", "davedude"),
		JArray.of(
			"2711chrissi",
			"Abracadabra",
			"Anaklysmos",
			"Ceeee",
			"DarkPixel",
			"David.transifex",
			"EmilKevinManuel",
			"ErichME",
			"Faquarl",
			"JorahEtLabora",
			"LenzB",
			"MacMoff",
			"Micksha",
			"Niseko",
			"Ordoviz",
			"Sarius",
			"Shtynow",
			"SirEddi",
			"Sorpl3x",
			"SurmanPP",
			"SwissQ",
			"ThunfischGott",
			"Timo_S",
			"Topicranger",
			"azrdev",
			"carrageen",
			"dome.scheidler",
			"galactictrans",
			"gekko303",
			"jeinzi",
			"johannes.schobel",
			"karoshi42",
			"koryphea",
			"luciocarreras",
			"lukasghesse",
			"mklr",
			"niemand",
			"oragothen",
			"razzifazzi0",
			"spixi",
			"tanjay",
			"unbekannterTyp",
			"wunst"
		),
	},
	{
		"CHI_TRAD",
		"繁體中文",
		"zh-hant",
		Status.__UNREVIEW,
		JArray.of("JZR", "Yichm", "p2635"),
		JArray.of(
			"DT227",
			"Fishbone",
			"Ken4Ro",
			"Lstron",
			"Relrin167",
			"Sotis425",
			"Zoe096423",
			"arnolam",
			"jackymaxj",
			"redbrow",
			"shiba",
			"唐延諭"
		),
	},
	{
		"JAPANESE",
		"日本語",
		"ja",
		Status.O_COMPLETE,
		JArray.of("daingewuvzeevisiddfddd", "oz51199"),
		JArray.of(
			"Gosamaru",
			"NickZhrbin",
			"Otogiri",
			"Siraore_Rou",
			"amama",
			"grassedge",
			"kiyofumimanabe",
			"librada",
			"mocklike",
			"tomofumikitano"
		),
	},
	{
		"POLISH",
		"polski",
		"pl",
		Status.X_UNFINISH,
		JArray.of("Daniel Witański", "Deksippos", "MrKukurykpl", "chronon", "kuadziw", "szymex73"),
		JArray.of(
			"Akmetari",
			"AntiTime",
			"Boguc",
			"Chasseur",
			"Ciechu",
			"Darden",
			"DarkKnightComes",
			"DogeseleQ",
			"GRan0000",
			"Hammil",
			"I256I",
			"KarixDaii",
			"KrnąbrnyOlaf",
			"Lufix",
			"MJedi",
			"MrCommander",
			"Odiihinia",
			"Ostsee0912",
			"Peperos",
			"RolsoN",
			"Scharnvirk",
			"Serpens13",
			"Tangens",
			"VasteelXolotl",
			"Voyteq",
			"Wiiiiiii",
			"bobas10",
			"bogumilg",
			"bvader95",
			"dusakus",
			"elchudy",
			"jajkoswinka",
			"michaub",
			"mikolka9144",
			"ozziezombie",
			"szczoteczka22",
			"taki1",
			"transportowiec96"
		),
	},
	{
		"ITALIAN",
		"italiano",
		"it",
		Status.O_COMPLETE,
		JArray.of("MottledElm", "NeoAugustus", "bizzolino", "funnydwarf", "inkubo87"),
		JArray.of(
			"4est",
			"Danelix",
			"DaniMare",
			"Danzl",
			"Dj1234",
			"Eriliken",
			"Esse78",
			"Guiller124",
			"Hydr46605",
			"IoannesMaria",
			"LN_90",
			"Mat323",
			"Mister64",
			"Noostale",
			"PicchiSeba",
			"Tugamer89",
			"Tysal",
			"andrea049ita",
			"andreafaffo",
			"andrearubbino00",
			"angelica.caruso",
			"cantarini",
			"carinellialessandro31",
			"dmytro.tokayev",
			"lorenzofrosi05",
			"mamon68596",
			"mattiuw",
			"max1234ita",
			"maxifire32",
			"nessunluogo",
			"righi.a",
			"umby000",
			"unknown888",
			"valerio.bozzolan"
		),
	},
	{
		"TURKISH",
		"türkçe",
		"tr",
		Status.X_UNFINISH,
		JArray.of("LokiofMillenium", "Mustafa.10", "T3kin5iZ", "emrebnk", "gorkem_yılmaz"),
		JArray.of(
			"AGORAAA",
			"AchernarPrime",
			"AcuriousPotato",
			"BurningDaylight",
			"ErenayDev",
			"Helgon",
			"Koga",
			"Mehmet_Emin_21",
			"MuratEfeYilmaz",
			"OzanAlkan",
			"TR_Muhittin",
			"Talha_0_0",
			"TheMBDsvs",
			"Yllcare",
			"YORGANSIZMTAV",
			"ahmetbakicakir",
			"akkaya.mustafa",
			"alikeremozfidan",
			"alpekin98",
			"barankrky",
			"denizakalin",
			"eraysall402",
			"erdemozdemir98",
			"hasantahsin160",
			"immortalsamuraicn",
			"kayikyaki",
			"kempilbey",
			"melezorus34",
			"mitux",
			"mustafadoslu",
			"ryuga",
			"superDpermn",
			"utkanozer13",
			"yasirckr85",
			"yukete"
		),
	},
	{
		"VIETNAMESE",
		"tiếng việt",
		"vi",
		Status.O_COMPLETE,
		JArray.of("Chuseko", "The_Hood", "nguyenanhkhoapythus"),
		JArray.of(
			"BlueSheepAlgodoo",
			"Phuc2401",
			"SpaceMetropolis",
			"Teh_boi",
			"Threyja",
			"Toluu",
			"bruhwut",
			"buicongminh_t63",
			"deadlevel13",
			"duongfg250",
			"h4ndy_c4ndy",
			"hniV",
			"khangxyz3g",
			"ngolamaz3",
			"nkhhu",
			"vdgiapp",
			"vtvinh24"
		),
	},
	{
		"UKRANIAN",
		"українська",
		"uk",
		Status.X_UNFINISH,
		JArray.of("Oster", "Snikewin", "zhushman00"),
		JArray.of(
			"AlexFenixUA",
			"Buster54",
			"Doodlinka",
			"Dotsent",
			"Lyttym",
			"MaxQuiet",
			"Mops",
			"Sadsaltan1",
			"TarasUA",
			"TheGuyBill",
			"Tomfire",
			"Volkov",
			"ZverWolf",
			"_bor_",
			"alexfenixva",
			"ddmaster3463",
			"filalex77",
			"holuydadko",
			"ingvarfed",
			"iu0v1",
			"jesternotricks",
			"lezzen",
			"myshokoleksander05",
			"oliolioxinfree",
			"qweez",
			"romanokurg",
			"so1der",
			"sterenkevicsasa",
			"vlisivka",
			"xojltoh",
			"yukete",
			"zhawty",
			"Мальвочка"
		),
	},
	{
		"INDONESIAN",
		"indonesia",
		"in",
		Status.__UNREVIEW,
		JArray.of("RF_4R4F1_03", "rakapratama"),
		JArray.of(
			"An_Ironstone",
			"Flasherx",
			"INDRA_SYAHPUTRA",
			"Izulhaaq",
			"Karanh",
			"M.Bintang.K",
			"PineFirebloom",
			"QiuQiuQi",
			"Ruzz_Axleod",
			"Taka31",
			"ZakyM313",
			"ZangieF347",
			"aachunemiku",
			"anagakenny24",
			"aryasatya_arifien",
			"atmorojo",
			"di9526985",
			"esprogarap",
			"hatsunnimiku",
			"icebearwand",
			"kirimaja",
			"lupar21",
			"luthfidzaky_ldzy",
			"mkakhsan301",
			"nicoalvito",
			"noeldycreator",
			"oolek",
			"wisnugafur"
		),
	},
	{
		"CZECH",
		"čeština",
		"cs",
		Status.__UNREVIEW,
		JArray.of("16cnovotny", "ObisMike", "novotnyvaclav"),
		JArray.of(
			"AshenShugar",
			"Autony",
			"Block_Vader",
			"Buba237",
			"JStrange",
			"Nerdiniel",
			"Patrik123",
			"RealBrofessor",
			"Thorn_123",
			"chuckjirka",
			"emteckos2",
			"kristanka",
			"luhan.lukas"
		),
	},
	{ "ARABIC", "العربية", "ar", Status.__UNREVIEW, false, JArray.of("getso") },
	{
		"DUTCH",
		"nederlands",
		"nl",
		Status.O_COMPLETE,
		JArray.of("AlbertBrand", "Mvharen"),
		JArray.of(
			"AvanLieshout",
			"Blokheck011",
			"Frankwert",
			"Gehenna",
			"Valco",
			"ZephyrZodiac",
			"link200023",
			"ojppe",
			"rmw",
			"th3f4llenh0rr0r"
		),
	},
	{
		"SWEDISH",
		"svenska",
		"sv",
		Status.X_UNFINISH,
		JArray.of("leowitchhh", "yeager"),
		JArray.of("KeyB", "Moistmemesneverlie", "antonaut", "dotMavriQ"),
	},
	{
		"HUNGARIAN",
		"magyar",
		"hu",
		Status.O_COMPLETE,
		JArray.of("dorheim", "summoner001", "szalaik"),
		JArray.of(
			"Csanevox",
			"Navetelen",
			"acszoltan111",
			"balazsszalab",
			"clarovani",
			"dhialub",
			"nanometer",
			"nardomaa",
			"savarall",
			"szemetvodor"
		),
	},
	-- FINNISH("suomi",      "fi", Status.X_UNFIN, new String[]{"TenguKnight"}, new String[]{"Allugaattori10", "Dakkus", "Jaskas123", "MailBoxGod", "Oftox", "Sautari", "Tikkari"} ),
	{
		"GREEK",
		"ελληνικά",
		"el",
		Status.X_UNFINISH,
		JArray.of("Aeonius", "Saxy"),
		JArray.of("DU_Clouds", "VasKyr", "YiorgosH", "fr3sh", "nikolaoskelirakis", "stefboi", "toumbo", "val.exe"),
	},
	{
		"BELARUSIAN",
		"беларуская",
		"be",
		Status.X_UNFINISH,
		JArray.of("AprilRain(Vadzim Navumaû)"),
		JArray.of("4ebotar", "Loentrin"),
	},
	-- CATALAN("català",     "ca", Status.X_UNFIN, new String[]{"Illyatwo2"}, new String[]{"Elosy", "n1ngu"})
	-- GALICIAN("galego",    "gl", Status.X_UNFIN, new String[]{"xecarballido"}, null),
	-- BASQUE("euskara",     "eu", Status.X_UNFIN, new String[]{"Deathrevenge", "Osoitz"}, null),
	{
		"ESPERANTO",
		"esperanto",
		"eo",
		Status.O_COMPLETE,
		JArray.of("Verdulo"),
		JArray.of("Raizin", "Rwelean", "kameluloj"),
	},
}, function(self, name: string, code: string, status: any, reviewers: any, translators: any)
	-- false in the list above is Java's null (a nil would cut the entry short)
	self._nativeName = name
	self._code = code
	self._status = status
	self._reviewers = if reviewers then reviewers else nil
	self._translators = if translators then translators else nil
end)

Languages.Status = Status

function Languages:nativeName(): string
	return self._nativeName
end

function Languages:code(): string
	return self._code
end

-- The statuses above are the original's: they describe its community bundles alone. Here every
-- text those bundles miss or left in English is filled by this game's own bundle (issue #188;
-- tools/messages/own-strings.md), so every language is complete and, while Rebrand.ON is set, the
-- language window shows each one as complete (docs/PORTING.md section 9). Specs that compare the
-- port with the original turn ON off and read the original's status.
function Languages:status(): any
	if Rebrand.ON then
		return Status.O_COMPLETE
	end
	return self._status
end

function Languages:reviewers(): any
	if self._reviewers == nil then
		return JArray.new(0)
	else
		return JArray.clone(self._reviewers)
	end
end

function Languages:translators(): any
	if self._translators == nil then
		return JArray.new(0)
	else
		return JArray.clone(self._translators)
	end
end

-- matchLocale(Locale): the locale given as its Locale.toString() form, whose language is the part
-- before the first "_".
function Languages.matchLocale(locale: string): any
	local language = string.match(locale, "^[^_]*") :: string
	--special case for chinese traditional, which matches more specifically than other languages
	if language == "zh" and string.find(locale, "Hant", 1, true) then
		return Languages.CHI_TRAD
	end
	return Languages.matchCode(language)
end

function Languages.matchCode(code: string): any
	for _, lang in Languages.values() do
		if lang:code() == code then
			return lang
		end
	end
	return Languages.ENGLISH
end

function Languages.requiresSmoothFont(lang: any): boolean
	return lang == Languages.CHI_SMPL
		or lang == Languages.CHI_TRAD
		or lang == Languages.KOREAN
		or lang == Languages.JAPANESE
		or lang == Languages.ARABIC
end

return Languages
