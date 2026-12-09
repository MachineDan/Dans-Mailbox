# Changelog

## 1.0.0 (2026-12-09)

First release of **Dan's Mailbox**: mailbox helpers for WoW Forever.

### Features
- **Tick mail to take or return:** checkboxes in the inbox, with **Take** and **Return** buttons for every ticked mail. Shift-click ticks a range, Ctrl-click ticks everything from one sender. COD, GM and non-returnable mail are skipped, and a run stops by itself when your bags are full or new mail arrives.
- **Ctrl-click to return** a mail straight to its sender.
- **Contacts button** next to the To: field: your alts (class colored, with level), the last 10 people you mailed, friends and guild.
- **Gold collected:** chat says how much gold you picked up when you leave the mailbox.
- **Gold subject:** an empty subject is filled with the gold you're sending, like `25g 50s`. Dropping an item in still names the mail after the item, even if you typed the gold first.
- **Item subject:** with several items attached, the subject names them all, stacks added up (`Linen Cloth (40), Copper Ore (5)`), or as many as fit followed by `+ 3 more`. Blizzard only names the first item.
- **Block trades at the mailbox,** restored when you leave.
- Alts from Postal's contact list are imported once.
- An options page in **Esc → Options → AddOns → Dan's Mailbox** (or `/dmb`), plus `/dmb status` and `/dmb reset`.
