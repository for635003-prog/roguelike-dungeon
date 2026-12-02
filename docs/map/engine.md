# Map: noosa engine (SPD-classes com.watabou.noosa + tweeners/particles/ui/audio) and the glwrap/gltextures rendering semantics a Luau software renderer must reproduce

Made on 2026-11-30 by reading Shattered Pixel Dungeon v4.0.3. A starting point for porting, not
a substitute for the Java source; where they disagree, the source wins.

Estimated Java lines needed for the sewers (floors 1-5): 5600

## How it works

Game.render() (SPD-classes/.../noosa/Game.java) runs one frame as: NoosaScript.resetCamera(), scissor off, glClear to black, scene.draw(), then step(). step() handles a pending scene switch (Camera.reset(), old scene destroyed, the new one built with Reflection.newInstance(sceneClass), elapsed/timeScale/timeTotal reset) and then update(): elapsed = timeScale * min(0.2, dt), input events, Music/Sample.update, scene.update(), Camera.updateAll(). So drawing always comes before the update, and the picture on screen is the state after the previous update. The scene graph is Gizmo -> Group -> Scene. Group.draw/update walk `members` by index (null holes from erase() are skipped; a member draws if exists && isVisible()), which makes it a strict painter's algorithm. Global GL state (the blend mode, the camera last set) is changed from inside draw() calls, for example by Emitter.lightMode, Flare, CircleArc and Fader.

Every leaf ends up in NoosaScript. It binds a texture, sets uCamera from the Visual's camera() (the parent camera is cached on the first call) plus a scissor for cameras that are not fullScreen, then uModel, then lighting, then draws quads or indexed triangles. Model space is the visual's own pixels (0..width, 0..height). Visual.updateMatrix builds T(x,y)·T(origin)·R(angle degrees, clockwise on screen)·S(scale)·T(-origin); BitmapText uses T·S·R and ignores origin. Camera maps world to device pixels as dx = cam.x + (wx - scroll.x - shakeX)*zoom and dy = cam.y + (wy - scroll.y - shakeY)*zoom, with origin top-left and y down; the matrix is written in NDC through invW2 = 2/Game.width and a y flip. PixelScene's PixelCamera first rounds scroll+shake to multiples of 1/zoom. The fragment shader is gl_FragColor = texture(uv) * (rm*b, gm*b, bm*b, am) + (ra, ga, ba, aa), where b = NoosaScript.brightnessMulti (1.0 at default brightness). The result is clamped to [0,1], then blended with SRC_ALPHA, ONE_MINUS_SRC_ALPHA (normal) or SRC_ALPHA, ONE (Blending.setLightMode, additive). Textures are straight alpha: Texture.premultiplied is set but never read.

Sampling is NEAREST + CLAMP by default (SmartTexture). TextureCache.createGradient and TextureCache.create use LINEAR + CLAMP; that covers FogOfWar's 2-px-per-tile fog scaled 8x, the gradients in InterlevelScene and TitleBackground, and the Halo texture. ShadowBox switches shadow.png to LINEAR, and SkinnedBlock (the water) uses REPEAT. Colour presets on Visual are just (M, A) pairs: tint, color, hardlight, lightness, brightness, alpha, invert. Several places use a negative M or a positive A (ShieldHalo am=-0.33 aa=0.33, the InterlevelScene gradient aa up to 1), so fully transparent texels can still be drawn.

UI text is not pixel art at game resolution. PixelScene.renderTextBlock rasterises FreeType pixel_font.ttf at size*defaultZoom device pixels, with an anti-aliased black border of size/10, and scales it by 1/defaultZoom. PixelScene also forces defaultZoom >= 2. Each Window gets its own Camera at defaultZoom, placed in device pixels and clipped by scissor. In GameScene, Camera.main zoom is defaultZoom + SPDSettings.zoom(), clamped to [1, 2*defaultZoom], while uiCamera stays at defaultZoom. Input arrives in device pixels and goes through a stack-mode Signal: the listener added last is asked first, and returning true stops the event. PointerArea hit-tests with Camera.hitTest and screenToCamera against an axis-aligned box that ignores rotation.

## Size

SPD-classes/src/main/java/com/watabou/noosa: 22 files, 4,126 lines (BitmapText 367, Camera 321, Game 325, Group 325, RenderedText 297, Visual 297, TextInput 265, Tilemap 244, NinePatch 237, NoosaScript 234, Image 193, PointerArea 154, MovieClip 146, TextureFilm 145, SkinnedBlock 129, Gizmo 101, Halo 80, Scene 75, ScrollArea 65, ColorBlock 48, PseudoPixel 48, Resizable 30). noosa/audio: 2 files, 517 lines (Music 330, Sample 187). noosa/particles: 3 files, 323 lines (Emitter 192, PixelParticle 68, BitmaskEmitter 63, which nothing in core uses). noosa/tweeners: 6 files, 304 lines (Tweener 84, PosTweener, ScaleTweener, CameraScrollTweener, AlphaTweener, Delayer). noosa/ui: 2 files, 232 lines (Component 109, Cursor 123). Whole noosa tree: 35 files, 5,502 lines. glwrap: 11 files, 1,052 lines (Texture 170, Matrix 161, Quad 161, Vertexbuffer 123, Program 80, Shader 68, Framebuffer 66, Uniform 64, Attribute 55, Renderbuffer 53, Blending 51); only the semantics of Blending, Matrix, Quad index order and Texture filter/wrap matter, the rest is GL plumbing that gets replaced. gltextures: 3 files, 401 lines (TextureCache 179, SmartTexture 123, Atlas 99). glscripts/Script: 82 lines (replaced). Checked total 6,955 lines. Adjacent and needed with it: input/ 7 files, 1,038 lines (PointerEvent 197, InputHandler 167, KeyBindings 141, KeyEvent 89, ScrollEvent 75, GameAction 69, ControllerHandler 300 later); utils/Signal 87; utils/PlatformSupport 239 (font parameters in getFont); desktop DesktopPlatformSupport text splitter regexes about 80. SPD-side users that define the look: core/.../scenes/PixelScene.java 506, ui/RenderedTextBlock.java 310, ui/Window.java 227, effects/ShadowBox.java 52, tiles/FogOfWar.java 352, effects/CircleArc.java 199, effects/Flare.java 184, sprites/CharSprite.java 892 (custom shadow pass).

## What the sewers need

Stage 1 needs the following.

Loop and scene graph:
- Game: render = draw then step; scene switch through a class table; elapsed clamped to 0.2 s; timeTotal; runOnRenderThread queue.
- Gizmo, Group, Scene with exact Group semantics: holes, recycle by exact class, addToBack/Front, bringToFront, stable sort.
- Visual (transform, motion, every colour preset, isVisible culling, overlapsScreenPoint).
- Image, ColorBlock, PseudoPixel.
- Camera: createFullscreen, PixelCamera alignment, integer zoom, scroll, snapTo, panTo, panFollow with deadzone, centerOffset, shake, screenToCamera/cameraToScreen/hitTest, non-fullscreen clipped cameras for every Window and ScrollPane, Camera.reset/add/remove/updateAll.

Drawables:
- TextureFilm, MovieClip.
- Tilemap, for all GameScene tilemaps: terrain, walls, raised terrain, wall blocking, grid, occlusion, terrain features.
- SkinnedBlock (scrolling water, inset bars), NinePatch (Chrome).
- BitmapText with Font.colorMarked (pixel_font.png digits in StatusPane, ItemSlot, BuffIndicator).
- RenderedText from pre-baked pixel_font.ttf glyph atlases at size×defaultZoom for sizes 5, 6, 7, 8, 9, 12 and button sizes. English only; no droid_sans, no Arabic overlay pass.

Input, motion, audio:
- PointerArea and ScrollArea, plus the PointerEvent, InputHandler and KeyEvent pieces that feed them.
- ui/Component.
- Tweener, AlphaTweener, PosTweener, ScaleTweener, Delayer, CameraScrollTweener.
- Emitter (including lightMode) and PixelParticle/Shrinking.
- Sample and Music, mapped to Roblox Sound.

Renderer (NoosaScript, Blending, Matrix, Quad index order, Texture filter/wrap):
- Textured affine quads, quad sets and indexed triangles (CircleArc turn counter in StatusPane; Flare in RankingsScene and resurrect).
- NEAREST/CLAMP, REPEAT and LINEAR/CLAMP sampling. LINEAR is needed for FogOfWar, the InterlevelScene and TitleBackground gradients, and ShadowBox.
- tex*M + A with clamp; normal and additive blending; brightnessMulti; scissor for non-fullscreen cameras.
- TextureCache: file, createSolid, createGradient, create, clear.

What can wait:
- Halo: TorchHalo and ShieldHalo appear only with Light or Barrier buffs.
- TextInput: only WndTextInput uses it.
- ui/Cursor: desktop custom cursors; Roblox Mouse.Icon covers it.
- BitmaskEmitter: unused in core.
- The controller virtual pointer in PixelScene and ControllerHandler.
- Atlas.
- Fractional pinch zoom: snap to integer zoom. SPD settles on Math.round anyway.
- Brightness settings other than the default, and the droid_sans/CJK/Arabic font paths.
- All GL plumbing (Program, Shader, Uniform, Attribute, Vertexbuffer, Framebuffer, Renderbuffer, Script). It is replaced, never ported.

## Suggested Luau design (advice; docs/PORTING.md and docs/DECISIONS.md win)

Recommended layout (pure modules, no Instances, except the presenter and the audio adapter):
- `Engine/Java.luau`: jround(x) = floor(x+0.5), itrunc, idiv, argb unpack with bit32, a stable sort, f32 rounding helper.
- `Engine/Signal.luau`, `Engine/Geom.luau` (Point, PointF, Rect, RectF).
- `Engine/Gfx/Texture.luau`: { w, h, pix: buffer RGBA8 straight alpha, filter = 'nearest' | 'linear', wrapU/V = 'clamp' | 'repeat' }, plus getPixel.
- `Engine/Gfx/TextureCache.luau`: path -> Texture from a pre-converted asset store; createSolid, createGradient, create; Pixmap-like fillRect for FogOfWar; fillCircle source-over for Halo later.
- `Engine/Gfx/Renderer.luau`, the NoosaScript replacement: current camera, clip rect, model affine (a, b, c, d, tx, ty), colorM (premultiplied by brightnessMulti), colorA, blend mode; drawQuad(tex, verts16), drawQuadSet(tex, verts, n), drawTriangles(tex, verts, indices, n).
- `Engine/Gfx/Raster.luau`: inner loops on a frame buffer of size Game.width*Game.height*4.
- `Engine/Gfx/Presenter.luau`: the only Instance user. Creates an EditableImage (AssetService:CreateEditableImage, at most 1024x1024), calls WritePixelsBuffer once per frame, shows it in an ImageLabel with ResampleMode Pixelated, maps Roblox input positions to device pixels as (pos - absPos) * Game.width / absSize.X, and handles safe insets.
- `Engine/Noosa/{Game, Gizmo, Group, Scene, Visual, Image, Camera, TextureFilm, MovieClip, Tilemap, NinePatch, SkinnedBlock, ColorBlock, PseudoPixel, BitmapText, RenderedText, PointerArea, ScrollArea}.luau`, plus `ui/Component`, `tweeners/*`, `particles/*`, and `audio/{Sample, Music}` (behind an adapter over Roblox Sound).
- Classes are metatables with single inheritance, `Class.super` and explicit `Parent.draw(self)`; class identity is used for recycle and switchScene.
- The driver is RunService.RenderStepped calling Game.render(dt): draw first, then step and update.

What the renderer must reproduce to look identical:

1. Coordinate systems. Model space is the visual's own pixels. World space comes from Visual.updateMatrix as a 2x3 affine: a=m0, b=m1, c=m4, d=m5, tx=m12, ty=m13. Rotation uses m0 = cos, m1 = sin, m4 = -sin, m5 = cos with angle in degrees, giving x' = cos*x - sin*y and y' = sin*x + cos*y, which is clockwise on screen. Device space, top-left origin with y down: dx = cam.x + (wx - sx)*zoom and dy = cam.y + (wy - sy)*zoom. For PixelCamera, sx = jround((scroll.x + shakeX)*zoom)/zoom; for other cameras, sx = scroll.x + shakeX. Compose model x camera into a single affine per draw.

2. Coverage uses GL pixel-centre rules. For axis-aligned quads (the vast majority), the pixel range is [ceil(x0 - 0.5), ceil(x1 - 0.5)) and the same for y, intersected with the canvas and the camera clip. For rotated or skewed quads and triangles (thrown items spinning, the InterlevelScene gradients rotated 90/180 degrees, Flare, CircleArc), invert the affine and test each pixel centre against the edges of the bounding box with a top-left fill rule. UV interpolation is plain affine (orthographic).

3. Sampling.
- NEAREST: texel = clamp(floor(u*W), 0, W-1); repeat wraps with floor(u*W) % W.
- LINEAR: s = u*W - 0.5, i = floor(s), f = s - i, clamp both neighbours, interpolate R, G, B and A separately (straight alpha).
- Flips swap the UV edges, as in Image.updateFrame.

4. Shading: c = tex*M + A per channel, then clamp to [0,1]. Do not skip texels with tex.a == 0 when aa > 0 (InterlevelScene, ShieldHalo).

5. Blending, with an 8-bit RGB destination cleared to black each frame:
- normal: dst = dst + (src - dst)*src.a
- light: dst = min(1, dst + src*src.a)
- Round to bytes per draw, as an 8-bit framebuffer would.

6. Clipping: only cameras with fullScreen == false (Window, ScrollPane content) clip, to [cam.x, cam.x + screenW) x [cam.y, cam.y + screenH).

7. Fast paths: an unrotated quad with integer device-pixel scale, M = 1, A = 0 and normal blend becomes a texel-row blit with an alpha test; ColorBlock becomes a rect fill; solid-colour particles become rect fills.

8. Resolution: pick Game.width/height as the device canvas so that PixelScene computes defaultZoom = 2. Examples: landscape 480x320 or a 640x360-class size, portrait 270x450. SPD never runs below zoom 2, text is rasterised at device resolution, and windows are positioned in device pixels. Set Game.density so that ceil(density*2.5) gives 2.

9. Speed: there are 150-230k device pixels per frame before overdraw. Keep the exact layer order of GameScene (terrain group < levelVisuals < floorEmitters < heaps < mobs < raised terrain < walls < wallBlocking < emitters < effects < gases < fog < spells < overFog < cells < statuses < health < emoicons < UI) but cache the static stretches as premultiplied layers in device space: terrain+water, walls, and the fog alpha map. Invalidate them on Tilemap.updateMapCell, on FogOfWar.updateFog, and when the water offset moves by one device pixel (5 px/s * zoom). Per frame, blit the cached layers and draw only the dynamic members. Premultiplied over is associative, so the result matches up to 8-bit rounding.

10. Fonts: a one-off Java tool on libGDX 1.14.2 calls FreeTypeFontGenerator with PlatformSupport.getFont's exact parameters for each size*zoom and dumps glyph bitmaps plus xoffset, yoffset, xadvance, kerning and lineHeight into Luau data. RenderedText reimplements single-line GlyphLayout from that data. RenderedTextBlock's regex lookaround splitter becomes a hand-written tokenizer.

11. Assets: convert every PNG offline into compressed RGBA buffers in ModuleScripts. This is deterministic and avoids asset moderation and resampling; the alternative is uploading images and calling CreateEditableImageAsync plus ReadPixelsBuffer.

12. Verification: golden-image tests that render the same scene in the Java desktop build and in the Luau renderer, with a pixel diff.

## What can be done in parallel

Once one agent has written the Renderer core plus Gizmo, Group, Visual, Image and Camera (about 1,800 Java lines, steps 3 and 4), these are independent leaves:
(a) TextureFilm, MovieClip, Tilemap, SkinnedBlock, NinePatch: 5 files, about 900 lines.
(b) BitmapText and Font.colorMarked: 1 file, 367 lines.
(c) The libGDX font baker tool (Java, outside the game) plus RenderedText and the RenderedTextBlock tokenizer and layout: 2 port files, about 600 lines, plus the tool.
(d) Tweeners: 6 files, 304 lines.
(e) Particles: Emitter and PixelParticle, 2 files, 260 lines.
(f) Audio: Sample and Music on Roblox Sound, 2 files, 517 lines.
(g) Input: PointerEvent, InputHandler, KeyEvent, ScrollEvent, KeyBindings and GameAction, plus PointerArea, ScrollArea and Component: about 9 files, 1,100 lines.

Three more can start immediately, before the core exists:
(h) The PNG to RGBA asset converter and its asset manifest. It needs no Java porting.
(i) The golden-image harness: Java headless screenshots of fixed scenes, plus a Luau dump and diff.
(j) The Java-semantics helper library.

After this subsystem, the roughly 60 core/effects classes and 30 particle classes are leaf work for other agents. Each is usually one small class over Image, Emitter or PixelParticle.

## Suggested port order

- 1. Java-semantics helpers (jround, itrunc, idiv, argb, stable sort, f32), Signal, Point/PointF/Rect/RectF, and a Luau class helper with exact-class identity.
- 2. Asset pipeline: PNG to RGBA buffer modules, plus Texture and TextureCache (file, createSolid, createGradient, create) with NEAREST/LINEAR/REPEAT flags.
- 3. Renderer core (the NoosaScript, Blending, Matrix and Quad replacement): framebuffer, affine compose, GL-rule quad raster with axis-aligned fast paths, general triangle path, nearest/bilinear/repeat sampling, tex*M+A with clamp, normal and additive blending, brightnessMulti, scissor clip. Then the EditableImage presenter. Start golden tests against Java screenshots here.
- 4. Gizmo, Group, Scene, Visual, Image, ColorBlock, PseudoPixel; Camera with createFullscreen, PixelCamera alignment, pan/follow/shake/centerOffset and the static camera list; Game loop (draw then step, scene switch, elapsed clamp, runOnRenderThread) driven by RunService.
- 5. TextureFilm and MovieClip, then Tilemap, SkinnedBlock and NinePatch. Together with step 4 this is enough for sprites, tiles and window chrome.
- 6. Text: BitmapText with Font.colorMarked (pixelFont); the offline libGDX font baker; RenderedText on baked glyphs; the RenderedTextBlock tokenizer and layout.
- 7. Input: InputHandler/PointerEvent/KeyEvent/ScrollEvent fed by Roblox UserInputService and mapped to device pixels, then PointerArea and ScrollArea with stack-mode priority and blockLevel; ui/Component.
- 8. Tweeners (Tweener, AlphaTweener, PosTweener, ScaleTweener, CameraScrollTweener, Delayer); Emitter and PixelParticle with light mode and recycle pooling.
- 9. Audio: Sample (load queue, delayed SFX, pan) and Music (play, playTracks, fadeOut) over Roblox Sound.
- 10. SPD glue that defines the look: PixelScene zoom policy, align and Fader; the Window camera and ShadowBox; FogOfWar on the LINEAR path; CircleArc and Flare triangles; the CharSprite shadow pass.
- 11. Performance pass once the output is pixel-correct: cached terrain, wall and fog layers, dirty invalidation, and measured frame budgets on a phone.
- 12. Later: Halo texture generation (Pixmap.fillCircle source-over), TextInput, custom cursors, controller pointer, other-language fonts, fractional pinch zoom.

## Java constructs that need care

- Deep single inheritance with super-call chains: Gizmo->Visual->Image->MovieClip->CharSprite->MobSprite->GooSprite, Gizmo->Group->Component->Window, Visual->PointerArea->ScrollArea, Image->PseudoPixel->PixelParticle->Shrinking. Overrides call super.update()/super.draw()/super.updateMatrix() and must become explicit Parent.method(self) calls.
- Anonymous subclasses that override update/draw/onClick on single instances, all over core: the TitleScene 'signs' Image with an additive draw(), the InterlevelScene gradient Image that sets aa in update(), the Window blocker PointerArea, anonymous Emitter.Factory with lightMode(), anonymous Tweener in HeroSelectScene. Luau needs per-instance method overrides or tiny local classes.
- Reflection: Game.switchScene(Class) followed by Reflection.newInstance(sceneClass); Group.recycle(Class) and getFirstAvailable with an exact g.getClass() == c check (not instanceof); PixelScene.saveWindows/restoreWindows store Window classes and re-create them. In Luau, pass class tables and compare getmetatable(obj) == Class exactly.
- Mutable static globals as engine state: Game.width/height/elapsed/timeTotal/timeScale, Camera.main/all/invW2/invH2, PixelScene.defaultZoom/uiCamera/pixelFont, NoosaScript.brightnessMulti, Emitter.freezeEmitters, the TextureCache map, the Texture.bound_id cache, and enum singletons Sample.INSTANCE and Music.INSTANCE.
- Gizmo.camera() has a hidden side effect: it caches the parent's camera in this.camera on first call, and Tilemap, Flare and CircleArc read the raw camera field (null means Camera.main). Port both behaviours exactly or objects land on the wrong camera.
- Group null holes: erase() leaves null, add() fills the first hole, remove() shifts indices (an element can be skipped in that pass), and the explicit length is re-read by `i < length` so members added mid-update are updated the same frame. Luau cannot use nil holes with # or ipairs; use a false sentinel plus an explicit length.
- Group.sort uses Collections.sort (stable TimSort) and only runs when the list is out of order; the GameScene mob comparator returns signum of y+height and puts null or non-Visual members last. Luau table.sort is unstable and errors on inconsistent comparators, so write a stable insertion or merge sort.
- float32 everywhere (Visual fields, Matrix math with (float)Math.sin and G2RAD, UV rects) against Luau doubles. Results can differ at exact .5 pixel-centre boundaries; emulate float32 rounding (buffer writef32/readf32) only in align and camera-scroll code if golden tests show off-by-one pixels.
- Java rounding and truncation: Math.round(x) = floor(x+0.5), so -2.5 becomes -2, while Luau math.round(-2.5) gives -3; PixelScene.align and RenderedText offsets need a jround helper. (int) casts truncate toward zero: Camera.createFullscreen does (int)(Game.width - w*zoom)/2 (cast, then integer division), and also Camera.zoom width, Window camera x/y, TextureFilm cols/rows, and Atlas index / cols.
- Signed 32-bit ARGB ints: 0xFF000000 is negative; ARGB to RGBA conversion is (c<<8)|(c>>>24); Visual.hardlight(int) uses (color >> 16)/255f without masking, so an alpha byte would leak into red (callers pass 0xRRGGBB); colour params and tint(int) unpack bytes with shifts. Use bit32 with explicit masking and arithmetic shifts.
- HashMap<Object,RectF> keyed by boxed Integer (frame index) versus Character (font glyph): 'A' and 65 are different keys. TextureCache keys mix String paths, Class objects, '1x1:'+color strings, and createGradient's ""+int[] array identity string (a new texture per call site array). Use typed string keys in Luau.
- Collections with order effects: HashSet<DelayedSoundEffect> (iteration order of delayed sounds, harmless), LinkedList Signal with addFirst stack mode (input priority = newest listener first; this matters), ArrayList of cameras updated in insertion order.
- Shared static Random generator stack (utils/Random) consumed by visuals: Camera.shake, Emitter.start delay and emit positions, particle factories (127 calls in core/effects), Music.playTracks, and TitleBackground. If level generation pushes a seeded generator and runs across several frames in Luau, visual updates would consume seeded numbers and change the dungeon.
- synchronized methods and a separate actor thread (GameScene actor thread; RenderedText.measure throws if called from it). Drop the locks in single-threaded Luau, but keep a deferred queue for Game.runOnRenderThread callbacks.
- Interfaces and callbacks: Resizable, Signal.Listener, MovieClip.Listener, Tweener.Listener, the abstract class Emitter.Factory, Game.SceneChangeCallback (beforeCreate/afterCreate).
- Varargs and overloads: TextureCache.createGradient(int...), Animation.frames(TextureFilm, Object...), and the many overloads of tint/hardlight/color (float vs int), Sample.play and Camera.zoom. Luau needs distinct function names or type dispatch.
- External libGDX behaviour with no Luau equivalent: FreeType rasterisation with stroker border and renderCount, BitmapFont GlyphLayout (kerning, xadvance, flipped y), PixmapPacker, Pixmap.fillCircle/fillRectangle with blending modes (Halo, FogOfWar), Gdx.graphics.getDeltaTime, and GL texture filtering and blending.

## Risks

- Fill rate in Luau. A 480x320 to 640x360 device canvas is 150-230k pixels per frame before overdraw (water, 5-7 tile layers, fog, UI). A naive per-frame redraw of everything, like the GL version does, will probably miss 60 fps on phones. Layer caching with invalidation is needed and frame cost must be measured on a real device; the sewer water scrolls continuously, which forces repaints about 10 times per second at zoom 2.
- Text fidelity. RenderedText is FreeType anti-aliased pixel_font.ttf at size x defaultZoom, with a size/10 black border and renderCount overdraw, laid out by libGDX GlyphLayout. Roblox cannot load TTFs, so glyphs must be baked offline per (size, zoom) with exactly those parameters. Changing the canvas zoom means rebaking, and getting the metrics wrong shifts every text line by a pixel.
- Picking a canvas at 1x game pixels would break SPD's assumptions: defaultZoom is forced to at least 2, text and window positions use device-pixel granularity, and PixelScene.align rounds to 1/zoom. The look and the layout maths would both drift.
- Bilinear (LINEAR) textures are part of the look: the soft FogOfWar edges, the loading-screen and title gradients, and the window ShadowBox. Replacing them with nearest sampling would visibly change the game, and bilinear sampling per device pixel is expensive unless cached.
- Rounding semantics. Java Math.round rounds half up (-2.5 to -2) while Luau math.round rounds half away from zero; (int) truncation toward zero, integer division and float32 rounding at .5 pixel centres can shift sprites, text and window cameras by one device pixel. A jround helper and golden-image diffs are needed.
- Order and side effects that are easy to get wrong: drawing before updating each frame; Gizmo.camera() caching the parent camera on first call; Tilemap, Flare and CircleArc using the raw camera field; Group null holes and the length re-read during the walk; recycle by exact class; the stable mob sort; blending toggled globally inside draw().
- EditableImage limits: 1024x1024 maximum, the per-device memory budget and possible failure to create on low-end phones, the cost of one WritePixelsBuffer per frame, and ImageLabel resampling (must be Pixelated).
- Asset pipeline. PNGs must become RGBA buffers. Uploaded Roblox images can be moderated, resized or recompressed, and splashes are 2.6 MB of PNG (much larger as raw RGBA), so embedding size and load time need a plan, for example lazy decoding with RLE.
- Shared Random stack. Camera.shake, emitters, particle factories, Music.playTracks and TitleBackground draw from the same generator stack as gameplay. If seeded level generation is spread across frames in Luau, visual updates would consume seeded numbers and change the dungeon. Either generate synchronously or give noosa its own generator.
- Input mapping. Roblox GUI inset, scaling and touch IDs have to be converted to Game.width/height device pixels, keeping DOWN/UP/CANCEL/HOVER pairing, drag ticks (null events) and the newest-listener-first priority that makes windows block the game view.
- Scissor clipping per Window and ScrollPane camera, with window cameras placed in device pixels. If it is missed, scroll lists and window contents spill outside the chrome.
- Several stage-1 HUD and scene pieces bypass Image and draw raw triangles or custom passes (CircleArc turn counter, Flare in rankings, the CharSprite shadow), so the renderer API must cover arbitrary indexed triangles with a model matrix, not just sprites.

## Key classes

- **Game** (`SPD-classes/src/main/java/com/watabou/noosa/Game.java`, 325 lines, sewers): Main loop. render() = resetCamera, clear to black, scene.draw(), then step(). step() does the reflective scene switch and then update(): elapsed = timeScale*min(0.2,dt), timeTotal, input, audio, scene.update, Camera.updateAll. Holds the static width/height (device pixels), density, elapsed, timeTotal, realTime. runOnRenderThread queues a callback for the next frame. Needs: Scene, Camera, InputHandler, Music, Sample, TextureCache, Reflection.
- **Gizmo** (`SPD-classes/src/main/java/com/watabou/noosa/Gizmo.java`, 101 lines, sewers): Base node: exists/alive/active/visible, parent, camera. camera() walks up the parents and caches the result in this.camera. kill/revive/killAndErase/remove. Needs: Group, Camera.
- **Group** (`SPD-classes/src/main/java/com/watabou/noosa/Group.java`, 325 lines, sewers): Ordered member list with null holes. erase() leaves a hole, add() fills the first hole, remove() shifts the list, and an explicit length is kept. update/draw walk by index, re-reading length, so members added during the walk are processed in the same pass. recycle(Class) reuses the first dead member of the exact class; particle and effect pooling depends on it. Also addToFront/addToBack, bringToFront, sendToBack, and a stable sort() that runs only when the list is unsorted. Needs: Gizmo, Reflection, Random.
- **Scene** (`SPD-classes/src/main/java/com/watabou/noosa/Scene.java`, 75 lines, sewers): Root Group. camera() returns Camera.main. Registers a key listener so the BACK action calls onBackPressed. Needs: Group, KeyEvent, KeyBindings.
- **Visual** (`SPD-classes/src/main/java/com/watabou/noosa/Visual.java`, 297 lines, sewers): Transform (x, y, width, height, scale, origin, angle, speed, acc, angularSpeed) with a lazily rebuilt 4x4 matrix T·T(o)·R·S·T(-o), plus the colour pair M=(rm,gm,bm,am) and A=(ra,ga,ba,aa) and the presets that set it: alpha, tint, color, hardlight, lightness, brightness, invert. isVisible() culls the box against camera scroll/size (skipped when angle != 0). overlapsScreenPoint is the hit test for input. Needs: Gizmo, Camera, Matrix.
- **Image** (`SPD-classes/src/main/java/com/watabou/noosa/Image.java`, 193 lines, sewers): Textured quad from a frame RectF in UV space; width/height = frame size in texels. Supports flipHorizontal/flipVertical. draw() binds the texture, sets the camera, uModel and lighting, then drawQuad. Almost every sprite and UI piece is one of these. Needs: Visual, SmartTexture, TextureCache, NoosaScript, Quad.
- **Camera** (`SPD-classes/src/main/java/com/watabou/noosa/Camera.java`, 321 lines, sewers): Viewport x/y in device pixels, world width/height, zoom, scroll, centerOffset, edgeScroll. Pan/follow with a deadzone, panTo, snapTo, shake (uses Random), screenToCamera/cameraToScreen, hitTest. createFullscreen(zoom) rounds the size up and centres it with an offset of zero or less. Cameras live in a static list updated by Camera.updateAll; Camera.reset() destroys them all. Cameras that are not fullScreen are scissor-clipped. Needs: Gizmo, Visual, Matrix, Random, Game.
- **NoosaScript** (`SPD-classes/src/main/java/com/watabou/noosa/NoosaScript.java`, 234 lines, sewers): The only shader: pos = uCamera*uModel*xy and frag = tex*uColorM + uColorA. lighting() multiplies rm/gm/bm, but not alpha or A, by the static brightnessMulti. camera() changes the uniform and scissor only when the camera changes. Draw calls: drawQuad, drawQuadSet (Tilemap, NinePatch, text), drawElements (arbitrary indexed triangles for Flare and CircleArc). This file becomes the Luau Renderer. Needs: Camera, Quad, Script, Vertexbuffer.
- **TextureFilm** (`SPD-classes/src/main/java/com/watabou/noosa/TextureFilm.java`, 145 lines, sewers): Map from frame key (Integer index, Character, or any Object) to a UV RectF. Builds grids with integer cols = texW/w and rows = texH/h, or explicit rects. Sprite sheets, tilesets and fonts are all built on it. Needs: TextureCache, RectF.
- **MovieClip** (`SPD-classes/src/main/java/com/watabou/noosa/MovieClip.java`, 146 lines, sewers): Frame animation on an Image. Animation(fps, looped) with delay = 1/fps. While frameTimer > delay it advances a frame; a non-looping clip stops on its last frame and calls listener.onComplete; play(anim, force) restarts the clip. Base of CharSprite and the other animated sprites. Needs: Image, TextureFilm, Game.
- **Tilemap** (`SPD-classes/src/main/java/com/watabou/noosa/Tilemap.java`, 244 lines, sewers): Grid of quads, cell size taken from tileset.get(0). Cells with data < 0, or failing needsRender(), are written as zero-size quads. Partial rebuild through updateMapCell or updateMap. Draws every quad each frame with the camera field, falling back to Camera.main when it is null. Base of DungeonTerrainTilemap, DungeonWallsTilemap, WallBlockingTilemap, GridTileMap, RaisedTerrainTilemap, TerrainFeaturesTilemap and the occlusion map. Needs: Visual, TextureFilm, SmartTexture, NoosaScript.
- **NinePatch** (`SPD-classes/src/main/java/com/watabou/noosa/NinePatch.java`, 237 lines, sewers): 9-slice of a texture sub-rect with left/top/right/bottom margins and optional flips. The centre and edges are stretched (nearest sampling). Every window chrome, button and panel (Chrome.java) is one of these. Needs: Visual, SmartTexture, Quad, NoosaScript.
- **BitmapText** (`SPD-classes/src/main/java/com/watabou/noosa/BitmapText.java`, 367 lines, sewers): Text in a bitmap font, one quad per char. Advances by glyph width + tracking; the matrix is T·S·R and ignores origin. Inner class Font extends TextureFilm; colorMarked/splitBy scans transparent separator columns to cut out glyphs; unknown chars fall back to '?'. PixelScene.pixelFont is fonts/pixel_font.png 3x5 with baseLine 6 and tracking -1, used for the numbers in StatusPane, ItemSlot and BuffIndicator. Needs: Visual, TextureFilm, SmartTexture, NoosaScript.
- **RenderedText** (`SPD-classes/src/main/java/com/watabou/noosa/RenderedText.java`, 297 lines, sewers): One word of FreeType text. Gets a BitmapFont from PlatformSupport.getFont(size, text, flipped=true, border=true) and lays it out with libGDX GlyphLayout. height = round(size*0.75), and the matrix gets an extra translate of round(height - renderedHeight). Drawing goes through a fake Batch that turns libGDX sprite vertices into noosa quads drawn with the word's M/A colours. An optional overlay pass (Arabic only) is not needed. Needs: Image, PlatformSupport(getFont), libGDX BitmapFont/GlyphLayout, NoosaScript.
- **ColorBlock** (`SPD-classes/src/main/java/com/watabou/noosa/ColorBlock.java`, 48 lines, sewers): 1x1 solid texture (TextureCache.createSolid, ARGB) scaled to the size; width() and height() return scale. Used for fades (PixelScene.Fader), bars and backgrounds. Needs: Image, TextureCache.
- **PseudoPixel** (`SPD-classes/src/main/java/com/watabou/noosa/PseudoPixel.java`, 48 lines, sewers): 1x1 white Image coloured with color() and sized with scale. Base of PixelParticle. Needs: Image, TextureCache.
- **SkinnedBlock** (`SPD-classes/src/main/java/com/watabou/noosa/SkinnedBlock.java`, 129 lines, sewers): Image whose texture uses REPEAT wrap with offset and scale in UV. The GameScene water layer scrolls 5 world px/s through offsetTo with autoAdjust. Also used for the translucent inset bars. Needs: Image, Texture(wrap).
- **PointerArea** (`SPD-classes/src/main/java/com/watabou/noosa/PointerArea.java`, 154 lines, sewers): Input hotspot registered on the stack-mode PointerEvent signal (the newest listener is asked first). Hit test is target.overlapsScreenPoint. Fires onPointerDown/onPointerUp/onClick/onDrag/onHoverStart/onHoverEnd; blockLevel (ALWAYS, WHEN_ACTIVE, NEVER) controls whether it stops the event. Every Button, every Window blocker and the CellSelector are built on it. Needs: Visual, PointerEvent, Signal, Camera.
- **ScrollArea** (`SPD-classes/src/main/java/com/watabou/noosa/ScrollArea.java`, 65 lines, sewers): PointerArea that also listens for mouse-wheel ScrollEvents. Used by ui/ScrollPane (for example in WndHero and WndJournal). Needs: PointerArea, ScrollEvent.
- **Component** (`SPD-classes/src/main/java/com/watabou/noosa/ui/Component.java`, 109 lines, sewers): Group with its own x/y/width/height and the createChildren() and layout() hooks; setPos/setSize/setRect call layout(). Base of every SPD UI widget. Needs: Group.
- **Tweener (+AlphaTweener, PosTweener, ScaleTweener, CameraScrollTweener, Delayer)** (`SPD-classes/src/main/java/com/watabou/noosa/tweeners/Tweener.java`, 304 lines, sewers): Gizmo-based timed interpolation. Snaps to the end value when the time left is under elapsed/2, then calls listener.onComplete and kill(); stop(complete) ends it early. CharSprite uses it for movement (PosTweener), jumps, invisibility and fades. Line count covers all 6 files. Needs: Gizmo, Visual, Camera, Game.
- **Emitter** (`SPD-classes/src/main/java/com/watabou/noosa/particles/Emitter.java`, 192 lines, sewers): Particle spawner Group. burst/pour/start with a random initial delay; emits into its target area or point through Factory.emit(); autoKill once no particles are alive. If factory.lightMode() is true, it switches the whole subtree to additive blending while drawing. Reads Random. Needs: Group, Visual, Blending, Random, Game.
- **PixelParticle** (`SPD-classes/src/main/java/com/watabou/noosa/particles/PixelParticle.java`, 68 lines, sewers): Recyclable coloured pixel with lifespan and origin 0.5; the Shrinking subclass scales down with remaining life. Base of most core/effects/particles classes. Needs: PseudoPixel, Game.
- **Halo** (`SPD-classes/src/main/java/com/watabou/noosa/Halo.java`, 80 lines): Radial glow. A 257x257 LINEAR texture built by stacking 64 Pixmap.fillCircle calls in 0xFFFFFF08 with source-over blending; hardlight colour, alpha = brightness. Only TorchHalo (Light buff), ShieldHalo (Barrier) and later regions use it. Needs: Image, TextureCache, libGDX Pixmap.
- **Sample** (`SPD-classes/src/main/java/com/watabou/noosa/audio/Sample.java`, 187 lines, sewers): SFX enum singleton. Loading queue processed one asset per update; play(id, leftVol, rightVol, pitch) turns the two volumes into volume + pan; playDelayed is counted down in update(). Called from 324 sites in core. Needs: Game, libGDX Sound.
- **Music** (`SPD-classes/src/main/java/com/watabou/noosa/audio/Music.java`, 330 lines, sewers): Single music player. play(asset, loop) or playTracks(tracks, chances, shuffle), which builds a random queue with Random.Float; fadeOut with a callback; volume and enable. Level, title and boss music go through it. Needs: Game, Random, libGDX Music.
- **Blending** (`SPD-classes/src/main/java/com/watabou/glwrap/Blending.java`, 51 lines, sewers): Global blend state. Normal = SRC_ALPHA, ONE_MINUS_SRC_ALPHA; light = SRC_ALPHA, ONE (additive). Called around draw() by Emitter, Fader, Flare, CircleArc, ShieldHalo, TorchHalo, Beam, Lightning, TitleScene and WelcomeScene glows, and GhostSprite. Needs: nothing.
- **Matrix** (`SPD-classes/src/main/java/com/watabou/glwrap/Matrix.java`, 161 lines, sewers): Column-major 4x4 helpers in float32. rotate puts cos/sin in m0, m1, m4, m5; translate and scale post-multiply. Only the 2D affine subset (m0, m1, m4, m5, m12, m13) is ever used, so it ports as a 2x3 affine. Needs: nothing.
- **Texture / SmartTexture** (`SPD-classes/src/main/java/com/watabou/gltextures/SmartTexture.java`, 293 lines, sewers): Texture state. Default NEAREST + CLAMP; filter() and wrap() override it. Keeps the Pixmap for getPixel (RGBA to ARGB) and for dynamic textures such as FogOfWar that are modified and re-uploaded. uvRect turns pixels into UV. Line count is SmartTexture 123 + glwrap/Texture 170. Needs: libGDX Pixmap.
- **TextureCache** (`SPD-classes/src/main/java/com/watabou/gltextures/TextureCache.java`, 179 lines, sewers): Texture registry keyed by asset path or Object. createSolid(ARGB) for 1x1 colours; createGradient(int...) for an Nx1 LINEAR+CLAMP gradient (keyed by the array's identity string); create(key, w, h) for a LINEAR blank Pixmap (FogOfWar, Halo); clear() when leaving the game scene; remove(). Needs: SmartTexture, libGDX Pixmap.
- **PlatformSupport (fonts)** (`SPD-classes/src/main/java/com/watabou/utils/PlatformSupport.java`, 239 lines, sewers): getFont(size, text, flipped, border) caches FreeType BitmapFonts with size, flip, borderWidth = size/10 (border colour CLEAR when border is off), renderCount 3 below size 20 else 2, hinting None, spaceX = -(int)borderWidth, incremental, and a shared PixmapPacker page (256/512/1024 by zoom). Desktop uses pixel_font.ttf for Latin/Cyrillic and droid_sans for CJK/Arabic. An offline font baker must copy these exact parameters. Needs: libGDX FreeType, PixmapPacker.
- **PointerEvent + Signal** (`SPD-classes/src/main/java/com/watabou/input/PointerEvent.java`, 284 lines, sewers): Collects DOWN/UP/CANCEL/HOVER events in device pixels, matches pointers by id, and dispatches once per frame in Game.update through a stack-mode Signal: addFirst, iteration over a snapshot that re-checks contains(), first true return stops. A null event means a drag tick. Line count is PointerEvent 197 + utils/Signal 87. Needs: InputHandler, Signal.
- **PixelScene** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/PixelScene.java`, 506 lines, sewers): SPD's camera and zoom policy. Minimum sizes 135x225 portrait, 240x160 landscape, 360x200 full UI. defaultZoom = gate(2, ceil(density*2.5), maxDefaultZoom), always at least 2. Camera.main is a PixelCamera with scroll aligned to the zoom; uiCamera is a fullscreen camera at defaultZoom. Also: pixelFont setup, font page size, brightness multiplier, align() = Math.round(pos*zoom)/zoom, renderTextBlock(size) = text at size*zoom scaled by 1/zoom, the Fader (ColorBlock alpha fade, optional additive), and shake. Needs: Camera, BitmapText, RenderedText, NoosaScript, TextureCache.
- **RenderedTextBlock** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/RenderedTextBlock.java`, 310 lines, sewers): Multi-word layout. Uses the platform regex splitter on spaces, newlines, _ and ** highlight toggles and parentheses; one RenderedText per token. Spacing: space = 1.667, word joins -0.667, line gap 2, wrap at maxWidth, centre/right alignment, every word placed with PixelScene.align. hardlight(TITLE_COLOR 0xFFFF44) for highlighted words. All UI text goes through it. Needs: RenderedText, Component, PlatformSupport.splitforTextBlock, PixelScene.
- **Window** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/Window.java`, 227 lines, sewers): Every window owns a non-fullscreen Camera at defaultZoom, centred in device pixels (so it is scissor-clipped), plus a full-screen blocker PointerArea on uiCamera, a ShadowBox at am 0.5 and a NinePatch chrome. This is the multi-camera case the renderer has to clip. Needs: Camera, PointerArea, NinePatch, ShadowBox, KeyEvent.
- **FogOfWar** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/FogOfWar.java`, 352 lines, sewers): Image over a power-of-two LINEAR texture (TextureCache.create) at 2 texels per tile, scaled 8x. Each cell's fill colour is chosen from visible, visited and mapped: 0x00000000, 0x99000000, 0x99193366 or 0xFF000000, with half-cell fills for walls. Only the changed rects are updated. Bilinear filtering gives the soft fog edges, so the renderer must reproduce LINEAR sampling. Needs: Image, TextureCache, libGDX Pixmap, Dungeon.level.
- **CircleArc / Flare** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/CircleArc.java`, 383 lines, sewers): Custom indexed-triangle geometry drawn with NoosaScript.drawElements. CircleArc is a solid-texture sector, additive; it is the StatusPane turn counter. Flare is a ray fan sampling a gradient texture, optionally additive; RankingsScene and the resurrect effect use it. The renderer therefore needs a general triangle path, not only quads. Line count is CircleArc 199 + Flare 184. Needs: Visual, NoosaScript, TextureCache, Blending.
- **CharSprite (shadow pass)** (`core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/CharSprite.java`, 892 lines, sewers): Shows what the renderer is asked to do. Before drawing the sprite it draws the same quad through a squashed shadowMatrix with lighting (0,0,0,am*0.6),(0,0,0,aa*0.6). Uses MovieClip, PosTweener/AlphaTweener, emitters and tint flashes. GameScene sorts mob sprites by y+height (stable sort). Needs: MovieClip, Tweener, Emitter, NoosaScript, Matrix.
