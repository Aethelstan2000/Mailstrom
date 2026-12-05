# Mailstrom

A World of Warcraft: Forever addon that helps you attach crafting materials to outgoing mail.
Mailstrom never sends mail. You review the mail and send it yourself.

By Aethelstan Eluneweald of The Iceni.

## Install

Copy the `Mailstrom` folder into `World of Warcraft/_forever_/Interface/AddOns/`, then restart the game
or `/reload`.

## Use

1. Open a mailbox and select **Send Mail**.
2. Click a category button (Cloth, Herbs, Cooking, Ore, Bars, Leather, Enchanting, Gems).
3. Mailstrom attaches matching whole stacks from your backpack, bags and reagent bag, up to the free
   attachment slots. Existing attachments are kept.

Recipients: click **Recipients** under the material buttons. Click a name to fill the To field.
Nothing is sent. Use the Saved list to store your own recipients.

Commands:
- `/mailstrom audit`: lists trade goods in your bags and the category each one would use. Read-only.
- `/mailstrom help`

## Categories

See `docs/DESIGN.md` section 3.1 for the rules. In short: Cloth and bolts of cloth; raw herbs; raw
meat ingredients (cooked food excluded); ores; smelted bars and ingots; leather and hides; enchanting
reagents; uncut gems (non-jewellery Jewelcrafting trade goods). Finished gear is never attached.

## Status

Version 0.3.0: attachment engine, classification, subject autofill and the recipient address book are implemented and covered by automated tests
that run outside the game. They have **not yet been verified in the Forever client**. See
`docs/IN_GAME_TEST_CHECKLIST.md`.

## Development

Run the tests from the repository root with Lua 5.1:

```
lua5.1 tests/run.lua
luacheck *.lua tests/
```

- `docs/DESIGN.md`: specification and acceptance tests
- `docs/API_NOTES.md`: API sources and unverified behaviour
- `CHANGELOG.md`: release history
