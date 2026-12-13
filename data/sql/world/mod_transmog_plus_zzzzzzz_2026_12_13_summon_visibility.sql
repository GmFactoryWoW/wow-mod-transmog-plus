-- Retire the duplicate HD water elemental and fit the arcane familiar's preview.
DELETE FROM `mod_transmog_plus_forms` WHERE `DisplayId` = 98600 AND `Form` = 'waterelemental'
    AND `PreviewCreature` = 9509000;
DELETE FROM `creature_template_model` WHERE `CreatureID` = 9509000 AND `Idx` = 0
    AND `CreatureDisplayID` = 98600;
DELETE FROM `creature_template_locale` WHERE `entry` = 9509000 AND `locale` = 'frFR'
    AND `Name` = 'Élémentaire d’eau HD';
DELETE FROM `creature_model_info` WHERE `DisplayID` = 98600;
DELETE FROM `creaturedisplayinfo_dbc` WHERE `ID` = 98600 AND `ModelID` = 98600;
UPDATE `creaturemodeldata_dbc` SET `GeoBoxMinX` = -1.7181448936462402,
    `GeoBoxMinY` = -1.2775505781173706,
    `GeoBoxMinZ` = 1.0696667432785034,
    `GeoBoxMaxX` = 1.7994935512542725,
    `GeoBoxMaxY` = 3.4067070484161377,
    `GeoBoxMaxZ` = 4.525051593780518
WHERE `ID` = 98609 AND `ModelName` = 'Creature\\TMPlus\\Summons\\M1380172\\M1380172.mdx';
