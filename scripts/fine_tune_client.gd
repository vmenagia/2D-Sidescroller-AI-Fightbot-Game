extends Node2D

signal upload_success(brain_path: String, version: int)
signal upload_failed(reason: String)

@export var base_url: String = "http://127.0.0.1:8000"
@export var bot_id: String = "bot_1"
@export var save_path: String = "res://models/bot_brain_advanced.onnx"
@export var checking_interval: float = 1.0

var _uploadRequest: HTTPRequest
var _downloadRequest: HTTPRequest
var _statusRequest: HTTPRequest
var _timer: Timer
var _is_checking: bool = false
var _version: int = 0 

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	print("molis mphkame")
	_uploadRequest = HTTPRequest.new()
	_downloadRequest = HTTPRequest.new()
	_statusRequest = HTTPRequest.new()
	_timer = Timer.new()
	_timer.wait_time = checking_interval
	
	add_child(_uploadRequest)
	add_child(_downloadRequest)
	add_child(_statusRequest)
	add_child(_timer)
	
	_uploadRequest.request_completed.connect(_on_upload_completed)
	_downloadRequest.request_completed.connect(_on_download_completed)
	_statusRequest.request_completed.connect(_on_status_completed)
	_timer.timeout.connect(_request_status)

func upload_data(training_data: Array) -> void:
	print("thes na kaneis upload")
	if training_data.is_empty():
		upload_failed.emit("No data found to upload")
		return
		
	var payload = {
		"bot_id" : bot_id,
		"frames" : training_data
	}
	
	var body = JSON.stringify(payload)
	var headers = PackedStringArray(["Content-Type: application/json"])
	var url = "%s/api/sessions/upload" % base_url.rstrip("/")
	
	var error = _uploadRequest.request(url, headers, HTTPClient.METHOD_POST, body)
	if error != OK:
		upload_failed.emit("Upload Request Error: " + str(error))
		print("Upload Request Error: " + str(error))
	
func _on_upload_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		upload_failed.emit("Upload failed (HTTP %d, result %d)." % [response_code, result])
		print("Upload failed (HTTP %d, result %d)." % [response_code, result])
		return
			
	_timer.start()
	_is_checking = true
	print("perimene zwo")
	_request_status()
	
func _request_status():
	if not _is_checking:
		return
		
	var url = "%s/api/bots/%s/status" % [base_url.rstrip("/"), bot_id]
	var error = _statusRequest.request(url,PackedStringArray(), HTTPClient.METHOD_GET)
	
	if error != OK:
		upload_failed.emit("Status request failed: " + str(error))
		print("Status request failed: " + str(error))
		_stop_checking()
	
func _on_status_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not _is_checking:
		return
		
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_stop_checking()
		upload_failed.emit("Status check failed (HTTP %d)." % response_code)
		print("Status check failed (HTTP %d)." % response_code)
		return
	
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	
	var status: String = str(parsed.get("status", ""))
	_version = int(parsed.get("version", 0))
	
	if status == "ready":
		_stop_checking()
		_download_model()
	elif status == "failed":
		_stop_checking()
		upload_failed.emit("Upload failed: " + str(parsed.get("error", "")))
		print("Upload failed: " + str(parsed.get("error", "")))
		
func _download_model():
	
	var url = "%s/api/bots/%s/model.onnx" % [base_url.rstrip("/"), bot_id]
	var error = _downloadRequest.request(url,PackedStringArray(), HTTPClient.METHOD_GET)
	
	if error != OK:
		upload_failed.emit("Download failed: " + str(error))
		print("Download failed: " + str(error))
		return
	
func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		upload_failed.emit("Download failed (HTTP %d)." % response_code)
		print("Download failed (HTTP %d)." % response_code)
		return
	
	var global_path = ProjectSettings.globalize_path(save_path)
	var base_dir = global_path.get_base_dir()
	
	if not base_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(base_dir)
	
	var file = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		upload_failed.emit("Failed to save to disk: " + str(save_path))
		print("Failed to save to disk: " + str(save_path))
		return
		
	file.store_buffer(body)
	file.close()
	upload_success.emit(save_path, _version)
	
func _stop_checking():
	_is_checking = false
	_timer.stop()
	print("teleiwse")
