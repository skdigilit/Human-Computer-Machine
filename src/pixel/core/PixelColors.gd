class_name PixelColors
extends RefCounted

## The colours an "add color" block can offer. The block stores the index of
## its colour in this list, so only ever add new colours at the end: changing
## the order would silently recolour saved programs.

## Hex value meaning "no colour"; painting with it empties a cell.
const EMPTY := ""
## Keys used by ChoiceChip menu entries.
const KEY_LABEL := "label"
const KEY_ICON := "icon"
const KEY_COLOR := "color"
const ERASER_NAME := "eraser"
const ERASER_ICON := "eraser.fill"
const CUSTOM_NAME := "custom"

## Positions in LIST, named so the starter program reads clearly.
enum Pick { BLACK, WHITE, GRAY, RED, ORANGE, YELLOW, GREEN, SKY, BLUE, PURPLE, PINK, BROWN, SKIN, ERASER }

const LIST: Array[Dictionary] = [
	{KEY_LABEL: "black", KEY_COLOR: "#1A1A1A"},
	{KEY_LABEL: "white", KEY_COLOR: "#FFFFFF"},
	{KEY_LABEL: "gray", KEY_COLOR: "#8C8C8C"},
	{KEY_LABEL: "red", KEY_COLOR: "#E0393E"},
	{KEY_LABEL: "orange", KEY_COLOR: "#F28C28"},
	{KEY_LABEL: "yellow", KEY_COLOR: "#FFD23F"},
	{KEY_LABEL: "green", KEY_COLOR: "#3FA34D"},
	{KEY_LABEL: "sky", KEY_COLOR: "#5BC0EB"},
	{KEY_LABEL: "blue", KEY_COLOR: "#2E5EAA"},
	{KEY_LABEL: "purple", KEY_COLOR: "#7B4FB5"},
	{KEY_LABEL: "pink", KEY_COLOR: "#F28AB2"},
	{KEY_LABEL: "brown", KEY_COLOR: "#7A4A2B"},
	{KEY_LABEL: "skin", KEY_COLOR: "#EDB98A"},
	{KEY_LABEL: ERASER_NAME, KEY_ICON: ERASER_ICON},
]

const SWATCH_SIZE := 64
const SWATCH_BORDER := 5
const SWATCH_BORDER_COLOR := "#3A3526"

static var _swatches: Dictionary = {}

## Hex colour of a list entry, or EMPTY for the eraser.
static func hex_at(index: int) -> String:
	if index < 0 or index >= LIST.size():
		return EMPTY
	return String(LIST[index].get(KEY_COLOR, EMPTY))

static func name_at(index: int) -> String:
	return String(LIST[index][KEY_LABEL]) if index >= 0 and index < LIST.size() else CUSTOM_NAME

## A bordered square of colour, used as a menu picture so even white shows up.
static func swatch_texture(hex: String) -> Texture2D:
	if not _swatches.has(hex):
		var image := Image.create(SWATCH_SIZE, SWATCH_SIZE, false, Image.FORMAT_RGBA8)
		image.fill(Color.html(SWATCH_BORDER_COLOR))
		var inner := SWATCH_SIZE - SWATCH_BORDER * 2
		image.fill_rect(Rect2i(SWATCH_BORDER, SWATCH_BORDER, inner, inner), Color.html(hex))
		_swatches[hex] = ImageTexture.create_from_image(image)
	return _swatches[hex]
