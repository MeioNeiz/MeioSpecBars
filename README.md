# Meio Spec Bars

Logged in or swapped spec to empty action bars? One click puts your buttons back.

For WoW Forever. Does one job: keeps a saved copy of your action bars for each spec. Works alongside Blizzard's bars and bar addons.

![Before: two action bars with every button empty after a login. With Meio Spec Bars: the same bars with all their spells back](docs/before-after.png)

## What it does

Forever's dual spec bug can empty action bars after a login or a spec swap. Meio Spec Bars saves your bars as you change them, one copy per spec, and asks when saved buttons are suddenly gone.

![The question after a login with empty bars: 20 buttons saved for your primary spec are empty, put them back? Restore my bars, or Keep them empty](docs/ask.png)

- Puts back spells, macros, items, mounts and gear sets, in the same buttons
- Notices one missing button at login, not only a full wipe. Emptied bars never replace your good copy unless you say so
- A button that can't go back yet, like a spell you haven't learned again, stays in the saved copy
- Your bars only change when you click or type it: it fills empty buttons, out of combat, and `/specbars undo` takes them off again
- Keeps up to five older copies per spec, and never drops the fullest one
- Optional: a gear set equipped when you swap to a spec

Good to know:

- This is a first version. Restoring has been tested with a real character's bars in a model of the game, not yet in the live game, so look over your bars after a restore and tell me if anything is in the wrong place
- Buttons that hold something else are left alone: take those off first if you want the old ones back. It doesn't cover the pet bar or controller bars
- It can't bring back a macro that was deleted. Two macros with the same name both come back as the first one

Settings: Esc > Options > AddOns > MeioSpecBars, or `/specbars`.

- `/specbars restore`: put this spec's saved buttons back into empty buttons
- `/specbars restore <1-5>`: put back an older copy, `/specbars status` lists them
- `/specbars undo`: take back the buttons the last restore put on
- `/specbars status`: what is saved for each spec, and what is empty now
- `/specbars save`: save this spec's bars as they are now
- `/specbars save on|off`: save by itself when you change a button (starts on)
- `/specbars gear 1|2 <set>|none`: gear set for your primary (1) or secondary (2) spec
- `/specbars help`: all of the above in chat

## Install

Use the CurseForge app, or unzip a GitHub release into
`World of Warcraft\_forever_\Interface\AddOns` and restart WoW fully.

## Feedback

Bugs, ideas or just a thumbs up: leave a comment on the CurseForge page. [GitHub issues](https://github.com/MeioNeiz/MeioSpecBars/issues) are welcome too.

## More Meio addons

[Meio Trainer Compare](https://www.curseforge.com/wow/addons/trainercompare) | [Meio Next Stop](https://www.curseforge.com/wow/addons/leavebutton) | [Meio Auto Rank](https://www.curseforge.com/wow/addons/meio-autorank) | [Meio Meter Hover](https://www.curseforge.com/wow/addons/meterhover) | [Meio Map](https://addons.wago.io/addons/meiomap) | [Meio Alts](https://addons.wago.io/addons/meioalts) | [Meio DPS](https://addons.wago.io/addons/meiodps) | [Meio Nameplates](https://addons.wago.io/addons/meioplates) | [Meio Hub](https://addons.wago.io/addons/meiohub) | [Meio Pets](https://addons.wago.io/addons/meiopets) | [Meio Stats](https://addons.wago.io/addons/meiostats) | [Meio Bags](https://addons.wago.io/addons/meiobags) | [Meio Fixes](https://addons.wago.io/addons/meiofixes) | [Meio Flight Times](https://addons.wago.io/addons/meioflighttimes) | [Meio Tooltips](https://addons.wago.io/addons/meiotooltipfold) | [Meio Autorun](https://addons.wago.io/addons/meioautorunturn) | [Meio Mail](https://addons.wago.io/addons/meiomail) | [Meio QoL](https://addons.wago.io/addons/meioqol) | [Meio TSM Browse](https://addons.wago.io/addons/tsmbrowse) | [Meionomics](https://www.curseforge.com/wow/addons/meionomics) | [Meio Spike Check](https://addons.wago.io/addons/meiospikecheck) | [Meio BiS Extras](https://addons.wago.io/addons/meiobisextras) | [Meio Buff Thanks](https://addons.wago.io/addons/meiobuffthanks) | [Meio Flare Fixes](https://addons.wago.io/addons/meioflarefixes) | [Meio Flare Questie](https://addons.wago.io/addons/meioflarequestie) | [Meio Shards](https://addons.wago.io/addons/meioshards) | [Meio Deaths](https://addons.wago.io/addons/meiodeaths) | [Meio Ding](https://addons.wago.io/addons/meioding) | [Meio Dungeons](https://addons.wago.io/addons/meiodungeons) | [Meio Errors](https://addons.wago.io/addons/meioerrors) | [Meio Escort](https://addons.wago.io/addons/meioescort) | [Meio Guild Race](https://addons.wago.io/addons/meioguildrace) | [Meio Quests](https://addons.wago.io/addons/meioquests) | [Meio Rolls](https://addons.wago.io/addons/meiorolls) | [Meio Rares](https://addons.wago.io/addons/meiorares)

## Licence

[MIT](LICENSE)
