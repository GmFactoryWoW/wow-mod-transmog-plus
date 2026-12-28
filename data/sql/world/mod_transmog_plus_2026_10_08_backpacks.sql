-- Backpacks: models worn on the back through a hidden aura. The spells' visuals and the models
-- are in the realm's client patch (built with buildthehomelab/wow-mod-visible-bags tools).
CREATE TABLE IF NOT EXISTS `mod_transmog_plus_backpacks` (
    `Id` int(10) unsigned NOT NULL,
    `Name` varchar(64) NOT NULL,
    `SpellId` int(10) unsigned NOT NULL,
    `UnlockPhase` tinyint(3) unsigned NOT NULL DEFAULT 0 COMMENT 'individual progression phase cleared (quest 66000+n); 0 = not by phase',
    `UnlockItem` int(10) unsigned NOT NULL DEFAULT 0 COMMENT 'item that unlocks it on use; 0 = none',
    `Model` varchar(128) NOT NULL DEFAULT '' COMMENT 'client model path, for the addon preview',
    `SortOrder` int(10) unsigned NOT NULL DEFAULT 0,
    PRIMARY KEY (`Id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DELETE FROM `mod_transmog_plus_backpacks`;
INSERT INTO `mod_transmog_plus_backpacks` (`Id`, `Name`, `SpellId`, `UnlockPhase`, `UnlockItem`, `Model`, `SortOrder`) VALUES
(1, 'Halfhill Farmer\'s Backpack',  90177, 0, 27621, 'Item\\ObjectComponents\\Cape\\Cape_Special_ChickenBackpack_C_01.m2', 1),
(2, 'Tuskarr Backpack',             90171, 1, 0, 'item\\objectcomponents\\cape\\cape_special_tuskarr_b_03.m2', 2),
(3, 'Fisherman\'s Pack',            90172, 2, 0, 'item\\objectcomponents\\cape\\cape_special_tuskarr_b_01.m2', 3),
(4, 'Dragonscale Backpack',         90175, 3, 0, 'item\\objectcomponents\\backpack\\backpack_wrathion_c_01.m2', 4),
(5, 'Climber\'s Pack',              90173, 4, 0, 'item\\objectcomponents\\cape\\cape_special_climbingpack_b_01.m2', 5),
(6, 'Kaldorei Backpack',            90174, 5, 0, 'item\\objectcomponents\\weapon\\misc_nightelfbackpack02.m2', 6),
(7, 'Tuskarr Trader\'s Pack',       90170, 6, 0, 'item\\objectcomponents\\cape\\cape_special_tuskarr_b_02.m2', 7),
(8, 'Radiant Traveler\'s Backpack', 90176, 7, 0, 'item\\objectcomponents\\cape\\cape_special_arathor_d_01_purple.m2', 8);

-- The introduction letter's item. It reuses "NPC Equip 27621", an unobtainable placeholder, since
-- the client draws bag icons from its own Item.dbc (the realm patch gives 27621 the backpack icon,
-- display 68743). No charges: if the item script is missing, using it changes nothing.
DELETE FROM `item_template` WHERE `entry` = 27621;
INSERT INTO `item_template` (`entry`, `class`, `subclass`, `SoundOverrideSubclass`, `name`, `displayid`, `Quality`, `Flags`, `BuyPrice`, `SellPrice`, `InventoryType`, `AllowableClass`, `AllowableRace`, `ItemLevel`, `RequiredLevel`, `maxcount`, `stackable`, `spellid_1`, `spelltrigger_1`, `spellcharges_1`, `spellcooldown_1`, `bonding`, `description`, `Material`, `ScriptName`) VALUES
(27621, 15, 0, -1, 'Halfhill Farmer\'s Backpack', 68743, 3, 0, 0, 0, 0, -1, -1, 1, 0, 1, 1, 90178, 0, 0, -1, 1, 'A backpack appearance for your Transmogrify collection.', -1, 'transmog_backpack_unlock');
DELETE FROM `item_template_locale` WHERE `ID` = 27621;

-- The backpack auras are put back by the module at login; saved ones would come back before
-- the module knows the character and leave the cloak showing through the backpack.
DELETE FROM `spell_custom_attr` WHERE `spell_id` BETWEEN 90170 AND 90177;
INSERT INTO `spell_custom_attr` (`spell_id`, `attributes`) VALUES
(90170, 0x01000000), (90171, 0x01000000), (90172, 0x01000000), (90173, 0x01000000),
(90174, 0x01000000), (90175, 0x01000000), (90176, 0x01000000), (90177, 0x01000000);

-- Backpack spells use the synchronized Spell.dbc. Clear the former test spells.
DELETE FROM `spell_dbc` WHERE `ID` BETWEEN 90179 AND 90189;
