# SeamlessChat

**Status:** Stale and unsupported. Kept in the repository for reference and excluded from release archives.

Optional chat addon. The `SeamlessChat` namespace in `SeamlessDB` holds addon settings in suite profiles
and per-character input history; `SeamlessChatHistoryDB` and `SeamlessChatLogDB` are per-character
saved lines and the chat log.

## Load order and integration

1. `src/core/bootstrap.lua`: obtains Core through AceAddon and shares its logger.
2. `db.lua`, `ace.lua`: schema skeleton, AceDB/AceAddon lifecycle and `/seamlesschat`.
3. `src/chat/`: line transforms and input history.
4. `src/features/features.lua`, followed by features in TOC order. Window mixins load before their
   XML.
5. `SeamlessChat.lua`: load diagnostic.
6. `src/options/`: the General (chat input), Messages, Windows, Buttons and Log pages, then
   `register.lua`.

`/seamlesschat` opens the Chat panel; `log`, `search <text>`, `reset` and
`loglevel` (delegated to Core) are subcommands.

Each page file declares its own defaults and controls; features contain runtime behavior only.
Feature groups bind to the current `GetSettings()` table and refresh their module.

### Chat line transforms and input history

- `lines.lua` — `app.lines`, the secure post-hook on the chat frames' `AddMessage` (ChatFrame1-10
  at file load, temporary windows via `FCF_OpenTemporaryWindow`; skips the combat log).
  Features change newly inserted chat lines by
  `app.lines:Register(order, func(chatFrame, message, chatType, infoID))`: `chatType` comes from
  the event AddMessage gets as 7th extra argument (so PARTY_LEADER, not PARTY), nil for print().
  Each transform runs in pcall and checks its own feature's switch. Lines with secret arguments
  skip transforms; a separate `restrictedTimestamp` callback only concatenates the display stamp
  onto their newest stored text, without copy links or content inspection. Timestamp backfill
  skips secret entries. Orders: grouped battleground
  notices 0, unread counts 1, class colors 5, URLs 10, channel names 20, timestamps 1000 (last, so
  its copy link holds the final line). Individual battleground notices use Blizzard's message event
  filters before insertion. Keep `AddMessage` on Blizzard's execution path.
- `input.lua` — `app.input`: plain arrow keys browse the chat input's sent lines (not secure slash
  commands, no consecutive repeats; Down past the newest empties the input), `inputHistoryLines`
  deep, per window; with `persistInputHistory` kept in `db.char.inputHistory` (temporary windows not).

### Feature integration

`app.features:New(key, prototype, ...libs)` creates an Ace module. Its settings page
selects Messages, Windows, Buttons or Log. Defaults live beside that page in `src/options/`;
`GetSettings()` reads `profile.features[key]`, the page declares controls, and `Refresh()`
reapplies changes. Add the file to the TOC after `features.lua` and document it in the README.

Set up in `OnEnable`, undo changes in `OnDisable`. Install permanent hooks once and guard them
with `self:IsEnabled()`. Preserve these ownership boundaries:

- `timestamps.lua`: final line transform; copy links must contain the fully transformed line.
- `history.lua`: per-character persisted public lines, restored once with `BackFillMessage`;
  relink saved copy links through `app.copy:Relink`.
- `copy.lua`, `copywindow.lua/xml`: copy via an edit box; never attach copy links to secret lines.
  Use an owned fade rather than tainting the shared `UIFrameFadeIn` list.
- `log.lua`, `logwindow.lua/xml`: structured per-character records and search UI. Never record
  secret text. Prune through the moving first index, compact at database shutdown.
- `urls.lua`, `channels.lua`, `unread.lua`: ordered line transforms (10, 20, 1 respectively).
  URL links carry their address so restored history remains usable.
- `background.lua`: visual overrides use `doNotSave`; preserve each window's native background.
- `skin.lua`: owns chat-button placement and styling; restore parents, anchors, art and hidden
  buttons on disable. Keep the bar on UIParent so switching docked tabs cannot hide it.

## Conventions

- Feature keys are persistent compatibility contracts; retain old SavedVariables names for migration.
- New feature settings and defaults belong in their page under `src/options/`.
- Keep the chat line post-hook in `src/chat/lines.lua`; transforms must preserve secret-value handling.
- Logout code reading settings registers AceDB `OnDatabaseShutdown`, never `PLAYER_LOGOUT`, because
  AceDB removes defaults when serializing its SavedVariables.
- The custom copy/log windows stay native Lua/XML UI; the options panel does not replace them.
