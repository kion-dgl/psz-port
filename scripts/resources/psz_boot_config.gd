class_name PSZBootConfig
extends Resource
## Boot sequence configuration (reference: retail DS C reference ov005 + ov000).

@export var online_mode_enabled: bool = false
@export var logo_hold_frames_30hz: int = 45
@export var logo_fade_seconds: float = 0.35
@export var logo_screens: Array[Texture2D] = []
