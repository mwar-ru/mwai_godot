class_name SoundManager
extends Node

const CONFIG_PATH: String = "user://sound_settings.json"
const ANDROID_CHANNEL_ID: String = "mwai_ai_replies_v1"
const ANDROID_NOTIF_ID: int = 4201
const SAMPLE_RATE: int = 44100

const MODE_OFF: String = "off"
const MODE_BACKGROUND: String = "background"
const MODE_ALWAYS: String = "always"

const SOUND_CHAT_REPLY: String = "chat_reply"
const SOUND_CHAT_THINKING: String = "chat_thinking"
const SOUND_CHAT_MCP: String = "chat_mcp"
const SOUND_GAME_SCENE: String = "game_scene"
const SOUND_ERROR: String = "error"

const SOUND_ORDER: Array[String] = [
	SOUND_CHAT_REPLY,
	SOUND_CHAT_THINKING,
	SOUND_CHAT_MCP,
	SOUND_GAME_SCENE,
	SOUND_ERROR,
]

var mode: String = MODE_BACKGROUND
var volume_percent: int = 80
var android_notifications_enabled: bool = true
var enabled_map: Dictionary = {
	SOUND_CHAT_REPLY: true,
	SOUND_CHAT_THINKING: true,
	SOUND_CHAT_MCP: true,
	SOUND_GAME_SCENE: true,
	SOUND_ERROR: true,
}
var custom_paths: Dictionary = {
	SOUND_CHAT_REPLY: "",
	SOUND_CHAT_THINKING: "",
	SOUND_CHAT_MCP: "",
	SOUND_GAME_SCENE: "",
	SOUND_ERROR: "",
}

var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _builtin_cache: Dictionary = {}
var _custom_cache: Dictionary = {}

func _ready() -> void:
	load_config()
	_ensure_players()

func _ensure_players() -> void:
	if not _players.is_empty():
		return
	for _i in range(2):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

static func get_sound_label(sound_id: String) -> String:
	match sound_id:
		SOUND_CHAT_REPLY:
			return "💬 Обычный ответ в чате"
		SOUND_CHAT_THINKING:
			return "🧠 Ответ в чате с размышлениями"
		SOUND_CHAT_MCP:
			return "🧩 Ответ в чате с MCP / инструментами"
		SOUND_GAME_SCENE:
			return "🎮 Сцена в Игре / Песочнице"
		SOUND_ERROR:
			return "⚠️ Ошибка ИИ"
		_:
			return sound_id

static func get_notification_title(sound_id: String) -> String:
	match sound_id:
		SOUND_CHAT_REPLY:
			return "Ответ готов"
		SOUND_CHAT_THINKING:
			return "Ответ с размышлениями готов"
		SOUND_CHAT_MCP:
			return "Ответ (MCP) готов"
		SOUND_GAME_SCENE:
			return "Сцена готова"
		SOUND_ERROR:
			return "Ошибка ответа ИИ"
		_:
			return "Ответ готов"

func set_mode(new_mode: String) -> void:
	if new_mode != MODE_OFF and new_mode != MODE_BACKGROUND and new_mode != MODE_ALWAYS:
		new_mode = MODE_BACKGROUND
	mode = new_mode
	save_config()
	if mode != MODE_OFF and OS.has_feature("android") and android_notifications_enabled:
		request_android_notification_permission()

func set_volume_percent(pct: int) -> void:
	volume_percent = clampi(pct, 10, 100)
	save_config()

func is_sound_enabled(sound_id: String) -> bool:
	return bool(enabled_map.get(sound_id, true))

func set_sound_enabled(sound_id: String, on: bool) -> void:
	enabled_map[sound_id] = on
	save_config()

func get_custom_path(sound_id: String) -> String:
	return str(custom_paths.get(sound_id, "")).strip_edges()

func set_custom_path(sound_id: String, path: String) -> void:
	var clean: String = path.strip_edges()
	custom_paths[sound_id] = clean
	_custom_cache.erase(sound_id)
	save_config()

func set_android_notifications_enabled(on: bool) -> void:
	android_notifications_enabled = on
	save_config()
	if on and OS.has_feature("android"):
		request_android_notification_permission()

func save_config() -> void:
	var data: Dictionary = {
		"mode": mode,
		"volume_percent": volume_percent,
		"android_notifications_enabled": android_notifications_enabled,
		"enabled_map": enabled_map,
		"custom_paths": custom_paths,
	}
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()

func load_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	var m_raw: String = str(d.get("mode", MODE_BACKGROUND))
	if m_raw == MODE_OFF or m_raw == MODE_BACKGROUND or m_raw == MODE_ALWAYS:
		mode = m_raw
	volume_percent = clampi(int(d.get("volume_percent", 80)), 10, 100)
	android_notifications_enabled = bool(d.get("android_notifications_enabled", true))
	var em: Variant = d.get("enabled_map", {})
	if em is Dictionary:
		for sid in SOUND_ORDER:
			if (em as Dictionary).has(sid):
				enabled_map[sid] = bool((em as Dictionary)[sid])
	var cp: Variant = d.get("custom_paths", {})
	if cp is Dictionary:
		for sid in SOUND_ORDER:
			if (cp as Dictionary).has(sid):
				custom_paths[sid] = str((cp as Dictionary)[sid]).strip_edges()

func notify_ai_event(sound_id: String, preview_text: String, is_in_background: bool) -> void:
	if mode == MODE_OFF:
		return
	if not is_sound_enabled(sound_id):
		return
	if mode == MODE_BACKGROUND and not is_in_background:
		return
	if OS.has_feature("android") and is_in_background and android_notifications_enabled:
		var posted: bool = _post_android_notification(
			get_notification_title(sound_id),
			_clean_preview_text(preview_text, sound_id)
		)
		if posted:
			# Если пользователь выбрал свой файл звука, можно дополнительно проиграть его, иначе системный звук уведомления уже сработал
			if get_custom_path(sound_id) != "":
				play_sound(sound_id)
			return
	play_sound(sound_id)

func preview_sound(sound_id: String) -> void:
	play_sound(sound_id)

func play_sound(sound_id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_players()
	if _players.is_empty():
		return
	var stream: AudioStream = _resolve_stream(sound_id)
	if stream == null:
		return
	var p: AudioStreamPlayer = _players[_next_player_idx % _players.size()]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	p.stop()
	p.stream = stream
	var lin: float = clampf(float(volume_percent) / 100.0, 0.05, 1.0)
	p.volume_db = linear_to_db(lin)
	p.play()

func validate_custom_sound_file(path: String) -> Dictionary:
	var clean: String = path.strip_edges()
	if clean == "":
		return {"ok": true, "message": "Используется встроенный звук"}
	if not FileAccess.file_exists(clean):
		return {"ok": false, "message": "Файл не найден"}
	var st: AudioStream = _load_custom_stream(clean)
	if st == null:
		return {"ok": false, "message": "Неподдерживаемый формат (нужен .wav, .ogg или .mp3)"}
	return {"ok": true, "message": "Пользовательский звук загружен"}

func _resolve_stream(sound_id: String) -> AudioStream:
	var cpath: String = get_custom_path(sound_id)
	if cpath != "":
		var cached: Variant = _custom_cache.get(sound_id, null)
		if cached is Dictionary and str((cached as Dictionary).get("path", "")) == cpath:
			var cst: Variant = (cached as Dictionary).get("stream", null)
			if cst is AudioStream:
				return cst as AudioStream
		var loaded: AudioStream = _load_custom_stream(cpath)
		if loaded != null:
			_custom_cache[sound_id] = {"path": cpath, "stream": loaded}
			return loaded
	if _builtin_cache.has(sound_id) and _builtin_cache[sound_id] is AudioStream:
		return _builtin_cache[sound_id] as AudioStream
	var built: AudioStreamWAV = _synthesize_builtin_sound(sound_id)
	_builtin_cache[sound_id] = built
	return built

func _load_custom_stream(path: String) -> AudioStream:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var ext: String = path.get_extension().to_lower()
	if ext == "wav":
		return AudioStreamWAV.load_from_file(path)
	if ext == "ogg":
		return AudioStreamOggVorbis.load_from_file(path)
	if ext == "mp3":
		return AudioStreamMP3.load_from_file(path)
	return null

# ===== ПРОЦЕДУРНЫЙ СИНТЕЗ 5 ЧИСТЫХ УВЕДОМЛЕНИЙ (44.1 kHz, 16-bit PCM) =====
# Первые 4 звука выполнены в едином мягком семействе (стиль OpenCode / маримба-колокольчик),
# 5-й (ошибка) — заметно более резкий нисходящий двойной сигнал тревоги.

func _synthesize_builtin_sound(sound_id: String) -> AudioStreamWAV:
	match sound_id:
		SOUND_CHAT_REPLY:
			# Мягкий двухнотный восходящий «дзинь» (E5 -> A5)
			return _render_notes_wav([
				{"start": 0.000, "dur": 0.19, "freq": 659.25, "amp": 0.42, "decay": 13.5, "attack": 0.006, "h2": 0.22, "h3": 0.06, "sharp": false},
				{"start": 0.082, "dur": 0.24, "freq": 880.00, "amp": 0.46, "decay": 11.0, "attack": 0.006, "h2": 0.18, "h3": 0.05, "sharp": false},
			], 0.34)
		SOUND_CHAT_THINKING:
			# Спокойный «размышляющий» трёхнотный перелив (D5 -> F#5 -> A5)
			return _render_notes_wav([
				{"start": 0.000, "dur": 0.20, "freq": 587.33, "amp": 0.36, "decay": 11.5, "attack": 0.009, "h2": 0.24, "h3": 0.08, "sharp": false},
				{"start": 0.088, "dur": 0.22, "freq": 739.99, "amp": 0.38, "decay": 10.5, "attack": 0.009, "h2": 0.22, "h3": 0.08, "sharp": false},
				{"start": 0.176, "dur": 0.27, "freq": 880.00, "amp": 0.42, "decay": 9.2, "attack": 0.010, "h2": 0.16, "h3": 0.06, "sharp": false},
			], 0.46)
		SOUND_CHAT_MCP:
			# Чёткий технологичный пинг инструмента (E5 -> B5 -> E6)
			return _render_notes_wav([
				{"start": 0.000, "dur": 0.14, "freq": 659.25, "amp": 0.38, "decay": 18.0, "attack": 0.004, "h2": 0.26, "h3": 0.10, "sharp": false},
				{"start": 0.070, "dur": 0.16, "freq": 987.77, "amp": 0.40, "decay": 16.0, "attack": 0.004, "h2": 0.22, "h3": 0.09, "sharp": false},
				{"start": 0.145, "dur": 0.22, "freq": 1318.51, "amp": 0.36, "decay": 13.0, "attack": 0.005, "h2": 0.14, "h3": 0.05, "sharp": false},
			], 0.38)
		SOUND_GAME_SCENE:
			# Тёплый мажорный аккорд-отклик сцены/песочницы (E5 -> G#5 -> B5)
			return _render_notes_wav([
				{"start": 0.000, "dur": 0.26, "freq": 659.25, "amp": 0.36, "decay": 9.5, "attack": 0.007, "h2": 0.20, "h3": 0.06, "sharp": false},
				{"start": 0.092, "dur": 0.28, "freq": 830.61, "amp": 0.38, "decay": 9.0, "attack": 0.007, "h2": 0.18, "h3": 0.05, "sharp": false},
				{"start": 0.184, "dur": 0.31, "freq": 987.77, "amp": 0.42, "decay": 8.0, "attack": 0.008, "h2": 0.16, "h3": 0.05, "sharp": false},
			], 0.52)
		SOUND_ERROR:
			# Более резкий нисходящий двойной сигнал ошибки (F#4 -> C4 с яркими нечётными гармониками)
			return _render_notes_wav([
				{"start": 0.000, "dur": 0.135, "freq": 369.99, "amp": 0.50, "decay": 7.5, "attack": 0.002, "h2": 0.28, "h3": 0.26, "sharp": true},
				{"start": 0.150, "dur": 0.220, "freq": 261.63, "amp": 0.54, "decay": 6.2, "attack": 0.002, "h2": 0.30, "h3": 0.28, "sharp": true},
			], 0.39)
		_:
			return _render_notes_wav([
				{"start": 0.000, "dur": 0.20, "freq": 659.25, "amp": 0.40, "decay": 12.0, "attack": 0.006, "h2": 0.20, "h3": 0.05, "sharp": false},
			], 0.24)

func _render_notes_wav(notes: Array[Dictionary], total_dur: float) -> AudioStreamWAV:
	var n_samples: int = maxi(1, int(ceilf(total_dur * float(SAMPLE_RATE))))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n_samples)
	var sr_f: float = float(SAMPLE_RATE)
	for note in notes:
		var t_start: float = float(note.get("start", 0.0))
		var dur: float = float(note.get("dur", 0.2))
		var freq: float = float(note.get("freq", 660.0))
		var amp: float = float(note.get("amp", 0.4))
		var decay: float = float(note.get("decay", 12.0))
		var attack: float = maxf(0.001, float(note.get("attack", 0.006)))
		var h2: float = float(note.get("h2", 0.2))
		var h3: float = float(note.get("h3", 0.06))
		var is_sharp: bool = bool(note.get("sharp", false))
		var i0: int = clampi(int(floorf(t_start * sr_f)), 0, n_samples)
		var i1: int = clampi(int(ceilf((t_start + dur) * sr_f)), 0, n_samples)
		for i in range(i0, i1):
			var lt: float = float(i - i0) / sr_f
			var env: float = exp(-lt * decay)
			if lt < attack:
				env *= (lt / attack)
			var rem: float = dur - lt
			if rem < 0.012:
				env *= clampf(rem / 0.012, 0.0, 1.0)
			var ph: float = TAU * freq * lt
			var s: float = sin(ph) + h2 * sin(ph * 2.0) + h3 * sin(ph * 3.0)
			if is_sharp:
				s += 0.15 * sin(ph * 5.0)
				s = tanh(s * 1.35)
			else:
				s *= 0.78
			buf[i] += s * amp * env
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(n_samples * 2)
	for i in range(n_samples):
		var v: float = clampf(buf[i], -0.96, 0.96)
		var iv: int = int(roundf(v * 32767.0))
		pcm[i * 2] = iv & 0xFF
		pcm[i * 2 + 1] = (iv >> 8) & 0xFF
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav

# ===== ANDROID НАТИВНЫЕ УВЕДОМЛЕНИЯ (СИСТЕМНЫЙ ЗВУК + ПРЕВЬЮ ОТВЕТА) =====

func request_android_notification_permission() -> void:
	if not OS.has_feature("android"):
		return
	var granted: PackedStringArray = OS.get_granted_permissions()
	for perm in granted:
		if str(perm) == "android.permission.POST_NOTIFICATIONS":
			return
	OS.request_permission("android.permission.POST_NOTIFICATIONS")

func _clean_preview_text(raw: String, sound_id: String) -> String:
	var s: String = raw.strip_edges()
	if s == "":
		return "Откройте приложение, чтобы посмотреть результат."
	# Снимаем BBCode и базовый Markdown для аккуратного текста в шторке Android
	var re_bb: RegEx = RegEx.create_from_string("\\[/?[a-zA-Z0-9_=#\"\\-\\s]+\\]")
	if re_bb != null:
		s = re_bb.sub(s, "", true)
	var bt: String = char(96)
	s = s.replace("**", "").replace("__", "").replace(bt + bt + bt, "").replace(bt, "")
	s = s.replace("\r\n", " ").replace("\n", " ").replace("\t", " ")
	var re_ws: RegEx = RegEx.create_from_string("\\s{2,}")
	if re_ws != null:
		s = re_ws.sub(s, " ", true)
	s = s.strip_edges()
	if s == "":
		return "Откройте приложение, чтобы посмотреть ответ." if sound_id != SOUND_ERROR else "Проверьте подключение или настройки провайдера."
	if s.length() > 150:
		s = s.substr(0, 147).strip_edges() + "..."
	return s

func _post_android_notification(title: String, body: String) -> bool:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return false
	var rt: Object = Engine.get_singleton("AndroidRuntime")
	if rt == null or not rt.has_method("getActivity"):
		return false
	var act_v: Variant = rt.call("getActivity")
	if JavaClassWrapper.get_exception() != null or act_v == null or not (act_v is JavaObject):
		return false
	var act: JavaObject = act_v as JavaObject
	var ctx_v: Variant = act.call("getApplicationContext")
	if JavaClassWrapper.get_exception() != null or ctx_v == null or not (ctx_v is JavaObject):
		return false
	var ctx: JavaObject = ctx_v as JavaObject
	var nm_v: Variant = ctx.call("getSystemService", "notification")
	if JavaClassWrapper.get_exception() != null or nm_v == null or not (nm_v is JavaObject):
		return false
	var nm: JavaObject = nm_v as JavaObject

	var use_channel: bool = false
	var ch_cls: Variant = JavaClassWrapper.wrap("android.app.NotificationChannel")
	if JavaClassWrapper.get_exception() == null and ch_cls != null:
		var ch_obj: Variant = (ch_cls as JavaClass).call("NotificationChannel", ANDROID_CHANNEL_ID, "Ответы ИИ", 4)
		if JavaClassWrapper.get_exception() == null and ch_obj != null and ch_obj is JavaObject:
			(ch_obj as JavaObject).call("setDescription", "Звуковые уведомления о готовности ответов ИИ")
			JavaClassWrapper.get_exception()
			nm.call("createNotificationChannel", ch_obj)
			if JavaClassWrapper.get_exception() == null:
				use_channel = true

	var b_cls: Variant = JavaClassWrapper.wrap("android.app.Notification$Builder")
	if JavaClassWrapper.get_exception() != null or b_cls == null:
		return false
	var b_v: Variant = (b_cls as JavaClass).call("Builder", ctx, ANDROID_CHANNEL_ID) if use_channel else (b_cls as JavaClass).call("Builder", ctx)
	if JavaClassWrapper.get_exception() != null or b_v == null or not (b_v is JavaObject):
		return false
	var b_obj: JavaObject = b_v as JavaObject

	var icon_res: int = 17301659
	var app_info: Variant = ctx.call("getApplicationInfo")
	if JavaClassWrapper.get_exception() == null and app_info != null and app_info is JavaObject:
		var ic_v: Variant = (app_info as JavaObject).get("icon")
		if JavaClassWrapper.get_exception() == null and (ic_v is int) and int(ic_v) != 0:
			icon_res = int(ic_v)

	b_obj.call("setSmallIcon", icon_res)
	b_obj.call("setContentTitle", title)
	b_obj.call("setContentText", body)
	b_obj.call("setAutoCancel", true)
	b_obj.call("setDefaults", -1)
	b_obj.call("setPriority", 1)
	JavaClassWrapper.get_exception()

	var big_cls: Variant = JavaClassWrapper.wrap("android.app.Notification$BigTextStyle")
	if JavaClassWrapper.get_exception() == null and big_cls != null:
		var big_v: Variant = (big_cls as JavaClass).call("BigTextStyle")
		if JavaClassWrapper.get_exception() == null and big_v != null and big_v is JavaObject:
			(big_v as JavaObject).call("bigText", body)
			b_obj.call("setStyle", big_v)
			JavaClassWrapper.get_exception()

	var pm_v: Variant = ctx.call("getPackageManager")
	var pkg_v: Variant = ctx.call("getPackageName")
	if JavaClassWrapper.get_exception() == null and pm_v != null and pm_v is JavaObject and pkg_v != null:
		var intent_v: Variant = (pm_v as JavaObject).call("getLaunchIntentForPackage", str(pkg_v))
		if JavaClassWrapper.get_exception() == null and intent_v != null and intent_v is JavaObject:
			(intent_v as JavaObject).call("addFlags", 536870912 | 67108864)
			var pi_cls: Variant = JavaClassWrapper.wrap("android.app.PendingIntent")
			if JavaClassWrapper.get_exception() == null and pi_cls != null:
				var pi_v: Variant = (pi_cls as JavaClass).call("getActivity", ctx, ANDROID_NOTIF_ID, intent_v, 134217728 | 67108864)
				if JavaClassWrapper.get_exception() == null and pi_v != null:
					b_obj.call("setContentIntent", pi_v)
					JavaClassWrapper.get_exception()

	var notif_v: Variant = b_obj.call("build")
	if JavaClassWrapper.get_exception() != null or notif_v == null:
		return false
	nm.call("notify", ANDROID_NOTIF_ID, notif_v)
	return JavaClassWrapper.get_exception() == null

func cancel_android_notifications() -> void:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return
	var rt: Object = Engine.get_singleton("AndroidRuntime")
	if rt == null or not rt.has_method("getActivity"):
		return
	var act_v: Variant = rt.call("getActivity")
	if JavaClassWrapper.get_exception() != null or act_v == null or not (act_v is JavaObject):
		return
	var ctx_v: Variant = (act_v as JavaObject).call("getApplicationContext")
	if JavaClassWrapper.get_exception() != null or ctx_v == null or not (ctx_v is JavaObject):
		return
	var nm_v: Variant = (ctx_v as JavaObject).call("getSystemService", "notification")
	if JavaClassWrapper.get_exception() == null and nm_v != null and nm_v is JavaObject:
		(nm_v as JavaObject).call("cancel", ANDROID_NOTIF_ID)
		JavaClassWrapper.get_exception()
