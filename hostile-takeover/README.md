# Siege & Desist

One company, stranded in a land that monsters hold. Alone or with up to five friends you build it up, carry supplies to the front
and take the land back, one region at a time. Money is fuel here, not the score.

Version 5 is a test of that idea: the Lowlands where you start, the Iron Hills next door, and one siege against the Warden who holds them.

## Run it
Double-click `Play Siege and Desist.bat`. To open it in the editor, import `project.godot` in Godot 4.7 or newer.

The game was called Hostile Takeover until version 5.3. The name is written in one place, `application/config/name` in `project.godot`:
the window, the title page and the built game read it from there. The folder, the launcher and the save files keep the old name,
and saved games and settings stay in the old folder (`custom_user_dir_name` in `project.godot`), so nothing is lost.

## Saved games
There are three save slots. The title page shows each one with the company's name, the time played and the region it has reached.
The game saves by itself, every half minute and when you leave, and only into the slot you are playing in.
A new game goes into the first empty slot. If you pick a used slot, the game asks before it replaces anything.
A game saved by an older version 5 shows up as slot 1.

Alone, the game pauses while the Esc menu is open. With friends it never pauses.

## Play with friends
Everybody shares one company: one purse, one storage, one base. It takes three steps.

1. **Host or join.** One person picks **Host a game** (or **Host a saved game**) and reads out the code on screen. The others type or paste it under **Join**.
2. **Who you are.** Your name and your character. Use the same name next time to get your seat and your gear back.
3. **Your class.** Swordsman, Gunner or Explosives expert. It decides what you start with.

The host can switch on **Ask before big spending** in the Esc menu. Friends then need a yes before they spend a lot of the shared money.

A friend who misses an evening, or who joins late, catches up by sitting down. They get a card pack for each one the others were handed meanwhile,
class items on loan up to what the others carry, the special moves everyone else has, all their skill points, and town quests a friend finished
can be handed in as they are. A page tells them what happened meanwhile.

Everyone needs the same version of the game. Windows may ask the host to allow it through the firewall.
The game asks the host's router to let friends in. If the router refuses, the code still works on the same home network. For friends elsewhere,
forward UDP port 24650 on the router. The code contains the host's internet address, so only share it with people you trust.

## Characters
| Character | Plays like | Gives |
|---|---|---|
| The Banker | Money first. Buy early and grow fast | Cheaper loans and $500 more at the start |
| The Engineer | A builder. The base does the heavy work | Everything you build works 15% faster |
| The Battle Mage | A fighter. Spells from far away | Stronger spells and faster mana |

Everyone starts with four spells. The weapon comes with the class you pick next.
The Banker's and the Engineer's bonus belong to the company. They count while anyone at the table plays that character, the host or a friend.
A Banker who joins brings the $500 once.

## The siege of the Iron Hills
The Warden sleeps in his lair in the hills. Nothing forces you to go: start when you are ready.

1. Build a **factory**. It makes shells, and the kit items that give you a class.
2. Put a **siege camp** in the hills, near the lair. Trucks carry shells and rations to it. The camp heals you and refills your flasks.
3. Build a **mortar** on the camp's ground. It fires the camp's shells by itself.
4. Walk to the lair and press **E** to wake him.

He adapts. Twice in the fight he hardens against whatever hurt him most: blades, bullets, blasts or spells. Change how you hit him, or let the shells do it.
In the last third three anchors rise around the lair and he heals while any of them stands.

If everyone falls or leaves the lair, the siege is lost: the camp is wrecked and he takes some ground back. He is a little weaker each time you come back, and the run goes on.
If you leave the game in the middle of a siege, it waits for you from the start of the stage you had reached. What you did in that stage is lost, so the game asks first.

### Classes
You pick your class when you start or join a game, right after your character. You start with its weapon and two of its items,
so its first trick works from the first minute. The factory makes the other two for its full power.

| Class | You start with | Works from the start | With four items |
|---|---|---|---|
| Swordsman | Steel sabre, Whetted edge, Parrying guard | Parries mark creatures, so bullets and blasts hurt them more | A parry hits everything within 4 m |
| Gunner | Severance pistol and ammo, Long sight, Quick spring | Bullets pin creatures, so blasts and heavy blows hurt them more | Every parry or roll reloads your gun |
| Explosives expert | Lead pipe, Short fuse, Satchel | Rolls leave a charge, heavy blows burst, and blasts crack creatures so blades hurt them more | Kills explode in a chain |

You are not locked in. Carry up to six items and swap them at headquarters or at the camp: two of one kind wake its first trick, four make you that class.
The classes help each other, so a mix is stronger than three of the same.
A game saved before version 5.3 asks you once, in Character under Class, and gives you the same starting set.

### The cannon
Headquarters has a cannon on its roof. Stand beside it, press **5** and click a spot on the map. It reaches 240 m from headquarters and 70 m round your camp or a captured base, and one of you or one of your buildings has to be within 45 m of the spot.
Out in the field, hold **Z** on an enemy to call a shot on it. A friend at the cannon answers with one click; with nobody there it fires by itself, at half speed.
One shot takes four shells and lands five seconds later. Build a warp pad by the camp and **G** takes you home and back, so going home for a shot is worth it. It doesn't work in a fight, a hit calls it off, and after a trip home you wait 90 seconds for the next. Enemies can destroy the pad.

## Keys
Every key can be changed in Settings, under Keys.

| Fighting | Does |
|---|---|
| Left click | Attack with what is in your hand: the weapon swings, the gun shoots. Hold it down to keep going |
| Right click | Heavy attack. It spends the power your hits have built, and each level is a bigger blow |
| F | Guard. Press just before a hit lands to parry. Settings can put guard back on right click |
| C | Swap between your weapon and your gun |
| E | Next to a brute that has lost its balance: take it over. E again to leap out and burst it |
| Space | Roll. For a moment nothing can hit you |
| Middle mouse | Lock on to one enemy. The wheel switches target |
| R | Reload. Ammo comes from the company's storage |
| V | Ultimate, when the meter is full. With no class: click the circles as the rings close. Swordsman: Thousand Cuts, flick the mouse to choose who is cut, then click once to sheathe. Gunner: Bullet Storm, just aim. Explosives expert: Carpet Bomb, draw the bomber's path, then click to set the bombs off |
| Shift (hold) | Drawn attack, for one bar of the meter and only with a class. Hold, draw with the mouse, let go. Swordsman: a dash along the line. Gunner: every creature you pass over is shot. Explosives expert: bombs along the trail |
| 1 to 4 | Your four spells |
| Q | Drink a flask |

Hits build power, up to three levels, and a perfect parry gives a whole level. It fades if you stop fighting.
The last blow of a combo sends a creature flying the way you aim, into a wall or into its friends.
Move the mouse as you click and the blow changes: across for a wide cut, forwards for a stab, back for a pull, a circle for a spin.

A gold ring closes in on you before a hit: **guard as it touches you.** A broken red ring can't be parried: **roll.**
**Learn to play** on the title page has nine short lessons: fighting, guns and spells, big moves, your class, your company, growing bigger, out in the land, the siege, and playing with friends. You do every step yourself, any step can be skipped, and a lesson never touches your saves.

**What's new** on the title page lists the new things of this version. A click puts you right in the middle of one, with everything you need in hand, for as long as you like. Nothing of it is saved.

Settings has Easy, Normal and Hard fights. **Fight a boss** on the title page is free practice. Three of the four bosses there are for practice only.

| The company | Does |
|---|---|
| E | Open the nearest building or the portal. At the lair: start the siege |
| B | Build and buy land. Hold and drag for fences |
| M | Market |
| Tab, U, N | Company, and straight to its Buildings and Bank pages |
| I, O | Character on gear and class, and on skills |
| J, P | Venture (or click the goal line under the top bar), mail |
| X | Map |
| 5, G | Cannon at headquarters, travel between the warp pad and headquarters |
| Z | Tap: ping a spot, an enemy or a building for your team. Hold on an enemy: call the cannon |
| T (hold) | Siege orders: supply, where the guards stand, automatic shells |
| H | Call a pack of creatures to fight for cash |
| Right click or Esc | Close a menu. Esc with nothing open: the menu |
| L, F11 | Sound, full screen |

## Change things
Prices, recipes and buildings are in `data/defs.gd`. Weapons, guns, spells, kit items and classes are in `data/gear.gd`.
The siege's numbers are at the top of `sim/siege.gd`. Attack timings are in `combat/attacks.gd`.

## How it's organised
- `sim/` the rules: the land, the company, the market, the bank, trucks and the siege
- `combat/` your fighter, the creatures and the bosses
- `net/` saving, hosting and joining. The host runs the rules, and each player runs their own fighter
- `view/` everything you see and hear, `ui/` the menus
- `CONTRACT.md` how the parts talk to each other

An older way to play, with rival companies, stocks and chapters, is still in the code for the tests (`versus`). New games don't use it.
