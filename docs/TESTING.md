# Mailstrom 0.3.0 verification

## Offline checks executed

On Linux, using stock **Lua/luac 5.1.5** built from lua.org and Python 3:

    LUA=/path/to/lua LUAC=/path/to/luac ./tools/test.sh
    git diff --check main...HEAD

Results: Lua syntax passed; generated catalogue matched **285** distinct
reviewed IDs; **23** unit cases passed; **one integrated client-double suite**
passed. It covers TOC loading, visibility, native subject handling, partial
success, changed source and unexpected held items, refusal and lock handling
without automatic recovery, safe recipient selection and live roster refresh.
Native batch cases cover delayed writes, a busy flag raised by the first
request, bag order, slot budget, changed/foreign attachments, partial results
with identical stacks, synchronous failure, competing UI, user's subject
edits and closing while pending. No observer moves items.
The Alts picker mock tests populated and empty blank lookups, multiword and UTF-8 prefixes, ambiguous bare names, preserved realm text, rejected API calls, and no persistence of suggestions.
The cursor fallback also covers a missing, busy, throwing or unreadable pending API;
a missing native lock; and restoring To after the mock rewrites or rejects it.
The separate `python3 tools/audit_materials.py /path/to/exports` check passed
for all 293 classification rows against Forever 1.60.1.71139. The tests do not connect to WoW or send mail.
No attempt was made to infer physical client results from the mock.

## Issue #12: full-name regression (not yet tested in-client)

Check an alt named `Spangle Fangle` appearing in both remembered alts and
Blizzard account suggestions. Clicking must fill `Spangle Fangle` exactly, not
`Spangle` or `Spangle-Fangle`. Log into the alt then a second character and
repeat. The logged-in character must not appear among its own alts. An
identical guild record should not make a complete alt name unselectable.
Incomplete first-name-only entries must remain blocked. Check manually typed
qualified names separately, and verify the To field before sending.

## New v0.3.0 BOE Gear checks (NOT RUN in Forever)

The new optional button previews gear for permanent class-incompatible
armour/weapon proficiencies only; see [BOE_GEAR.md](BOE_GEAR.md).
The unit fixtures exercise druid mail/plate/shield/sword, class-appropriate
leather/staff, all nine player classes, epic/BOP negatives, and level-unlock
mail/plate/polearms. The integrated client double asserts the preview is
read-only and the Confirm action excludes druid-wearable leather.
These are **mock tests**, not real Forever client acceptance.

Test the preview and confirm click against expendable green/blue BOE items;
check actual outgoing slots, item count and no movement on Cancel. Check
locked/bound/epic gear, current class differences, low-level mail/plate
proficiencies and absence of any unsolicited mail sending.

## Required Forever client checklist

The owner reported that 0.2.3 attached multiple stacks and that native To autocomplete found a newly created alt before first login. The 0.2.4 add-on lookup still requires an in-client check.

Record client version, build, and TOC from `/dump GetBuildInfo()`, locale,
and the tested item IDs, stack sizes, class/subclass and observations. Turn on
`/console scriptErrors 1`, then `/reload` if necessary. Test without other
mail addons first. Check the actual basket; do not send test items by default.
For an item linked to chat, `C_Item.GetItemInfoInstant` on its link returns ID,
with class/subclass in returns 6/7; `C_Item.GetItemInfo` reports bind type as
return 14. Item source evidence is in [materials.csv](materials.csv).

| Design tests | In-client procedure and expected result |
| --- | --- |
| AT-01–03 | Open Inbox: hidden. Select Send Mail: eight vertical text buttons and Address book to the right. Switch tabs, close/reopen and try your normal resolution/UI scale; neither panel should obstruct Blizzard's mail controls. |
| AT-04–09, AT-14 | Test the material matrix below. Start with nonmatching stacks already attached and an empty gap. Check exact item, quantity, bag ordering, free slots, source movement and preservation of existing stacks. Click another category. One click should attach as many eligible whole stacks as fit using the native bag path. Record count, order and whether confirmation was delayed. No delayed callback may start another move. Record the build and whether the native mail lock or pending flag was observable; a source declaration is not a protected-action test. |
| AT-10–13 | Full basket, item already on cursor, locked/soulbound/refundable stack, and no matching items. Confirm no unintended move. Test refusal with expendable materials and an invalid/unavailable context: no false success; test normal and locked source, a held item and a partial batch; verify no cursor clear, automatic return or follow-on attachment. Put down any held item manually. |
| AT-15–19 | Note To, subject, body and money/COD before an attach. Blank or whitespace-only subject with verified cloth should become `Cloth materials`, including Blizzard's native auto-subject case. A typed subject survives, a later category does not replace the generated subject, and no match leaves blank alone. While a move is pending, edit subject or close the draft; no late overwrite or movement. |
| AT-20–22, AT-24–27 | Log into two chars (including another realm/ruleset where possible). Check current char is excluded from Alts. Verify genuine two-word names and exact To text for qualified addresses. Test same name on two realms, multiple bare copies and a known plus bare copy; show a safe refusal when the user clicks an ambiguous bare entry, even with filters. Test retained source tags, sorted/searchable rows and offline contacts. Check unavailable/empty roster, refresh and selecting with an existing draft. Compare the exact outgoing text from each row (bare, qualified, case/spacing variants) as well as Blizzard autocomplete and server routing. Blizzard's cross-ruleset eligibility still applies. |
| Issue #11 | Open Address book → Alts with a blank filter. Note whether the new alt appears without first entering the world on that character. If not, type its prefix. Verify the exact multiword name or qualified address reaches To only after selection and does not persist as a new logged-in alt. Try an ambiguous name and check the addon refuses an unsafe bare selection. No need to send. |
| AT-23 | Add a Saved contact, reject a duplicate, rename it, reload, verify persistence and remove with confirmation. Verify that older saved entries are visible, cannot fill To, and work only after reconfirmation. Verify the Friends and Guild lists were not changed. |

### Representative materials

Include each positive and negative together, and do not assume the negative
remains negative for an unrelated category. Examples are source/mocked
fixtures until observed in the client.

| Button | Must attach when eligible | Must not attach |
| --- | --- | --- |
| Cloth | Linen Cloth (2589), Bolt of Linen Cloth (2996) | Linen Cloak (2570), Coarse Thread (2320) |
| Herbs | Peacebloom (2447), Demonsage (248821) | Minor Healing Potion (118), Herb Seeds (268415) |
| Cooking | Chunk of Boar Meat (769), Mild Spices (2678), Raw Winter Squid (13755), Spring Water (159), Shiny Red Apple (4536), Whimsyfin (251524) | Charred Wolf Meat (2679), Herb Baked Egg (6888), Grilled Squid (13928), Savory Whimsyfin Delight (251525), Melon Juice (1205) |
| Ore | Copper Ore (2770), recipe Dark Iron Ore (11370), Pitchblende (249426), Torbernite (248820) | Copper Bar (2840), Coarse Stone (2836), same-name Dark Iron Ore (11099) if present |
| Bars | Copper Bar (2840), Sulfuron Ingot (17203), Heavy Thorium Bar (251291) | Copper Ore (2770), Solid Grinding Stone (7966) |
| Leather | Light Leather (2318), Cured Light Hide (4231), Pristine Scale (249429) | Light Armor Kit (2304), Salt (4289) |
| Enchanting | Strange Dust (10940), Nexus Crystal (20725), Essence of Air (7082) | Runed Copper Rod (6218), Lesser Wizard Oil (20746), Elemental Earth (7067) |
| Gems | Malachite (774), Blue Pearl (4611), Huge Emerald (12364), Fel Crystal (248819) | Righteous Orb (12811), finished jewellery and a cut/socketable gem if available |

Do not count a missing cut-gem sample as a client pass. The offline fixture
for a cut gem deliberately models a cut-gem classification; the Forever
snapshot did not expose that fixture's item. Confirm availability before
recording an in-game negative. If item data isn't cached, open its tooltip
and retry; report a skipped item rather than adding a speculative fallback.
