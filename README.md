# CCCheck

A World of Warcraft Forever addon that tells you whether you can crowd-control an NPC, and with what.

## What you see

- **Tooltip**: hover any enemy NPC for a line like `CC: Polymorph`. If none of yours work, it says so, e.g. `CC: none of yours work on this (Undead)`.
- **Target strip**: icons of your CC spells that work on your target appear above the target frame. Green border means it should work, blue means you've seen it work on this mob, and red means a boss or a mob you've seen to be immune.
- **Bosses** are flagged as immune to most crowd control.

By default it shows only CC **you** know (including your pet's, such as the Succubus's Seduction). Type `/cccheck all` to see every class's options, which is handy for planning a group pull. Yours show in white and other classes' in grey.

## What works on what

| Spell | Class | Works on |
|---|---|---|
| Polymorph | Mage | Humanoid, Beast, Critter |
| Sap | Rogue | Humanoid (out of combat only) |
| Hibernate | Druid | Beast, Dragonkin |
| Shackle Undead | Priest | Undead |
| Banish | Warlock | Demon, Elemental |
| Fear | Warlock | Most mobs (can run into more) |
| Seduction | Warlock (Succubus) | Humanoid |
| Enslave Demon | Warlock | Demon |
| Freezing Trap | Hunter | Anything |
| Scare Beast | Hunter | Beast |
| Turn Undead | Paladin | Undead |
| Repentance | Paladin | Humanoid, Demon, Dragonkin, Giant, Undead |
| Hex | Shaman | Humanoid, Beast |

These are the general rules by creature type. Spells your class doesn't have on Forever simply never show for you.

## It learns specific mobs

Some mobs are immune despite their type. CCCheck watches your own casts:
- If your CC **lands**, it marks that spell as working on that mob ("seen working").
- If the mob **shrugs it off twice**, it marks it immune ("immune (seen)", with an X on the icon) and tells you in chat. It waits for two misses so a single resist doesn't count.

What it learns is saved and shared across all your characters.

## Commands

| Command | What it does |
|---|---|
| `/cccheck` | Check your current target in chat |
| `/cccheck all` | Show every class's CC, not just yours |
| `/cccheck strip` | Turn the target icon strip on or off |
| `/cccheck tooltip` | Turn the tooltip line on or off |
| `/cccheck reset` | Put the icon strip back above the target frame |
| `/cccheck forget` | Forget all learned immunities |

Shift + drag the icon strip to move it. `/ccinfo` works too.

## Install

Copy the `CCCheck` folder into `World of Warcraft\_forever_\Interface\AddOns\`, then fully restart the game.
