class_name PixelDrawingDownload
extends RefCounted

## Hands a saved drawing to the player as a browser download. A web page can't
## open the computer's folders, so this is how a drawing leaves the browser.

const MIME_TYPE := "application/octet-stream"

## Download the file at `path`. Returns "" on success or a message to show.
static func start(path: String) -> String:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return "%s could not be downloaded." % path.get_file()
	JavaScriptBridge.download_buffer(bytes, path.get_file(), MIME_TYPE)
	return ""
