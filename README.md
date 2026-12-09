<p align="center">
  <img src="media/dans-mailbox-logo.webp" alt="Dan's Mailbox logo" width="320">
</p>

# Dan's Mailbox

Mailbox helpers for WoW Forever: tick a few mails and take or return them all at once, and mail your alts in two clicks.

Dan's Mailbox works inside Blizzard's own mail window. It doesn't replace it, and it only adds what the
game is missing: Forever's mailbox already has **Open All**, Shift-click to take everything from one mail,
and right-click to attach an item from your bags. Every feature can be turned off on its own.

## Features

- **Tick mail to take or return:** a checkbox on each mail in your inbox, and **Take** and **Return** buttons
  that work through every ticked mail.
  - **Shift-click** a checkbox to tick everything between it and the last one you clicked.
  - **Ctrl-click** a checkbox to tick every mail from that sender.
  - COD and GM mail are never taken from, and mail that can't go back (auction house, NPCs, already returned)
    is never returned. The run stops by itself when your bags are full, or if new mail arrives, so it never
    acts on the wrong mail. Click **Stop** to stop it yourself.
  - When it's done, chat tells you how many mails it handled and how much gold it collected.
- **Ctrl-click to return:** Ctrl-click a mail in the inbox to send it straight back to its sender.
- **Contacts button** next to the **To:** field:
  - **Your alts** first, class colored with their level, so mailing yourself is two clicks.
    Characters are added the first time you log in on them.
  - **Recently mailed:** the last 10 people you sent mail to.
  - **Friends** and **Guild**, with online players first.
  - Forget an alt or clear the recent list from **Manage list**.
- **Gold collected:** when you leave the mailbox, chat says how much gold you picked up.
  Postage you paid doesn't count against it.
- **Gold subject:** send gold with an empty subject and it's filled in for you, like `25g 50s`.
  A subject you typed yourself is never replaced.
- **Item subject:** mail with several items is named after all of them, like
  `Linen Cloth (40), Copper Ore (5)`, or `Linen Cloth (40) + 3 more` when they don't fit.
- **Block trades at the mailbox:** no trade window popping up over your mail.
  Trade blocking is turned back off when you leave, unless you had it on already.

## Installation

1. Download **`DansMailbox-x.y.z.zip`** from the [latest release](https://github.com/MachineDan/Dans-Mailbox/releases/latest)
   (not the "Source code" downloads, and not **Code → Download ZIP**).
2. Open the zip and drag the **`DansMailbox`** folder inside it into your AddOns folder, for example
   `World of Warcraft\_forever_\Interface\AddOns\`. You should end up with `AddOns\DansMailbox\DansMailbox.toc`.
3. Restart the game.

Or install it through the CurseForge app, which does all of this for you.

## Usage

Open the options with `/dmb`, or from **Esc → Options → AddOns → Dan's Mailbox**. Changes apply right away.

| Option | What it does |
| --- | --- |
| **Tick mail to take or return** | Checkboxes in the inbox, with Take and Return buttons |
| **Ctrl-click to return** | Ctrl-click a mail to send it back |
| **Contacts button** | Alts, recent recipients, friends and guild next to the To: field |
| **Gold collected** | Say how much gold you collected when you leave the mailbox |
| **Gold subject** | Fill an empty subject with the gold you're sending |
| **Item subject** | Name a mail with several items after all of them (`+ 3 more` when they don't fit) |
| **Block trades at the mailbox** | Block trade requests while the mailbox is open |
| **Defaults** | Turn everything back on |

All options are on by default.

### Slash commands

`/dmb` and `/dansmailbox` both work.

| Command | What it does |
| --- | --- |
| `/dmb` | Open the options |
| `/dmb status` | List which features are on |
| `/dmb reset` | Reset all settings to defaults |

## Good to know

- **Coming from Postal?** Your alts from Postal's contact list are imported once, the first time you log in
  with Dan's Mailbox. You can keep both installed, but turn off the Postal modules that do the same thing
  (Select, Express, BlackBook, Rake, Wire, TradeBlock) so you don't get two of each button.
- **Ticks follow the inbox position.** If mail arrives or leaves while you're ticking, the ticks are cleared
  instead of moving onto a different mail.
- **Mail with a letter stays in your inbox** after its gold and items are taken.
- **Forever names:** characters have a first name and a surname ("Healy Dan"), and the contact list always uses the full name.

## Compatibility

Made for the WoW Forever (**1.60**) client. No libraries.

## License

[MIT](LICENSE)
