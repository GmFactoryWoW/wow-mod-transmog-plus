SET
@Entry = 190012,
@Name = "Warpweaver";

DELETE FROM `creature_template` WHERE `entry` = @Entry;
INSERT INTO `creature_template` (`entry`, `name`, `subname`, `IconName`, `gossip_menu_id`, `minlevel`, `maxlevel`, `exp`, `faction`, `npcflag`, `rank`, `dmgschool`, `BaseAttackTime`, `RangeAttackTime`, `unit_class`, `unit_flags`, `type`, `type_flags`, `lootid`, `pickpocketloot`, `skinloot`, `AIName`, `MovementType`, `HoverHeight`, `RacialLeader`, `movementId`, `RegenHealth`, `CreatureImmunitiesId`, `flags_extra`, `ScriptName`) VALUES
(@Entry, @Name, "Transmogrifier", NULL, 0, 80, 80, 2, 35, 1, 0, 0, 2000, 0, 1, 0, 7, 138936390, 0, 0, 0, '', 0, 1, 0, 0, 1, 0, 0, 'npc_transmogrifier');

DELETE FROM `creature_template_model` WHERE `CreatureID` = @Entry;
INSERT INTO `creature_template_model` (`CreatureID`, `Idx`, `CreatureDisplayID`, `DisplayScale`, `Probability`, `VerifiedBuild`) VALUES
(@Entry, 0, 19646, 1, 1, 0);

DELETE FROM `creature_template_locale` WHERE `entry` = @Entry;
INSERT INTO `creature_template_locale` (`entry`, `locale`, `Name`, `Title`) VALUES
(@Entry, 'koKR', @Name, "변형기"),
(@Entry, 'frFR', 'Tisse-dimension', 'Transmogrificateur'),
(@Entry, 'deDE', @Name, "Transmogrifier"),
(@Entry, 'zhCN', @Name, "变形者"),
(@Entry, 'zhTW', @Name, "幻化大師"),
(@Entry, 'esES', @Name, "Transfigurador"),
(@Entry, 'esMX', @Name, "Transfigurador"),
(@Entry, 'ruRU', @Name, "Трансмогрификатор");

SET @GREETING := 601084;
DELETE FROM `npc_text` WHERE `ID` = @GREETING;
INSERT INTO `npc_text` (`ID`, `text0_0`) VALUES
(@GREETING, 'Greetings, $N. Do you wish to alter the appearance of your equipment?');

DELETE FROM `module_string` WHERE `module` = 'mod-transmog-plus';
INSERT INTO `module_string` (`module`, `id`, `string`) VALUES
('mod-transmog-plus', 1, 'Slot transmogrified.'),
('mod-transmog-plus', 2, 'Invalid source item.'),
('mod-transmog-plus', 3, 'All slot transmogs removed.'),
('mod-transmog-plus', 4, 'Slot hidden.'),
('mod-transmog-plus', 5, 'Slot transmog removed.'),
('mod-transmog-plus', 6, 'You do not have enough money.'),
('mod-transmog-plus', 7, 'Remove all transmogs'),
('mod-transmog-plus', 8, 'Remove all slot transmogs?'),
('mod-transmog-plus', 9, 'Back...'),
('mod-transmog-plus', 10, 'Hide slot'),
('mod-transmog-plus', 11, 'Remove transmog from slot'),
('mod-transmog-plus', 12, 'Next Page'),
('mod-transmog-plus', 13, 'Previous Page'),
('mod-transmog-plus', 14, 'No valid appearances found for this slot.'),
('mod-transmog-plus', 15, 'This item\'s appearance has been added to your collection.'),
('mod-transmog-plus', 16, 'Free'),
('mod-transmog-plus', 17, 'Equipment slot is empty.'),
('mod-transmog-plus', 18, 'appearance(s) from your gear, bags and bank added to your collection.'),
('mod-transmog-plus', 19, 'Visit a transmogrifier to change your appearance.'),
('mod-transmog-plus', 20, 'illusion added to your collection.'),
('mod-transmog-plus', 21, 'backpack added to your collection. Find it in the Backpacks tab.'),
('mod-transmog-plus', 22, 'is already in your backpack collection.'),
('mod-transmog-plus', 23, 'Backpacks aren\'t available on this realm.'),
('mod-transmog-plus', 24, 'new druid form looks unlocked. Find them in the Forms tab.'),
('mod-transmog-plus', 25, 'new totem looks unlocked. Find them in the Totems tab.'),
('mod-transmog-plus', 26, 'new demon looks unlocked. Find them in the Demons tab.'),
('mod-transmog-plus', 27, 'look unlocked. Find it in the transmogrification window.'),
('mod-transmog-plus', 28, 'Use {} to open the transmogrification window.'),
('mod-transmog-plus', 29, 'Halfhill Farmer''s Backpack'),
('mod-transmog-plus', 30, 'Tuskarr Backpack'),
('mod-transmog-plus', 31, 'Fisherman''s Pack'),
('mod-transmog-plus', 32, 'Dragonscale Backpack'),
('mod-transmog-plus', 33, 'Climber''s Pack'),
('mod-transmog-plus', 34, 'Kaldorei Backpack'),
('mod-transmog-plus', 35, 'Tuskarr Trader''s Pack'),
('mod-transmog-plus', 36, 'Radiant Traveler''s Backpack'),
('mod-transmog-plus', 37, 'summon appearances unlocked. Find them in the transmogrification window.');

-- Replace the module's ten capital spawns at the supplied WotLK coordinates.
SET @CapitalSpawn := 4959000;
SET @CapitalText := 601085;
SET @CapitalPoi := 10110;

START TRANSACTION;
DELETE FROM `creature` WHERE `id` = @Entry AND `guid` BETWEEN 4959000 AND 4959009;
INSERT INTO `creature`
    (`guid`, `id`, `map`, `spawnMask`, `phaseMask`, `position_x`, `position_y`, `position_z`, `orientation`,
     `VerifiedBuild`, `Comment`) VALUES
(4959000, @Entry, 0,   1, 1, -8776.759,    728.0148,  100.28,   1.3716, 0, 'Warpweaver - Stormwind'),
(4959001, @Entry, 0,   1, 1, -4716.035,   -953.5998,  505.29,   5.6591, 0, 'Warpweaver - Ironforge'),
(4959002, @Entry, 1,   1, 1,  9867.186,   2494.941,  1315.8757, 6.0294, 0, 'Warpweaver - Darnassus'),
(4959003, @Entry, 530, 1, 1, -3732.3713, -11475.978,  -119.93,   0.3966, 0, 'Warpweaver - The Exodar'),
(4959004, @Entry, 1,   1, 1,  1890.2751, -4313.1113,   23.40,   4.7854, 0, 'Warpweaver - Orgrimmar'),
(4959005, @Entry, 1,   1, 1, -1038.1089,  -300.2153,  159.04,   2.3175, 0, 'Warpweaver - Thunder Bluff'),
(4959006, @Entry, 0,   1, 1,  1750.847,     83.733,   -62.26,   2.4057, 0, 'Warpweaver - Undercity'),
(4959007, @Entry, 530, 1, 1,  9573.145,  -7057.554,    26.05,   1.2521, 0, 'Warpweaver - Silvermoon'),
(4959008, @Entry, 530, 1, 1, -1724.4155,  5192.4624,  -40.20,   3.6292, 0, 'Warpweaver - Shattrath'),
(4959009, @Entry, 571, 1, 1,  5656.843,    646.5409,  647.99,   0.37,   0, 'Warpweaver - Dalaran');

DELETE FROM `npc_text` WHERE `ID` BETWEEN @CapitalText AND @CapitalText + 9;
INSERT INTO `npc_text` (`ID`, `text0_0`, `Probability0`, `VerifiedBuild`) VALUES
(@CapitalText + 0, 'Here to give your armor a new look? Try the Warpweaver near the Trade District clothiers.'
 '$B$BI have marked the spot on your map. Light be with you.', 1, 0),
(@CapitalText + 1, 'Fine steel deserves a fine finish! Look for the Warpweaver near Ginny Longberry.'
 '$B$BI have marked the spot for you.', 1, 0),
(@CapitalText + 2, 'Even the moon wears a different face from one night to the next.'
 '$B$BFollow the mark to the Warpweaver, traveler. Elune light your steps.', 1, 0),
(@CapitalText + 3, 'The Light shines through a crystal in many colors. Your armor can do the same, in a fashion.'
 '$B$BI have marked the Warpweaver on your map. Light guide you.', 1, 0),
(@CapitalText + 4, 'You want armor worthy of the Horde? Go see the Warpweaver near Magenius.'
 '$B$BHere. I have marked the spot. Lok''tar!', 1, 0),
(@CapitalText + 5, 'The wind changes, yet the mesa endures. So may your armor take on a new look.'
 '$B$BYou will find the Warpweaver near Hamuul Runetotem. Walk with the Earth Mother.', 1, 0),
(@CapitalText + 6, 'Tired of looking as though you just climbed out of the grave? I know the feeling.'
 '$B$BThe Warpweaver is where I marked your map. Do try to keep all your limbs on the way.', 1, 0),
(@CapitalText + 7, 'A tasteful enchantment can do wonders for an unfortunate choice of armor.'
 '$B$BThe Warpweaver is near Zalle. I have marked the place for you.', 1, 0),
(@CapitalText + 8, 'Many peoples have made Shattrath their home, and each has brought its own craft.'
 '$B$BYou will find the Warpweaver in the Lower City, near Wind Trader Lathrai.', 1, 0),
(@CapitalText + 9, 'Changing the shape of steel without touching its enchantments takes a delicate spell.'
 '$B$BYou will find the Warpweaver near Abra Cadabra. I have marked the spot.', 1, 0);

DELETE FROM `gossip_menu` WHERE `MenuID` BETWEEN @CapitalText AND @CapitalText + 9;
INSERT INTO `gossip_menu` (`MenuID`, `TextID`)
SELECT `ID`, `ID` FROM `npc_text` WHERE `ID` BETWEEN @CapitalText AND @CapitalText + 9;

DELETE FROM `points_of_interest` WHERE `ID` BETWEEN @CapitalPoi AND @CapitalPoi + 9;
INSERT INTO `points_of_interest` (`ID`, `PositionX`, `PositionY`, `Icon`, `Flags`, `Importance`, `Name`)
SELECT @CapitalPoi + `guid` - @CapitalSpawn, `position_x`, `position_y`, 7, 99, 0, 'Transmogrifier'
FROM `creature` WHERE `id` = @Entry AND `guid` BETWEEN @CapitalSpawn AND @CapitalSpawn + 9;

-- Remove translations at the old option slots before recalculating the free slots.
DELETE FROM `gossip_menu_option_locale`
WHERE EXISTS (
    SELECT 1 FROM `gossip_menu_option` AS `menu`
    WHERE `menu`.`MenuID` = `gossip_menu_option_locale`.`MenuID`
      AND `menu`.`OptionID` = `gossip_menu_option_locale`.`OptionID`
      AND `menu`.`ActionMenuID` BETWEEN @CapitalText AND @CapitalText + 9
      AND `menu`.`ActionPoiID` = @CapitalPoi + `menu`.`ActionMenuID` - @CapitalText
);

DELETE FROM `gossip_menu_option`
WHERE `ActionMenuID` BETWEEN @CapitalText AND @CapitalText + 9
  AND `ActionPoiID` = @CapitalPoi + `ActionMenuID` - @CapitalText;
INSERT INTO `gossip_menu_option`
    (`MenuID`, `OptionID`, `OptionIcon`, `OptionText`, `OptionType`, `OptionNpcFlag`,
     `ActionMenuID`, `ActionPoiID`, `VerifiedBuild`)
SELECT `guard`.`gossip_menu_id`, COALESCE(MAX(`existing`.`OptionID`) + 1, 0), 0, 'Transmogrifier', 1, 1,
    @CapitalText + `city`.`offset`, @CapitalPoi + `city`.`offset`, 0
FROM (
    SELECT 68 AS `entry`, 0 AS `offset` -- Stormwind
    UNION ALL SELECT 5595, 1           -- Ironforge
    UNION ALL SELECT 4262, 2           -- Darnassus
    UNION ALL SELECT 16733, 3          -- The Exodar
    UNION ALL SELECT 3296, 4           -- Orgrimmar
    UNION ALL SELECT 3084, 5           -- Thunder Bluff
    UNION ALL SELECT 36213, 6          -- Undercity Kor'kron Overseers
    UNION ALL SELECT 5624, 6           -- Undercity Guardians
    UNION ALL SELECT 16222, 7          -- Silvermoon
    UNION ALL SELECT 19687, 8          -- Shattrath
    UNION ALL SELECT 32686, 9          -- Dalaran, main city directions
    UNION ALL SELECT 32727, 9          -- Dalaran, Underbelly directions
) AS `city`
INNER JOIN `creature_template` AS `guard` ON `guard`.`entry` = `city`.`entry`
LEFT JOIN `gossip_menu_option` AS `existing` ON `existing`.`MenuID` = `guard`.`gossip_menu_id`
WHERE `guard`.`gossip_menu_id` <> 0 AND (`guard`.`npcflag` & 1) <> 0
GROUP BY `guard`.`gossip_menu_id`, `city`.`offset`;
COMMIT;
