# Changelog

All notable changes to **mwar's AI Playground** are documented in this file.

## [0.8.11]
### Fixed & Improved
- **Mobile Feed Overflow & Intermediate Agent Step Visibility** (`scripts/narrative_manager.gd`, `scripts/main.gd`):
  - Fixed unwrapped live placeholder labels (`wait_lbl`), device/queued badges, and long metadata footers stretching `messages_list` horizontally off narrow mobile screens during streaming and retry nudges.
  - Fixed `NarrativeManager._build_entry_widgets()` hiding assistant step cards whenever `narrative` was empty (`<mcp_call>`-only steps); step cards now render `· шаг N`, tool traces, thinking drawers, and stats reliably.
- **Transparent Flawed Attempts & `⚙️ Система` Trigger Tracking (Host + Remote Client)** (`scripts/mcp_agent_controller.gd`, `scripts/narrative_manager.gd`, `scripts/main.gd`):
  - Replaced silent `reset_live_stream_turn()` wipes with `_commit_flawed_attempt_and_queue_system_trigger()` across all 6 recovery guards (truncated calls, toolless intent/thinking-only nudges, hallucination/self-check guards, reasoning-loop retries, and stream-error retries).
  - Rendered `is_system_trigger` prompts as user-side **«⚙️ Система:»** cards with collapsible trigger text (excluded from permanent LLM context by default while individually inspectable and toggleable), and synced live `live_user_is_system` / `live_user_system_title` and empty-step resets to Remote Clients.
- **Compact Mobile Project Banner & Mid-Stream Project Switching** (`scripts/main.gd`):
  - Added a 200px minimum width on `left_row`, switched `btns` to a compact wrapping `HFlowContainer`, and shortened badge/button labels so the Project Banner stays readable on portrait phones.
  - Unlocked **«Папка»**, `ProjectPickerModal`, and **«Выйти»** during active generation by cleanly stopping/committing the in-flight turn in the current project before executing `_pending_post_agent_action` (`enter_project` / `exit_project`).

## [0.8.10]
### Fixed & Improved
- **Placeholder-Safe Markdown/URL Formatting & Structured Table Rendering (Host + Remote Client)** (`scripts/styles/common_style.gd`, `scripts/narrative_manager.gd`):
  - Isolated inline code, Markdown links (supporting balanced parentheses inside URLs), angle autolinks, and bare URLs with trailing formatting/bracket trimming (`*`, `_`, `~`, quotes, `[lb]`) before applying bold/strikethrough/italic (including word-boundary `_italic_`), fixing broken `**https://...**` → `]https://...**` BBCode output.
  - Added ordered list formatting and Markdown table fallback inside `CommonStyle.markdown_to_bbcode()` plus full GFM Markdown table parsing and responsive `GridContainer` + horizontal `ScrollContainer` rendering (`_create_table_block_panel()`) across finalized messages, intermediate agent notes, and live streaming on both host and remote client.
- **Clean Error/Interruption Banners & Legacy `[color=...]` Cleanup** (`scripts/main.gd`, `scripts/narrative_manager.gd`):
  - Replaced literal `[color=...]` BBCode tags emitted in Chat error, crash-recovery, model-refresh, and save entries with clean Markdown, updated `_strip_interruption_banners()`, added error card border tinting, and sanitized legacy `[color=...]` tags outside code blocks in Chat rendering.
- **Automatic Empty-Stream & Transient Stream-Error Retries** (`scripts/api_client.gd`, `scripts/mcp_agent_controller.gd`, `scripts/main.gd`):
  - Expanded `ApiClient`'s empty-stream auto-retry to recover even when the server returns non-zero bytes/SSE events (e.g. `finish_reason=tool_calls` with empty content) while keeping cancellation responsive during the retry timer.
  - Added up to 2 automatic retries with backoff in `McpAgentController.retry_after_stream_error()` (wired from `Main._on_stream_error()`) for transient stream drops, timeouts, connection resets, and HTTP 429/5xx responses.

## [0.8.9]
### Fixed & Improved
- **Native `tool_calls` Fallback, `<details>` Cleanup & Unparsed Tool-Call Recovery** (`scripts/api_client.gd`, `scripts/mcp_manager.gd`, `scripts/mcp_agent_controller.gd`, `scripts/narrative_manager.gd`, `scripts/project_mode_manager.gd`):
  - Captured OpenAI/Ollama/Gemini native `delta.tool_calls` / `functionCall` chunks in `ApiClient` and materialized them into `<mcp_call>` blocks when text content omits inline XML calls.
  - Added balanced JSON trailing-junk trimming in `_try_parse_call_json_variant()`, `<invoke>` tag support, `has_unparsed_tool_call_block()` with auto-retry and transparent fallback warnings (never silently hiding unparsed blocks), multi-pass empty `<details>`/`<summary>` cleanup in `strip_mcp_call_blocks()` and `clean_live_stream_preview()`, and explicit prompt rules banning `<details>` wrappers and toolless intent stubs.
- **Trailing Multi-Paragraph Intent Continuation & Thinking-Only Auto-Nudge** (`scripts/mcp_agent_controller.gd`):
  - Upgraded `_looks_like_unexecuted_intent()` to strip `<details>`/`<summary>` tags, inspect the trailing non-empty line and last sentence across multi-paragraph replies (up to 2400 chars), recognize `"вызываю"` and tool-name stubs alongside Russian/English present-continuous prefixes, auto-nudge thinking-only stops, and raise the nudge limit to `3`.

## [0.8.8]
### Fixed & Improved
- **Host & Client Parity: Device Badges, Synced Queue & Queue Actions** (`scripts/mcp_agent_controller.gd`, `scripts/narrative_manager.gd`, `scripts/main.gd`):
  - Fixed `McpAgentController` wiping `sender_device` on its second `begin_live_stream()` call; added `_cur_step_sender_device` across queued/step/final agent turns and rendered the `📱 <device>` badge on live, queued, step, and final user cards on both host and client.
  - Exported full queue metadata (`id`, `mode`, `target_kind`, `text`, `timestamp`, `no_context`, `temp_context`, `sender_device`) and `q_sig` in `_build_remote_host_snapshot()`, rendered synced queue cards on remote clients via `_remote_queue_items`, stopped client sends during active generation from clobbering the live card, and forwarded `remove_queue_item` / `interrupt_queue_item` actions to the host.
- **Real-Time Tool Call Visibility (Host & Client)** (`scripts/mcp_agent_controller.gd`, `scripts/main.gd`):
  - Tracked `_active_running_trace` inside `_sync_live_traces()` and included it in `peek_live_snapshot()`, replaced `live_tr.size()` with a status-aware `_compute_traces_sig()` hash in `rev_s` and on the client so `running -> OK/ERR` transitions push immediately, and yielded one `process_frame` before synchronous `project_manager.execute_tool()` calls so the running tool card renders immediately on the host.
- **Remote Client Thinking Toggle, Auto-Scroll, Typewriter Streaming & Per-Step Cards** (`scripts/mcp_agent_controller.gd`, `scripts/main.gd`):
  - Revealed `live_thinking_toggle_btn` during remote streaming whenever `live_thinking` is non-empty and persisted expanded finished thinking cards across `log_rev` rebuilds.
  - Replaced poll-time distance checks with user-scroll-aware `_remote_client_follow_bottom` so bottom auto-scroll stays active when new content arrives.
  - Fed polled `live_text` into the smooth typewriter reveal loop (with a client-tuned rate curve) instead of replacing card text in chunky jumps.
  - Exported current-step-only `live_traces` and `live_step_idx` so clients split multi-step agent turns into separate cards matching the host.
- **Web Search & Online Fetch Hardening** (`scripts/web_search_manager.gd`):
  - Deduplicated HTTP headers case-insensitively in `_http_request_raw()` (eliminating duplicate `User-Agent`/`Accept` headers that caused HTTP 400/422 errors), bumped `USER_AGENT` to `0.8.8`, and applied `BROWSER_UA` on HTML search/fetch endpoints.
  - Added `_sanitize_url()` (quotes/backticks/spaces/auto-`https://`), `_sanitize_search_query()`, numeric/typographic HTML entity decoding (`&#NNN;`, `&#xHHH;`, smart quotes, ellipses), HTML comment/embedded tag stripping, and `172.16.0.0/12`/`[::1]` safety checks.
  - Fixed `_extract_dev_tags()` with word-boundary matching, kept StackExchange `tagged` `;` separators unencoded, sanitized GitHub Issues qualifiers, validated SearXNG URL schemes, captured response `content-type` to skip binary downloads and preserve JSON/Markdown/plain text, and returned actionable hints on HTTP 401/403/404/429.
- **Ultra-Short Reasoning Loop Detector & Present-Tense Intent Continuation** (`scripts/main.gd`, `scripts/mcp_agent_controller.gd`):
  - Lowered `_detect_reasoning_loop()` minimum length to `56` and check cadence to `40`, added Rule 3a for ultra-short hesitation/action-chatter oscillation (`>= 8` lines such as `Пишу./Финал./Действую./OK./Хорошо.`), and lowered Rule 3b threshold to `14`.
  - Added Russian and English present-continuous intent prefixes and markers (such as `"читаю"`, `"смотрю"`, `"проверяю"`, `"reading "`, `"checking "`) to `_looks_like_unexecuted_intent()` so the auto-continue nudge catches mid-task stalls with zero tool calls.
- **Mobile Overflow, PC Feed Clipping & Device Back on Image Preview** (`scripts/ui/remote_connect_modal.gd`, `scripts/narrative_manager.gd`, `scripts/ui/image_viewer_modal.gd`, `scripts/main.gd`):
  - Converted rigid `HBoxContainer` rows/tabs/actions in `RemoteConnectModal` to responsive `HFlowContainer`, enabled autowrap/clip on checkboxes and labels, clipped sub-cards, removed rigid button widths, and connected viewport `size_changed` to `resize_modal()`.
  - Fixed `hdr_rtl` inheriting `SIZE_EXPAND_FILL` with `AUTOWRAP_OFF` inside `HFlowContainer`, enabled `clip_contents` and right margin on message/queued/code/trace/thinking/mode-box panels, and added a throttled deferred width-refit guard inside `_on_messages_list_sorted()`.
  - Handled `KEY_BACK`, `physical_keycode == KEY_BACK`, `ui_cancel`, and `MOUSE_BUTTON_XBUTTON1` in `ImageViewerModal`, checked `is_open or visible` consistently across handlers, and released GUI focus on open.

## [0.8.7]
### Fixed & Improved
- **Instant Client Message Visibility & Reduced Lag** (`scripts/remote_host_manager.gd`, `scripts/main.gd`):
  - Exported `live_user_text` and `live_sender_device` in `_build_remote_host_snapshot()`, rendered an immediate optimistic user bubble on client send, and synced host `live_user_text` onto the live card while generating.
  - Added separate `log_rev` delta caching so `chat_log` is only serialized/sent on real history changes, cached host `project_tree_rev` scans for 5 seconds, and gated client `update_smartbar_ui()` updates.
- **Independent Per-Device Scrolling** (`scripts/narrative_manager.gd`, `scripts/main.gd`):
  - Added `_keep_scroll_for_next_live_card` so a device scrolled up reading history stays pinned even when another device submits a new message.

## [0.8.6]
### Added & Improved
- **Vision Inspection for Project Images** (`scripts/project_mode_manager.gd`, `scripts/mcp_agent_controller.gd`):
  - Added `include_image` (`vision` / `view_image`) support to `project_inspect_image`, returning temporary raster previews for `.ico`/`.svg` and hinting vision-capable models to inspect the image directly when metrics are ambiguous.
- **Dedicated Read-Only Patch Notes & System Log Views** (`scripts/ui/patch_notes_view.gd`, `scripts/ui/system_log_view.gd`, `scripts/app_logger.gd`, `scripts/update_manager.gd`, `scripts/settings_drawer.gd`, `scripts/main.gd`):
  - Stopped dumping release notes and startup shell command outputs into chat feeds.
  - Added **PatchNotesView** (fetches/caches GitHub Releases, highlights current/previous/new versions, auto-opens post-update scrolled to previous version) and **SystemLogView** (persisted `user://system_events.json`, live filtering for `error`, `startup`, `background`, `remote`, copy/clear).
  - Fixed `UpdateManager._log_err()` calling nonexistent `AppLogger.error` instead of `err`.
- **Responsive Slash Commands Modal** (`scripts/ui/slash_commands_modal.gd`, `scripts/slash_command_manager.gd`):
  - Fixed horizontal overflow on narrow windows using responsive `HFlowContainer` wrapping and collapsed both the help banner and the new-command editor by default at the top.
- **Faster Large Scene Loading** (`scripts/narrative_manager.gd`):
  - Lowered eager initial render cap and added on-demand **«⬆️ Показать ещё …»** lazy batch loading for older chat history entries.
- **Remote Client/Host Tree, Images, Live Telemetry & Session Restore** (`scripts/remote_host_manager.gd`, `scripts/main.gd`, `scripts/narrative_manager.gd`):
  - Added `GET /api/project/tree` and `GET /api/project/image` with safe path-traversal checks and remote `ImageViewerModal` preview on clients.
  - Added persisted last active remote session (`user://remote_last_session.json`) with automatic reconnect on startup.
  - Streamed real-time `live_status_short`, `live_elapsed_sec`, `live_tokens`, `live_thinking`, `live_text`, and `live_traces` from host to client with delta-gated UI updates.
  - Tagged messages sent from remote devices with `sender_device` and rendered a `📱 <device>` footer badge on user cards.
- **Scroll Jump Fix, Diagnostic Logging & Short-Line Reasoning Loop Detector** (`scripts/narrative_manager.gd`, `scripts/main.gd`, `scripts/mcp_agent_controller.gd`):
  - Guarded scroll teardown before removing cards in `render_messages()`, paused background prepending during active generation, prevented un-laid-out anchors from snapping to `0`, marked programmatic scrolls in `smart_scroll`/`pin_live_stream_bottom_if_needed`, preserved client scroll on `log_sig` rebuilds, and stopped redundant `set_ui_locked()`/trace/thinking/live-card rebuilds on unchanged remote polls.
  - Added throttled `[SCROLL_JUMP]` and `[THINK_LOOP]` diagnostic entries to `mwai_last_run.log`.
  - Upgraded `_detect_reasoning_loop()` to catch short-line hesitation loops (lines `< 18` chars) and word-level vocabulary collapse, raising retry limit to 2 with an explicit anti-hesitation directive.

## [0.8.5]
### Added & Improved
- **Hard `Auto` / `Plan` / `Build` Mode Switcher in Project Mode** (`scripts/project_mode_manager.gd`, `scripts/mcp_agent_controller.gd`, `scripts/slash_command_manager.gd`, `scripts/ui/status_controls_popup.gd`, `scripts/main.gd`):
  - Added persisted `agent_mode` (`auto` | `plan` | `build`) in `user://project_mode.json` with tailored system prompt directives and remote host/client mirroring (including `rev_s` delta invalidation and disconnect restore).
  - Hard-blocked mutating project file tools, icon generation, mutating git/shell tools, and `file:path` auto-saving when `Plan` mode is active, while skipping `HALLUCINATION_GUARD` / `SELF_CHECK_GUARD` nudges during planning.
  - Added `/auto`, `/plan`, `/build` slash commands (with Russian aliases) and a 3-button mode selector plus live active-mode status header in `StatusControlsPopup` and the Project Banner.
- **Full Remote Workspace Mirroring (App-to-App LAN / Tailscale)** (`scripts/remote_host_manager.gd`, `scripts/theme_manager.gd`, `scripts/vendor_manager.gd`, `scripts/mcp_manager.gd`, `scripts/slash_command_manager.gd`, `scripts/ui/model_switcher_popup.gd`, `scripts/main.gd`):
  - Mirrored full host environment to connected clients without borrowing client layout/scale/fonts: providers & model lists (API keys stripped/masked on host), active model & reasoning settings, favorites, host-side vendor model refresh, MCP servers & global toggle, custom slash commands metadata, web search state, project status, and theme/bg-pattern/word-wrap preferences (preserving client OS detection when host theme mode is `SYSTEM`).
  - Mirrored active agent approval prompts from host to client so Allow/Decline actions resolve directly on the host.
  - Added `remote_readonly` guards and complete local backup/restore on disconnect across `ThemeManager`, `VendorManager`, `McpManager`, and `SlashCommandManager`.
  - Upgraded `RemoteHostManager` with non-blocking chunked TCP response writes, `rev`/`ws_rev` delta polling (`unchanged: true` fast path), and FIFO queued action delivery.
- **Autonomous Agent Reliability & Verification Upgrades** (`scripts/mcp_agent_controller.gd`, `scripts/project_mode_manager.gd`):
  - Added fuzzy anchor line-number & context snippet hints when `project_edit_file` fails to match `old_text`.
  - Added repeated identical tool-call loop breaker (`[LOOP_BREAKER]`), modified-file tracking preserved alongside the original task goal in compaction digests, and a one-shot post-edit verification nudge (`[SELF_CHECK_GUARD]`) before final completion.

## [0.8.4]
### Added
- **App-to-App LAN & Tailscale Remote Host / Client Mode** (`scripts/remote_host_manager.gd`, `scripts/ui/remote_connect_modal.gd`, `scripts/main.gd`, `scripts/settings_drawer.gd`, `scripts/slash_command_manager.gd`):
  - Added persisted Host Server mode (`TCPServer` on `0.0.0.0:18480`, UDP LAN discovery beacon on `18481`, device name, password, configurable per-connect password policy, token revocation, and local LAN/Tailscale IP list).
  - Added Client mode with remembered devices list (storing only host/token, never saving remote chat sessions locally), live LAN discovery, manual LAN/Tailscale connection, top `🌐 Подключено к: ...` banner, live state mirroring, action forwarding, and full local session restore on disconnect; accessible via Settings and `/remote`.
- **Per-Step Agent Message Cards, Tool Call Timestamps & Mid-Task Queue Injection** (`scripts/mcp_agent_controller.gd`, `scripts/narrative_manager.gd`, `scripts/main.gd`):
  - Prefixed every tool call trace header with `HH:MM:SS · ` execution timestamps.
  - Split multi-round tool executions into separate finalized message cards per step (each with its own tokens, elapsed time, speed, thinking, and tool traces) without injecting synthetic user bubbles between steps.
  - Drained queued chat messages immediately after each completed tool round and injected them into the active agent turn on the fly.
- **OS Autostart, Startup Slash Commands & Live MCP Status Indicators** (`scripts/settings_drawer.gd`, `scripts/ui/mcp_modal.gd`, `scripts/slash_command_manager.gd`, `scripts/ui/slash_commands_modal.gd`, `scripts/main.gd`):
  - Added cross-platform OS Autostart toggle (Windows Registry `HKCU\...\Run`, Linux `~/.config/autostart`, macOS `LaunchAgents`).
  - Added `run_on_startup` flag and **«⚡ Выполнять при запуске программы»** checkbox for custom slash commands so local servers like `llama-swap`/`llama-server` can launch automatically on startup.
  - Added live MCP working indicators in Settings Hub, Search/MCP/Commands page, and `McpModal`.
- **Native `.ico` Frame Decoder in `project_inspect_image`** (`scripts/project_mode_manager.gd`):
  - Added pure-GDScript decoding for embedded PNG and 32/24/8/4/1-bit DIB BMP frames inside `.ico` files.

### Fixed & Improved
- **Fast Startup for Huge Histories (1M+ tokens)** (`scripts/session_manager.gd`, `scripts/project_mode_manager.gd`, `scripts/narrative_manager.gd`, `scripts/main.gd`):
  - Switched autosave & project context writes to compact JSON plus fast-tail caches (`*_tail.json`) and background `Thread` hydration of older history entries with capped initial feed render tail.
- **Persistent Model Reasoning Metadata & Feed Scroll Snap-Back Fix** (`scripts/api_client.gd`, `scripts/ui/scroll_assist.gd`, `scripts/narrative_manager.gd`, `scripts/main.gd`):
  - Raised metadata reasoning priority above `/props` and runtime heuristics so `llama-swap` / OpenAI reasoning levels persist across restarts.
  - Notified `NarrativeManager.notify_user_scroll()` from `ScrollAssist` and custom scrollbars and restricted live auto-pinning strictly to active generation without upward scroll.
- **Anti-Hallucination & Anti-Reasoning-Loop Guards, Web Search Overhaul, Cutoff UX & Settings Cleanup** (`scripts/mcp_agent_controller.gd`, `scripts/web_search_manager.gd`, `scripts/mcp_manager.gd`, `scripts/narrative_manager.gd`, `scripts/ui/status_controls_popup.gd`, `scripts/settings_drawer.gd`, `scripts/main.gd`):
  - Added 0-tool hallucination/self-dialogue auto-nudge (up to 2×), live streaming `<think>` repetition loop detector with concise retry, unified `web_fetch` routing, and empty `<details>`/truncated-JSON cleanup.
  - Upgraded `web_search` with StackOverflow tech-tag extraction, GitHub Issues API, primary-tech anchor relevance filtering, and multi-engine result merging.
  - Auto-kept partial cutoff replies/traces in context, dismissed «▶ Продолжить с места обрыва» immediately on click or new message, and collapsed the continuation prompt with exact incoming token count.
  - Removed «Сессия и песочница» from Settings and moved Save/Load/Reset/Sandbox actions into the expandable chat status menu (`StatusControlsPopup`).

## [0.8.3]
### Added
- **Interactive HTML Demo / Preview Mode (`.mwai_preview/`) with Built-in Live-Reload Server** (`scripts/preview_server.gd`, `scripts/project_mode_manager.gd`, `scripts/main.gd`, `scripts/settings_drawer.gd`):
  - Added pure-GDScript `PreviewServer` (`TCPServer` bound strictly to `127.0.0.1:18420–18460`) serving `<PROJECT>/.mwai_preview/` with path-traversal protection, automatic live-reload script injection (`/__mwai_ver`), and safe read-only `/__project/...` asset access (blocking `.git`, `.mwai_project`, and `.env*`).
  - Added persisted `html_preview_mode` toggle in **Settings → Projects & Git**, automatic `.mwai_preview/` entry insertion into `.gitignore`, and dedicated agent system prompt guidance.
  - Added **«🌐 Демо»** / **«🌐 Создать демо»** button in the Project Banner with live running indicator (`🌐 Демо ●`), automatic browser live-reload bump on agent file edits, and clean server shutdown on project switch/exit.

## [0.8.2]
### Fixed & Improved
- **Qwen3.5/Qwen4 Native XML & BBCode `[mcp_call]` Tool-Call Parsing** (`scripts/mcp_manager.gd`):
  - Added `_try_parse_xml_function_call()` and `_infer_server_for_tool_name()` to execute native `<tool_call><function=TOOL><parameter=KEY>VAL</parameter></function></tool_call>` calls (including parameterless calls and safe string preservation for file contents) as well as square-bracket `[mcp_call]...[/mcp_call]` / `[tool_call]...[/tool_call]` blocks, stripping all variants cleanly from chat output.
- **Project Tree Scroll Thumb, Isolated Tree MMB & PC-Standard Click/Hold MMB Autoscroll** (`scripts/ui/scroll_assist.gd`):
  - Added full `Tree` support (`_find_tree_v_scrollbar`, `_hook_tree`, thumb handle, wheel, touch, PageUp/PageDown, and MMB) and blocked MMB/PageUp-Down over the Project Banner/Tree from falling through to `messages_scroll`.
  - Upgraded desktop MMB scrolling to match native PC browsers: a short MMB click toggles sticky autoscroll on until the next mouse click or `Esc`, while holding/dragging MMB scrolls until release.
- **`AGENTS.md` Merge Button Auto-Hide & Interactive Conflict Resolution** (`scripts/project_mode_manager.gd`, `scripts/main.gd`):
  - Upgraded the default template to `<!-- mwai-agents-template: v2 -->`, aligned `needs_agents_md_update()`, refreshed the Project Banner live via `_refresh_project_agents_banner_state()`, and required the agent to present numbered A/B/C conflict options instead of overwriting silently.
- **Consistent Icon Background Baking & Runtime-Safety Agent Rules** (`scripts/project_mode_manager.gd`, `scripts/git_github_manager.gd`):
  - Baked `bg_color`/`bg_gradient` into `save_svg_path` inside `_tool_generate_icon()` with a `>= 72%` `.ico` transparency warning, and added security (URL validation before shell launch, `User-Agent` + HTTP disposal), pre-commit batch review, and startup-crash/mock-blindspot prevention rules to `AGENTS.md` v2 and system prompts.

## [0.8.1]
### Fixed & Improved
- **Tool-Call XML Parsing, Truncation Auto-Retry & Live Stream Deduplication** (`scripts/mcp_manager.gd`, `scripts/mcp_agent_controller.gd`, `scripts/narrative_manager.gd`):
  - Matched paired outer `<tool_call>`/`<mcp_call>`/`<api_call>` blocks before inner `</function>` tags, recovered hybrid Qwen4 `<parameter=server":"project"{"tool":...` payloads, stripped orphan/unclosed tool tags cleanly, added automatic retry (up to 2×) on truncated/broken tool calls, and cleared the live stream body immediately when transitioning to tool execution so step notes never duplicate below running tool cards.
- **Light Theme Approval Button & Persistent Decision History Cards** (`scripts/main.gd`, `scripts/narrative_manager.gd`, `scripts/mcp_agent_controller.gd`):
  - Replaced invalid `pal["bg_input"]` in `_style_approval_banner()` with theme-aware subtle/white styling and explicit text colors, and recorded every user approval/decline/block decision as a permanent color-coded trace card (`kind == "approval"`) in the chat feed.
- **Code Block Word-Wrap with True Logical Line Numbering** (`scripts/ui/theme_manager.gd`, `scripts/settings_drawer.gd`, `scripts/narrative_manager.gd`, `scripts/main.gd`):
  - Added a persisted **«↩️ Перенос строк в блоках кода»** setting using `RichTextLabel.get_paragraph_count()` and `get_paragraph_offset()` so wrapped visual continuation lines remain unnumbered while diff highlights span every wrapped visual row.
- **Web Search Relevance Filtering, Query Normalization & Upgraded Multi-Engine Cascade** (`scripts/web_search_manager.gd`):
  - Added path/symbol query normalization, specific-vs-generic keyword relevance scoring (rejecting off-topic pages matching only generic words like `build`/`2025`), gzip-safe decoding, and an upgraded free fallback chain (DuckDuckGo HTML POST → Yahoo Search → DuckDuckGo Lite → StackOverflow JSON API → simplified query → Bing RSS → GitHub JSON API → Wikipedia) plus concise query guidance in the agent prompt.
- **Safe Non-Destructive `git_sync`, Protected `git_repair_state`, CI-Only Guard & Windows Cyrillic Repair** (`scripts/git_github_manager.gd`, `scripts/mcp_agent_controller.gd`):
  - Added `git_sync`, blocked `git_repair_state` from discarding unpushed commits without `force_discard_local=true` + danger confirmation, added `continue_rebase`, instructed CI-only agents not to probe with `project_run_command`, and added automatic CP1251→UTF-8 mojibake repair + UTF-8 Git/PowerShell encoding flags.
- **Project Tree Scroll Stability, Input-Aware Resume & Post-Compression Auto-Continue** (`scripts/main.gd`, `scripts/ui/scroll_assist.gd`, `scripts/mcp_agent_controller.gd`):
  - Fixed feed scroll drops when toggling/resizing/pinning the Project Tree and released `Tree` focus on feed wheel scroll; appended any text typed in the input field on Continue/Resume and triggered automatic resume after context-overflow auto-compression.

## [0.8.0]
### Fixed & Improved
- **Settings Updates Status (`v<null>`)** (`scripts/settings_drawer.gd`, `scripts/update_manager.gd`):
  - Fixed the Settings hub "Обновления" row showing `Доступно обновление v<null>!` on the latest version by reading `UpdateManager.last_release_info` with `compare_semver` validation instead of nonexistent `has_update`/`latest_version` properties, and cleared `last_release_info` when up to date.
- **Settings "Compress Context" Button Styling** (`scripts/settings_drawer.gd`):
  - Switched `🗜️ Сжать контекст` from permanent accent-active (`is_active=true`) styling to standard neutral action button styling (`is_active=false`).
- **Slash Commands Shell Editor Placeholder Highlight** (`scripts/ui/slash_commands_modal.gd`):
  - Removed the stray Godot default `current_line_color` bar and opaque inner `background_color` rectangle over the `llama-bg` placeholder in `_script_edit` (`CodeEdit`), added theme-aware placeholder/line-number/current-line colors, and restricted `highlight_current_line` to focused non-empty text.
- **Exact Adaptive Project Tree Height** (`scripts/main.gd`):
  - Measured true rendered `Tree` row metrics (`Font.get_height`, `v_separation`, `selected`/`panel` margins) plus a deferred exact refit via `get_item_area_rect()` on the last visible `TreeItem`, eliminating the persistent ~1-row vertical scrollbar when expanding folders below the height cap.
- **Auto-Nudge on Intent-Only Agent Turns & Clearer Local Command Warning** (`scripts/mcp_agent_controller.gd`, `scripts/settings_drawer.gd`):
  - Added `_looks_like_unexecuted_intent()` + automatic continuation nudge (up to 2 per turn) when a model announces an action without emitting any `<mcp_call>`, and clarified the local shell command safety hint in Projects & Git settings.

## [0.7.9]
### Fixed & Improved
- **Context Overflow Prevention & Seamless Auto-Recovery** (`scripts/api_client.gd`, `scripts/mcp_agent_controller.gd`, `scripts/main.gd`):
  - Calibrated `ApiClient.estimate_tokens()` for Cyrillic, code/JSON punctuation, and live server `usage.prompt_tokens` scaling, enforced a hard safety ceiling below `n_ctx`, added 3-stage mid-loop agent compaction (including pre-step-1), and added reactive HTTP 400 `exceed_context_size_error` recovery that caches `n_ctx`, compacts context, and resumes autonomously.
- **Empty Stream Auto-Retry & Thinking-Truncation Handling** (`scripts/api_client.gd`):
  - Tracked `raw_bytes_received`, `sse_events_count`, and `finish_reason`; added automatic one-time retry on 0-byte empty streams, graceful completion with preserved thinking on `finish_reason == "length"`, and concise diagnostics if empty.
- **Real File Line Numbers in Diff Blocks & Per-Action Web Sources** (`scripts/narrative_manager.gd`, `scripts/project_mode_manager.gd`):
  - Parsed `@@ -old +new @@` hunk headers in `NarrativeManager._compute_diff_line_labels()` to render true file line numbers and hunk range hints, and moved clickable web source lists inline onto each `web_search` / `web_fetch` trace card.
- **Scroll-to-Bottom Overlap Fix & Hardened Live Autoscroll** (`scripts/ui/scroll_assist.gd`, `scripts/narrative_manager.gd`, `scripts/main.gd`):
  - Registered `ui["project_banner"]` and `ui["approval_banner"]` in `ScrollAssist` viewport bounds/overlay checks so `↓` floats cleanly above the Project Banner, and fixed false autoscroll drops during layout growth and scrollbar sync.
- **Native Godot 4 Project Tree Crash Fix, Live Crash-Recovery Checkpoints & Clearer `AGENTS.md` Banner** (`scripts/main.gd`, `scripts/project_mode_manager.gd`, `scripts/mcp_agent_controller.gd`):
  - Deferred `TreeItem` placeholder removal (`remove_child` + deferred `free`) out of `Tree.item_collapsed`, added atomic live checkpoints (`user://live_recovery_checkpoint.json`), clarified `📄 AGENTS.md` / `+N док.` badge, and made `⇄ Обновить AGENTS.md` conditional.

### Added
- **External `.git` Self-Healing, Repo Visibility & Protected Rename** (`scripts/git_github_manager.gd`):
  - Added `git_repair_state` (safe rebase/merge/lock cleanup & detached-HEAD sync on in-project and external `--git-dir` without shell commands), `github_set_repo_visibility` (`public`/`private`), and `github_rename_repo` (always user-confirmed) across GitHub, Gitea/Forgejo, and GitLab.
- **Strict Repository Boundary Lock & Interactive Confirmation Gate** (`scripts/git_github_manager.gd`, `scripts/mcp_agent_controller.gd`, `scripts/main.gd`):
  - Added `GitGithubManager.check_repo_boundary()` with defense-in-depth enforcement inside `execute_tool_async()` and argument sanitization (`erase("_user_approved")`), strictly blocking non-matching repo names, `remote_url` changes/bindings, non-`origin` push/pull, local `origin` drift, repo renames, and remote-modifying shell commands unless explicitly approved via a red danger confirmation banner; removed legacy `default_github_repo` fallback for active projects.
  - Added a standard amber confirmation banner (**Approve & Run** / **Decline & Prepare Script**) for restricted Git/local-command actions when unchecked in Settings, while preserving full autonomy strictly inside the bound project repository when checkboxes are enabled.
- **Guided Progressive Projects & Git Settings Subpage** (`scripts/settings_drawer.gd`):
  - Replaced the 4 provider buttons with an `OptionButton` dropdown, added step-by-step setup when unconfigured, and organized the configured view into a compact connected header, explicit user-locked project repository card, permissions card, and collapsible paths/author sections.

## [0.7.8]
### Fixed & Improved
- **RFC 8259 Control-Character JSON Escaping, ANSI Stripping & Preserved Error Traces** (`scripts/api_client.gd`, `scripts/tool_result_processor.gd`, `scripts/mcp_agent_controller.gd`, `scripts/main.gd`):
  - Added `ApiClient.safe_json_stringify()` (escaping raw bytes `< 0x20` like `U+001B` ESC to `\u00XX`) and `ToolResultProcessor.strip_ansi_and_control()`, and fixed `Main._on_stream_error()` to preserve completed `traces`/`mcp_calls`, prior thinking, and accumulated `stats`.
- **Automatic `reasoning_effort` Error Recovery, Verified Level Caching & Clean 0-Token Resume** (`scripts/api_client.gd`, `scripts/main.gd`):
  - Added server error parsing for unsupported `reasoning_effort` with verified persistent caching (`efforts_verified = true`), middle-effort auto-selection (`high` for `[low, high, xhigh]`), live UI refresh via `reasoning_efforts_discovered`, and clean 0-token Resume without duplicating context.

## [0.7.7]
### Added
- **Multi-Level Reasoning Effort Selector (Online Providers & Local `llama-swap` / `llama.cpp` / `Ollama`)** (`scripts/api_client.gd`, `scripts/main.gd`, `scripts/ui/status_controls_popup.gd`, `scripts/slash_command_manager.gd`, `scripts/ui/vendors_modal.gd`):
  - Added full `reasoning_effort` support (`none`, `minimal`, `low`, `medium`, `high`, `xhigh`) mapped natively to OpenAI Chat & Responses (`reasoning_effort` / `reasoning.effort`), Azure OpenAI, OpenRouter (`reasoning.effort`), F5AI, Google Gemini 2.5/3 (`thinkingBudget` / `thinkingLevel`), Anthropic Claude (`thinking.budget_tokens`), Ollama (`think`), and `llama-swap`/`llama.cpp` (`reasoning_effort` + `chat_template_kwargs.enable_thinking`).
  - Extracted `reasoning_effort` defaults and optional `reasoning_efforts` arrays from `meta` / `meta.llamaswap` / `metadata` even when `reasoning_mode: "always"`, keeping the Thinking button unlocked to switch effort depth with per-model persistence (`user://model_reasoning_efforts.json`), a floating dropdown selector, badge indicator, and `/think <level>` command support.
- **Visual CI Artifact Inspection (`ci_fetch_artifact_images`)** (`scripts/git_github_manager.gd`, `scripts/mcp_agent_controller.gd`):
  - Added `ci_fetch_artifact_images` with 302-safe redirect downloading (stripping `Authorization`), Desktop `curl` fallback, and `ZIPReader` image extraction for GitHub Actions and GitLab CI artifacts.
  - Wired `McpAgentController` to attach extracted CI screenshots as multimodal images via `FileAttachmentManager.inspect_file()` into the next agent turn (with automatic compaction of older tool attachments) so Vision models can inspect CI screenshots and fix UI issues directly.
- **Hub-and-Subpages Settings Drawer Redesign** (`scripts/settings_drawer.gd`, `scripts/main.gd`):
  - Replaced the overloaded tabbed/long-scroll settings view with a compact zero-scroll **Hub** screen showing 7 live-status section rows (**Model & Context**, **Search, MCP & Commands**, **Projects & Git**, **Appearance & Display**, **Sounds & Notifications**, **Session & Sandbox**, **Updates**), each opening a dedicated subpage with `← Back` navigation integrated with `Esc` and Android Back.

## [0.7.6]
### Fixed
- **TLS Handshake Failures (`HTTPRequest result=5, status=0`) in Git/CI API & Web Search** (`scripts/git_github_manager.gd`, `scripts/web_search_manager.gd`):
  - Added explicit `TLSOptions.client()`, `Connection: close`, ephemeral-config Desktop `curl` fallback for persistent Godot TLS errors, and 3-retry resilience during CI status polling.
- **Web Search Empty Results, Tool JSON Escapes & `llama-swap` Metadata** (`scripts/web_search_manager.gd`, `scripts/mcp_manager.gd`, `scripts/api_client.gd`):
  - Upgraded `web_search` to cascade Bing RSS → DuckDuckGo Lite → DuckDuckGo HTML → Wikipedia with optional Tavily/Brave/SearXNG providers and honest network diagnostics.
  - Fixed invalid backslash escape sequences (e.g. `\d`, `\s`) inside JSON tool arguments and hybrid/unclosed `<tool_call>` XML blocks in `McpManager`.
  - Extracted `context_length` and reasoning metadata immediately from `meta` / `meta.llamaswap` / `metadata` in `ApiClient`.
- **Light Theme Project Tree Hover, Live Theme Switching Mid-Generation, MMB Thinking Scroll & Bottom Collapse Glitch** (`scripts/main.gd`, `scripts/narrative_manager.gd`, `scripts/ui/scroll_assist.gd`):
  - Added explicit Light/Dark `Tree` hover/selection colors and StyleBoxes so hovered filenames stay crisp in Light theme.
  - Implemented `NarrativeManager.refresh_live_stream_theme()` and live re-theming of active streaming cards, code blocks, traces, thinking box, fades, and Project Banner/Tree during generation.
  - Extended `ScrollAssist` to support MMB drag-scrolling inside scrollable `RichTextLabel` thinking boxes, and fixed awkward collapse animation jumps when collapsing tall blocks from their bottom button.

### Added
- **Multi-Provider Git & CI Hosting (GitHub, Gitea/Forgejo, GitLab, Generic Git) & 4-Tab Settings Drawer** (`scripts/git_github_manager.gd`, `scripts/settings_drawer.gd`):
  - Added per-provider hosting profiles with 100% seamless migration of existing v0.7.5 `github_token` configurations and provider-aware setup guides/API adapters.
  - Reorganized `SettingsDrawer` into 4 fixed segmented tabs (**AI**, **Appearance**, **Git**, **System**) and added Web Search provider configuration under **AI**.
- **AI App Icon Generation & User PNG Reference Compositing** (`scripts/project_mode_manager.gd`, `scripts/main.gd`, `scripts/mcp_agent_controller.gd`):
  - Added `project_inspect_image` and `project_generate_icon` with ThorVG SVG rasterization, pure-GDScript RGBA8 compositing over user-attached PNG/JPG/WebP references (crop, corner background removal, auto-trim, silhouette glow, squircle/circle masks, SVG overlays), and multi-size PNG/WebP/JPG/Windows `.ico` export.
- **Frosted Pinnable Project Tree, Full-Row Diff Highlights, Collapsed Tools, Chronological Agent Notes, Chat File Overwrite & Resume** (`scripts/main.gd`, `scripts/narrative_manager.gd`, `scripts/mcp_agent_controller.gd`, `scripts/file_attachment_manager.gd`):
  - Added GPU frosted backdrop blur on the Project Banner & expanded Tree, adaptive tree height, and a conditional `📌` Pin button (shrinking the chat feed cleanly above the tree when vertical space permits).
  - Added full-width GitHub/VS Code-style diff background highlights, collapsed-by-default completed tool traces, preserved intermediate agent notes, chat-mode diff + **«💾 Заменить исходный»**, and **«▶ Продолжить с места обрыва»** on interrupted/errored replies.

## [0.7.5]
### Added
- **Global External `.git` Root & Dynamic Per-Project Resolution** (`scripts/git_github_manager.gd`, `scripts/settings_drawer.gd`):
  - Added `external_git_root` (with native folder picker) so any project automatically resolves its external Git directory to `<external_git_root>/<reponame>.git` using `--git-dir` + `--work-tree` (falling back to standard in-project `.git` when empty).
  - Removed the global `default_github_repo` input in favor of dynamic per-project repo/origin derivation with a live preview line in `SettingsDrawer`.
- **Autonomous GitHub Repo Creation, CI Build Waiter & Extended Git Tools** (`scripts/git_github_manager.gd`, `scripts/mcp_agent_controller.gd`):
  - Added `github_create_repo` (`POST /user/repos`, guarded by `allow_push`) with automatic local/external `git init`, `core.bare=false`, and `origin` binding.
  - Added non-blocking `github_actions_wait` polling with live status callbacks, instant Stop-button cancellation, and automatic failed-job log retrieval on failure.
  - Added `git_pull`, `git_restore`, automatic `-u origin <branch>` upstream tracking on first `git_push`, and opt-in `project_run_command` behind `allow_local_commands` (OFF by default; GitHub Actions CI is the default verification workflow).
- **Built-in Collapsible One-Time Setup Guide & Token Scope Diagnostics** (`scripts/settings_drawer.gd`, `scripts/git_github_manager.gd`):
  - Added an expandable high-contrast setup guide directly inside the Git & GitHub settings card with a quick-open button for `https://github.com/settings/tokens`, and upgraded `test_connection_async()` to inspect `X-OAuth-Scopes` (`repo` / `workflow`) and verify `external_git_root`.
- **Dynamic Settings-Aware `AGENTS.md`** (`scripts/project_mode_manager.gd`, `scripts/main.gd`):
  - Wired `project_manager.set_git_manager(git_manager)` so generated, merged, and queried `AGENTS.md` templates reflect the user's active Git, push, external `.git`, and local-command settings.

### Fixed
- **Tool-Call JSON Parsing & Agent Routing Resilience** (`scripts/mcp_manager.gd`, `scripts/mcp_agent_controller.gd`):
  - Hardened `_try_parse_call_json_variant()` to strip nested markdown code fences inside `<mcp_call>` blocks and escape raw literal newlines/tabs inside JSON strings, expanded unfenced range matching to include `tool_call`, and updated `McpAgentController` routing so `project_run_command` and Git/GitHub tool aliases always dispatch reliably and refresh the project tree after repository state changes.

## [0.7.4]
### Fixed
- **Light theme readability on `VendorsModal` metadata hint card** (`scripts/ui/vendors_modal.gd`):
  - Explicitly styled the read-only YAML `TextEdit` (`read_only`/`normal` StyleBoxes, `font_readonly_color`/`font_color = pal["text"]`, monospace font), switched description text to high-contrast `pal["text"]`, and added explicit accent hover/pressed/focus colors on the collapsible toggle button.
- **Project Mode edge cases for autonomous agents** (`scripts/project_mode_manager.gd`, `scripts/mcp_agent_controller.gd`, `scripts/main.gd`):
  - Added `read_text_with_encoding()` with UTF-16 LE and UTF-8 BOM decoding, fixed `project_edit_file` failing on Windows `CRLF` files while preserving original line endings, fixed `project_search_text` returning empty results when targeting a single file (and skipped UTF-16 LE binary false positives), added tool/parameter name aliases, and refreshed the inline Project File Tree automatically after file changes.

### Added
- **Optional Auto-Context Compression** (`scripts/settings_drawer.gd`, `scripts/main.gd`, `scripts/mcp_agent_controller.gd`):
  - Added an opt-in **Auto-Context Compression** toggle (disabled by default) in `SettingsDrawer` supporting threshold configuration in either **% of model context window** or **fixed token count**, persisted in `user://settings.json`.
  - Triggers safely after turn completion (plain chat and multi-step agent runs) with anti-loop protection and preservation of the most recent exchange when ≥3 active turns exist, plus automatic mid-run compaction of older tool outputs inside `McpAgentController`.
- **Built-in Desktop Git & GitHub Actions Integration** (`scripts/git_github_manager.gd`, `scripts/settings_drawer.gd`, `scripts/mcp_agent_controller.gd`, `scripts/main.gd`):
  - Added `GitGithubManager` running Git asynchronously on a worker `Thread` with full support for both in-project `.git` and external `--git-dir` + `--work-tree` repositories (keeping `.git` outside working project folders).
  - Stored GitHub PAT and Git configuration strictly in `user://git_github_config.json` (never in project repos or `.git/config`), passed PAT securely via per-command `-c http.extraHeader`, and redacted tokens from all outputs.
  - Exposed 10 autonomous Project Mode tools (`git_status`, `git_diff`, `git_log`, `git_commit`, `git_push`, `git_branch`, `git_tag`, `git_init_or_sync_remote`, `github_actions_status`, `github_actions_logs` with 302-safe redirect fetching that strips `Authorization` before hitting Azure Blob Storage) plus Settings UI and a live connection test button.

## [0.7.3]
### Fixed
- **Code block line-number alignment & non-hijacking header horizontal scroll** (`scripts/theme_manager.gd`, `scripts/narrative_manager.gd`, `scripts/ui/scroll_assist.gd`):
  - Enforced monospace fonts across all 5 `RichTextLabel` font slots (`normal`, `bold`, `italics`, `bold_italics`, `mono`) and replaced the separate `RichTextLabel` gutter with a custom-drawn `Control` aligned directly to `code_rtl.get_line_offset(i)` baselines.
  - Replaced the nested horizontal `ScrollContainer` with a clipped viewport (`code_clip`) so mouse-wheel scrolling always scrolls the chat feed vertically, moved the horizontal `HScrollBar` into the code block header (synced live into `ScrollAssist`'s floating Sticky Header), and added Middle Mouse Button (MMB) horizontal drag-panning over overflowing code blocks.
- **MCP & Project tool-call parsing reliability** (`scripts/mcp_manager.gd`, `scripts/mcp_agent_controller.gd`):
  - Extended `McpManager.extract_mcp_calls()` and `strip_mcp_call_blocks()` to parse XML `<mcp_call>` / `<api_call>` / `<tool_call>` blocks in addition to fenced markdown and unfenced fallbacks, and accept both `"server"` and `"serverId"` keys.
  - Strengthened post-tool continuation instructions so Project Mode agents complete multi-step tasks autonomously without stopping prematurely after initial inspection calls.
- **Desktop text selection scrolling, SettingsDrawer click interception, and live auto-scroll drops** (`project.godot`, `scripts/styles/common_style.gd`, `scripts/ui/scroll_assist.gd`, `scripts/narrative_manager.gd`, `scripts/main.gd`):
  - Disabled `input_devices/pointing/emulate_touch_from_mouse` in `project.godot` and ignored emulated desktop touch events (`device == -1`) so LMB text selection never scrolls the feed.
  - Added overlay detection in `ScrollAssist` (`_has_blocking_overlay_open()`) to hide feed nav buttons, sticky header, and feed thumb handle while `SettingsDrawer` or any modal/popup is open, and prioritized open overlays in `_find_scroll_under_pos()`.
  - Stopped `NarrativeManager` and `Main` from disabling live streaming auto-scroll on plain mouse clicks, layout height growth, or minor transient scroll clamping.

### Added
- **Git-style unified diffs & file encodings in Project Mode** (`scripts/project_mode_manager.gd`, `scripts/file_attachment_manager.gd`, `scripts/mcp_agent_controller.gd`, `scripts/narrative_manager.gd`):
  - `project_write_file` and `project_edit_file` now support explicit encodings (`utf-8`, `utf-8-bom`, `utf-16le`), automatically default `.ps1`/`.psm1`/`.psd1` files to `utf-8-bom` (and preserve existing BOM on edits), and return unified diffs (`diff`, `diff_stats`, `file_path`, `rel_path`, `encoding`).
  - File modification traces auto-expand with a syntax-highlighted `diff` block plus quick **Open** and **Show in Folder** buttons; `file:path` generated blocks in Project Mode now save directly inside the active project directory.
- **Expandable Project File & Folder Tree with context menu** (`scripts/main.gd`):
  - Clicking the Project Banner title toggles an inline lazy-loaded `Tree` of project directories and files with double-click file opening and a right-click `PopupMenu` (Open, Show in Explorer / File Manager, Copy Relative Path, Copy Full Path, Refresh).
- **Quick MCP toggles, visible `AGENTS.md` merge controls, configurable agent step limit, and Project Mode session restore** (`scripts/mcp_manager.gd`, `scripts/project_mode_manager.gd`, `scripts/ui/status_controls_popup.gd`, `scripts/settings_drawer.gd`, `scripts/main.gd`):
  - Added persistent `global_enabled` and per-server quick toggles in `StatusControlsPopup`, visible **«⇄ AGENTS.md»** merge buttons plus the `project_get_standard_agents_template` tool (eliminating confusion with external MCP server instructions), a **«Лимит шагов агента (0 = ∞)»** setting in `SettingsDrawer` (default `0` = unlimited), and automatic restoration of the last active project on startup.

## [0.7.2]
### Fixed
- **In-session update download reliability** (`scripts/update_manager.gd`, `scripts/ui/settings_drawer.gd`):
  - Replaced long-lived reused `HTTPRequest` nodes with fresh per-request instances tagged by generation tokens (`_recreate_api_http()`, `_recreate_dl_http()`), explicit `TLSOptions.client()`, `Connection: close`, `Accept: application/octet-stream, */*`, and stale partial-archive cleanup.
  - Added a 22-second byte-progress stall watchdog with automatic non-threaded download retry, ZIP/APK integrity verification before running platform updaters, full platform fallback URL backfill on partial manifests, and made the **«🌐 Скачать с GitHub вручную»** fallback button always visible when an update is detected.
- **Status row expandable menu click & close behavior** (`scripts/main.gd`, `scripts/ui/status_controls_popup.gd`):
  - Set `MOUSE_FILTER_IGNORE` on `status_update_row` and `live_status_label` (keeping `MOUSE_FILTER_STOP` on the inline Update and Dismiss buttons) so clicking/tapping anywhere across the status bar opens `StatusControlsPopup`, and aligned its anchor to `status_drawer_panel`.
  - Added global `_input` outside-click and `Esc` handling plus backdrop input consumption and a 280 ms reopen debounce in `StatusControlsPopup` so clicking the status row or outside the popup closes it cleanly without immediately reopening.

### Added
- **Expanded Markdown code syntax highlighting** (`scripts/styles/common_style.gd`):
  - Raised the `highlight_code_bbcode()` character limit from `3500` to `32000` so longer scripts are no longer rendered as unhighlighted plain text.
  - Added full **Python** highlighting (triple-quoted multi-line strings, `f`/`r`/`b`/`u` string prefixes, decorators, dunder identifiers, and standard builtins) alongside dedicated syntax rules for **Rust, Go, C/C++/C#, Java/Kotlin/Swift/Dart, PHP/Ruby/Lua/GLSL, PowerShell/Bash/Shell, SQL, HTML/XML/SVG/Vue, CSS/SCSS, JSON/YAML/TOML/INI, Dockerfile, and Diff/Patch**.

## [0.7.1]
### Added
- **Project Mode recommended `AGENTS.md` & `/project_agents` command** (`scripts/project_mode_manager.gd`, `scripts/slash_command_manager.gd`, `scripts/main.gd`):
  - Automatically creates an anonymized recommended `AGENTS.md` in the project root on activation if none exists, including a two-script workflow pattern (Script 1: workspace & Git setup supporting separate project/repo paths and local gitignored config; Script 2: automated verification, commit, tag, and push to GitHub/CI).
  - Added built-in `/project_agents [merge | reset]` command: merges an existing project `AGENTS.md` with the built-in template via the AI agent by default, or overwrites it with the clean default template when called with `reset`.
- **Centralized & configurable Project Mode context storage**:
  - Moved per-project chat contexts and shared registry out of project repositories into `<Downloads>/mwai_playground/.mwai_project_default` by default (with backward-compatible read fallback for legacy v0.7.0 `<PROJECT>/.mwai_project/chat_context.json`).
  - Added **«📁 Контексты проектов»** folder selector (path input, native `FileDialog` browse, apply, and reset to default) in `SettingsDrawer` so users can point storage to synced cloud folders (e.g. OneDrive) for cross-device project context sharing.
- **Numbered Markdown code blocks & configurable code font size** (`scripts/narrative_manager.gd`, `scripts/ui/theme_manager.gd`, `scripts/ui/settings_drawer.gd`):
  - Added a pinned non-selectable line-number gutter with horizontal `ScrollContainer` (`AUTOWRAP_OFF`) to both finalized and live-streamed Markdown code blocks so logical line numbers stay pixel-aligned and are excluded from text selection/copy.
  - Reduced default automatic code block font size by 1 px (`clampi(main_font_size - 2, 9, 26)`) and added a **«Шрифт кода (Markdown)»** control (numeric `LineEdit`, `−`/`+`, and Auto reset) in `SettingsDrawer`.
- **Accurate decode `tok/s` throughput metric** (`scripts/api_client.gd`, `scripts/mcp_agent_controller.gd`, `scripts/narrative_manager.gd`):
  - Measures pure decode throughput excluding TTFT/prompt evaluation (preferring server `timings.predicted_per_second`, `timings.predicted_ms`, Ollama `eval_duration`, or `usage.completion_time`, falling back to `output_tokens / (last_token_time - first_token_time)`) and displays `%.1f tok/s` in assistant message footers and full-context copies.
- Added `chevrons_down` SVG pictogram to `IconManager`.

### Changed
- **Refined `ScrollAssist` feed navigation & thumb handle positioning** (`scripts/ui/scroll_assist.gd`):
  - Fixed **↑** (Step Up) and **↓** (Step Down) message navigation buttons in the top-right corner of the chat feed and **⇊** (Jump to Bottom + resume auto-scroll) in the bottom-right corner.
  - Positioned the quick-scroll thumb handle to the **left** of the fixed navigation column so buttons never jump horizontally when the thumb appears, and suppressed thumb activation during step-up/step-down message jumps.
- **Fixed `VendorsModal` adaptive height and portrait width** (`scripts/ui/vendors_modal.gd`):
  - Re-enabled tight content-fitted height on short views (capped at 85% viewport height when tall) and eliminated oversized minimum widths in the Detail screen so it fits cleanly inside vertical/portrait layouts.

## [0.7.0]
### Added
- **Project Mode («Ведение проекта»)** (`scripts/project_mode_manager.gd`, `scripts/ui/project_picker_modal.gd`):
  - Autonomous sandboxed file agent for Chat mode (`project_list_files`, `project_read_file`, `project_write_file`, `project_edit_file`, `project_delete_file`, `project_search_text`) strictly restricted to the chosen project directory and subdirectories with live tool-call traces in `McpAgentController`.
  - Automatic loading of root `AGENTS.md` (and local `.md` files referenced inside it) into the agent system prompt.
  - Isolated per-project chat persistence inside `<PROJECT>/.mwai_project/chat_context.json` (leaving regular Chat completely untouched in `user://last_session.json`), while `user://project_mode.json` caches only the last and recent project directory paths (defaulting to `Documents/Проект по умолчанию`).
  - Built-in `/project` (open last/default project or `/project off` to return to regular Chat) and `/project_select` (open `ProjectPickerModal`) slash commands, `StatusControlsPopup` shortcuts, and an active Project Banner with quick folder switch and exit controls.
- Collapsible Markdown code blocks (both finalized and live-streamed) with top toggle next to Copy, bottom collapse buttons (`▲ Свернуть`) on tall code blocks, expanded Thinking blocks, and MCP/Project tool traces, plus a floating **Sticky Header** in `ScrollAssist` that pins the active block's title, Copy, and Collapse controls while scrolling through it.
- Floating smart feed scroll navigation buttons in `ScrollAssist` (bottom-right of feed): **↑** jumps to the top of the current scrolled-past message and steps up message-by-message on subsequent clicks; **↓** smoothly jumps to the bottom and immediately re-enables live auto-scroll (`Main.resume_feed_autoscroll()` / `NarrativeManager.scroll_to_bottom_and_resume_autoscroll()`).
- Inline per-provider **Refresh Models** SVG button directly on provider headers in `ModelSwitcherPopup`, allowing model list refresh and reasoning/context cache reset without opening Provider Settings.
- Standardized local server `metadata` parsing in `ApiClient` (`reasoning_mode`, `reasoning_effort`, `reasoning`, `supports_thinking` in `meta` / `meta.llamaswap`), `reasoning_effort: "none"` payload support on local OpenAI-compatible servers in fast mode, and a collapsible YAML `metadata` hint card with copy button for local providers in `VendorsModal`.
- Added `brain_lock`, `bolt_lock`, `folder_code`, and `folder_open` SVG pictograms to `IconManager`.

### Changed
- Enforced strict reasoning lock in `Main` and `StatusControlsPopup`: models detected as `thinking_only` or `no_thinking_only` now disable the thinking toggle button with `brain_lock` / `bolt_lock` SVG icons and block conflicting `/think` / `/fast` commands until provider models are manually refreshed (which clears cached reasoning and context entries via `ApiClient.clear_provider_caches()`).
- Redesigned assistant message footers in `NarrativeManager` into a full-width compact `HFlowContainer` (compact `host:port`, condensed token breakdown, thinking toggle, and timestamp) to eliminate narrow multi-line wrapping.
- Fixed `VendorsModal` prematurely shrinking below the 85% viewport height ceiling on both List and Detail screens.

### Fixed
- Fixed **«Открыть папку с файлом»** on AI-generated files opening the Windows Documents folder instead of `Downloads/mwai_playground/generated_files`: `FileAttachmentManager.open_containing_folder()` now uses native `OS.shell_show_in_file_manager()` with a normalized Windows path and proper two-argument `explorer.exe` fallback.
- Never drop live reasoning tokens when a model emits thinking while `fast_mode` is enabled in the UI: `ApiClient` now streams and persists all thinking tokens into the collapsible «Мысли» block and immediately locks the model as `thinking_only` on the fly.
- Fixed auto-scroll staying permanently paused for the rest of a generation after scrolling up and returning to the bottom (`Main.append_latest_narrative_entry()` now honors `_live_stream_state["auto_scroll"]`).

## [0.6.9]
### Changed
- Redesigned `VendorsModal` (`scripts/ui/vendors_modal.gd`) into a clean two-screen master-detail interface inside the modal:
  - **Providers List screen**: compact rows displaying only the enable checkbox, clickable provider name row with right chevron, and trash delete button, keeping the list scannable on both desktop and mobile.
  - **Provider Detail screen**: dedicated per-provider configuration view with a **Back** button (also wired to `Esc` and Android Back via `VendorsModal.handle_back_request()` in `main.gd`), active toggle, clickable limit hints, connection settings, 12B Safe Mode, timeout, searchable models list, and favorites.
  - Creating a custom provider now navigates directly into its Detail screen, and emoji controls inside `VendorsModal` were replaced with theme-tinted SVG pictograms via `IconManager`.

### Added
- Persistent `deleted_builtin_ids` tracking in `VendorManager` (`scripts/vendor_manager.gd`): deleting any built-in preset provider via the trash button now keeps it permanently removed across restarts instead of silently re-adding it on startup.
- Explicit **"Вернуть стандартных провайдеров"** button (`VendorManager.restore_default_presets()` and `get_missing_default_presets_count()`) to restore missing built-in presets on demand without overwriting existing entries.
- Added `arrow_left`, `chevron_right`, `rotate_ccw`, `plus`, `refresh`, `eye`, `eye_off`, and `star` SVG pictograms to `IconManager`.

## [0.6.8]
### Added
- Built-in cross-platform `ImageViewerModal` (`scripts/ui/image_viewer_modal.gd`) and `FileAttachmentManager.load_model_preview_image()`: clicking/tapping any image attachment (pending strip, chat/game history, or AI-generated image) opens the exact image sent to the LLM with resolution/format/compression metadata, full touch gesture support (2-finger pinch-to-zoom, 1-finger pan, double-tap 2×, native trackpad magnify/pan), mouse wheel/drag/double-click, keyboard shortcuts (`Ctrl++`, `Ctrl+-`, `Ctrl+0`, `Esc`), Android Back handling, and an external OS open button.
- Adaptive 4-button `input_actions_grid` (`GridContainer`) beside the input field containing SVG icon buttons for **Thinking/Fast**, **Web Search**, **Attach File**, and **Send/Stop**, dynamically switching between **1 column (4 rows)** when base input height permits, **2×2**, and **1 row (4 columns)** for compact base input heights.

### Fixed
- Fixed clicking the status row not opening `StatusControlsPopup`: replaced the `PanelContainer` target (which lacked a `pressed` signal) with a full-rect native flat `Button` hitbox with hover styling inside `ui_builder.gd` and explicitly synced `top_level` popup viewport bounds in `StatusControlsPopup._position_panel()`.
- Fixed `fast_mode_btn` leaking beneath the input field in v0.6.7 due to `LayoutController.apply_responsive_layout()` forcing hidden legacy buttons visible, and stopped `LayoutController` from overwriting the SVG icon on `copy_all_button` with emoji text.

## [0.6.7]
### Added
- Full file attachment pipeline (`scripts/file_attachment_manager.gd`) supporting multi-file picker, window Drag & Drop, and `Ctrl+V` clipboard paste (native clipboard images saved persistently to `Downloads/mwai_playground/clipboard_cache` + Windows Explorer file drop list), automatic image downscaling/compression (up to 1600 px), text/code sniffing, Office XML extraction (`.docx`, `.xlsx`, `.pptx`, `.odt`), native PDF attachments for Gemini/Anthropic/OpenAI Responses, and multimodal payloads across all 7 protocols in `ApiClient`.
- Instant local file validation before calling the LLM: unsupported files are flagged with an amber out-of-context badge while still allowed into the chat feed without entering AI context, and empty-text messages with at least one supported file can be sent directly.
- AI file generation in chat: answers containing `\`\`\`file:name.ext` or `<generated_file name="...">` blocks are automatically saved to `Downloads/mwai_playground/generated_files` (including minimal `.docx` generation via `ZIPPacker`) and rendered as clickable file cards with **Open** and **Open Folder** actions.
- Built-in `/clear_clipboard_cache` slash command (aliases `/clearclip`, `/clipcache`, agent-capable) and status drawer button to clear cached clipboard images.
- `IconManager` (`scripts/ui/icon_manager.gd`) providing DPI-aware, theme-tinted SVG pictograms across the top bar, input dock, status drawer, and file cards.
- Upward-expanding grouped `StatusControlsPopup` (`scripts/ui/status_controls_popup.gd`) triggered by tapping/clicking the status row, showing both SVG icons and full text labels in every layout.

### Changed
- Decluttered the bottom input dock: moved all mode toggles, bulk context controls, context compression, and Find-in-Page into `StatusControlsPopup`, leaving only the active-mode status trigger + Copy button on the status row and Paperclip + Send/Stop beside the input field.
- Removed duplicate unversioned archive copies (`mwai_godot-windows.zip`, `mwai_godot-linux.zip`, `mwai_godot-android.apk`) from `.github/workflows/release.yml` and updated `UpdateManager._build_fallback_assets()` to use versioned asset URLs exclusively.

### Fixed
- Restored real-time visibility of MCP, Custom API, Web Search, local filter, and Slash command tool calls during multi-step agent streaming: `NarrativeManager` now maintains a persistent `live_stream_traces_box` above the live stream body across agent turns, and `McpAgentController` renders each call immediately as `⏳ Выполняется...` before execution and updates it live to `✓ OK` / `⚠️ Ошибка` with expandable arguments and results upon completion.

## [0.6.6]
### Added
- Always-editable input during AI generation with a dynamic Send / Stop button (short click cleanly cancels the active stream and advances the queue; holding Stop for 3 seconds with a live countdown cancels generation and clears the entire queue).
- Unified global FIFO request queue (`Main.request_queue`) spanning Chat, Game turns, and Sandbox creation/edits with inline queued user + assistant placeholder cards below the active stream, **⚡ Вклиниться** (clean interrupt + immediate promote) and **✕ Убрать** actions, plus `NarrativeManager.heal_partial_markdown()` and `ApiClient.stream_canceled` so canceled replies stay cleanly formatted in context.
- Per-command opt-in **"🤖 Доступно агенту"** setting (disabled by default) in `SlashCommandManager` and `SlashCommandsModal` for both Desktop custom shell commands and safe built-in commands, with Chat-mode-only agent invocation in `McpAgentController`.

### Fixed
- Fixed MCP tool calls dropping mid-session with `HTTPRequest (result=5, HTTP 0)` until restart: added `Connection: close`, explicit `TLSOptions`, non-threaded retry, fresh `HTTPClient` fallback (with TLS fallback on persistent handshake errors), and automatic `Mcp-Session-Id` reset + re-initialization in `McpManager.call_tool()`.
- Fixed live streaming Markdown glitches during multi-step MCP agent replies (glued step boundaries like `\`\`\`Text`, raw `\`\`\`mcp_call` tool blocks, stray trailing backticks, and unclosed inline formatting) via `Main.reset_live_stream_turn()`, `NarrativeManager.clean_live_stream_preview()`, and `_heal_live_inline_md()`.
- Fixed feed scroll getting pinned to the bottom during streaming: `notify_user_scroll()` now immediately disables `auto_scroll` on mouse wheel up, drag, pan gesture, or scrollbar drag up, and only re-enables auto-follow when the user returns within 18 px of the bottom.
- Fixed silent startup exit on Windows 11 builds where Hyper-V/WSL dynamic excluded port ranges reserve UDP port `49873`: single-instance detection now verifies a fresh foreign PID heartbeat before exiting and falls back cleanly to non-ephemeral/ephemeral ports (`38741..38743`, `0`) or file-based wakeup.
- Fixed unsaved custom command form fields being wiped in `SlashCommandsModal` when expanding built-in commands or rebuilding UI, preserved custom audio path drafts in `SettingsDrawer`, and rendered crisp SDF `CheckBox` icons in `ThemeManager`.

## [0.6.5]
### Added
- Slash command system (`scripts/slash_command_manager.gd`, `scripts/ui/slash_command_popup.gd`, `scripts/ui/slash_commands_modal.gd`) with live `/` autocomplete above the chat input (`Up`/`Down`/`Tab`/`Enter`/`Esc` navigation) and 25 built-in non-deletable commands (`/help`, `/compact`, `/clear`, `/status`, `/context`, `/model`, `/think`, `/fast`, `/nocontext`, `/temp`, `/search`, `/commands`, `/providers`, `/mcp`, `/settings`, `/find`, `/copy`, `/export`, `/import`, `/theme`, `/chat`, `/game`, `/sandbox`, `/stop`, `/quit`).
- Desktop-only custom shell commands persisted in `user://slash_commands.json`, automatically detecting PowerShell 7 (`pwsh`) / Windows PowerShell on Windows or Bash/Zsh on Linux/macOS, sourcing `$PROFILE` / `~/.bashrc` / `~/.zshrc`, supporting full multi-line scripts, and explicitly disabling shell history persistence (`PSReadLine SaveNothing` / `unset HISTFILE`).
- Dual execution modes for custom commands: non-blocking background one-shot execution with timeout protection and chat output capture (default), plus an optional **"Выполнение в терминале"** toggle to launch long-running interactive commands in a visible Windows Terminal / PowerShell / OS terminal window.
- OS-aware PowerShell and Bash/Zsh `CodeHighlighter` syntax highlighting and mode limitation guidance inside `SlashCommandsModal`, plus `ApiClient.cancel_active_stream()` to power `/stop`.

### Fixed
- Fixed local context-window detection on `llama-swap` and `llama-server` staying stuck at stale cached values (e.g. `64k` after updating `-c 131072`): added `localhost -> 127.0.0.1` fallback to `_http_json_get`, handled all `/running` and `/v1/models` `status.value`/alias formats, added fallback probes to `/props?model=` and `/slots`, and triggered live refresh on local HTTP 200 stream start, model refresh, and `/status` / `/context`.

## [0.6.4]
### Added
- Automatic reasoning / fast-mode detection and switching for provider-locked models (`thinking_only` and `no_thinking_only`): reads `llama-swap` `meta.llamaswap.aliases`, `llama-server` `/props` (`reasoning_budget == 0` and `n_ctx` via `/running` without triggering unintended model loads), Ollama `/api/show` `capabilities`, OpenRouter `supported_parameters`, conservative model-ID heuristics, and runtime observation, with lock badge UI (`🔒⚡` / `🔒🧠`), preserved preferred mode for hybrid models, and one-click manual unlock.
- Full support for **OpenAI Responses API** (`/v1/responses`) and **Azure OpenAI** (`api-key` header + `api-version` query handling), bringing the protocol picker to 7 standard API types alongside OpenAI Chat, Ollama, Anthropic, Google Gemini, and F5AI, plus a disabled built-in `llama-swap / llama.cpp` preset.
- Automatic `localhost -> 127.0.0.1` IPv4 connection fallback and `chat_template_kwargs: {"enable_thinking": false}` support for local OpenAI-compatible servers (`llama-server --jinja`, vLLM, LM Studio).

### Fixed
- Fixed protocol `OptionButton` dropdowns inside `VendorsModal` sometimes closing immediately upon click by switching option buttons to `ACTION_MODE_BUTTON_RELEASE`, removing redundant `PopupMenu` size overrides during `about_to_popup`, and pausing deferred modal resizing while a dropdown is open.
- Synced active vendor `base_url`, `protocol`, and `auth_token` immediately when edited inside `VendorsModal` without requiring re-selection of the model.

## [0.6.3]
### Added
- `SoundManager` (`scripts/sound_manager.gd`) with 5 distinct procedural notification sounds: plain chat reply, thinking chat reply, MCP-assisted chat reply, Game scene / Sandbox game generation & edit completion, and a sharper error alert.
- Sound & notification settings section in `SettingsDrawer`: 3 modes (Off, Background / Tray / OS Unfocused, Always), master volume control, individual enable/disable checkboxes, preview playback, and custom `.wav` / `.ogg` / `.mp3` file selection with reset-to-default for each sound.
- Native Android background notifications via `NotificationChannel` and `BigTextStyle` displaying the event title and the start of the AI response with the system notification sound, plus `android.permission.POST_NOTIFICATIONS` in `export_presets.cfg`.

### Fixed
- Removed the hardcoded 980 px `MODAL_MAX_W` width cap in `VendorsModal` and `McpModal` that restricted modals to a narrow strip on 1080p/1440p/4K and Windows HiDPI displays.
- Made full-width and full-height modal thresholds DPI-aware (`900 px` / `720 px` scaled by active font scale) and added direct visible-card height summation plus live `viewport.size_changed` tracking in `VendorsModal`.

### Changed
- Added `ModalsStyle.compute_modal_width()` (85% of viewport width on wide displays, ~98% on compact windows) and scaled the inline provider model dropdown height dynamically to viewport height.

## [0.6.2]
### Fixed
- Fixed `VendorsModal` ("Провайдеры и ключи") overflowing below the application window on its very first open due to frame-0 `AUTOWRAP_WORD_SMART` minimum-size expansion and `PRESET_TOP_LEFT` resets before layout settled.

### Changed
- Removed the fixed 760 px modal height ceiling in `ModalsStyle`: `VendorsModal` now uses up to 85% of available window height (shrinking cleanly to content height when no scrollbar is needed, and re-fitting when toggling model dropdowns or editing providers) and automatically expands to 100% of available height on short windows (<= 660 px usable height) or when the virtual keyboard is open.
- Applied the shared adaptive modal height calculation to `McpModal`.

## [0.6.1]
### Added
- Windows system tray integration via `StatusIndicator`: clicking the window close button (`X`) minimizes the application to the tray instead of exiting, and clicking the tray icon restores and focuses the window.
- Single-instance wake-up mechanism (localhost UDP listener + heartbeat/wakeup file in `user://`) that restores the existing window when the executable is launched a second time.
- Global `Ctrl+Q` keyboard shortcut (layout-independent) and tray context menu item to quit the application completely.
- Dynamic status indicator badge on the system tray icon: no badge when idle, blue while AI generation is active, red when the last request resulted in an error, and green when a background AI response completes until the user opens the window and scrolls to view the response.

## [0.6.0]
### Fixed
- Eliminated first-frame horizontal shifting when opening `SettingsDrawer` by setting `top_level` `position` and `pivot_offset` instead of `global_position` during the open scale animation.
- Cleared pending Android JNI exceptions after querying `BatteryManager` and cached battery readings with a 15-second TTL.
- Pre-warmed the Godot 4.7.2 export-template cache in the `validate-and-prepare` CI stage so parallel Windows, Linux, and Android jobs read from cache without reservation warnings.

### Changed
- Added signature caching to `CommonStyle.apply_accent_button_style()`, bulk context toggle buttons, and the top cutout status bar, and skipped redundant idle `modulate.a` writes in `Main._process()`.

## [0.5.28]
### Added
- Configurable minimum input field height from 1 to 9 lines (default 3) persisted separately for portrait and landscape layouts, with an automatic compact 1x4 toggle strip in 1-line mode.

### Changed
- Filtered orientation-specific settings in `SettingsDrawer` (interface scale, minimum input lines, top inset) to display only the controls for the currently active orientation while keeping portrait and landscape values stored independently.

## [0.5.27]
### Fixed
- Enabled startup update checks via `release-manifest.json` and `github.com/releases/latest` on every launch without being skipped by the 6-hour API TTL, while keeping the 6-hour cooldown strictly for `api.github.com` fallback requests.
- Initialized the inline status-bar update controls before binding `UpdateManager` in `Main._ready()` so newly discovered updates always appear immediately.
- Fixed `ModelSwitcherPopup` opening slightly shifted to the left of its trigger button due to `global_position` interacting with the open scale animation.

### Changed
- Dynamically sized `ModelSwitcherPopup` height to fit its visible items and grow when expanding provider groups up to 85% of available window height whenever 85% exceeds the fixed maximum height (preserving the fixed maximum and small-window clamping otherwise).

## [0.5.26]
### Fixed
- Extended the translucent blurred status-bar backdrop across the full window width in landscape layout with a seamless transition into the feed fade.
- Aligned the right Game HUD column (minimap and character status) flush with the top navigation bar below the status bar in landscape layout, eliminating empty vertical space above the map.

## [0.5.25]
### Fixed
- Locked `ModelSwitcherPopup` and all `OptionButton` dropdown popups strictly to the width of their trigger buttons.
- Eliminated popup shifting and scroll jumping when expanding or collapsing provider groups in `ModelSwitcherPopup`.
- Kept the top navigation bar ("Чат · Игра · Модель · Настройки") fixed at the exact same top position across Chat and Game modes, placing the minimap and character status below it.

### Changed
- Sized `SettingsDrawer` to 95% of viewport width in portrait orientation and 50% in landscape orientation.

## [0.5.24]
### Changed
- Added subtle translucency to the Game start screen editable story box and campaign parameters panel (Difficulty, Story Acts, Starting Locations, Permadeath) so the background pattern shows through while preserving high text and slider contrast in both Light and Dark themes.
- Applied matching frosted translucency to the bottom input dock and main message input field.

## [0.5.23]
### Added
- Inline **Update** and dismiss buttons right next to the idle status line when a new release is detected at startup.
- Automatic release-notes entry added to Chat mode (marked excluded from AI context and deduplicated per version tag) right when clicking Update.
- Quick filter chips (**All / Favorites / Free**) and active-model summary card in `ModelSwitcherPopup`.

### Changed
- Redesigned `ModelSwitcherPopup` and `SettingsDrawer` layouts for cleaner visual hierarchy, balanced action grids, comfortable touch/mouse targets, and a dedicated Updates section.
- Raised visual contrast of the Game start screen settings block (Difficulty, Story Acts, Starting Locations, sliders, inputs, and Permadeath toggle) across both Light and Dark themes.
- Disabled per-message deletion in Game mode so campaigns play cleanly as-is or via full reset.

## [0.5.22]
### Added
- Deep Space Rangers 2-inspired overhaul of the offline Prison quest ("Колония Мацион"): 12 locations (including Shower & Laundry, Underground Club "Яма", and Guard Control Room), **Смекалка** stat, prison status & faction tension, trainable racing cockroach & Colony Championship, contraband crafting (shiv from aluminum spoon, EMP jammer, laser cutter, technician uniform), multi-step dossier investigation, milestone prison events, and 10 unique victory endings.
- Dedicated Quest Master prompt module (`scripts/quest/quest_master_prompt.gd`) with stronger narrative structure, NPC character voices, meaningful trade-offs, anti-softlock rules, and strict Russian declension inside entity tags.
- Clean `.gitignore` and `CHANGELOG.md`.
- Predictable latest-download release assets and `release-manifest.json` with SHA-256 checksums in GitHub Releases.

### Changed
- Upgraded GitHub Actions release workflow to current Node 24-native major versions (`actions/checkout@v6`, `actions/setup-java@v6`, `actions/upload-artifact@v7`, `actions/download-artifact@v8`, `softprops/action-gh-release@v3`) with 7-day artifact retention and Android keystore validation.
- Hardened `UpdateManager` with 6-hour auto-check TTL throttling, `Retry-After` / `X-RateLimit-Reset` handling on HTTP 403/429, `release-manifest.json` support, and `pwsh`-first self-cleaning Windows update script.

## [0.5.21]
### Changed
- Enlarged DPI-adaptive startup loading screen typography with live viewport scale synchronization.
- Replaced full stream-card rebuilds with incremental committed-block rendering, 60 FPS adaptive reveal buffering, status throttling, and UTF-8 carry-buffer decoding in `ApiClient`.

## [0.5.20]
### Changed
- Accelerated startup with non-empty chat history via lazy MCP/search cards, scroll-triggered background history loading, cached context stats, and lazy modal initialization.
- Preserved active Chat mode on launch when Sandbox was previously left open.
- Always labeled the model and provider on API error cards and improved Android keyboard height detection.

## [0.5.18]
### Fixed
- Synchronized `SettingsDrawer` update state immediately on background release detection and prioritized rate-limit-free `github.com/.../releases/latest` checks with deferred fallbacks.

## [0.5.17]
### Fixed
- Migrated Android APK self-installer to `androidx.core.content.FileProvider` with ZIP header validation and automatic install continuation after granting `REQUEST_INSTALL_PACKAGES`.
