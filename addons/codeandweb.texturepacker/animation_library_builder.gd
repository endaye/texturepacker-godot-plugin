# The MIT License (MIT)
#
# Copyright (c) 2018 Andreas Loew / CodeAndWeb GmbH www.codeandweb.com
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.

# Builds the AnimationLibrary for a sheet. Free of editor dependencies so the
# headless test suite can exercise the reimport behavior directly.

extends RefCounted

const ANIMATION_FPS := 10
const ANIMATION_FRAME_DURATION := 1.0 / ANIMATION_FPS

const ATLAS_TRACK := ".:texture:atlas"
const REGION_TRACK := ".:texture:region"
const MARGIN_TRACK := ".:texture:margin"

# how many frames the previous import wrote — see frame_count_of
const FRAME_COUNT_META := "texturepacker_frame_count"


func build(libraryFile, animations, spriteFrames) -> bool:
	var library = load_existing_library(libraryFile)
	remove_deleted_animations(library, animations)
	for animation in animations:
		var settings = animation_settings_for(library, animation.name)
		var frames = animation.frames.map(func(frameName): return spriteFrames[frameName])
		library.add_animation(animation.name, create_animation(frames, settings))

	if ResourceSaver.save(library, libraryFile) != OK:
		printerr("Failed to save resource " + libraryFile)
		return false
	library.take_over_path(libraryFile)
	return true


# AnimationPlayers in open scenes hold a reference to the cached library —
# update that instance in place so a reimport shows up without a scene reload
func load_existing_library(libraryFile):
	if ResourceLoader.exists(libraryFile, "AnimationLibrary"):
		var library = ResourceLoader.load(libraryFile, "AnimationLibrary", ResourceLoader.CACHE_MODE_REPLACE_DEEP)
		if library is AnimationLibrary:
			return library
	return AnimationLibrary.new()


func remove_deleted_animations(library, animations):
	var currentNames = animations.map(func(animation): return animation.name)
	for existingName in library.get_animation_list():
		if not currentNames.has(String(existingName)):
			library.remove_animation(existingName)


# keep loop mode and per-frame speed the user set on a previous import
func animation_settings_for(library, animationName):
	var settings = {"loop_mode": Animation.LOOP_LINEAR, "frame_duration": ANIMATION_FRAME_DURATION}
	if not library.has_animation(animationName):
		return settings

	var previousAnimation = library.get_animation(animationName)
	settings.loop_mode = previousAnimation.loop_mode
	var previousFrameCount = frame_count_of(previousAnimation)
	if previousFrameCount > 0 and previousAnimation.length > 0:
		settings.frame_duration = previousAnimation.length / previousFrameCount
	return settings


# The per-frame speed is length / frame count, so the frame count has to be the
# one the previous import WROTE, not the keys currently on the track: deleting a
# single region key in the Godot editor would otherwise stretch every remaining
# frame on the next import. Libraries written before this metadata existed fall
# back to counting keys, which is what they were built with anyway.
func frame_count_of(animation) -> int:
	if animation.has_meta(FRAME_COUNT_META):
		return int(animation.get_meta(FRAME_COUNT_META))

	var regionTrack = animation.find_track(REGION_TRACK, Animation.TYPE_VALUE)
	if regionTrack == -1:
		return 0
	return animation.track_get_key_count(regionTrack)


# the region track keeps one key per frame — it carries the frame timing that
# the reimport merge reads back; atlas and margin only key run boundaries
func create_animation(frames, settings):
	var animation = Animation.new()
	animation.loop_mode = settings.loop_mode
	animation.length = frames.size() * settings.frame_duration
	animation.set_meta(FRAME_COUNT_META, frames.size())
	add_animation_track(animation, ATLAS_TRACK, keys_at_run_boundaries(frames.map(func(frame): return frame.texture)), settings.frame_duration)
	add_animation_track(animation, REGION_TRACK, keys_per_frame(frames.map(func(frame): return frame.region)), settings.frame_duration)
	add_animation_track(animation, MARGIN_TRACK, keys_at_run_boundaries(frames.map(func(frame): return frame.margin)), settings.frame_duration)
	return animation


func keys_per_frame(values):
	var keys = []
	for index in values.size():
		keys.append({"index": index, "value": values[index]})
	return keys


# each run of equal values is keyed at its first AND last frame: backward
# playback applies keys only as they are crossed, so the run-end key is what
# restores the earlier value when playing across a change in reverse
func keys_at_run_boundaries(values):
	var keys = []
	for index in values.size():
		var startsRun = index == 0 or values[index] != values[index - 1]
		var endsRun = index == values.size() - 1 or values[index] != values[index + 1]
		if startsRun or endsRun:
			keys.append({"index": index, "value": values[index]})
	return keys


func add_animation_track(animation, trackPath, keys, frameDuration):
	var track = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, trackPath)
	animation.value_track_set_update_mode(track, Animation.UPDATE_DISCRETE)
	for key in keys:
		animation.track_insert_key(track, key.index * frameDuration, key.value)
