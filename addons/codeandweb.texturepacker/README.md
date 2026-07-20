# TexturePacker Importer

This is a plugin for [Godot Engine](https://godotengine.org) to import sprite sheets
generated with [TexturePacker](https://www.codeandweb.com/texturepacker) as
Godot `AtlasTexture` resources.

**Note:** This plugin version is compatible with Godot 4.3 and newer.
Use the version from the **godot-3** branch if you are using Godot 3.

**Requires TexturePacker 8.2.0 or newer** to import animations: that is the first
version whose **Godot SpriteSheet** exporter writes the `animations` block into
the `.tpsheet`. Sprite sheets exported by older versions still import as
`AtlasTexture` resources, they just produce no `AnimationLibrary`.


## Installation

Download it from the [Godot Asset Store](https://store.godotengine.org/asset/codeandweb/texturepacker-importer).

Alternatively, download or clone this repository and copy the contents of the
`addons` folder to your own project's `addons` folder.

**Important:** Enable the plugin in Project Settings → Plugins.


## Features

* Imports sprite sheets as native Godot `AtlasTexture` resources
* Supports trimmed sprites (margin)
* Supports MultiPack — multiple atlases per `.tpsheet`
* Supports normal maps — auto-generates a `CanvasTexture` pairing diffuse + normal for 2D dynamic lighting
* Each sheet generates a `<name>.sprites/` folder, one `.tres` per sprite — drag-and-drop ready in the FileSystem dock
* Removes stale sprite resources automatically when sprites disappear from the sheet
* Atlas images go through Godot's standard texture import pipeline, so every compression format Godot supports (ASTC, ETC1/ETC2, DXT1/DXT5, Basis Universal) works out of the box
* Generates an `AnimationLibrary` for AnimationPlayer from the animations detected by TexturePacker
* Multi-sprite rigs can be hand-animated from the generated per-sprite resources — see [Animating several sprites in one AnimationPlayer](#animating-several-sprites-in-one-animationplayer)


## Usage (once the plugin is enabled)

1. Create a sprite sheet in TexturePacker
2. Save the image and `.tpsheet` file into your Godot project's asset folder
3. Godot picks them up automatically and imports each sprite as an `AtlasTexture`


## Using the generated animations (AnimationPlayer + Sprite2D)

Enable **Auto-detect animations** in TexturePacker (8.2.0 or newer): sprites whose
file names end in a frame number (e.g. `run-right/RunRight_0001.png` …
`RunRight_0006.png`) are grouped into animation sequences and written to the
.tpsheet. The importer saves one `AnimationLibrary` per sheet to
`<sheet>.animations.tres`, containing one looping animation per sequence
(10 fps), named after the sprite path (`Character-run-right-RunRight` — `/` is
not allowed in Godot animation names). Each animation drives the `atlas`,
`region` and `margin` of a single `AtlasTexture` — trimmed sprites play with
the correct size and offset, without one texture resource per frame, and
multipack sheets work since the atlas is keyframed too.

To use it in your scene:

1. Add a `Sprite2D` and assign it any `AtlasTexture`
   (make it unique — the animation modifies it).
2. Add an `AnimationPlayer` and point its **Root Node** at that `Sprite2D`.
   The tracks are written as `.:texture:region` etc., where `.` means the
   AnimationPlayer's **Root Node** — no node names are baked in, so the same
   library drives any sprite.

   The simplest arrangement is to make the `AnimationPlayer` a **child of the
   Sprite2D**: `root_node` already defaults to `..`, so it works with no
   configuration at all. The AnimationPlayer can live anywhere else in the
   scene as long as `root_node` resolves to the sprite, e.g.

   ```gdscript
   $UI/AnimationPlayer.root_node = $UI/AnimationPlayer.get_path_to($Sprite2D)
   ```
3. In the AnimationPlayer's animation list, choose **Manage Animations… →
   Load Library** and select `<sheet>.animations.tres`. Load it under the
   empty library name (the default) — otherwise animations must be addressed
   as `"libraryname/animation"`.
4. Play any of the generated animations, e.g. from code:
   `$Sprite2D/AnimationPlayer.play("Character-run-right-RunRight")`

Sprites without a trailing frame number are treated as static poses and get no
animation.

The frame tracks are rebuilt from the sheet on every import, so only
whole-animation settings survive a reimport, matched by animation name:

* **Loop mode** is kept.
* **Playback speed** is kept. Change an animation's *length* in the editor to
  change its per-frame speed — that per-frame speed is what survives. If the
  frame count changes in TexturePacker the animation gets longer or shorter at
  the same speed, rather than playing faster: adding frames to a walk cycle
  should not make the character walk faster.

Anything at the level of an individual key is regenerated and will not survive:

* A keyframe **dragged to a different time** snaps back to even spacing.
  Non-uniform per-frame timing (holding one frame longer than the rest) is not
  supported — the `.tpsheet` carries no per-frame durations.
* A keyframe **deleted** from a frame track comes back.
* **Custom tracks** added to a generated animation are discarded.

Renaming a sequence in TexturePacker resets its settings to the defaults
(10 fps, looping), since settings are matched by name.

For playback-only speed changes you don't need to touch the library at all:
`play("Character-run-right-RunRight", -1, 1.5)` or `speed_scale`.


## Animating several sprites in one AnimationPlayer

The generated `AnimationLibrary` drives **one** sprite. Its tracks are written as
`.:texture:region`, where `.` is the AnimationPlayer's **Root Node**, and an
AnimationPlayer has only one Root Node. So a character built from several
Sprite2D nodes — body, head, weapon, muzzle flash — cannot be animated from a
single generated animation.

For rigs like that, keyframe the **`texture`** property with the per-sprite
`AtlasTexture` resources the plugin already generates in `<sheet>.sprites/`,
instead of using the generated library:

1. Add an `AnimationPlayer` anywhere above your sprites and set its **Root
   Node** to their common parent.
2. Add a value track per sprite, with the node path of that sprite and the
   property `texture` — e.g. `Body:texture`, `Head:texture`, `Weapon:texture`.
3. Set each track's update mode to **Discrete** (frames should snap, not blend).
4. Drop the `.tres` file for each frame from `<sheet>.sprites/` onto the track
   at the time you want it shown.

This is the same idea as animating the `frame` property of a sprite sheet with
`hframes`/`vframes`, except each key holds a whole `AtlasTexture`. Trimmed
sprites still render correctly, because every `AtlasTexture` carries its own
region and margin.

You get full manual control in exchange: your own frame rate, your own node
paths, several sprites on one timeline, and non-uniform timing (holding a frame
longer than the rest). The cost is one resource reference per key rather than
the shared texture the generated library uses, which is not a concern at
character-rig sizes.


## Known issues

- TileSet import is no longer supported: Godot 3 had an API where a tile could be
  retrieved by its name. This is no longer available in Godot 4.


# Release notes

### 4.8.0 (unreleased)

* Generate an `AnimationLibrary` per sheet (`<sheet>.animations.tres`) from the
  animations exported by TexturePacker (requires TexturePacker 8.2.0 or newer
  with **Auto-detect animations** enabled)
* Animations drive `atlas`, `region` and `margin` of a single `AtlasTexture`
  for AnimationPlayer + Sprite2D — trimmed sprites and multipack sheets work
* Atlas and margin tracks only key each run of equal values at its first and
  last frame — sparse, but still correct when playing in reverse
  (`play_backwards()` or a negative `speed_scale`), where Godot applies
  discrete keys only as the playhead crosses them
* Reimports update the `AnimationLibrary` in place, so AnimationPlayers in
  open scenes pick up sheet changes without a scene reload
* Loop mode and speed changed in the Godot editor are preserved on reimport
* An existing `<sheet>.animations.tres` is never deleted
* A `.tpsheet` that is malformed or was written by another tool is now rejected
  with a single message naming the offending element, instead of a cascade of
  script errors and a half-written sprite folder
* An animation whose frames name sprites that are not on the sheet is skipped
  with a warning; the rest of the sheet still imports
* Fixed: with normal maps, generated resources embedded duplicate copies of
  the `CanvasTexture` instead of referencing the generated `.tres` file

### 4.7.1 (2026-07-07)

* Minor repository cleanup

### 4.7.0 (2026-06-23)

* Compatibility with Godot 4.7 import pipeline
* Register sheet images as import dependencies via `append_import_external_resource()`
* Reload imported textures with `CACHE_MODE_REPLACE_DEEP` so fresh imports are picked up
* Added fallback return in `_get_preset_name()` (required by Godot 4.7 parser)
* Guard recursive sprite cleanup against missing directories
* Clarified minimum supported Godot version as 4.3

### 4.3.0 (2025-12-08)

* Support sprites with normal map (use `CanvasTexture` if normal map is present)

### 4.2.0 (2025-06-11)

* Remove sprites no longer present on a sheet
* Refresh Godot UI after import

### 4.1.0 (2023-08-28)

* Fixed problem when sprite sheet was updated
* Improved error handling
* Removed TileSet importer code

### 4.0.1 (2022-10-13)

* The plugin now works with Godot 4 beta 2

### 4.0.0 (2022-10-04)

* The plugin now works with Godot 4
* The old version working with Godot 3 is now on the godot-3 branch

### 1.0.5 (2020-06-16)

* Fixed syntax to support Godot 3.2.2
* Fixed memory leak (thanks @2shady4u)
* Support additional image formats: webp, pvr, tga (thanks @AntonSalazar)
* Renamed **master** branch to **main**

### 1.0.4 (2018-12-11)

* Fixed syntax to support Godot 3.1

### 1.0.3 (2018-10-05)

* Reduced memory usage during import

### 1.0.2 (2018-04-18)

* Sprite sheets can now be placed in sub folders

### 1.0.1 (2018-03-14)

* Fixed order of import to prevent "No loader found on resources" error

### 1.0.0 (2018-03-12)

* Initial release


## License

[MIT License](LICENSE). Copyright (c) 2018 Andreas Loew / CodeAndWeb GmbH
