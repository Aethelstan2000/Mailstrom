# Mailstrom: Full Feature Implementation Plan

Source of truth: `docs/DESIGN.md` (v1.1). Current code: `Mailstrom.lua` (single prototype file, v0.1.0), `Mailstrom.toc`, `README.md`, `README.txt`. No tests, no changelog, no SavedVariables.

## 1. Verified context

From the Warcraft Wiki (warcraft.wiki.gg, Forever pages; this is research, not in-client testing):

- **Interface for Forever is `16001`.** This matches the TOC. Keep it. Game type suffix `Mailstrom_Forever.toc` is optional and not needed.
- `C_Item.GetItemInfoInstant` is documented for Forever. Return positions 6 and 7 are `classID` and `subClassID`. The wiki example (Silk Cloth 4306 = class 7, subclass 5) confirms Cloth = subclass 5. Its input also accepts a localised name.
- `GetSendMailItem(index)` returns `name, itemID, texture, count, quality`. `itemID` is available since 7.0.3. The prototype only reads the name. `quality` is buggy (always -1), so do not use it.
- `ATTACHMENTS_MAX_SEND` is the documented attachment limit (12). Read it at runtime with a fallback of 12. Do not cache it at file load.
- `MAIL_SEND_INFO_UPDATE` is a documented event for Forever. It fires when outgoing attachments change, including manual drags.
- `C_Container.GetContainerItemInfo` returns a table with `itemID`, `stackCount`, `isLocked`, `isBound`, `hasLoot`, `isFiltered`, `hasNoValue`, `isReadable`, `hyperlink`, `iconFileID`, and `itemName`. It returns nil for empty slots.
- `C_Container.UseContainerItem` is protected. The wiki says it may be called when the Mail frame is open on the Send Mail tab, which is how attachment works. It is not documented whether several calls are allowed in one click. Treat that as unverified.
- Forever bag IDs: 0 = backpack, 1–4 = bags, 5 = reagent bag (Forever has reagent bags), -1 = keyring (do not scan).
- Forever tradeskills are standard. Uncut gems and other reagents were not checked against Forever item data.
- Web search is unavailable. Some wiki pages returned 404. Confirm the remaining APIs (guild roster, friends list) on the Forever pages before M3.

Prototype defects to fix (confirmed by reading the code):
1. Classification is subclass-based. Ore and bars rely on English names with loose `" ore"` and `" bar"` substrings. Gems use `subClassID == 4 and classID ~= 3`, which is redundant because `classID == 7` is already required.
2. The Cooking `rawFish` IDs are unverified and may be wrong.
3. Attachment counting is done by a delayed 0.3 s timer and compares counts for the whole click. It does not confirm each stack and can misreport when clicks overlap.
4. No pending or re-entry guard. A second click before confirmation can over-count.
5. Candidate revalidation is incomplete. Stack counts and cursor state are not rechecked after each attempt.
6. The panel uses `DIALOG` strata. This can overlap other essential frames. Use the mailbox frame's strata and a higher level instead.
7. Everything is global. There is no test surface.

## 2. Decisions

| # | Decision | Rationale |
|---|---|---|
| D1 | Release versions: M1 = `0.1.1`, M2 = `0.2.0`, M3 = `0.3.0`. | Design section 10 maps milestones to v0.1.x and minor releases. |
| D2 | Branches: `feature/milestone-1-attachment-engine` from `main`; `feature/milestone-2-subject-autofill` from M1 branch; `feature/milestone-3-address-book` from M2 branch. One PR each, stacked: PR2 targets PR1's branch, PR3 targets PR2's branch. | User explicitly asked for a development branch per milestone. This overrides the session-branch rule for this task. Report if pushing fails. |
| D3 | Flat file layout at repo root, matching existing structure. Each file starts with `local ADDON, ns = ...` to avoid globals. Pure logic lives in files that do not touch WoW globals, so tests can load them. | Keeps classification and selection testable without a client. |
| D4 | Scan order: backpack (0), bags (1–4), reagent bag (5, only if it has slots). Keyring is excluded. | Reagent bags hold crafting reagents, which is the purpose of the addon. The design says "equipped bags", so this is a judgement call. Document it. |
| D5 | Attachment is one synchronous attempt loop per click, bounded by free slots. Each attempt is revalidated and followed by a cursor check. Confirmation is asynchronous via `MAIL_SEND_INFO_UPDATE`, with a 2 s timeout that only clears the pending flag. No repeated timers drive attachment. | Respects design section 6 and avoids timer-driven bypass of client restrictions. Whether several calls per click work on Forever is unverified; the engine must work either way. |
| D6 | While an operation is pending, further clicks are refused with a short message. | Prevents over-attachment. |
| D7 | Classification defaults (conservative, prefer misses to false positives): Cloth = class 7 subclass 5. Herbs = subclass 9. Leather = subclass 6. Enchanting = subclass 12. Cooking = subclass 8 (Meat). Ore = subclass 7 and name ends with ` Ore`. Bars = subclass 7 and name ends with ` Bar` or ` Ingot`. Gems = subclass 4 and name starts with `Rough `. | Subclass numbers match the wiki and design. Name rules are English-only. Gems and Cooking exceptions are unverified and get fixed by the audit tool. |
| D8 | The raw-fish `rawFish` list is not used for matching. It moves to a `pendingFish` table, which the audit command reports, so the user can validate it in-game. | Unverified IDs risk false positives. Design section 9.3 asks for this. |
| D9 | Add `/mailstrom audit` (user-approved): read-only chat output listing bag items with classID, subclassID, name, bind state, and category decision. Paginated to avoid chat spam. Works without mail open. Also `/mailstrom help`. | User approved. Lets the user validate Forever items and report results. |
| D10 | Subject format (M2): `Herbs` for Herbs; `<Category> materials` for the others (for example `Cloth materials`, `Ore materials`, `Cooking materials`). | Follows design examples. Herbs is a plural noun on its own. |
| D11 | Address book (M3) UI: one extra "Recipients" button below the eight material buttons, opening a movable popup with search, grouped sections, and Saved add/rename/remove. Selecting an entry only calls `SendMailNameEditBox:SetText`. | Keeps the eight buttons unchanged. Popup avoids taller panel. |
| D12 | SavedVariables (M3): account-wide `MailstromDB` with `schema = 1`, `alts = {}` keyed by `Name-NormalizedRealm`, and `saved = {}` (array of `{name, realm, note}`). Guild and friends are never persisted. | Matches design FR-32 default. |

## 3. Milestone 1: Attachment engine and classification (`0.1.1`)

Branch from `main`.

### Files
- `Mailstrom.toc`: version `0.1.1`, interface `16001`, list the new files in load order.
- `Classification.lua` (pure): `ns.Categories` (ordered list of 8 keys, labels). `ns.Classify(info)` takes `{itemID, classID, subClassID, name}` and returns a category key or nil. Use `Enum.ItemClass.Tradegoods` and `Enum.ItemTradegoodsSubclass` when present, else numeric fallbacks. Subclass numbers are fixed constants.
- `Selection.lua` (pure): `ns.SelectCandidates(snapshot, category, freeSlots)`. Snapshot entries are `{bag, slot, itemID, stackCount, isLocked, isBound, hasLoot, isFiltered, name, classID, subClassID}`. It drops locked, bound, `hasLoot`, and `isFiltered` items. It returns up to `freeSlots` candidates in bag order, then slot order. It never splits or merges stacks.
- `Attach.lua` (WoW layer): `ns.AttachCategory(key)`, the pending state machine, and `MAIL_SEND_INFO_UPDATE` handling.
- `Panel.lua`: create the panel once. Anchor `TOPLEFT` to `MailFrame` `TOPRIGHT`. Use `MailFrame:GetFrameStrata()` and `MailFrame:GetFrameLevel() + 10`. Hook `SendMailFrame` and `MailFrame` show/hide, and show only when the Send tab is visible. Keep the eight buttons and their text.
- `Commands.lua`: `/mailstrom audit` and `/mailstrom help`.
- `Mailstrom.lua`: bootstrap. Creates `ns`, registers events, calls panel creation on `MAIL_SHOW`, `ADDON_LOADED` for `Mailstrom` or `Blizzard_MailUI`, and `MAIL_CLOSED`.
- `Fixtures/` or `tests/fixtures/materials.lua`: representative records, one per positive and negative case, grouped by category. Each record has a `source` field: `wiki-example`, `design-example`, or `unverified-client`. Do not claim an item ID is verified unless it came from the wiki or the client.
- `tests/run.lua`: minimal assertion harness, Lua 5.1 compatible, no dependencies. Loads the pure modules via `loadfile` with `("Mailstrom", ns)`.
- `tests/test_classification.lua`, `tests/test_selection.lua`, `tests/test_static.lua`.
- `.luacheckrc`: `std = "lua51"`, WoW globals declared.

### Attach engine steps (`AttachCategory(key)`)
1. Refuse with a message if: a pending operation exists; the Send tab is not visible; `GetCursorInfo()` is non-nil; the combat lockdown is active (keep the prototype rule); or required APIs are missing (`C_Container.*`, `GetSendMailItem`, `UseContainerItem`).
2. Count current attachments with `GetSendMailItem(i)` for `i = 1, ATTACHMENTS_MAX_SEND`. `free = max - count`. If `free <= 0`, print "Mail attachments are full." and stop.
3. Build a snapshot of bags 0–5 via `C_Container.GetContainerNumSlots` and `GetContainerItemInfo`. Classify. Select candidates.
4. If no candidates, print "No eligible <label> stacks found." and stop.
5. Set `pending = {key, before = count, attempts = 0, expected = n}`.
6. For each candidate up to `free`:
   - Revalidate: the same `itemID` at the same location, not locked, not bound, same `stackCount`.
   - If `GetCursorInfo()` is non-nil, stop and report "An item is on your cursor; no further items were attached."
   - `UseContainerItem(bag, slot)`, increment `attempts`.
   - If the cursor now holds an item, stop and report it. Never pick up or drop items.
7. Set `pending.expectedAdded = attempts`. Start a 2 s guard timer. On each `MAIL_SEND_INFO_UPDATE` while pending, recount attachments. When `count - before >= attempts`, or on timeout, finalise.
8. Finalise: `confirmed = count - before` (clamped to 0). Clear `pending`. Print a concise result: "Attached N <label> stack(s)." or the partial/failed message. Call the M2 subject hook if `confirmed > 0` (M2 only).
9. Never call any send function. Never touch `SendMailMoney`, COD, subject, body, or the recipient in M1.

### Tests (M1)
- Classification: each category has at least 3 positive and 3 negative fixtures. Include: bolts of cloth (positive Cloth), finished tailoring armour (negative), cooked food class 0 (negative Cooking), cut gem class 3 (negative Gems), smelted bar named `Copper Bar` (negative Ore, positive Bars), `Rough Stone` subclass 7 (negative Ore and Bars), `Copper Ore` (positive Ore), leather armour class 4 (negative Leather), enchanting dust (positive Enchanting), a non-English name for ore (documented miss).
- Selection: no candidates; free slots 0; partial fill; order by bag then slot; locked and bound skipped; reagent bag 5 included; never returns more than `freeSlots`.
- Static: no reference to `SendMail(`, `SendMailMailButton`, `SendMailCODButton`, `SetSendMoney`, or `SendMailMoney` in source; every `.lua` file parses (`luac -p` if available).

## 4. Milestone 2: Subject autofill (`0.2.0`)

Branch from the M1 branch. PR base is the M1 branch.

- `Subject.lua` (pure): `ns.SubjectFor(key)` returns the label per D10. `ns.ShouldAutofill(currentText, confirmedCount)` returns true only when `confirmedCount > 0` and `trim(currentText) == ""`.
- Hook into `Attach.lua` finalisation. Read `SendMailSubjectEditBox:GetText()` and set with `SetText` only if the autofill condition holds. Guard that the widget exists.
- Never change the subject on a click with `confirmed == 0`. Never repeat after the subject is non-blank.
- Tests: AT-16 to AT-19 as pure cases (blank + success, manual text, blank + no items, whitespace-only, and repeat after autofill).

## 5. Milestone 3: Address book (`0.3.0`)

Branch from the M2 branch.

### Data (`AddressBook.lua`, pure where possible)
- `MailstromDB = {schema = 1, alts = {}, saved = {}}` declared in TOC `## SavedVariables: MailstromDB`. Migrate on load if `schema` is missing.
- Alt capture on `PLAYER_LOGIN` and `PLAYER_ENTERING_WORLD`: `UnitName("player")`, `GetNormalizedRealmName()` (for addressing), `GetRealmName()` (for display), class and faction. Store `lastSeen`. Exclude the current character from the Alts list.
- Guild source: guarded `IsInGuild()`, `GetNumGuildMembers()`, `GetGuildRosterInfo(i)`. Refresh on `GUILD_ROSTER_UPDATE`. Request roster refresh via the documented guild roster call, rate-limited. Empty or unavailable states show a message and invent nothing.
- Friends source: guarded `C_FriendList` API when present, else the legacy global. Refresh on `FRIENDLIST_UPDATE`. Offline friends are listed as offline. Names without a realm are used as given.
- Merge: key = lowercase name plus lowercase realm, or name alone when no realm. Keep all source labels. Prefer an address with a realm when two sources disagree. Sort alphabetically within each group. Search is a case-insensitive substring filter.
- Saved: add, rename, remove via a small editor. Never write guild or friends data into `saved`.

### UI
- `AddressBookUI.lua`: "Recipients" button below the eight buttons. Popup contains a search box, four sections (Alts, Guild, Friends, Saved), and an entry per recipient. Clicking an entry calls `SendMailNameEditBox:SetText(address)` only. Do not auto-focus Send, change subject, body, money, or COD.

### Tests (M3)
- Merge and dedup (AT-25), alt realm handling (AT-24), search and sort (AT-26), saved add/rename/remove and persistence with a fake SavedVariables table (AT-23), empty roster handling (AT-21 pure part), static check that the address book code never references send functions.

## 6. Validation levels (report all three in PR descriptions)

1. **Automated, run here if tooling exists:** `lua tests/run.lua` (or `luajit`), `luac -p` on every `.lua` file, `luacheck` if installed. Check the environment first. If none of these is installed, report that they could not be run.
2. **Verified against documentation:** each WoW API used has a wiki link in `docs/API_NOTES.md`, marked verified or unverified.
3. **Requires the Forever client:** the in-game checklist in `docs/IN_GAME_TEST_CHECKLIST.md`. Mark every item "not run". Do not claim otherwise.

## 7. Documentation deliverables

- `CHANGELOG.md` (Keep a Changelog format; entries for 0.1.1, 0.2.0, 0.3.0).
- `README.md`: purpose, install, use, commands, limitations, link to design and checklist.
- `README.txt`: update in-addon text for each release.
- `docs/API_NOTES.md`: every API with source link and status.
- `docs/IN_GAME_TEST_CHECKLIST.md`: AT-01 to AT-27, plus audit command steps and classification review.
- Do not edit `docs/DESIGN.md`.

## 8. Git and PR workflow

1. Milestone 1: create the branch, then small commits in this order: TOC/bootstrap, classification + fixtures + tests, selection, attach engine, panel, audit command, docs. Open PR against `main`.
2. Milestone 2: branch from M1, commits, PR against M1 branch.
3. Milestone 3: branch from M2, commits, PR against M2 branch.
4. Never commit to `main`. Never rewrite published history.
5. If push or PR creation fails, report the exact error and leave branches local.

## 9. Risks and open items to report in PRs

- Classification is unverified against Forever item data. The audit command is the validation path. Gems and Cooking rules and the Ore/Bar English-name rules are the main risks. Non-English clients get fewer matches and this must be documented.
- Whether several `UseContainerItem` calls succeed in one click is unknown. The engine works either way, but the result may be "one stack per click".
- Timing of `MAIL_SEND_INFO_UPDATE` and of bag updates is unknown. The 2 s guard timeout may need adjusting after in-game testing.
- Guild roster and friends APIs on Forever are not yet confirmed. M3 must check before relying on them and must degrade to empty states.
- `UseContainerItem` is protected. Documented as allowed on the Send tab. If refused in-game, the engine reports failure and attaches nothing.
- Reagent bag inclusion (D4) is a judgement call and should be confirmed in-game.

## 10. Acceptance mapping

- AT-01 to AT-03: in-game only. Code paths: panel show/hide hooks.
- AT-04 to AT-07: classification tests (automated) plus in-game checks.
- AT-08 to AT-14: selection and pending-state tests (automated) plus in-game checks.
- AT-15: static no-send and no-field-change tests (automated) plus in-game check.
- AT-16 to AT-19: subject tests (M2).
- AT-20 to AT-27: address-book tests (M3) plus in-game checks.
- Smoke test for all eight categories and load without Lua errors: in-game only.
