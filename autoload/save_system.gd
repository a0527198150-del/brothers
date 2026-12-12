extends Node
## SaveSystem (autoload, stub for stage 0): save and load, format versions, autosave.
## Files go to Constants.SAVE_DIR (user://saves). Format version: Constants.SAVE_FORMAT_VERSION.

@warning_ignore_start("unused_signal")
signal saved(slot: int)
signal loaded(slot: int)
@warning_ignore_restore("unused_signal")

## Slot used for autosave.
const AUTOSAVE_SLOT: int = 0

## Slot of the last save or load.
var slot: int = AUTOSAVE_SLOT
