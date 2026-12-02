# This game's own texts

Everything the game shows comes from the original's translated bundles, except the texts listed
here: the original's texts that name the game, which this game renames (docs/DECISIONS.md D8),
and the few texts the port adds. They live in one bundle of their own,
`assets/messages/own/own.properties`, with English as the source. Messages reads it before the
original's bundles (src/shared/Rebrand), in the chosen language with English under it: until a
key is translated, a player in another language sees its English text.

22 keys: 12 override the original's keys, 10 are the port's own (`roguelike.*`); 19 are to be
translated, 3 are shown as they are in every language. The translations also carry 1,393 texts
of the original that its translators left out or in English (issue #188, below), which have no
English line here: their English is the original's.

## How to translate

- One file per language next to the English one: `assets/messages/own/own_<code>.properties`,
  UTF-8, with the codes of the original's `messages/Languages.java` (`ru`, `de`, `zh`, `zh-hant`,
  `pt`, `in` for Indonesian...). Same keys, `key=value` on one line, `\n` for a line break.
- Start from the original's own translation of the same key (in
  `../spd-reference/core/src/main/assets/messages/<bundle>/<bundle>_<code>.properties`) and change
  only what the English changes: the game's name becomes "Roguelike Dungeon", and where the text is
  the original's history it names "Shattered Pixel Dungeon" as the game this one is based on. Keep
  the original translators' wording and terms everywhere else.
- "Roguelike Dungeon" is the game's name: keep it in Latin letters in every language.
- `_text_` marks highlighted words (drawn in yellow); keep the underscores paired.
- `roguelike.revive.button`, `roguelike.heroes.unlock` and `roguelike.heroes.all` have a
  placeholder: `%d`, the price in Robux. Keep it, and keep "R$" (Roblox's sign for Robux) after
  it as it is.
- Then run the converter, which writes the modules the game reads, and the checks:
  `python tools/messages/convert.py ../spd-reference/core/src/main/assets assets/messages src/shared/spd/messages/properties src/lang`,
  then `bash scripts/check.sh`. If a translation brings a character no shipped text used before,
  the translations spec fails until the font is baked again (`bash tools/fonts/run.sh FontBaker`).

Lengths: a text that wraps has room for the longest of the original's translations of the same
key; "longest original" below gives it, in characters. One-line texts give the room in characters
at their text size (the pixel font is about 2.7 px a character at size 6, 3.6 at 8, 4.1 at 9).

## The original's texts, renamed

| Key | English | Where it is shown | What it means | Length |
| --- | --- | --- | --- | --- |
| `scenes.welcomescene.update_intro` | Roguelike Dungeon has been updated! | Welcome screen after the game was updated, first line of the message, text size 6, wraps at 300 px | Greeting after an update | one or two lines; longest original 46 |
| `scenes.welcomescene.update_msg` | It now brings v4.0 of Shattered Pixel Dungeon, the game it is based on: arguably that game's biggest update yet! There's a massive new quest, a bunch of new in-game art, 6 new enchantments, and plenty smaller changes and adjustments. | Welcome screen after an update, below the intro | What the update brought: the original's v4.0 | wraps; longest original 213 |
| `scenes.welcomescene.patch_intro` | Roguelike Dungeon has been patched! | Welcome screen after a small update, first line, size 6 | Greeting after a patch | one or two lines; longest original 61 |
| `scenes.welcomescene.what_msg` | It seems that your current saves are from a future version of Roguelike Dungeon! ... | Welcome screen when the saves come from a newer version | Warning: saves from a newer version may break | wraps; longest original 271 |
| `scenes.welcomescene.save_warning` | Roguelike Dungeon was interrupted while trying to save your game data recently. ... | Warning window over the welcome screen, size 6 | The last save was interrupted; the data should be fine | wraps; longest original 521 |
| `scenes.titlescene$changesbutton.desc` | Roguelike Dungeon is regularly updated with overhauls to existing game content, or entirely new content! ... | Update window from the title's Changes button (only when an update is offered; on Roblox none is) | What game updates bring | wraps; longest original 413 |
| `ui.updatenotification$wndupdate.desc` | (the same text as the previous key) | Update window from the update notice (not shown on Roblox) | What game updates bring | wraps; longest original 431 |
| `windows.wndranking$statstab.copy_seed_desc` | Would you like to use the dungeon seed from this ranking as a custom seed for a new game? ... | Rankings, a run's stats tab, the window after tapping the seed | Offer to reuse a run's seed; seeded games earn no badges; other versions make other dungeons | wraps; longest original 514 |
| `windows.wndvictorycongrats.thank_you` | Thank you so much for playing Roguelike Dungeon! | Congratulations window after the first win, size 6 | Thanks for playing | one or two lines; longest original 63 |
| `items.food.pasty.shattered_desc` | This large slice of vanilla cake has colorful sprinkles and green frosting. ... Happy birthday Shattered Pixel Dungeon! | Item description of the pasty, during the original's birthday week (August) | A birthday cake for Shattered Pixel Dungeon, which this game is based on (first released on August 5th 2014) | wraps; longest original 361 |

The full English of each is in `own.properties`.

## The port's own texts

| Key | English | Where it is shown | What it means | Length |
| --- | --- | --- | --- | --- |
| `roguelike.aboutscene.title` | Roguelike Dungeon | About screen, the first credits entry, title, size 8, in a 120-130 px column | The game's name | keep as is (the name); one line holds 33 characters |
| `roguelike.aboutscene.body` | Roblox port\nThe source is public under the _GPL-3_ licence | About screen, below that title, size 6, same column | This game is a Roblox port; its source is public under GPL-3 | two lines of up to 44 characters each |
| `roguelike.changesscene.intro` | Roguelike Dungeon is based on _Shattered Pixel Dungeon v4.0.3_ by Evan Debenham. The updates below are the history of Shattered Pixel Dungeon, written by its developer. | Changes screen, a notice above the change history, size 6, wraps | Whose history the list below is | wraps; up to about 250 |
| `roguelike.revive.button` | Revive - %d R$ | Game over screen, the button under New game and Menu while the hero's death waits, size 9, one line beside the ankh's icon; `%d` is the price in Robux | Buy a revive for this price: the hero rises where it fell | one line; keep the word short (about 14 characters), the price takes up to 6 more |
| `roguelike.heroes.unlock` | Unlock - %d R$ | Hero select screen, a locked hero's window, a red button under the unlock text, size 9, one line; `%d` is the price in Robux | Buy this hero for this price | one line; keep the word short (about 14 characters), the price takes up to 6 more |
| `roguelike.heroes.all` | All heroes - %d R$ | The same window, the button under it | Buy every locked hero at once for this price | one line; about 20 characters before the price |
| `roguelike.revive.revived` | You rise again, full of life! | The game log after a revive bought for Robux, size 6, wraps | The hero has come back to life at full health | one or two lines; about 40 |

## Shown as they are in every language (do not translate)

The original shows its Arabic support window in Arabic and English together, whatever the
language; this game does the same with its name in place of the original's.

| Key | Text | Where it is shown |
| --- | --- | --- |
| `roguelike.wndarabicwarn.title_ar` | Arabic: "Experimental Arabic support!" | Window after switching to Arabic, title |
| `roguelike.wndarabicwarn.body_ar` | Arabic: the warning, naming Roguelike Dungeon | Same window, first text |
| `roguelike.wndarabicwarn.body` | _Experimental Arabic Support!_ ... Roguelike Dungeon now supports Arabic! ... | Same window, English text below |

## Translations that name the original where English does not

- Greek (`el`): `scenes.heroselectscene.daily_desc` and `scenes.heroselectscene.daily_nowin` name
  "Shattered Pixel Dungeon" in the daily run's description. Add both keys to `own_el.properties`
  with the original's Greek text and this game's name.
- `items.artifacts.lloydsbeacon.desc_set` names "Pixel Dungeon" in English and nine translations:
  no generator of the original drops Lloyd's beacon (only the bosses' code refers to it), so the
  text is not seen in play. Left as it is.

## The revive texts (2026-12-02)

`roguelike.revive.button` and `roguelike.revive.revived` were added with the revive for Robux
(docs/DECISIONS.md D9) and translated into all 23 languages at once. The button's word is the
verb or noun the original's translators use for the ankh's resurrection (WndResurrect's title,
"Воскрешение", "Auferstehung", "復活"...), made into a short button label; the log line follows the
person the original uses for the player in each language (вы in Russian, Belarusian and Ukrainian,
vous in French, du in German...). Both are checked by `tests/spec/translations.spec.luau` with
the other own texts.

## The hero pass texts (2026-12-02)

`roguelike.heroes.unlock` and `roguelike.heroes.all` were added with the heroes sold as game
passes (docs/DECISIONS.md D10) and translated into all 23 languages at once: the usual short
"unlock" verb of each language and a plain "all heroes".

## The translations (2026-12-02)

All 23 languages have `own_<code>.properties`: the 10 texts that name the game and the port's
`roguelike.aboutscene.body` and `roguelike.changesscene.intro`, 12 keys each, and Greek also the
two daily-run keys above (278 in all). One agent wrote them together so every language says the
same thing. `roguelike.aboutscene.title` is left out everywhere: it is the name, and English gives
it. `tests/spec/translations.spec.luau` checks that each language reads its own text, not the
English, that texts which do not name the original do not name it in any language, and that the
highlight markers stay paired; the glyph test there covers the new characters (none needed a new
bake).

- Each text is the original's translation of the same key with only the English's change made, so
  terms, tone and person (du/Sie, tu/vous, ты/вы) stay the original translators'.
- Where a language's grammar would have to decline the name, the text says "the game Roguelike
  Dungeon" (Russian "Игра Roguelike Dungeon", Polish "Gra", Czech "Hra", Esperanto "La ludo"...).
- Chinese (both scripts) and Korean name the original by its translators' names for it
  (破碎的像素地牢, 破碎像素地城, 섀터드 픽셀 던전) where the text names the original;
  "Roguelike Dungeon" stays in Latin letters there as everywhere.
- `update_msg` is kept within the room the welcome screen gives it (233 characters, the English's
  length) in every language, and the cake's description within its longest original (361).
- Mistakes in the original's translations of these keys were fixed while they were rewritten:
  the seed note in Chinese, Japanese and Polish said seeded games do *not* appear at the bottom of
  the rankings; unpaired highlight markers (Dutch, Belarusian) and a missing paragraph break
  (Italian) in the same note; typos (German "größe", "Steuseln"; French "à été"; Czech
  "hodnocen í"; Vietnamese "dã chơi"; Greek "γεννέθλια"); and Belarusian, whose update text and
  thanks the original left in English.

## The texts the original's translators left out (2026-12-02, issue #188)

The original marks 15 of its 23 translations unfinished or unreviewed, and the language window
said so ("translation incomplete" for Russian). Measured against the 4,996 English keys of the
nine bundles: 7 languages lack keys outright (16 each, the Android backup window; Belarusian 18),
and every language keeps some keys with the English text unchanged. Each such text was looked at:
1,393 are translated into the own bundles, in a section of their own at the end of each file, and
355 stay as they are because the language writes them the same (names such as Tengu and
Yog-Dzewa, weapons such as katana, shared words such as French "Journal", the loanwords the
language's own bundle uses), listed in `tests/fixtures/translations_same_as_english.txt`. Texts
with no letters (DM-300, "...", "???") are the same in every language and are not listed.

| Language | Translated | Language | Translated |
| --- | --- | --- | --- |
| Belarusian (`be`) | 815 | Portuguese (`pt`) | 12 |
| Swedish (`sv`) | 212 | Russian (`ru`) | 12 |
| Greek (`el`) | 97 | Turkish (`tr`) | 9 |
| German (`de`) | 47 | Italian (`it`) | 6 |
| Korean (`ko`) | 47 | Indonesian (`in`) | 5 |
| Ukrainian (`uk`) | 47 | French (`fr`) | 2 |
| Spanish (`es`) | 44 | Dutch (`nl`), Hungarian (`hu`) | 1 each |
| Polish (`pl`) | 36 | the other 7 | 0 |

- The rules above hold: each term is the one the language's own bundle uses for the same item,
  monster or mechanic (looked up key by key), the person and formality are the bundle's for that
  place, placeholders and highlight markers are kept exactly.
- Where the bundle had no word for a term (Belarusian, whose bundle left most of the Cleric and
  the vault quest in English), one word was chosen and used in every text: Belarusian Priest
  "Жрэц", greater elemental "вышэйшы элементаль", the Cleric's spells "загавор", and the spell
  names in the talents the same as in the spells.
- Texts that name Shattered Pixel Dungeon (the Android backup window, not shown on Roblox) name it
  as their English does; the 10 texts this game renames keep their own translations above.
- With this, every language is complete, and the language window shows each one as complete
  (`Languages:status()`, docs/PORTING.md section 9). `tests/spec/translations.spec.luau` checks
  that every English key reads in every language, except the listed texts, and that a listed
  text still reads as the English. The new Belarusian quotation marks « » were baked into the
  font's Belarusian set.

## The language window (issue #194, 2026-12-02)

Since #188 every language is complete through this bundle, so two texts of the language window
are changed in all 23 languages, each written from the original translators' own sentence:

| Key | English | Why |
| --- | --- | --- |
| `windows.wndsettings$langstab.transifex` | Translated by volunteers through _Transifex_, completed for this game. | the volunteers' work stays credited; the texts this game filled in are said to be added, with no name (the owner: no credit to us) |
| `windows.wndsettings$langstab.completed` | This language has been fully translated. | "and reviewed" dropped: the added texts had no native review |
