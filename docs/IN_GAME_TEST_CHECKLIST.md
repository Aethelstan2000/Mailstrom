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
| AT-07 | Uncut and cut gems; click **Gems**. | Only "Rough " uncut gems attach. Record any uncut gem names that do not match. | NOT RUN |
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
