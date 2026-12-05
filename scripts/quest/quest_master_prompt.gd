class_name QuestMasterPrompt
extends RefCounted

## Усилитель инструкций ИИ-Мастера квестов (генерация кампаний, ходы ГМ и расширение актов).
## Автоматически подключается из ApiClient.send_chat() при is_game = true и expect_json = true.
const MARKER := "[QM-PRO]"

const ARCHITECT_RULES_FULL := """
[QM-PRO] СТАНДАРТ КАЧЕСТВА АРХИТЕКТОРА КВЕСТОВ (уровень «Космических рейнджеров 2»):
1. ЖИВОЙ МИР БЕЗ ПУСТЫХ КОМНАТ: у каждой локации своя атмосфера (запахи, звуки, детали, риски), запоминающийся NPC с речевой манерой и личным интересом, и минимум 2 содержательных действия (не просто «осмотреть комнату»).
2. НЕЛИНЕЙНОСТЬ И ЦЕНА ВЫБОРА: избегай линейной «кишки» — делай петли и обходные пути (сила / смекалка / дипломатия / хитрость). Действия должны иметь цену (время, HP, ресурсы, репутация одной фракции в обмен на другую) и ощутимые последствия.
3. АНТИ-СОФТЛОК: каждый предмет из requires/locked ОБЯЗАТЕЛЬНО выдаётся через inventory_add в достижимой незапертой локации (или лежит в стартовом инвентаре). Не добавляй «кнопок бесплатного фарма» без риска или расхода ресурсов.
4. ГРАММАТИКА И ТЕГИ: теги [локация: ...], [предмет: ...], [персонаж: ...], [важно: ...] разрешены ТОЛЬКО в полях desc/narration/prologue, и слова внутри тегов обязаны стоять в верном русском падеже («в [локация: тюремной библиотеке]», «без [предмет: схемы вентиляции]»). В названиях узлов, connections, inventory_add, requires, choices.text и preview — ТОЛЬКО чистый текст без тегов и markdown (предметы в именительном падеже).
5. СТРОГИЙ JSON: возвращай один валидный JSON-объект по запрошенной схеме без пояснений до или после него."""

const ARCHITECT_RULES_COMPACT := """
[QM-PRO] Качество квеста: нелинейный граф с петлями, живые NPC с характером, цена выбора (риск/ресурсы/репутация), 0 софтлоков (каждый ключ достижим). Теги [локация:/предмет:/персонаж:/важно:] только в desc/narration и в верном русском падеже; в keys/choices/inventory — чистый текст. Верни строго валидный JSON."""

const GM_TURN_RULES_FULL := """
[QM-PRO] СТАНДАРТ КАЧЕСТВА ГЕЙММАСТЕРА:
1. ПРИЧИНА И СЛЕДСТВИЕ: честно проверяй инвентарь, статы и обстановку. Не поддакивай невозможным действиям — если герой блефует, лезет напролом или нарушает правила мира, назначай реальные последствия (урон, потеря ресурса/репутации, тревога или гибель при безрассудстве).
2. НАГРАДА ЗА СМЕКАЛКУ: за умный, нестандартный ход вознаграждай уликой, новым предметом (inventory_add), новым проходом (new_connections) или изменением отношения NPC.
3. ПЛОТНАЯ ХУДОЖЕСТВЕННАЯ ПРОЗА: пиши 2 выразительных абзаца от второго лица (конкретика, диалоги с живым характером NPC, темп, без воды и канцелярита). Не повторяй дословно ввод игрока.
4. ОСМЫСЛЕННЫЕ ВАРИАНТЫ (choices): давай 2–4 разноплановых тактических хода (силовой / скрытный / дипломатичный / исследовательский) с кратким честным preview последствий и риска. Не дублируй очевидные переходы, если для них уже есть выходы на карте.
5. ЧИСТОТА ФОРМАТА: теги [локация:/предмет:/персонаж:/важно:] — ТОЛЬКО в narration и в правильном русском падеже; в choices, sub_actions.text/preview, inventory_add/remove и new_connections — чистый текст без тегов и markdown. Верни строго валидный JSON."""

const GM_TURN_RULES_COMPACT := """
[QM-PRO] Гейммастер: честные последствия по статам/инвентарю (без подыгрывания), награда за смекалку, 2 сочных абзаца с живыми NPC, 2–4 разноплановых choices. Теги [локация:/предмет:/персонаж:/важно:] только в narration в верном падеже; в choices/inventory/connections — чистый текст. Строго JSON."""

static func enhance_game_messages(messages: Array, compact_mode: bool = false) -> void:
	if messages.is_empty():
		return
	var sys_idx: int = -1
	for i in range(messages.size()):
		var m: Variant = messages[i]
		if m is Dictionary and str((m as Dictionary).get("role", "")) == "system":
			sys_idx = i
			break
	if sys_idx == -1:
		return
	var sys_dict: Dictionary = messages[sys_idx] as Dictionary
	var content: String = str(sys_dict.get("content", ""))
	if content == "" or (MARKER in content):
		return
	var low: String = content.to_lower()
	var is_architect: bool = ("world_graph" in low) or ("new_nodes" in low) or ("start_location" in low) or ("actions_by_location" in low) or ("архитектор" in low)
	var is_gm: bool = ("narration" in low) or ("гейммастер" in low) or ("sub_actions" in low) or ("damage_hp" in low)
	var addon: String = ""
	if is_architect:
		addon = ARCHITECT_RULES_COMPACT if compact_mode else ARCHITECT_RULES_FULL
	elif is_gm:
		addon = GM_TURN_RULES_COMPACT if compact_mode else GM_TURN_RULES_FULL
	else:
		return
	sys_dict["content"] = content.strip_edges() + "\n\n" + addon
	messages[sys_idx] = sys_dict
