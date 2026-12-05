Mailstrom v0.3.0 — World of Warcraft: Forever
Author: Aethelstan Eluneweald of The Iceni

INSTALLATION
Extract the Mailstrom folder into:
World of Warcraft/_forever_/Interface/AddOns/
Restart the game if this is the first installation.

USE
Open a mailbox and select Send Mail. Eight category buttons appear to the
right of the mailbox. Click one to attach matching whole stacks from your
backpack, bags and reagent bag. Mailstrom does not send the mail for you.

COMMANDS
/mailstrom audit   List trade goods in your bags and the category each would
                   use. Read-only; works without the mailbox open.
/mailstrom help

CATEGORIES
Cloth: trade-goods cloth, including bolts.
Herbs: herb trade goods.
Cooking: meat-class trade goods (raw ingredients). Cooked food is never attached.
Ore: metal/stone trade goods whose name ends with " Ore".
Bars: metal/stone trade goods whose name ends with " Bar" or " Ingot".
Leather: leather-class trade goods.
Enchanting: enchanting-class trade goods.
Gems: jewelcrafting trade goods (uncut gems). Settings, wire, chains, thread, clasps and bands are excluded.

KNOWN LIMITATIONS
* Not yet verified in the Forever client. Use /mailstrom audit and the
  in-game checklist (docs/IN_GAME_TEST_CHECKLIST.md) to check your items.
* Ore, bar and gem rules use English item names. Other languages will match fewer items.
* Some uncut gems or cooking ingredients may not match. Mailstrom errs on the side
  of not attaching uncertain items.
* Existing attachments are never replaced. The client may limit how many stacks
  attach per click; click again for more.

Subject: when attachments are confirmed and the subject is blank, it is set to "<Category> materials"
(Herbs: "Herbs"). A subject you have typed is never changed.

RECIPIENTS
Click Recipients under the material buttons. The popup lists Alts (your characters on this
account), Guild, Friends and Saved (your own). Click a name to fill the To field. Nothing is sent.
Use the search box to filter. Saved: type a name and press Add, or Edit an entry, change it and Save,
or Delete. Guild and friends are shown live and are not saved.

No automatic sending and no settings panel in this version.
