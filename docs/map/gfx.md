# Map: Sprites, effects, particles, assets (images, fonts/text rendering, sounds, music)

Made on 2026-11-30 by reading Shattered Pixel Dungeon v4.0.3. A starting point for porting, not
a substitute for the Java source; where they disagree, the source wins.

Estimated Java lines needed for the sewers (floors 1-5): 12300

## How it works

Every on-screen object is a noosa Visual: a float x/y, scale, origin, angle, speed/acc/angularSpeed, and an 8-float colour transform (rm,gm,bm,am multiply plus ra,ga,ba,aa add). That transform is what hardlight, tint, alpha, brightness and invert all write to. Visual is extended by Image (a texture plus a frame rect), then MovieClip (Animation = fps, looped flag, frames taken from a TextureFilm grid, with an onComplete listener), then CharSprite and its subclasses.

CharSprite (892 lines) holds the idle/run/attack/operate/zap/die animations and the move/jump tweens. Its completion callbacks drive game logic: Char.onAttackComplete, onOperateComplete and onMotionComplete, a volatile isMoving flag plus notifyAll, and animCallback. It also has 14 State effects (burning, frozen, paralysed, invisible, etc.), each implemented as an emitter, tint block, halo or flare. Emote icons, the health bar, blood splashes, flash, and a drop shadow are drawn the same way: the sprite's own texture, black at 0.6 alpha, squashed to 1.2 x 0.25.

About 75 of the 90 sprite classes are pure data: a texture, new TextureFilm(texture, w, h), and 4-6 animations with an fps and frame list. They are created by reflection from Mob.spriteClass (130 references). Only around 15 have real behaviour; the stage-1 ones are Goo, Mimic, Piranha, Statue, Hero and Missile.

ItemSprite draws items.png through ItemSpriteSheet. That class is a 988-line static table: 512 slots of 16x16 with exact sub-rects (250 assignItemRect calls), plus an Icons sub-film of 8x8 tiles from item_icons.png (61 assignIconRect calls). ItemSprite handles heap drop arcs, glow pulsing and the landing sounds. MissileSprite extends it with a straight 240 px/s tween and spin speeds looked up per item class.

Effects are short-lived Visuals added to GameScene layers:
- Speck: 7x7 frames, 37 typed behaviours.
- Splash: shrinking pixel particles.
- Flare: an additive triangle fan with a gradient.
- Lightning: two rotated, stretched images, additive.
- Wound, Ripple, Surprise: scale and fade.
- FloatingText: a text block that stacks and fades, plus damage and hit-reason icons.
- BlobEmitter: emits on every visible cell of a gas.
- CellEmitter: places an emitter on a cell.
- MagicMissile: 718 lines of bolt types.
- Pushing: an Actor (VFX priority) that holds the turn loop until its tween ends.

Particles are Emitter.Factory singletons. They recycle pooled PixelParticles, and 19 factories ask for additive "light mode" blending.

There are two text paths:
- BitmapText uses the colour-marked 3x5 pixel_font.png (1024x8, baseline 6, tracking -1) for small numbers.
- RenderedText rasterises pixel_font.ttf through libGDX FreeType at size × defaultZoom device pixels, with a border of size/10 and no hinting, then scales it down by 1/zoom. Text is therefore sharper than game pixels. Per word, a regex switches to droid_sans.ttf for Hangul, CJK, kana and Arabic. RenderedTextBlock splits words on spaces, newlines, brackets and CJK boundaries, toggles highlight on '_' and '**', and wraps to maxWidth.

Audio is a Sample enum (libGDX Sound, with volume and a pitch that also changes speed, plus a delayed-play queue) and a Music enum. Music has a single player, looping play(), and playTracks(list, chances) which builds a random queue, refills it when a track ends, and supports fadeOut. Visual code draws from the same com.watabou.utils.Random stack as gameplay.

## Size

CODE:
- sprites/: 90 files, 10,714 lines. Biggest: ItemSpriteSheet 988, CharSprite 892, ItemSprite 418, FistSprite 307, VaultBossElementalSprite 273, ElementalSprite 260, GooSprite 223, CrystalWispSprite 203, HeroSprite 195, MissileSprite 187. The other ~80 mob sprites are 49-183 lines each, mostly data.
- effects/: 34 files, 5,207 lines. MagicMissile 718, Speck 563, FloatingText 511, BadgeBanner 218, CircleArc 199, Flare 184, EmoIcon 173, Lightning 166, Degradation 157, SpellSprite 155, Transmuting 154, Pushing 146, Splash 136, Swap 128 (dead code, 0 users); the rest 52-115 each.
- effects/particles/: 24 files, 1,929 lines, 57-130 each. WoolParticle has 0 users.
- Text: SPD-classes noosa/RenderedText 297, noosa/BitmapText 367, ui/RenderedTextBlock 310, messages/ArabicUtils 240, font code in utils/PlatformSupport (239 lines) and desktop/DesktopPlatformSupport (182 lines).
- Audio: noosa/audio/Music 330, noosa/audio/Sample 187.
- Assets.java: 350 lines (manifest).
- Engine base these depend on (SPD-classes/noosa): Visual 297, Image 193, MovieClip 146, TextureFilm 145, Group 325, Gizmo 101, Halo 80, PseudoPixel 48, particles/Emitter 192, PixelParticle 68, tweeners 304, Blending 51.

ASSETS (core/src/main/assets):
- sprites/: 78 PNG, 253 KB. Mostly palette PNGs with 4-167 colours. Hero sheets (warrior.png etc.) are 256x128 with 12x15 frames in 7 armour-tier rows of 15 px. items.png is 256x512 RGBA: 1,317 colours, 33 partial-alpha levels, at most 69 colours per 16x16 cell. Also item_icons.png 128x64 (8x8 tiles). RGBA sheets: swarm (407 colours), piranha, ghost, lotus.
- environment/: 28 PNG, 283 KB. tiles_<region>.png are 256x256 RGBA with 1,224-1,897 colours; tiles_sewers has 1,375 colours, at most 174 per 16x16 cell. terrain_features.png 256x256 has 2,351 colours. Also raised_terrain 128x128 (414 colours), water0-4 32x32 (4-bit), visual_grid, wall_blocking, occlusion_shadows, and 11 custom_tiles (sewer_boss 256x32, rat_king_room 128x16, weak_floor 128x16, ...).
- interfaces/: 21 PNG, 155 KB. icons 256x128 RGBA (3,790 colours, at most 215 per cell); banners 512x256 RGBA (1,270 colours, 250 alpha levels); chrome, status_pane, toolbar, menu_pane, menu_button, boss_hp, buffs, large_buffs, talent_icons, talent_button, hero_icons, radial_menu, badges, change_icons 128x1024, arcs1/2, shadow, locked_badge, surface.
- effects/: 6 PNG, 151 KB. effects.png 32x64, specks.png 128x8 (7x7 cells), spell_icons 128x16, text_icons 128x64 (7x8 cells), fireball-short 256x256 (47x47 frames) and fireball-tall 256x512 (61x61 frames), both RGBA with 6,405 and 9,370 colours.
- fonts/: pixel_font.png 1024x8 (4-bit) and pixel_font.ttf 65.7 KB (2048 upm, 935 codepoints: Basic Latin 95, Latin-1 96, Ext-A 128, Ext-B 9, Greek 75, Cyrillic 256, Latin Ext Additional 90, punctuation 37, other 149; no kern table). Outside core: desktop/src/main/assets/fonts/droid_sans.ttf, 4.26 MB, 34,820 codepoints (Hangul 11,172, CJK 20,902, Arabic 253).
- splashes/: 2.6 MB. 11 JPG at 800x450 (~27k colours each), plus title/ archs 1024x256, back_clusters 512x512, front_small 1024x512, mid_mixed 2048x1024 (palette PNGs, 100-129 colours).
- sounds/: 67 MP3, mono, 16-48 kHz. 62.9 s total, 581 KB. Longest is descend at 4.8 s.
- music/: 31 OGG Vorbis, 44.1 kHz stereo. 2,527.3 s (42.1 min) total, 18.0 MB. Longest is halls_boss at 139.8 s.
- All audio: 98 files, ~2,590 s (43.2 min).
- messages/: 216 .properties files (24 languages x 9 bundles), 19 MB. Distinct characters: en 88, ru 144, zh 2,415, zh-hant 2,384, ja 1,875, ko 1,102.
- gdx/: desktop cursors and textfield; not needed.

## What the sewers need

STAGE 1 NEEDS:

Sprites (~4,300 lines):
- CharSprite with all States.
- MobSprite.
- HeroSprite: warrior.png only, the 7 armour-tier rows, idle/run/die/attack/zap/operate/fly/read, avatar() for the status pane.
- ItemSprite with heap types, drop, glow and shadow.
- The full ItemSpriteSheet table, including Icons. Every item category can drop in the sewers, so generate all 512 slots.
- MissileSprite.
- DiscardedItemSprite.
- The sewer mob sprites: Rat, Albino, Snake, Gnoll, GnollExile, Swarm, Crab, HermitCrab, Slime, CausticSlime, Goo, Mimic (plus golden/crystal rows), Piranha, PhantomPiranha, Statue/ArmoredStatue, Wraith, Bee, Sheep (flock trap), RatKing (RatKingRoom on the Goo floor), Mirror (scroll of mirror image).

Effects (~4,760 of 5,207 lines): everything except BadgeBanner, Chains and Swap (Swap is dead code).
- Speck, Splash, Flare, Lightning, Pushing, CellEmitter.
- Wound, Ripple, Surprise, FloatingText (hit and miss icons may start reduced), BlobEmitter, EmoIcon, Effects.
- CheckedCell (searching), Identification, Enchanting, Degradation, Transmuting, SpellSprite.
- MagicMissile and Beam (wands drop in the sewers).
- Torch and Shield halos; Ice, Dark and Glow blocks.
- ShadowBox (window shadow), CircleArc (StatusPane), TargetedCell.
- BannerSprites (title logo, GAME_OVER, BOSS_SLAIN) and Fireball (title torches).

Particles (~1,610 lines): 20 of 24, everything except Wool (unused), SpectralWall, Sacrificial and Web.

Text (~1,650 lines):
- BitmapText with pixel_font.png.
- RenderedText, RenderedTextBlock (highlight markup, wrapping) and the Latin splitter.
- Baked pixel_font.ttf glyphs. English uses 88 distinct characters; Cyrillic/Greek/Vietnamese come free from the same font.

Audio:
- Sample: all 67 SFX (62.9 s total, which also matches the Assets.Sounds.all preload).
- Music: theme_1/theme_2 (title, rankings), sewers_1/2/3 via playTracks with chances, sewers_boss. That is 6 tracks, 346.8 s.

Images:
- warrior.png, items.png, item_icons.png and the 18 sewer mob sheets.
- tiles_sewers, water0, terrain_features, raised_terrain, visual_grid, wall_blocking, occlusion_shadows; custom_tiles sewer_boss, rat_king_room, weak_floor.
- effects.png, specks, spell_icons, text_icons, fireball-short/tall.
- interfaces: chrome, icons, status_pane, menu_pane, menu_button, toolbar, shadow, boss_hp, buffs, large_buffs, talent_icons, talent_button, hero_icons, banners.
- Title layers: archs, back_clusters, front_small, mid_mixed.
- splashes/sewers.jpg (interlevel) and splashes/warrior.jpg (hero select).

CAN WAIT:
- About 70 non-sewer mob and NPC sprite classes (~6,400 lines). The Ghost quest sprite is included in that.
- BadgeBanner, Chains; the Wool, SpectralWall, Sacrificial and Web particles.
- ArabicUtils, droid_sans.ttf and all CJK/Korean/Arabic text.
- Other classes' sheets and splashes; avatars, amulet, surface, badges, locked_badge, change_icons, radial_menu, arcs1/2 (Archs is unused).
- The other 4 tile sets and water1-4, the other custom tiles.
- 25 music tracks, including sewers_tense, which only plays during the Ghost quest or after taking the amulet.

## Suggested Luau design (advice; docs/PORTING.md and docs/DECISIONS.md win)

PURE DATA AND LOGIC (no Instances):

Spd/Gfx:
- Texture.lua: decodes a generated sheet module into {w, h, fmt, pal: buffer RGBA8, idx: buffer u8} and lazily expands to RGBA8.
- Film.lua: TextureFilm as integer pixel rects {x, y, w, h} by frame id.
- Visual.lua / Image.lua / MovieClip.lua / Group.lua / Tweeners.lua: a straight port of the noosa scene graph, keeping float x/y, origin, scale, angle, speed/acc, the rm..aa colour transform and the exact MovieClip stepping.
- Emitter.lua / PixelParticle.lua: per-constructor pools replace Group.recycle.
- Blitter.lua: the only hot loop, writing into a canvas buffer with buffer.readu32/writeu32.
  - Fast path for axis-aligned 1:1 blits with flipX.
  - Palette path: apply the Visual colour transform to the ≤256-entry palette once per draw, then copy indices. This makes flash/hardlight/tint/alpha fades and the black 0.6-alpha shadow nearly free.
  - Scaled/rotated nearest-neighbour path for missiles, specks, lightning, falls, ripples and emotes.
  - Additive blend mode, plus a triangle-fan fill for Flare.

Spd/Sprites:
- CharSprite.lua, MobSprite.lua, HeroSprite.lua, ItemSprite.lua, MissileSprite.lua (hand-ported).
- SpriteDefs.lua: generated from the ~75 data-only Java sprite classes by a parser script. It reads texture(...), new TextureFilm(texture, W, H) and new Animation(fps, loop).frames(film, ...) into {sheet, fw, fh, anims = {idle = {fps, loop, frames}, ...}, blood}.
- Behaviour subclasses (Goo, Mimic, Statue, Piranha, RatKing...) are small Luau modules that extend a def.
- Registry.lua maps the spriteClass name to a constructor, replacing reflection.
- ItemSpriteSheet.lua is generated from the Java: constants plus a rect table plus the Icons table.

Spd/Effects and Spd/Effects/Particles: one module per Java file. A factory is a table {emit = function(emitter, index, x, y), lightMode = bool}. Callbacks that gameplay waits on (motion, attack, operate, Pushing, Lightning, MagicMissile, Missile) are plain Luau functions. The core's turn loop resumes its coroutine from them. Add a 'headless' flag that fires them immediately, for tests and fast-forward.

Spd/Text:
- BitmapFont.lua: pixel_font.png, colour-marked, LATIN_FULL.
- GlyphAtlas.lua: baked pixel_font.ttf.
- TextBlock.lua: RenderedTextBlock layout, '_' and '**' highlight, maxWidth wrapping, alignment.
- FloatingText.lua.

ASSET PIPELINE (offline Python with Pillow and fontTools; outputs committed as generated .luau):

png2luau.py, per PNG:
- Index 0 is transparent (any pixel with A = 0). Palette entries keep their partial alpha: items.png has 33 alpha levels, banners 250.
- At most 255 colours in the sheet: format 'idx8', one shared palette. This covers warrior (108) and all sewer mob sheets (4-167).
- More than 255 colours but at most 255 per film cell: format 'idx8cell', one palette per cell. Measured: items.png 1,317 colours but at most 69 per 16x16 cell; tiles_sewers 1,375 but at most 174; terrain_features 2,351 but at most 143; icons 3,790 but at most 215; raised_terrain at most 54; swarm at most 47.
- Otherwise: 'rgba8'. This covers fireball frames (641 colours per 47x47 frame) and banners title frames (660-727 colours).
- Encode the bytes as base64 in a long-bracket string and decode once at require time into a buffer.
- Expected size: about 1.4x the raw indices. items.png is about 180 KB of source for 128 KB of indices.
- Title layers (mid_mixed 2048x1024, 128 colours) stay idx8: 2 MB indexed versus 8 MB as RGBA.

Splashes: sewers.jpg and warrior.jpg (800x450, ~27k colours). Either quantise offline to 256 colours (360 KB each), or keep them out of the software path: upload them as Roblox image assets and show them in an ImageLabel behind the canvas. They are static, full-screen backgrounds.

Do not rely on uploading the sprite PNGs and reading them back with AssetService:CreateEditableImageAsync:ReadPixelsBuffer, unless a test proves byte-exact pixels and alpha. Converting to Luau data keeps every sprite deterministic, works without asset permissions, and works in tests.

FONT BAKING (font2luau.py):
- Rasterise pixel_font.ttf with Pillow's FreeType backend, unhinted, at the exact device sizes the port uses: size × uiZoom for sizes {5, 6, 7, 8, 9, 12} and the zoom levels you support.
- Bake fill and a size/10 black border as two 4-bit alpha planes.
- Store metrics: xadvance (with spaceX = -border), bearing, line height = round(size*0.75). The font has no kern table.
- Bake only the characters the shipped languages use: en 88; ru 144; all Latin/Cyrillic about 935 codepoints.
- For CJK later, bake only the characters in that language's bundles: zh 2,415, ja 1,875, ko 1,102. Bake them from droid_sans and draw them through the same atlas code. Roblox cannot load custom TTFs, and TextLabel fonts would not match.
- Draw text into a UI canvas at device or zoom resolution, not at 1x game pixels.

AUDIO (the only Instance-touching module, behind an interface):
- AudioIds.lua is generated: an Assets path maps to an rbxassetid.
- Sample.lua keeps a pool of Sound instances per id under SoundService. Volume = global × volume; PlaybackSpeed = pitch, which matches libGDX, where pitch also changes speed. Pan is ignored. playDelayed is a timer list ticked from the frame loop. Preload with ContentProvider:PreloadAsync on the title screen.
- Music.lua is a faithful state-machine port. One Sound per track, Looped for play(track, true); the Ended event runs playNextTrack; the queue is built from chances with the VFX/UI RNG; fadeOut is a manual volume ramp on Game.elapsed; the rotated-list 'same list' check is kept.

UPLOADS:
- Upload the 98 audio files (67 MP3 SFX and 31 OGG tracks, ~43.2 min, 18.6 MB) to the same owner (user or group) as the experience, because audio is private to its owner by default. Use the Open Cloud Assets API from a script and write the returned IDs into AudioIds.lua.
- Stage 1 is 73 uploads (all SFX plus 6 tracks, 409.7 s total).
- As far as I know, the limits are about 100 audio uploads per 30 days for ID-verified creators (10 for others), up to 7 minutes and about 20 MB per file. Every track fits; the longest is 139.8 s. Check these limits before uploading.
- If the upload quota is tight, pack the 67 SFX into one or two 'audio sprite' files with gaps. Play each slice with Sound.PlaybackRegionsEnabled and PlaybackRegion (start/end per SFX in a generated table).

## What can be done in parallel

Can start right away, with no engine dependency:
- Asset tooling, about 4 scripts: png2luau, font baker, sprite-def extractor, audio uploader plus ID manifest. One agent.
- ItemSpriteSheet generation. Mechanical; one agent or part of the tooling work.

Once Visual, Image, MovieClip, TextureFilm, Group, Emitter, PixelParticle and the Blitter interface exist, these are independent leaf work:
- Particles: 24 files, 1,929 lines, 57-130 lines each. Each is a factory plus a reset/update curve with no cross-dependencies. Two agents, about 12 files each.
- Mob sprites: 90 files, 10,714 lines. About 75 are pure data and can be generated, then checked by eye against the sheets. The ~15 behavioural ones split cleanly by region:
  - sewers ~20 files, ~1,490 lines, stage 1
  - prison ~12
  - caves ~15, including Crystal*, Gnoll* and Fungal*
  - city ~12
  - halls ~10, including the Yog fists
  - vault and misc ~15
  One agent per region.
- Effects: 34 files. Simple leaves, about 20 files under 160 lines each: Wound, Ripple, Surprise, CheckedCell, IceBlock, DarkBlock, GlowBlock, ShadowBox, Halos, SpellSprite, BannerSprites, Fireball, Effects, Identification, Enchanting, Degradation, Transmuting, Beam, Chains, CircleArc, TargetedCell. Four larger, coupled ones: Speck (563), MagicMissile (718, needs the particles), FloatingText (511, needs TextBlock), Pushing (needs the actor loop). Two or three agents.
- Audio (Sample and Music, 517 lines). Independent of graphics; one agent.
- Text baking and TextBlock layout (~1,000 lines plus tooling). One agent.

Keep a single owner for CharSprite, MobSprite and HeroSprite and the Blitter contract. Every other piece calls into them, and their callbacks are coupled to the turn loop.

## Suggested port order

- 1. Tooling first (independent of game code): png2luau.py (idx8 / idx8cell / rgba8 per sheet, base64 to buffer), sprite-def extractor from the Java sprite classes, ItemSpriteSheet generator, font2luau.py (pixel_font.ttf baked at the chosen sizes, plus pixel_font.png), audio upload script that writes AudioIds.lua.
- 2. Engine visuals: Visual, Image, Gizmo/Group (with recycle pools), MovieClip with Animation, TextureFilm, the tweeners (Pos/Alpha/Scale/Delayer). The Blitter: palette tint, flipX, shadow pass, scale and rotation, additive blending. Plus the canvas flush to EditableImage, which is owned by the renderer subsystem.
- 3. Text: BitmapText (pixel_font.png), GlyphAtlas plus RenderedText measuring, RenderedTextBlock layout and highlight markup. Needed early by every HUD and window.
- 4. ItemSpriteSheet data, then ItemSprite: icons for inventory, quickslot and heaps; drop, glow and shadow.
- 5. CharSprite core (place, move, attack, operate, zap, die, jump, flash, turnTo) with its callbacks wired into the actor loop; MobSprite; HeroSprite (warrior tiers, avatar).
- 6. Emitter, PixelParticle, Speck, Splash, CellEmitter, BlobEmitter, then the CharSprite State visuals (burning, chilled, frozen, invisible, levitating, marked, healing, shielded, illuminated, glowing, aura), with the particles they need.
- 7. Sewer mob sprites: generated defs for Rat, Albino, Snake, Gnoll, GnollExile, Swarm, Crab, HermitCrab, Slime, CausticSlime, Wraith, Bee, Sheep, Statue, Piranha; hand-ported GooSprite, MimicSprite, PhantomPiranhaSprite, RatKingSprite, MirrorSprite.
- 8. Combat and feedback effects: FloatingText (icons and stacking), Wound, Surprise, Ripple, EmoIcon, Pushing (actor), MissileSprite, Flare, Lightning, MagicMissile and Beam with their particles, SpellSprite, CheckedCell (search), Identification, Enchanting, Degradation, Transmuting, halos and blocks.
- 9. Audio: Sample (pooling, pitch, delayed play), then Music (play, playTracks, fadeOut), hooked to scene changes and the sewer levels' playLevelMusic.
- 10. Title, interlevel and death visuals: TitleBackground layers, Fireball torches, BannerSprites (logo, GAME_OVER, BOSS_SLAIN), the interlevel splash, ShadowBox.
- 11. Later stages: the remaining ~70 sprite classes by region, BadgeBanner, Chains, the remaining particles, the other region tiles and music, CJK/Arabic glyph baking and ArabicUtils.

## Java constructs that need care

- Deep inheritance chain Gizmo > Visual > Image > MovieClip > CharSprite > MobSprite > RatSprite (6 levels); ItemSprite > MissileSprite; Group > Emitter > BlobEmitter; Component > RenderedTextBlock > FloatingText. Use Luau metatable classes with explicit super calls; update/draw/onComplete overrides are everywhere.
- Reflection: Mob.sprite() returns Reflection.newInstance(spriteClass) (130 spriteClass references); Group.recycle(Class) pools particles and effects by class (emitter.recycle(GooParticle.class)). Replace with a name-to-constructor registry and per-class pools keyed by the constructor table.
- Anonymous and inner classes: every particle has a static anonymous Emitter.Factory (FACTORY, UP, BURST...); MobSprite's death fade is an anonymous AlphaTweener overriding onComplete; MobSprite.fall uses an anonymous ScaleTweener overriding updateValues; Callback lambdas for animation and tween ends; EmoIcon.Sleep/Alert/Investigate/Lost and GooSprite.GooParticle are nested classes. Port factories as tables {emit=function, lightMode=bool}.
- Static init blocks: ItemSpriteSheet has 250 assignItemRect and 61 assignIconRect calls inside static{} blocks, some in for-loops over slot ranges. MissileSprite fills a static HashMap<Class,Integer> of spin speeds. Generate these as plain Luau tables.
- Class-keyed lookup with isAssignableFrom: MissileSprite loops over ANGULAR_SPEEDS.keySet() and takes the first assignable class. HashMap iteration order would decide the result if two keys matched; today none overlap, but keep an explicit ordered list.
- Enums: CharSprite.State (14 values) is collected into HashSet<State> stateAdditions/stateRemovals and processed in HashSet iteration order, which depends on identity hash and is nondeterministic but visual only. Also Effects.Type, BannerSprites.Type, Sample/Music as singleton enums.
- Threads: the actor thread and render thread share sprites. CharSprite attack/operate/zap/onComplete are synchronized; isMoving is volatile with notifyAll() when motion completes; FloatingText.show goes through Game.runOnRenderThread; RenderedText.measure throws if called from the actor thread. Luau is single-threaded, so this becomes coroutine/continuation handoff: logic must yield until onAttackComplete, onOperateComplete or onMotionComplete fire.
- Visuals in the turn order: Pushing is an Actor (VFX_PRIO+10) whose act() returns false until its Effect tween calls next(). Lightning, MagicMissile and MissileSprite call gameplay callbacks when their animation ends.
- Float maths: all Visual and tween maths is float32 (Game.elapsed); Luau uses doubles. Visual only, but frame-timer loops (while frameTimer > delay) and alpha thresholds can differ by one frame.
- Integer division and casts: worldToCamera uses cell / width and cell % width (use // and %); bloodBurstA uses (int)Math.min(9*Math.sqrt(damage/HT), 9); MovieClip.Animation.clone uses Math.round(1/delay).
- ARGB colours are signed Java ints (0xFFBB0000 is negative). Visual.hardlight(int) does (color >> 16)/255f with no mask, so it relies on callers passing RGB only. tint(int) takes alpha from the top byte. In Luau use bit32 with explicit masks and reproduce the unmasked shift where it matters.
- Blend modes: normal (SRC_ALPHA, ONE_MINUS_SRC_ALPHA) and light/additive (SRC_ALPHA, ONE). The additive mode is requested by 19 factory/effect files (Emitter.lightMode, Flare, Lightning).
- GL-dependent visuals the software renderer must emulate: the shadow pass (same texture, colour transform 0,0,0,am*0.6, matrix scaled by shadowWidth/Height), Flare's triangle fan with a generated gradient texture, Halo's generated 257x257 circle texture, Lightning and Missile rotation plus non-uniform scale, PixelParticle (PseudoPixel) with fractional size and origin 0.5.
- Random: emitters, Speck, Lightning jitter, EmoIcon scale, CharSprite.link (turnTo with Random.Int) and Music.playTracks all use the global com.watabou.utils.Random stack. That stack is also used for seeded level generation (pushGenerator(seed)). Give VFX their own RNG in the port.
- HashMap ordering: FloatingText hit and miss reason maps (HashMap<Integer,Float>) are sorted with a comparator; ties fall back to HashMap key order (ascending small ints). Splash.FACTORIES is a HashMap keyed by colour. Speck factories and FloatingText stacks use SparseArray.
- Generics: Class<? extends Item>, Class<? extends CharSprite>, ArrayList<Emitter>; synchronized(State.class) and synchronized(EmoIcon.class) blocks.
- Bundle and save: sprites are not serialised. The sprite is rebuilt from the restored Char (link() and updateSpriteState()), so no class-name save issue lives here. The item image index comes from Item.image() at runtime.
- libGDX FreeType text: fonts are generated incrementally per (size, border, flip) key into a PixmapPacker page of 256/512/1024 (doubled for CJK). Text is laid out by libGDX GlyphLayout, which must be re-implemented: xadvance, glyph offsets, fullwidth last-glyph fix, height = round(size*0.75).

## Risks

- Render resolution: SPD draws the world at camera zoom (2-5 device px per game px), aligns positions to 1/zoom, and uses fractional particle sizes, rotation and scaling. Text is rendered at device resolution (a size-6 text has cap height of about 4.4 game px). A 1:1 game-pixel EditableImage will look much coarser, and text will be unreadable. EditableImage is capped at 1024x1024 and Luau fill rate is limited, so a 2-3x world canvas is costly. Plan a high-resolution UI/text canvas, or a 2x world canvas split into tiles, and settle it with the renderer subsystem early.
- Colour counts: 8 sheets exceed 256 colours (items 1,317, tiles_sewers 1,375, terrain_features 2,351, icons 3,790, banners 1,270, raised_terrain 414, swarm 407, fireball 6,405), so a single global u8 palette is impossible. Use per-cell palettes (max per 16x16 cell measured at 47-215) or RGBA8. Partial alpha must be kept (items has 33 levels, banners 250); collapsing it to 1-bit visibly breaks glows, shadows and the title.
- Game logic waits on visuals: attack, operate and zap resolve in CharSprite.onComplete; movement ends via onMotionComplete and isMoving; jump, Pushing (an Actor), MissileSprite, Lightning and MagicMissile end through callbacks. If a callback is dropped, or the sprite is off-screen or paused (the PARALYSED path), the turn loop stalls or desyncs. Provide a headless or instant mode and port the paused/finished edge case in CharSprite.update.
- Text fidelity: libGDX FreeType is used with no hinting, a border of size/10 (a transparent border when unbordered, to keep spacing), spaceX = -border, renderCount 3 under 20 px, and a y correction of round(height - renderedHeight). 282 of the 935 glyphs are anti-aliased off-grid outlines. The offline rasteriser must match these, or line widths, wrapping and window sizes shift. Window layouts depend on measured text width.
- Roblox cannot use custom TTFs, so all text is baked bitmaps. CJK needs 1,100-2,400 glyphs per language per size; bake only the characters the bundles use. Arabic needs ArabicUtils shaping, RTL and the two-pass render.
- Audio logistics: 98 uploads in total (73 for stage 1) count against the monthly audio upload quota (about 100 per 30 days for ID-verified creators, as far as I know). Uploads go through moderation, so expect delays and possible false flags. Assets are private to their owner, so upload under the experience's owner. If needed, pack SFX into audio sprites with PlaybackRegion, then test the timing accuracy of short SFX such as click (0.10 s) and step (0.18 s).
- Licence: the code and assets (art, music by the SPD team) are GPL-3.0. Publishing a Roblox port means the Luau source has to be available under GPL-3. The owner must decide this before publishing.
- Shared RNG: in Java, visual effects draw from the same Random stack as gameplay. Effects created while a seeded generator is pushed (level generation or seeded item rolls) would shift seeds if ported naively, and Luau frame rates differ. Use a separate VFX RNG in the port.
- Memory and performance: decoding everything to RGBA8 is wasteful (mid_mixed title layer is 8 MB, items 512 KB, banners 512 KB). Keep sheets indexed and expand only the cells in use. Per-pixel tinting in Luau is slow; apply the colour transform to the palette instead.
- Frame-rate-dependent animation: MovieClip uses while(frameTimer > delay) and float elapsed. Looped onComplete fires once per loop (GooSprite pump, ItemSprite glow). With variable Roblox frame dt, cap elapsed the way Game does, or skipped frames will fire several callbacks in one update.
- Nondeterministic orders in Java: CharSprite.State HashSet iteration, FloatingText reason-map ties, and the class-keyed MissileSprite lookup. These are visual-only, but they need explicit stable orders in Luau so tests are reproducible.

## Key classes

- **CharSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/CharSprite.java`, 892 lines, sewers): Base MovieClip for every character. Holds the idle/run/attack/operate/zap/die animations, move (PosTweener at 0.1 s per cell) and jump tweens, and worldToCamera placement (cell centre, raised 6/16 tile). Its completion callbacks drive logic: onAttackComplete, onOperateComplete, onMotionComplete, isMoving plus notifyAll. Also handles 14 State visuals, emotes, flash, bloodBurst, floating status text and the black 0.6-alpha squashed shadow pass. Needs: MovieClip, Visual, Tweener/PosTweener/AlphaTweener, Emitter, Speck, FlameParticle, SnowParticle, ShadowParticle, IceBlock/DarkBlock/GlowBlock, TorchHalo/ShieldHalo, Flare, EmoIcon, FloatingText, Splash, CharHealthIndicator (ui), GameScene (emitter layers, ripple, sortMobSprites), DungeonTilemap.SIZE, Char/Dungeon.level.
- **MobSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/MobSprite.java`, 84 lines, sewers): Mob base. Shows sleep from Mob.state, fades a dead body out over 3 s, and does the fall-into-chasm animation (spin at 720 deg/s while scaling to 0). Needs: CharSprite, AlphaTweener, ScaleTweener, Mob.
- **HeroSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/HeroSprite.java`, 195 lines, sewers): Hero sprite: 12x15 frames on warrior.png. The armour tier selects a 15 px row (sub-film via tiers()). Animations: idle, run at 20 fps, die, attack, operate, fly, read. Pans the camera to follow; avatar() supplies the status pane portrait; blood is suppressed. Needs: CharSprite, TextureFilm, Camera.panFollow, Hero/HeroClass.spritesheet, TextureCache.
- **ItemSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/ItemSprite.java`, 418 lines, sewers): Sprite for heaps, item icons and missiles, sourced from items.png. Handles heap types (chest, tomb, bones), the drop arc with landing sounds chosen by terrain, the Glowing colour pulse, the item emitter, the shadow pass, and pick() for pixel colour lookup. Needs: MovieClip, ItemSpriteSheet, Heap/Item, CellEmitter, Speck, Sample, GameScene.ripple, Terrain.
- **ItemSpriteSheet** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/ItemSpriteSheet.java`, 988 lines, sewers): Static index table for 512 slots of 16x16 in items.png. Each slot has an exact sub-rect (250 assignItemRect calls in static blocks, some inside loops). Nested Icons class maps 8x8 rune/potion/scroll/ring markers in item_icons.png (61 assignIconRect calls). Pure data, best generated mechanically. Needs: TextureFilm, Assets.
- **MissileSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/MissileSprite.java`, 187 lines, sewers): Thrown-item flight: straight PosTweener at 240 px/s (x3 for darts fired with a crossbow, x1.5 for some projectiles). Angle derived from direction, spin 0/90/720/1440/2160 deg/s from a static HashMap keyed by class and matched with isAssignableFrom. Completion callback resolves the throw. Needs: ItemSprite, PosTweener, DungeonTilemap.raisedTileCenterToWorld, Item classes.
- **GooSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/GooSprite.java`, 223 lines, sewers): Floor-5 boss sprite, 20x14 frames. Pump and pumpAttack animations. The warning emitters are placed on every cell in field of view within warnDist, checked with Ballistica in both directions. Black GooParticle spray below half HP; the CHARGEUP sound is pitched by distance. Needs: MobSprite, CellEmitter, ElmoParticle, PixelParticle.Shrinking, Ballistica, Sample.
- **MimicSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/MimicSprite.java`, 154 lines, sewers): Mimic and Golden/Crystal/Ebony variants from rows of mimic.png, with a hidden (chest) state versus a revealed state. Needs: MobSprite, Mimic.
- **RatSprite (template for the sewer mob sprites)** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/RatSprite.java`, 50 lines, sewers): The pure-data pattern: texture, 16x15 film, idle/run/attack/die frame lists with fps. Stage 1 needs about 20 of these (1,490 lines): Rat, Albino, Snake, Gnoll, GnollExile, Swarm, Crab, HermitCrab, Slime, CausticSlime, Piranha, PhantomPiranha (110), Statue, Wraith, Bee, Sheep, RatKing (93), Mirror (uses the hero sheet), Goo, Mimic. Variants share one sheet by row offset (Albino uses frames 16-30 of rat.png). Needs: MobSprite, TextureFilm.
- **Speck** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Speck.java`, 563 lines, sewers): The 7x7 symbol particle from specks.png. 16 base frames plus 21 derived types: gases TOXIC/CONFUSION/STENCH, COIN, HEALING, STAR, LIGHT, WOOL, ROCK, BUBBLE, STEAM, JET, etc. Per-type motion, rotation, scale and alpha curves, and a cached factory per type, some with lightMode. Used by 123 files. Needs: Image, TextureFilm, Emitter.Factory, ColorMath, Random.
- **Splash** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Splash.java`, 136 lines, sewers): Coloured burst of shrinking 4 px PixelParticles in a cone (40-80 px/s, gravity 100). Used for blood, slime and barrels, with factories cached by colour. Needs: Emitter, PixelParticle.Shrinking, GameScene.emitter, DungeonTilemap.
- **Flare** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Flare.java`, 184 lines, sewers): Additive n-ray star: a triangle fan textured with a generated 5-stop gradient, rotating and scaling in then out. Used for level-up, the CharSprite AURA state and many item effects. Needs: Visual, TextureCache.createGradient, Blending light mode, CharSprite.
- **Lightning** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Lightning.java`, 166 lines, sewers): 0.3 s additive bolt. Each arc is two rotated and x-stretched copies of effects.png LIGHTNING with a jittered midpoint; callback on finish. Used by the shocking trap and Wand of Lightning. Needs: Group, Image, Effects, Blending light mode, Random.
- **Pushing** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Pushing.java`, 146 lines, sewers): Knockback and displacement visual implemented as an Actor at VFX_PRIO+10. Its 0.15 s decelerating Effect holds the actor loop until it calls next(). This is a gameplay-timing dependency. Needs: Actor, CharSprite.worldToCamera, Camera, GameScene.sortMobSprites.
- **CellEmitter** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/CellEmitter.java`, 70 lines, sewers): Helpers that position an Emitter from GameScene's pools over a cell: get, center, bottom, floor. 101 users. Needs: Emitter, GameScene.emitter/floorEmitter, DungeonTilemap.
- **FloatingText** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/FloatingText.java`, 511 lines, sewers): Rising, fading combat and status text (size 9, 1 s, rises 16 px) with optional 7x8 icons from text_icons.png. Texts stacked per cell key are nudged up. getHitReasonIcon/getMissReasonIcon unwind accuracy/evasion modifiers through a HashMap sorted by a comparator; ties keep HashMap order. Needs: RenderedTextBlock, Image, TextureFilm, GameScene.status, many buff/item classes for reason icons.
- **BlobEmitter** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/BlobEmitter.java`, 74 lines, sewers): Emits a gas or fire particle on every cell of a blob's area that is visible (or mapped/visited when alwaysVisible). Visual half of toxic, confusion and fire blobs. Needs: Emitter, Blob, Dungeon.level.heroFOV.
- **EmoIcon** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/EmoIcon.java`, 173 lines, sewers): Pulsing Sleep, Alert, Investigate and Lost icons from interfaces/icons.png above a sprite. Needs: Image, Icons (ui), CharSprite, GameScene.add.
- **Wound / Surprise / Ripple** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Wound.java`, 259 lines, sewers): Three tiny scale-and-fade images from effects.png: Wound (98, red slash on hit), Surprise (98, '!' on a surprise attack), Ripple (63, water ring on steps, item drops and sewer sinks). Needs: Image, Effects, Group.recycle, DungeonTilemap.
- **MagicMissile** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/MagicMissile.java`, 718 lines, sewers): Wand and spell bolt: an emitter flying at 200 px/s with 18 bolt types and cone variants, each binding a particle factory. Needed for every wand that can drop in the sewers. Needs: Emitter, FlameParticle, CorrosionParticle, LeafParticle, PoisonParticle, PurpleParticle, RainbowParticle, EarthParticle, ElmoParticle, ShadowParticle, BloodParticle, Speck.
- **SpellSprite** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/SpellSprite.java`, 155 lines, sewers): Big icon that pops above the hero (spell_icons.png) for FOOD, MAP, CHARGE, BERSERK, ANKH, HASTE, VISION, PURITY. Needs: Image, CharSprite.
- **Effects** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Effects.java`, 74 lines, sewers): Named sub-rects of effects.png: RIPPLE, LIGHTNING, WOUND, EXCLAMATION, CHAIN, DEATH_RAY, LIGHT_RAY, HEALTH_RAY, etc. Needs: Image.
- **CheckedCell / Identification / Enchanting / Degradation / Transmuting** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Identification.java`, 600 lines, sewers): Item and search feedback: CheckedCell 69 (searched or mapped cell flash), Identification 105, Enchanting 115, Degradation 157, Transmuting 154. Pixel-pattern and fading item-icon effects for the identify, upgrade, transmute and enchant scrolls and stones. Needs: Image, Group, ItemSprite, PixelParticle.
- **BannerSprites + Fireball** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/BannerSprites.java`, 123 lines, sewers): Fixed rects of banners.png: title logo plus glow (portrait and landscape), BOSS_SLAIN, GAME_OVER. Fireball (61 lines) is the 24-frame title torch from fireball-short/tall.png. Needs: Image, MovieClip, TitleScene, GameScene.
- **ShieldHalo / TorchHalo / IceBlock / DarkBlock / GlowBlock** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/ShieldHalo.java`, 351 lines, sewers): CharSprite state visuals. The halos (80 and 73 lines) draw a procedurally generated 257x257 radial texture (noosa/Halo). The blocks (73, 61, 64 lines) tint the target sprite for frozen, darkened and glowing. Needs: Halo (SPD-classes), Gizmo, CharSprite.
- **FlameParticle (particle template)** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/FlameParticle.java`, 67 lines, sewers): Typical particle: a PixelParticle subclass with a static Emitter.Factory (lightMode true), reset(x, y) with speed, acc, lifespan and colour or size curves. Stage 1 needs 20 of the 24 particle files (~1,611 lines): Flame, Elmo, Snow, Shadow, Poison, Corrosion, Spark, Leaf, Blast, Smoke, Earth, Energy, Purple, Rainbow, Blood, Flow, Shaft, Wind, Pitfall, Challenge. Needs: PixelParticle, Emitter.Factory, ColorMath, Random.
- **Emitter** (`SPD-classes/src/main/java/com/watabou/noosa/particles/Emitter.java`, 192 lines, sewers): Particle Group. Either pours at an interval or bursts N; positioned on a rect or a target Visual; autoKill when empty; random start delay; lightMode means additive blending (SRC_ALPHA, ONE). Needs: Group, Visual, Random, Blending.
- **MovieClip + TextureFilm** (`SPD-classes/src/main/java/com/watabou/noosa/MovieClip.java`, 291 lines, sewers): Frame animation: delay = 1/fps, while(frameTimer > delay) stepping, onComplete fired at the end of every loop. TextureFilm (145 lines) slices a texture into a row-major grid of frame ids or holds explicit rects. Needs: Image, Visual, Game.elapsed.
- **Visual** (`SPD-classes/src/main/java/com/watabou/noosa/Visual.java`, 297 lines, sewers): Transform (x, y, origin, scale, angle) and motion (speed, acc, angularSpeed) integrated per frame. 8-float colour transform with hardlight, tint, color, lightness, alpha and invert. Defines the blit contract the software renderer must honour. Needs: Gizmo, Camera.
- **RenderedText** (`SPD-classes/src/main/java/com/watabou/noosa/RenderedText.java`, 297 lines, sewers): One word of FreeType text at device resolution: font chosen per string, width from GlyphLayout with a fullwidth last-glyph fix, height = round(size*0.75), y-offset correction, optional two-pass black underlay (Arabic). Needs: PlatformSupport.getFont, libGDX BitmapFont/FreeType.
- **BitmapText** (`SPD-classes/src/main/java/com/watabou/noosa/BitmapText.java`, 367 lines, sewers): Colour-marked bitmap font (pixel_font.png, LATIN_FULL charset, baseline 6, tracking -1) used by 25 files for small numbers: quickslot and inventory counts, item level labels, buff counters, journal. Needs: Visual, SmartTexture.
- **RenderedTextBlock** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/RenderedTextBlock.java`, 310 lines, sewers): Multi-word layout: tokenises via splitforTextBlock, toggles highlight on '_' and '**' (Window.TITLE_COLOR), hardlights per word, wraps to maxWidth, aligns left/center/right, detects RTL. Created by PixelScene.renderTextBlock(text, size) at size*zoom, zoomed by 1/zoom. Sizes in code: 6 (72 calls), 9 (27), 7 (10), 5, 8, 12. Needs: RenderedText, PlatformSupport.splitforTextBlock, ArabicUtils, Component (ui).
- **DesktopPlatformSupport (font part)** (`desktop/src/main/java/com/shatteredpixel/shatteredpixeldungeon/desktop/DesktopPlatformSupport.java`, 182 lines, sewers): Picks pixel_font.ttf for Latin, Cyrillic and Greek, or droid_sans.ttf when a word matches Hangul, CJK, kana, fullwidth or Arabic. Holds the word-splitting regexes. With PlatformSupport.getFont (239 lines) it sets the FreeType parameters: border size/10 (clear when no border), spaceX = -border, no hinting, renderCount 3 under 20 px, incremental glyph packing, missing glyph '�'. Needs: libGDX FreeTypeFontGenerator, PixmapPacker.
- **Sample** (`SPD-classes/src/main/java/com/watabou/noosa/audio/Sample.java`, 187 lines, sewers): Sound effects: play(id, volume, pitch) with overlapping instances (pitch also changes speed), playDelayed queue ticked in update(), global volume and enable, queued preload of Assets.Sounds.all. Needs: libGDX Sound, Game.elapsed.
- **Music** (`SPD-classes/src/main/java/com/watabou/noosa/audio/Music.java`, 330 lines, sewers): Single music player. play(track, loop); playTracks(list, chances, shuffle) builds a queue with Random.Float() < chance and refills it on completion. A rotated list counts as the same list; fadeOut(duration, callback); pause, resume, enable. Needs: libGDX Music, Random, Game.elapsed.
- **Assets** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/Assets.java`, 350 lines, sewers): Manifest of every texture, splash, sound (67, plus the all[] preload list) and music path (31). This becomes the key space of the generated Luau asset and audio-ID tables. Needs: nothing.
- **ArabicUtils** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/messages/ArabicUtils.java`, 240 lines): Arabic glyph shaping and RTL reordering for text blocks. Needs: RenderedTextBlock.
- **BadgeBanner** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/BadgeBanner.java`, 218 lines): Badge-unlocked popup and badge icon film (badges.png). Belongs to the badges UI, which is later. Needs: Image, PixelScene.
