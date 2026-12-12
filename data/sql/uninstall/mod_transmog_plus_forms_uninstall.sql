-- Removes the bundled druid form, shaman totem and warlock demon looks.
-- Run by hand on the databases marked below.

-- acore_world
-- Druid preview creatures and display/model data.
DELETE FROM `creature_template_model` WHERE `CreatureID` IN (
    SELECT `entry` FROM `creature_template` WHERE `entry` BETWEEN 9501000 AND 9501499 AND `subname` = 'Druid Form'
);
DELETE FROM `creature_template` WHERE `entry` BETWEEN 9501000 AND 9501499 AND `subname` = 'Druid Form';
DELETE FROM `creaturedisplayinfo_dbc` WHERE `ID` BETWEEN 95000 AND 95264;
DELETE FROM `creaturemodeldata_dbc` WHERE `ID` BETWEEN 9500 AND 9591;
DELETE FROM `creature_model_info` WHERE `DisplayID` BETWEEN 95000 AND 95264;

-- Stock druid preview creatures.
DELETE FROM `creature_template_model` WHERE `CreatureID` IN (
    SELECT `entry` FROM `creature_template` WHERE `entry` BETWEEN 9510000 AND 9539999 AND `subname` = 'Default Druid Form'
);
DELETE FROM `creature_template` WHERE `entry` BETWEEN 9510000 AND 9539999 AND `subname` = 'Default Druid Form';

-- Shirvallah preview creatures and display/model data.
DELETE FROM `creature_template_model` WHERE `CreatureID` IN (
    SELECT `entry` FROM `creature_template` WHERE `entry` BETWEEN 9505000 AND 9505499 AND `subname` = 'Druid Form'
);
DELETE FROM `creature_template` WHERE `entry` BETWEEN 9505000 AND 9505499 AND `subname` = 'Druid Form';
DELETE FROM `creaturedisplayinfo_dbc` WHERE `ID` BETWEEN 95900 AND 95903;
DELETE FROM `creaturemodeldata_dbc` WHERE `ID` BETWEEN 95900 AND 95900;
DELETE FROM `creature_model_info` WHERE `DisplayID` BETWEEN 95900 AND 95903;

-- Shaman preview creatures and display/model data.
DELETE FROM `creature_template_model` WHERE `CreatureID` IN (
    SELECT `entry` FROM `creature_template` WHERE `entry` BETWEEN 9501500 AND 9501999 AND `subname` = 'Totem'
);
DELETE FROM `creature_template` WHERE `entry` BETWEEN 9501500 AND 9501999 AND `subname` = 'Totem';
DELETE FROM `creaturedisplayinfo_dbc` WHERE `ID` BETWEEN 96000 AND 96059;
DELETE FROM `creaturemodeldata_dbc` WHERE `ID` BETWEEN 96000 AND 96059;
DELETE FROM `creature_model_info` WHERE `DisplayID` BETWEEN 96000 AND 96059;

-- Warlock preview creatures and display/model data.
DELETE FROM `creature_template_model` WHERE `CreatureID` IN (
    SELECT `entry` FROM `creature_template` WHERE `entry` BETWEEN 9502500 AND 9502999 AND `subname` = 'Demon Look'
);
DELETE FROM `creature_template` WHERE `entry` BETWEEN 9502500 AND 9502999 AND `subname` = 'Demon Look';
DELETE FROM `creaturedisplayinfo_dbc` WHERE `ID` BETWEEN 98000 AND 98062;
DELETE FROM `creaturemodeldata_dbc` WHERE `ID` BETWEEN 98000 AND 98007;
DELETE FROM `creature_model_info` WHERE `DisplayID` BETWEEN 98000 AND 98062;

DROP TABLE IF EXISTS `mod_transmog_plus_form_spells`;
DROP TABLE IF EXISTS `mod_transmog_plus_forms`;
DELETE FROM `module_string` WHERE `module` = 'mod-transmog-plus' AND `id` IN (24, 25, 26, 27);

-- acore_characters
-- DROP TABLE IF EXISTS `mod_transmog_plus_form_choice`;
-- DROP TABLE IF EXISTS `mod_transmog_plus_form_unlocks`;
