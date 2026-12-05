# Mailstrom 0.2.0 verification

## Offline checks executed

On Linux, using stock **Lua/luac 5.1.5** built from lua.org and Python 3:

    LUA=/path/to/lua LUAC=/path/to/luac ./tools/test.sh
    git diff --check main...HEAD

Results: Lua syntax passed; generated catalogue matched **278** distinct
reviewed IDs; **13** unit cases passed; the integrated client double passed
TOC loading, panel visibility, whole-stack attachment with a pre-existing
attachment, native subject handling, normal and locked-ghost cursor recovery,
lock/cursor blocking, selecting To without changing other draft fields,
and live roster event refresh. The tests do not connect to WoW or send mail.
No attempt was made to infer physical client results from the mock.

## Required Forever client checklist (not run)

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
| AT-04–09, AT-14 | Test the material matrix below. Start with nonmatching stacks already attached and an empty gap. Check exact item, quantity, bag ordering, free slots, source movement and preservation of existing stacks. Click another category. Note how many moves one hardware click permits; if confirmation is deferred, observe it and click again to continue. |
| AT-10–13 | Full basket, item already on cursor, locked/soulbound/refundable stack, and no matching items. Confirm no unintended move. Test refusal with expendable materials and an invalid/unavailable context: no false success; verify any held stack before proceeding. |
| AT-15–19 | Note To, subject, body and money/COD before an attach. Blank or whitespace-only subject with verified cloth should become `Cloth materials`, including Blizzard's native auto-subject case. A typed subject survives, a later category does not replace the generated subject, and no match leaves blank alone. While a move is pending, edit subject or close the draft; no late overwrite or movement. |
| AT-20–22, AT-24–27 | Log into two chars (including another realm/ruleset where possible). Check current char is excluded from Alts. Verify genuine two-word names and exact To text for local and cross-realm addresses, same name on two realms, visible multiple-source tags, sorted/searchable rows, and offline contacts. Check unavailable/empty roster, refresh and selecting with an existing draft. Blizzard's cross-ruleset eligibility still applies. |
| AT-23 | Add a Saved contact, reject a duplicate, rename it, reload, verify persistence and remove with confirmation. Verify the Friends and Guild lists were not changed. |

### Representative materials

Include each positive and negative together, and do not assume the negative
remains negative for an unrelated category. Examples are source/mocked
fixtures until observed in the client.

| Button | Must attach when eligible | Must not attach |
| --- | --- | --- |
| Cloth | Linen Cloth (2589), Bolt of Linen Cloth (2996) | Linen Cloak (2570), Coarse Thread (2320) |
| Herbs | Peacebloom (2447), Demonsage (248821) | Minor Healing Potion (118), Herb Seeds (268415) |
| Cooking | Chunk of Boar Meat (769), Mild Spices (2678), Raw Winter Squid (13755), Whimsyfin (251524) | Charred Wolf Meat (2679), Herb Baked Egg (6888), Grilled Squid (13928), Savory Whimsyfin Delight (251525) |
| Ore | Copper Ore (2770), Pitchblende (249426) | Copper Bar (2840), Coarse Stone (2836) |
| Bars | Copper Bar (2840), Sulfuron Ingot (17203), Heavy Thorium Bar (251291) | Copper Ore (2770), Solid Grinding Stone (7966) |
| Leather | Light Leather (2318), Cured Light Hide (4231), Pristine Scale (249429) | Light Armor Kit (2304), Salt (4289) |
| Enchanting | Strange Dust (10940), Nexus Crystal (20725) | Runed Copper Rod (6218), Lesser Wizard Oil (20746) |
| Gems | Malachite (774), Huge Emerald (12364) | Righteous Orb (12811), finished jewellery and a cut/socketable gem if available |

Do not count a missing cut-gem sample as a client pass. The offline fixture
for a cut gem deliberately models a cut-gem classification; the Forever
snapshot did not expose that fixture's item. Confirm availability before
recording an in-game negative. If item data isn't cached, open its tooltip
and retry; report a skipped item rather than adding a speculative fallback.
