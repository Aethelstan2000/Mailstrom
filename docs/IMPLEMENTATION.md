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

## Material catalogue

Runtime classification uses **278 reviewed item IDs** plus their expected
class/subclass as a sanity check. It does not match English names, accept
an entire subclass, or infer “raw” from the mere presence of a Reagent flag.
The reviewable source is [materials.csv](materials.csv), with names and
evidence; `python3 tools/materials.py` regenerates the compact Lua table.

The source data was extracted from Forever **1.60.1.70959** with
[Item](https://wago.tools/db2/Item/csv?build=1.60.1.70959),
[ItemSparse](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.70959),
[SkillLine](https://wago.tools/db2/SkillLine/csv?build=1.60.1.70959),
[SkillLineAbility](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.70959),
[SpellReagents](https://wago.tools/db2/SpellReagents/csv?build=1.60.1.70959)
and [SpellEffect](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.70959).

- **Cooking:** joined Cooking (skill 185 and its child skill lines) to recipe
  spell reagents and excluded generated cooking outputs. Curated out prepared
  drinks, quest items and items used for fuel or cooking equipment. Raw fish
  and other proven ingredients can be in the Consumable class. Some herbs
  appear under both Cooking and Herbs because the recorded recipes use them.
- **Ore/Bars:** reviewed separately; they share a metal/stone subclass that
  also includes grinding stones, flux and coal. Includes Forever materials
  with names that don't contain “Ore”, e.g. Pitchblende. Does not infer from
  names at runtime.
- **Gems:** natural raw stones, mining crystals and pearls selected explicitly.
  The client data puts Malachite and unrelated things in miscellaneous
  trade goods. A broad Jewelcrafting rule would miss these raw gems and
  is not a safe positive test. A cut gem or jewellery is never inferred
  to be a material just because of its name.
- **Cloth/Herbs/Leather/Enchanting:** the review screened the broad subclasses
  for items such as threads, herb seeds, salts/feathers, rods, and oils.
  Included textile intermediates and cured hides are intentional. Items not
  securely classifiable using this data are omitted until verified.

New or missing IDs, unclear data, special bind types and uncached item data
fail closed. The game remains the authority on actual mail restrictions.
When an item is missing, record it on the current client using the checklist,
then add a row and test. Do not widen a subclass to cover it.
