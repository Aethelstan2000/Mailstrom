# Mailstrom in-game test checklist (WoW Forever)

**Status: none of these items has been run.** The automated tests cover pure logic and a stubbed
WoW API only. Record each result as PASS, FAIL or NOT RUN with the date and the client build.

Setup: copy the `Mailstrom` folder to `_forever_/Interface/AddOns/`, enable the addon, log in.
Run `/reload` after copying new files.

## Load and panel

| ID | Step | Expected | Result |
| --- | --- | --- | --- |
| AT-01 | Open the mailbox on the Inbox tab. | Mailstrom panel hidden. | NOT RUN |
| AT-02 | Select Send Mail. | Eight labelled buttons appear to the right of the mailbox. | NOT RUN |
| AT-03 | Switch tab or close the mailbox. | Panel hides; mailbox still works. | NOT RUN |
| — | Log in with no Lua errors (check the error display). | No errors on load. | NOT RUN |
| — | Confirm the panel does not cover mailbox attachments or the send fields. | No overlap. | NOT RUN |

## Attachment (Send Mail tab open)

| ID | Step | Expected | Result |
| --- | --- | --- | --- |
| AT-04 | Carry several ordinary cloth stacks; click **Cloth**. | Whole stacks attach up to free capacity. | NOT RUN |
| AT-05 | Include bolts of cloth and tailoring armour; click **Cloth**. | Bolts attach; armour stays. | NOT RUN |
| AT-06 | Raw ingredients and cooked food; click **Cooking**. | Raw ingredients attach; cooked food stays. | NOT RUN |
| AT-07 | Uncut and cut gems; click **Gems**. | Uncut gems attach (any name); cut gems (class 3) and settings/wire do not. Record any uncut gem name that does not attach, and any non-gem that does. | NOT RUN |
| — | Click **Ore** and **Bars** with ore, bars and stone. | Ore only in Ore; bars only in Bars; stone never. | NOT RUN |
| — | Click **Herbs**, **Leather**, **Enchanting**. | Only the matching raw material types attach. | NOT RUN |
| AT-08 | Pre-fill some attachment slots; click a category. | Existing attachments kept; only free slots used. | NOT RUN |
| AT-09 | Click one category, then another. | Second category fills remaining slots. | NOT RUN |
| AT-10 | Fill all 12 slots; click any category. | Nothing moves; "Mail attachments are full." | NOT RUN |
| AT-11 | Hold an item on the cursor; click a category. | Nothing happens; cursor item stays. | NOT RUN |
| AT-12 | Include soulbound or locked stacks. | Skipped. | NOT RUN |
| AT-13 | No matching materials; click a category. | Bags and mail unchanged; "No eligible … stacks found." | NOT RUN |
| AT-14 | More candidate stacks than free slots. | Never exceeds the limit; no stack left on the cursor. | NOT RUN |
| AT-15 | After each attachment test, inspect the outgoing mail. | Not sent. Recipient, subject, body and postage unchanged. | NOT RUN |

## Engine behaviour to observe (see docs/API_NOTES.md)

| Check | Expected | Result |
| --- | --- | --- |
| One click with several matching stacks. | Record whether several stacks attach per click or only one. | NOT RUN |
| Attachment message timing. | Result appears after the mail updates; no duplicate messages. | NOT RUN |
| Click again immediately after an attach. | Either a "still updating" message or a correct second attach, never a double count. | NOT RUN |
| Partial result: if one stack refuses to attach. | Message says "Confirmed N of M" and lists stacks that could not be confirmed. No success claim for the refused stack. | NOT RUN |
| Manual change during an attempt (drag a different item into the mail). | Report includes "Other attachments changed during the attempt". The manual item is not reported as a category stack. | NOT RUN |
| Item left on the cursor by the client. | Attempts stop; warning shown; nothing is picked up or dropped by the addon. Check the cursor and the mail manually. | NOT RUN |
| Mailbox closed during an attempt, then reopened. | No stale report after reopening; a new attempt works. | NOT RUN |

## Subject autofill (0.2.0)

| ID | Step | Expected | Result |
| --- | --- | --- | --- |
| AT-16 | Blank subject; attach Cloth successfully. | Subject becomes `Cloth materials` once. | NOT RUN |
| AT-17 | Type a subject; attach items. | Subject unchanged. | NOT RUN |
| AT-18 | Blank subject; click a category with no matching items. | Subject stays blank. | NOT RUN |
| AT-19 | After autofill, attach another category. | Subject unchanged. | NOT RUN |

## Audit command

| Step | Expected | Result |
| --- | --- | --- |
| Run `/mailstrom help`. | Lists the commands. | NOT RUN |
| Run `/mailstrom audit` with mixed bags (no mail needed). | Summary counts per category, then one line per trade good: `bag:slot name [class/subclass] -> category`. | NOT RUN |
| Compare audit output with the expected categories in `tests/fixtures/materials.lua`. | Record any mismatch with name, class, subclass and bag line. Send these back to fix the rules. | NOT RUN |
| Unvalidated raw fish in bags. | Summary reports the count, and those items are not attached. | NOT RUN |

## Address book (0.3.0)

Open with the **Recipients** button under the eight material buttons (Send Mail tab only).

| ID | Step | Expected | Result |
| --- | --- | --- | --- |
| AT-20 | Click a known alt. | To field fills exactly as `Name-Realm`; nothing sent; subject/body/money unchanged. | NOT RUN |
| AT-21 | Check Guild with a populated roster, outside a guild, and right after login. | Members listed; "You are not in a guild." / "not loaded yet" messages; no errors. | NOT RUN |
| AT-22 | Change a friend online/offline; open the popup. | Friends shown with (offline) where applicable; saved list unchanged. | NOT RUN |
| AT-23 | Add, rename and delete a Saved entry; `/reload`; reopen. | Saved entries persist. | NOT RUN |
| AT-24 | Log a character in on another realm. | Alts entry shows `Name-Realm` (no spaces in realm). | NOT RUN |
| AT-25 | Same exact address in alts and guild (for example `Thrall-Silvermoon`). | Appears once with labels "Alts, Guild". | NOT RUN |
| AT-25b | Same name without a realm in guild, and `Name-Realm` in alts. | Two entries. The realm-less entry shows "(realm not given)" and is never replaced by the realm-qualified address (issue #6). | NOT RUN |
| AT-26 | Type in the search box; check alphabetical order. | Matching entries only; alphabetical within each section. | NOT RUN |
| AT-27 | Select a recipient with an existing subject, body and attachments. | Only the To field changes. | NOT RUN |

## Forever API and UI verification (issue #8)

Documentation and static status comes from the Warcraft Wiki (Forever game type, TOC 16001) and
repository tests. **None of the in-client items below has been run.** Record PASS / FAIL / NOT RUN with
the client build (`/dump select(4, GetBuildInfo())`) and reproduction notes.

| Item | Documentation / static status | In-client status |
| --- | --- | --- |
| `## Interface: 16001` loads on Forever | Documented (TOC format page, Forever = 16001) | NOT RUN |
| `MailFrame` / `SendMailFrame` show/hide hooks drive the panel | Frame names not confirmed from Forever UI source (not reachable here) | NOT RUN |
| `SendMailSubjectEditBox` exists and accepts `SetText` | Not documented here; Blizzard widget name assumed | NOT RUN |
| `SendMailNameEditBox` exists and accepts `SetText` | Not documented here; Blizzard widget name assumed | NOT RUN |
| `MailstromDB` SavedVariables round trip (add, `/reload`, reopen) | TOC directive documented; Forever 1.60.1 notes say SavedVariables loading was fixed in 1.60.1 build 70009 | NOT RUN |
| `GetGuildRosterInfo` (name with realm, online flag, offline members) | Documented for Forever | NOT RUN |
| `C_GuildInfo.GuildRoster` (roster refresh) | Not confirmed in the Forever page text reviewed; guarded | NOT RUN |
| `C_FriendList.GetFriendInfoByIndex` (name, connected) | Documented for Forever | NOT RUN |
| `C_FriendList.GetNumFriends` / `ShowFriends` | Not separately confirmed; guarded and falls back to a message | NOT RUN |
| `UnitName("player")` at `PLAYER_LOGIN` | Forever 1.60.1 notes: returned "Unknown" before PLAYER_LOGIN was fixed; addon records alts only at PLAYER_LOGIN | NOT RUN |
| `GetNormalizedRealmName` / `GetRealmName` | Assumed standard; not separately confirmed | NOT RUN |
| Ore and bar name rules on representative items | English-name heuristic; localisation limitation documented | NOT RUN |
| Gem name rule on uncut gems without the "Rough " prefix | Heuristic; check with `/mailstrom audit` | NOT RUN |
| Panel and Recipients popup placement, scroll, search, manual entry | Layout only; cannot be verified without the client | NOT RUN |
| No uncontrolled Lua errors at load, mail open/close, popup open/close | Mocked load path only (tests/test_attach.lua) | NOT RUN |
