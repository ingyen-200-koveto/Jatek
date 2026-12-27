class_name Guard
extends RefCounted
## Looks after the start of the game. Every step of it is written down at once in user://start.txt (the machine and
## the steps, nothing about the player), so that a start that went wrong can be looked up afterwards. And a thread
## that does nothing else listens to the main loop: if that has given no sign of life for SILENCE seconds, the game
## is started again the plain way (see Game.plain), instead of leaving the player with a picture that stands still.

const LOG := "user://start.txt"
const KEEP := 160                     # lines of earlier starts that stay in the file
const SILENCE := 25.0
const LOOK := 250                     # ms between two looks at the main loop

var _beat := 0
var _thread: Thread
var _on := false
var _t0 := 0
var _doing := ""
var _last_note := ""

## The file is opened anew for every line: whatever happens next, the line is there.
func note(line: String) -> void:
	_doing = line
	_write("%8.2f  %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, line])
	beat()

static func _write(line: String) -> void:
	var f := FileAccess.open(LOG, FileAccess.READ_WRITE) if FileAccess.file_exists(LOG) else FileAccess.open(LOG, FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line(line)
		f.close()

func begin(plain: bool, quality: String) -> void:
	if FileAccess.file_exists(LOG):
		var old := FileAccess.get_file_as_string(LOG).split("\n")
		if old.size() > KEEP:
			var cut := FileAccess.open(LOG, FileAccess.WRITE)
			if cut:
				cut.store_string("\n".join(old.slice(old.size() - KEEP)))
				cut.close()
	var scr := DisplayServer.window_get_current_screen()
	_write("")
	_write("=== %s  %s%s" % [ProjectSettings.get_setting("application/config/version", ""), Time.get_datetime_string_from_system(false, true), "  plain start" if plain else ""])
	_write("%s %s, %s x%d, %d MB" % [OS.get_name(), OS.get_version(), OS.get_processor_name(), OS.get_processor_count(), int(OS.get_memory_info().get("physical", 0)) / 1048576])
	_write("%s, %s %s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version(), quality])
	_write("screen %s %.0f Hz, window %s mode %d" % [DisplayServer.screen_get_size(scr), DisplayServer.screen_get_refresh_rate(scr), DisplayServer.window_get_size(), DisplayServer.window_get_mode()])
	beat()
	if not plain:
		_on = true
		_thread = Thread.new()
		_thread.start(_listen)

func beat() -> void:
	_beat += 1

## The menu is there: nothing left to look after.
func done() -> void:
	note("the menu is there")
	_on = false

## Has the listener gone home? (It is let go of only then: nobody waits for it.)
func gone() -> bool:
	if _thread and not _thread.is_alive():
		_thread.wait_to_finish()
		_thread = null
	return _thread == null

## (Counted in looks, not by the clock: a computer that was asleep has not stood still.)
func _listen() -> void:
	var last := -1
	var quiet := 0
	while _on:
		OS.delay_msec(LOOK)
		if _beat != last:
			last = _beat
			quiet = 0
			continue
		quiet += 1
		if quiet * LOOK >= SILENCE * 1000.0 and _on:
			_write("stood still for %d s after: %s" % [int(SILENCE), _doing])
			again()
			return

## Starts the game anew and ends this one, whatever state it is in.
static func again() -> void:
	var args := OS.get_cmdline_args()
	var own := OS.get_cmdline_user_args()
	if not own.is_empty() and not args.has("--"):
		args.append("--")
		args.append_array(own)
	var id := OS.create_process(OS.get_executable_path(), args)
	_write("started again" if id > 0 else "could not be started again")
	if id > 0:
		OS.kill(OS.get_process_id())
