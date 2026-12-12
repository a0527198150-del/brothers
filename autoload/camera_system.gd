extends Node
## CameraSystem (autoload, stub for stage 0): security cameras - which are installed or broken, the
## live feed, snapshots in turns, event recording, plate recognition, alerts.
## Holds camera ids and logs only. The camera Nodes live in the world (world/cameras/) and register
## by id; the rendering budget values are in Constants.CAMERA_*.

@warning_ignore_start("unused_signal")
signal camera_alert(camera_id: StringName, event_id: StringName)
signal camera_broken(camera_id: StringName)
signal plate_spotted(camera_id: StringName, plate: String)
signal live_camera_changed(camera_id: StringName)
@warning_ignore_restore("unused_signal")

## Ids of installed cameras.
var installed: Array[StringName] = []
## Ids of broken cameras.
var broken: Array[StringName] = []
## Id of the camera shown live, or &"" for none.
var live_camera: StringName = &""
## Recorded events, each { "camera_id": StringName, "event_id": StringName, "time": float }.
var event_log: Array[Dictionary] = []
