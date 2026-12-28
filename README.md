# Transmog Plus 1.15.9

<div align="center">
  
![Interface Version](https://img.shields.io/badge/Interface-30300-blue)
![WoW Version](https://img.shields.io/badge/WoW-3.3.5a-orange)
[![Version](https://img.shields.io/badge/Version-1.15.9-green)](https://github.com/EvilTactician/wow-mod-transmog-plus)
[![License](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)

</div>

Slot-based transmogrification module for [AzerothCore](https://github.com/azerothcore/azerothcore-wotlk).
Appearances are stored per slot (not per item), so your look stays when you swap gear.

This is the EvilTactician fork of the buildthehomelab fork. It is based on
[Saor79's fork](https://github.com/Saor79/mod-transmog-plus) including its
`feature/transmog-sets` branch (the Transmog Sets browser), which in turn forks
[Stefan2102/mod-transmog-plus](https://github.com/Stefan2102/mod-transmog-plus). On top of that
it collects appearances the retail way (see below) and ships a migration from mod-transmog.

## Features

- Slot-based transmog -- appearances stay on the equipment slot when you swap gear.
- Account-wide collection -- any appearance unlocked by one character is available account-wide.
- Appearances unlock the retail way: when you equip an item, when it lands in your bags (loot,
  vendors, quest rewards, crafting, trades, mail, the auction house, the guild bank) or when you
  disenchant it, including winning it on a Disenchant roll in a group. Turning in a quest collects every reward it offers, not only the one you
  picked. A scan on login collects everything already equipped, in your bags and in your bank,
  and the rewards of every quest already turned in. Each trigger can be switched off in the
  config.
- One tile per look: items that share a model are grouped, and the tile's tooltip lists every
  item with that look, collected or not. A look counts as collected from any of its items.
- Search box under the Items grid filters by item name (any item with the look). Tick
  **Missing** to list the looks the selected item could use that your account hasn't collected
  yet. The server builds that list and runs the search on it. Click a missing look to try it
  on; Shift-click any look to link the item in chat.
- **Type** and **Sort** above the Items grid. Type shows one armor type (Cloth, Leather, Mail,
  Plate, Cosmetic) or one weapon type (Daggers, Polearms, Shields, ...), with how many of each
  you have; the pick carries across slots of the same kind (armor or weapons) until logout.
  Sort orders by name, quality or item level; your equipped look and Hidden stay first. With
  Missing ticked the server applies both (`GetMissing` type and sort fields).
- Illusions: weapon enchant glows unlock for the account when you enchant a weapon (or own an
  enchanted one) and can be shown on the main hand or off hand from the Illusions tab, or
  hidden altogether (`Transmog.Illusions.Enable`).
- Equipment transmogrification uses the equipped item's merchant sell price, with
  `Transmog.PriceCopper` as the minimum per slot. Hiding or resetting equipment is free.
- Clicking an unlocked backpack, form, totem or demon look previews it and stages it for **Apply**.
  Each non-default look costs the flat cosmetic rate (`Transmog.CosmeticPriceCopper`). Going back to the
  default look or removing a backpack is free.
- Backpacks: Blizzard's newer backpack cloaks, worn on the character's back from the Backpacks
  tab. Purchases, the introduction letter's backpack and progression rewards are shared across
  the account. Each character chooses its own compatible appearance. A worn backpack hides
  the cloak, and comes off in shapeshift forms. It
  needs the realm's client patch, which carries the models and spells 90170-90178 (built with
  [wow-mod-visible-bags](https://github.com/buildthehomelab/wow-mod-visible-bags)); the list
  is the world table `mod_transmog_plus_backpacks` (`Transmog.Backpacks.*`).
- Druid forms: druids pick a look for each shapeshift form from
  the Forms tab, like retail's barber shop. Cosmetic looks start locked and follow their
  assigned requirement or can be bought with the configured item. A look goes on whenever the
  form's normal model would, so transforms (costumes, Polymorph) still win
  (`Transmog.Forms.Enable`). A look can be in both the Travel and Aquatic Form lists (an
  otter): picked for both, the two forms swap for free on entering and leaving water, like
  retail's Travel Form (`Transmog.Forms.WaterSwap`).
- Shaman totems: shamans pick a look for each totem element (fire,
  earth, water, air) from the Totems tab, which takes the Forms tab's place for them. The look
  goes on when the totem is summoned, and everyone sees it (`Transmog.Totems.Enable`).
- Warlock demons: warlocks pick a look for each demon (imp,
  voidwalker, succubus, felhunter, felguard, infernal, doomguard) from the Demons tab. The look
  goes on whenever the demon is out, and everyone sees it; the demon's size on the ground, its
  reach and its abilities stay its own (`Transmog.Demons.Enable`).
- Bundled catalogs fill the world table `mod_transmog_plus_forms`. Each class's configuration
  controls its tab. Keep the matching client assets for the custom models and display IDs.
  The demon display IDs follow this realm's merged client patch, including the backported Darkglare.

  | Catalog by buildthehomelab | Looks |
  |---|---|
  | [wow-mod-retail-druid-forms](https://github.com/buildthehomelab/wow-mod-retail-druid-forms) | 269 druid forms, including four Claws of Shirvallah looks |
  | [wow-mod-retail-shaman-totems](https://github.com/buildthehomelab/wow-mod-retail-shaman-totems) | 80 totem looks |
  | [wow-mod-retail-warlock-pets](https://github.com/buildthehomelab/wow-mod-retail-warlock-pets) | 74 demon looks |
- Mages get the **Elementals** tab and death knights get the **Summons** tab, enabled by
  `Transmog.MageElementals.Enable` and `Transmog.DeathKnightSummons.Enable`. The built-in
  previews use the original WotLK creatures. To supply additional looks, use the existing
  `mod_transmog_plus_forms` table with a valid `DisplayId` and a matching `PreviewCreature`.
  The catalog keys are `waterelemental`, `ghoul`, `armyghoul`, `gargoyle`, and `bloodworm`.
- Looks that come with a spell: a row in the world table `mod_transmog_plus_form_spells`
  (`DisplayId`, `SpellId`) makes a look wait for that spell as well as its phase, so a mount can
  bring its form look along: [wow-mod-retail-pets](https://github.com/buildthehomelab/wow-mod-retail-pets)'
  Whoofle Bramblewing mount is also a flight form look for every druid who knows it. Learning the
  spell announces the look in chat, and a locked one says in the tab what it comes with.
- Outfits are saved on the server for the whole account. Each character's old outfits are
  uploaded the first time it opens the window.
- Transmog Sets browser in the addon.
- `/transmog`, or a key bound under Key Bindings > Transmog, opens the transmog window
  anywhere, no NPC needed (switch off with `Transmog.OpenAnywhere = 0`). `/transmog anchor`
  moves the new-appearance alert.
- With the [Journal](https://github.com/EvilTactician/wow-mod-forever-journal) addon installed,
  the transmog window is also the Journal's **Appearances** tab, beside its dungeons, mounts and
  pets. It opens there the way `/transmog` does, so it needs `Transmog.OpenAnywhere = 1`; with it
  off the tab says to visit a Transmogrifier.
- The transmog window uses its original frame, portrait, tabs, and appearance tiles.
- Preview tiles frame the part of the body the slot covers; weapon tiles zoom on the hand
  holding the weapon. If a race frames badly, `/transmog camera <depth> <side> <height>
  [rotation]` nudges the selected slot's tiles for the session (`/transmog camera reset` undoes
  it); positive depth zooms in, positive height shows lower on the body.
- Option to hide individual armor slots (helm, shoulders, chest, shirt, tabard, etc.).
- Right-click a slot in the window to strip its transmog, or click the disenchant icon next to
  the reset arrow to strip every slot and illusion at once; Apply confirms it (free).
- Set bonus tooltips count your real equipped pieces. The client counts the visible
  (transmogged) items, so without the addon a transmogged set piece showed as missing and its
  bonuses grey, although the server applied them all along.
- The character pane shows your real items' icons and quality, also on hidden slots. The client
  otherwise draws the transmog appearance's icon, and an empty slot for a hidden one.


## Addon

This module includes a WoW 3.3.5a client addon in the `addon/` directory. It provides a
visual transmog interface with 3D item preview. If the addon is not installed, the standard
gossip menu is used as a fallback.

![Original addon artwork](docs/addon_preview.png)

The screenshot shows the original artwork. The current version adds tabs and filters to this layout.

## Requirements

- An [AzerothCore](https://github.com/azerothcore/azerothcore-wotlk) WotLK (master) server. It
  also builds on the mod-playerbots core fork; no playerbot module is needed.
- A WoW 3.3.5a (12340) client.
- The `Transmog` addon (in `addon/`) for the transmog window, collection tooltips, outfits and
  sets. Without it only the NPC's gossip menu works.
- Don't run it together with [azerothcore/mod-transmog](https://github.com/azerothcore/mod-transmog);
  see "Migrating from mod-transmog".

## Installation

1. Clone the module into the `modules/` folder of your AzerothCore source directory. Keep the
   folder name `mod-transmog-plus`, because AzerothCore derives the loader function name from it:

   ```bash
   git clone https://github.com/EvilTactician/wow-mod-transmog-plus.git mod-transmog-plus
   ```
2. Re-run CMake and build.
3. Copy `conf/mod_transmog_plus.conf.dist` to `mod_transmog_plus.conf` and adjust as needed.
4. Import the SQL files manually, or let AzerothCore auto-import them on next server start.
5. The world SQL places the Warpweaver in all ten WotLK capitals. Use `.npc add 190012` for additional locations.

Addon installation (optional): copy the `addon/Transmog/` folder to your client's
`Interface/AddOns/` directory.

### Chargement depuis FrameXML dans un MPQ (3.3.5a)

1. Depuis le dossier du module, lancez `python addon/package_framexml.py` avec Python 3.9 ou supérieur.
2. Décompressez `addon/Transmog-FrameXML.zip` et importez son dossier `Interface` à la racine du MPQ.
3. Dans votre version de `Interface\FrameXML\FrameXML.toc`, ajoutez en dernière ligne
   `Transmog\Loader.xml`. Conservez les entrées existantes.
4. Désactivez la copie classique de Transmog pour éviter un double chargement, puis relancez le client.

Le chargeur reprend l’ordre du TOC de l’addon. Régénérez le paquet après chaque modification.
Les tenues sont synchronisées avec le serveur. Les variables locales du TOC classique ne sont pas
enregistrées par ce chargeur. Pour le raccourci clavier, copiez le bloc `<Binding>` de
[`Bindings.xml`](addon/Transmog/Bindings.xml) dans le bloc `<Bindings>` de `Interface\FrameXML\Bindings.xml`.

### Installation en français

1. Installez le module et laissez AzerothCore importer les mises à jour SQL au démarrage.
   Pour une installation manuelle, importez
   les fichiers de `data/sql/world/` dans la base world par ordre de nom, en terminant par
   [la traduction française](data/sql/world/mod_transmog_plus_world_frFR.sql).
2. Le [SQL principal](data/sql/world/mod_transmog_plus_world.sql) place le Tisse-dimension dans les dix capitales.
   L’option **Transmogrificateur** dans le menu des gardes indique son emplacement sur la carte.
   La commande MJ `.npc add 190012` permet d’en placer un ailleurs.
3. Copiez le dossier `addon/Transmog/` dans `Interface/AddOns/` de votre client 3.3.5a et
   relancez le client. Le client `frFR` sélectionne automatiquement les textes français.

La commande `/transmog` ouvre aussi l’addon à distance si `Transmog.OpenAnywhere = 1`.
Les titres du catalogue d’ensembles sont traduits. Les noms d’objets chargés en jeu et des
apparences fournies par des packs tiers dépendent des traductions du client ou des packs.

Sur une installation existante, réimportez dans la base world les SQL des
[formes](data/sql/world/mod_transmog_plus_2026_10_08_forms.sql), des
[totems](data/sql/world/mod_transmog_plus_2026_10_10_totems.sql) et des
[démons](data/sql/world/mod_transmog_plus_2026_10_10_demons.sql).
Les modules de collections séparés peuvent être retirés de la compilation après l’import.
Le client doit conserver les correctifs qui fournissent les modèles et les affichages
personnalisés.

Pour vendre le déblocage des formes, totems, démons et sacs à dos, activez
`Transmog.CosmeticUnlockCurrency.Enable` et renseignez `ItemID` et `Quantity` sous le même préfixe
dans la configuration du serveur. Sur une installation existante, réimportez le
[SQL des personnages pour les formes](data/sql/characters/mod_transmog_plus_2026_10_08_forms.sql)
dans la base personnages pour créer la table des achats de formes, totems et démons, propres à chaque personnage.

Pour les sacs à dos, réimportez le [SQL des sacs à dos](data/sql/characters/mod_transmog_plus_2026_10_08_backpacks.sql)
dans la base personnages avant de redémarrer le serveur. Il regroupe les anciens déblocages par compte.
Les achats, les récompenses de progression et les apparences obtenues par objet sont partagés.
Chaque personnage conserve son choix et les restrictions de race et de sexe restent applicables.

## Migrating from mod-transmog

mod-transmog-plus replaces [azerothcore/mod-transmog](https://github.com/azerothcore/mod-transmog).
Don't run both. To move over:

1. Remove mod-transmog (and mod-transmog-collect, whose features are built in here) from
   `modules/`, add this module and rebuild.
2. Start the worldserver once so the mod-transmog-plus tables get created, then stop it.
3. Run [`sql/migrate_from_mod_transmog.sql`](sql/migrate_from_mod_transmog.sql) against the
   characters database. It copies every account's collection and the transmogs on equipped
   items. Transmogs on items in bags or the bank and mod-transmog's saved sets don't carry over;
   the file explains why. It leaves the old tables in place and is safe to run twice.
4. Start the worldserver. mod-transmog's NPC (entry 190010) no longer does anything; spawn this
   module's NPC (190012) wherever the old one stood.

## Configuration

All prices, quality restrictions, type rules, and requirement ignores are configurable in
`mod_transmog_plus.conf`. See the distributed config file for details.

## Known Limitations

- **Hidden appearance**: When a slot is hidden, its character-sheet icon turns invisible
  instead of showing a special icon. This happens because a fake item entry number is used
  to represent the hidden state, which is necessary for proper equipment refresh.
- **Set bonus counter**: Transmogging an item that belongs to an equipment set causes the
  client to show an incorrect set count (e.g. 5/6 instead of 6/6). The set bonus still
  functions correctly -- this is a display-only issue in the character sheet.

## Troubleshooting

- **The module builds but the NPC and commands do nothing**: the folder isn't named
  `mod-transmog-plus`, so AzerothCore never calls the loader.
- **No transmog window, only a gossip menu**: the `Transmog` addon isn't installed in the
  client's `Interface/AddOns/`. `/transmog` also needs the addon and `Transmog.OpenAnywhere = 1`.
- **The NPC isn't there**: spawn it with `.npc add 190012`. The old mod-transmog NPC (190010)
  no longer does anything.
- **Two transmog modules**: remove mod-transmog before adding this one and migrate its data,
  see "Migrating from mod-transmog".
- **A hidden slot's icon turns invisible on the character sheet, or a set shows 5/6 instead of
  6/6**: both are known display-only limitations, see "Known Limitations".

## Credits

Author of this fork: EvilTactician

Author of the original fork: [buildthehomelab](https://github.com/buildthehomelab)

Based on:
- [flekz-games](https://github.com/flekz-games) for [cmangos-transmog](https://github.com/flekz-games/cmangos-transmog)
- [malinmr](https://github.com/malinmr) for porting the addon to AzerothCore
- [Stefan2102](https://github.com/Stefan2102) for mod-transmog-plus
- [Saor79](https://github.com/Saor79) for the Transmog Sets browser

## License

GNU Affero General Public License v3, see [LICENSE](LICENSE).
