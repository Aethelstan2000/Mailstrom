# Independent implementation plan

Base: main at `4c9bdca7c8b3a6027030f96a36f43472a4223039`.
Specification: [DESIGN.md](DESIGN.md), v1.1. The prototype's use of broad
subclasses, localised English labels, attempted-move counts and one generic
delayed count are not sufficient to establish eligibility or successful moves.

1. Audit the Forever client-exported API and item data. Keep positive material
   IDs with expected classes separate from runtime and UI logic; reject unknowns.
2. Implement a whole-stack attachment transaction against an explicit free mail
   slot, with a source/target recheck and a verified result. If confirmation is
   deferred, observe the result but do not schedule further item moves. Add
   blank-subject assistance and account for Blizzard's own default subject.
3. Add a searchable address book with explicit selection, realm-aware keys,
   live roster reads and account-wide persistence for alts and manual entries.
4. Run standalone Lua 5.1 tests and publish as a review branch. Leave the
   acceptance scenarios requiring the actual Forever UI marked unverified.

## Client API evidence

Target interface **16001**, as returned by
[`GetBuildInfo` in the captured 1.60.1 client](https://github.com/Atraeau/WoW-Addons/blob/main/docs/api/README.md).
The API review used Blizzard's exported Forever UI at commit
`e52e9b10ac9a55e7e3a7956f407da0872bf8a922`:

- [MailFrame.lua](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua)
  shows the native attachment button's explicit slot call
  `ClickSendMailItemButton(index, false)`, `HasSendMailItem`,
  the five `GetSendMailItem` results and `ATTACHMENTS_MAX_SEND` (12 in that
  source). It also assigns a default subject from the first occupied slot
  on `MAIL_SEND_INFO_UPDATE`. Mailstrom reads that exact native default and
  the edit box's user-change revision; it does not blindly replace nonblank text.
- [ContainerDocumentation](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua)
  provides `PickupContainerItem` and the structured `GetContainerItemInfo`.
  [ItemDocumentation](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua)
  defines the class, subclass and binding fields of `C_Item.GetItemInfo`.
  Mailstrom requires an unbound, unlocked stack with ordinary binding metadata,
  and verifies its identity and quantity. It does not use
  `UseContainerItem`, which is context-dependent and could use a consumable.
- [FriendListDocumentation](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/FriendListDocumentation.lua)
  provides indexed character friends as structured results and a refresh event.
  The roster follows `GetNumGuildMembers` / `GetGuildRosterInfo`, requests
  a refresh via [`C_GuildInfo.GuildRoster`](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/GuildInfoDocumentation.lua)
  and tolerates unavailable results. Full names preserve the space between
  first and last names used by Forever and retain explicit realm suffixes.

These are source confirmations, not proof that addons can run every action
under a hardware click or that the server accepts a particular attachment,
address or ruleset combination. No restriction is bypassed. A successful
move requires a precise new slot with the expected item and quantity,
an observable source change, and an empty cursor. If there is an outgoing
item link, it is checked as well. Changes to other slots stop the batch.
The timeout and event paths only check an already attempted move and may
update a still-eligible subject; they never pick up or attach an item.

## Follow-up: addressing without guessing a realm

A roster's bare name and a bare Saved value are **unknown**, even when the
local player's realm is known. Only an explicit suffix or realm attached to
a directly observed player identity qualifies the key. Mailstrom preserves
all unknown roster rows separately, including duplicates within one source.
An ambiguous bare row cannot fill To; its ambiguity is evaluated across all
sources before any group filter or search. It still appears with a label
so the player can find and correct it. An unambiguous bare address uses only
the exact bare name, without asserting Blizzard's routing. A realm-qualified
selection uses the original supplied address; case/realm spacing normalisation
is used only for matching. Qualified rows preserve source labels and
provenance, and prefer the exact manually saved address when present.

The player's name and optional realm come from
[`UnitFullName("player")`](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua)
without substituting a generic current realm label or layer. Where the client
also exposes a player GUID, it keys that alt record, not the destination.
With neither GUID nor realm, the addon remembers the observed bare address
only; it cannot distinguish two such logins with identical spelling. Neither
a saved GUID nor a chat layer label supplies a missing mail realm. Old v0.2.0
string entries have unknown provenance: the picker shows them for reference
without writing To. Confirm older manual entries via Saved, or log into an
older alt again to record a fresh entry.

## Follow-up: batching and cursor compromise

The exported [Forever mail UI](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua)
uses an explicit slot in the native click path and handles asynchronous mail
updates and an unrefundable-item lock. The generated
[`C_Mail` documentation](https://github.com/Gethe/wow-ui-source/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/MailInfoDocumentation.lua)
lists `IsCommandPending()` and the mail update/lock events. These sources
establish call shapes and busy states, not that a third-party addon has
permission to perform several protected operations on one hardware click.
No real-client timing or cursor recovery was observed in this review.

Within the single hardware click, continue in bag/slot order only after the
previous draft change is confirmed via the exact new slot and count, an empty
cursor, and a vacant original bag slot. Check the current client slot capacity,
the command-pending flag and Blizzard's dialog again before moving a stack.
Target confirmation preserves all earlier attachments. If the client gives a
delayed result, a read-only movement check observes that attempt and the
next moving action requires a new click. Tooltips and chat say so explicitly.

Before placing the pick, require the expected cursor ID and item link and
either a vacant source or the same stack's locked representation. A different
item, an unlocked stale copy, an occupied target or a changed/unknown mailbox
state stops the batch. After refusal, **never call ClearCursor or issue another
pickup to return an item**. The client contract does not establish that a
locked or apparently empty slot is safe to restore into. The status asks the
player to put down a held stack manually. A successful first move followed by
a failed second move keeps the first one; there is no rollback claim.

## Material catalogue and reproducible audit

Runtime classification uses **279** reviewed IDs, with class/subclass checks.
The human-maintained [materials.csv](materials.csv) contains 287 rows because
some herbs are documented Cooking inputs too. Every row was checked against
Forever **1.60.1.71139**, with its exact item name, class/subclass, ordinary
binding and named recipe evidence. The audit checks that Cooking entries are
positive recipe inputs and not Cooking outputs, and that the Gems entries have
no socket-gem metadata. Neither the audit nor the addon infers eligibility
from an English display name or accepts a broad subclass.

Source exports: [Item](https://wago.tools/db2/Item/csv?build=1.60.1.71139),
[ItemSparse](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71139),
[SkillLine](https://wago.tools/db2/SkillLine/csv?build=1.60.1.71139),
[SkillLineAbility](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.71139),
[SpellReagents](https://wago.tools/db2/SpellReagents/csv?build=1.60.1.71139),
[SpellName](https://wago.tools/db2/SpellName/csv?build=1.60.1.71139) and
[SpellEffect](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139).
The earlier 70959 and intermediate 71037 snapshots were also consulted.
These are game-data checks, not play or mail verification.

| Category | Audit decision |
| --- | --- |
| Cloth | Raw textiles, bolts and evidenced textile intermediates. Finished gear, vendor thread and specialist filament remain outside Cloth. |
| Herbs | Actual herbs, mushrooms and similar gatherables used as ingredients. Cultivation seeds are not raw herbs. |
| Cooking | Recipe inputs in Cooking skill lines only; no cooking outputs. **Refreshing Spring Water (159)** goes into Boiled Clams and Thistle Tea. **Shiny Red Apple (4536)** goes into Strider Stew and Jungle Stew. Like milk, these basic ingredients qualify even if consumable as-is. Prepared vendor drinks such as Melon Juice stay excluded on purpose, even if used in a recipe, as do fish used solely in Alchemy, plain foods with no Cooking recipe evidence and prepared fish steaks. |
| Ore | Raw mined ore/minerals rather than stone, flux or new metal parts. Added **Torbernite (248820)**, a [mined reagent](https://www.wowhead.com/forever/item=248820/torbernite) in miscellaneous trade goods. Kept recipe-backed Dark Iron Ore **11370**, held out the same-name **11099** with no recipe evidence. |
| Bars | Metal bars and ingots, including processed recipe materials and smelted Elementium Bar; not ore, grinding stones or fabricated metal parts. |
| Leather | Raw/cured hides, leather, scales and comparable ingredient stock. Kept Scale of Onyxia; held out **Refined Scale of Onyxia (17967)** because the audit found a creation spell, not a supported downstream recipe. Feathers, salts and finished armour kits are not leather stock. |
| Enchanting | Supported dusts, essences, shards and crystals, including Mote of Magic. No rods, oils, disenchantable effigies or pendants, or Luminous Residue: the latter is linked to enchanting quests but does not have a supported enchant-recipe use in the snapshot. |
| Gems | Raw stones and pearls, not socketables, jewellery, generic miscellaneous goods or unconfirmed quest-class gems. Added **Blue Pearl (4611)**, a Flash Bomb ingredient, and **Fel Crystal (248819)**, a [mined crystal](https://www.wowhead.com/forever/item=248819/fel-crystal) with two enchant recipes and a transmutation use. Classified Torbernite as ore, not a gemstone. |

Important candidates to retest on newer/live builds include **Raw Plated
Armorfish (13890)** and **Dig Rat (5051)**, real Cooking inputs that have
quest classification and are held back until mailing is established. Test
**Black Diamond (11754)** separately for the same reason. Do not assume
cut gems are obtainable on the reference Forever build; the synthetic
cut-gem fixture is a separate assertion.

### Add a future material

1. Record the exact ID, current game build, class/subclass, binding,
   stack status and why it meets that button's definition. Check client
   data for recipe inputs/outputs, or capture reliable evidence of the
   item's role. Check ambiguous or restricted items in the actual client
   and keep the observation distinct from source evidence.
2. Add only that reviewed category/ID row to `docs/materials.csv`. Add
   a close negative fixture as well as the positive. Never introduce
   a wildcard subclass.
3. Download the seven linked CSVs locally (do not commit them), then run:

       python3 tools/audit_materials.py /path/to/exports --refresh-evidence
       python3 tools/audit_materials.py /path/to/exports
       python3 tools/materials.py
       python3 tools/materials.py --check
       ./tools/test.sh

   If using a new build, update the documented pins after checking the
   audit diff. The evidence refresh never adds rows. A failure is a prompt
   to check authoritative data, not to weaken the runtime rule.
