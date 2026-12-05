# Mailstrom API notes

Status key: **documented** = stated in Warcraft Wiki for the Forever game type (research only);
**unverified** = not confirmed in-client on Forever. Nothing here has been tested in the client.

| API | Used for | Status | Source / note |
| --- | --- | --- | --- |
| `## Interface: 16001` (TOC) | Forever interface | documented | TOC format page lists Forever = 16001 |
| `C_Item.GetItemInfoInstant(itemID)` | classID (6th) and subClassID (7th) | documented | Wiki example: Silk Cloth = 7 / 5. Accepts item IDs. |
| `GetSendMailItem(index)` | Counting attached stacks | documented | Returns name, itemID, texture, count, quality. Quality is always -1 (not used). Limit is `ATTACHMENTS_MAX_SEND`. |
| `ATTACHMENTS_MAX_SEND` | Attachment limit | documented | Global constant; code falls back to 12. |
| `MAIL_SEND_INFO_UPDATE` | Confirming attachments | documented event for Forever | Fires when outgoing attachments change, including manual drags. Timing relative to bag updates is **unverified**. |
| `C_Container.GetContainerNumSlots(bag)` | Bag scan | documented | Bags 0–4 and reagent bag 5 (Forever reagent-bag slot). Keyring (-1) is not scanned. |
| `C_Container.GetContainerItemInfo(bag, slot)` | Bag scan and revalidation | documented | Table fields: itemID, stackCount, isLocked, isBound, hasLoot, isFiltered, itemName (10.1.5+). Returns nil for empty slots. `itemName` availability on Forever is **unverified**; name falls back to `C_Item.GetItemNameByID`. |
| `GetSendMailItem` itemID and count | Attachment identity | documented | Returns name, itemID, texture, count, quality (7.0.3+ adds itemID). Used to match each requested stack by itemID and count (issue #7). |
| `C_Container.UseContainerItem(bag, slot)` | Attaching a stack | documented as protected, allowed on Send Mail tab | Wiki lists "Mail frame open and on Send Mail tab: add the item to the attachments" as an allowed case. Whether several calls per click succeed is **unverified**. |
| `GetCursorInfo()` | Cursor guard | assumed standard | Used to refuse work while an item is held and to detect a stuck cursor. **Unverified** on Forever. |
| `C_Timer.After` | Guard timeout only (2 s) | assumed standard | Clears a pending attachment that never confirms. It does not drive any attachment. |
| `InCombatLockdown()` | Combat guard | assumed standard | Kept from v0.1.0. |

## Behaviour that must be checked in-client

- Whether `UseContainerItem` attaches several stacks in one click or only one.
- Whether `GetSendMailItem` reflects the new attachment before or only after `MAIL_SEND_INFO_UPDATE`.
- Whether `GetCursorInfo()` ever reports an item after a refused attachment.
- Whether `itemName` is populated for every bag item on Forever. Name rules (ore, bar, gem) rely on it.

## Classification limits

- Ore, bar and gem rules are English-name based. Non-English clients get fewer matches; nothing is attached by mistake.
- The gem rule (Jewelcrafting trade goods, minus settings, wire, chains, thread, clasps and bands) is a name heuristic. Check it with `/mailstrom audit`; false positives and misses are both possible (issue #5).
- Cooking uses the Meat subclass (8). Raw fish are classified only if the client places them there. Wiki Classic database evidence: item ID 6291 is "Raw Brilliant Smallfish" (warcraft.wiki.gg, Database data). The other 20 legacy fish IDs remain unvalidated and are not used (issue #4).
- Cooking uses the Meat subclass only. The v0.1.0 raw-fish list is held in `ns.PendingFish` and is not used for matching.

## Address book (0.3.0)

| API | Used for | Status | Source / note |
| --- | --- | --- | --- |
| `GetGuildRosterInfo(index)` | Guild members (name, online flag) | documented for Forever | Warcraft Wiki: returns `Name-Realm` for cross-realm members; offline members are included. Used guarded: empty roster shows a status message. |
| `GetNumGuildMembers()`, `IsInGuild()` | Guild availability | assumed standard | Not separately confirmed on Forever. |
| `C_GuildInfo.GuildRoster()` / `GuildRoster()` | Requesting a fresh roster | assumed standard | Rate-limited to once per 15 s. Refresh on `GUILD_ROSTER_UPDATE`. **Unverified** on Forever. |
| `C_FriendList.GetFriendInfoByIndex(index)` | Friends list | documented for Forever | Returns table with `name`, `connected`. No realm field: friends are addressed by the name the client gives. |
| `C_FriendList.GetNumFriends()`, `C_FriendList.ShowFriends()` | Friend count and refresh | assumed standard | Not separately confirmed on Forever. Legacy `GetNumFriends`/`GetFriendInfo` used only if the namespace is absent. |
| `UnitName`, `UnitClass`, `GetNormalizedRealmName`, `GetRealmName` | Recording the current character as an alt | assumed standard | Normalised realm (no spaces) is used for addressing. **Unverified** on Forever. |
| `SendMailNameEditBox:SetText(text)` | Filling the To field | assumed Blizzard widget | Only the To field is written; nothing is sent. **Unverified** on Forever. |
| `SavedVariables: MailstromDB` (TOC) | Alts and Saved recipients | documented TOC directive | Account-wide. Guild and Friends are never written to it. |

Address book limitations:
- Alts are only known for characters logged into on this account.
- Friends with no realm cannot be given a realm. Mailstrom never invents one.
- Guild and friends data may be stale until the server sends an update.
