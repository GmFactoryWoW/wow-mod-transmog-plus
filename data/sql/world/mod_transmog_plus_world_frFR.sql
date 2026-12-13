-- French localization for mod-transmog-plus. Apply after the module's world SQL.
SET @NpcEntry := (SELECT `entry` FROM `creature_template` WHERE `entry`=190012 AND `ScriptName`='npc_transmogrifier');
SET @ItemEntry := (SELECT `entry` FROM `item_template` WHERE `entry`=27621 AND `ScriptName`='transmog_backpack_unlock');

UPDATE `creature_template_locale` SET `Name` = 'Tisse-dimension', `VerifiedBuild` = 0
WHERE `entry` = @NpcEntry AND `locale` = 'frFR' AND `Name` = 'Warpweaver';

DELETE FROM `npc_text_locale` WHERE `ID` = 601084 AND `Locale` = 'frFR' AND @NpcEntry IS NOT NULL;
INSERT INTO `npc_text_locale` (`ID`, `Locale`, `Text0_0`)
SELECT 601084, 'frFR', 'Bonjour, $N. Souhaitez-vous modifier l''apparence de votre équipement ?'
WHERE @NpcEntry IS NOT NULL;

-- Capital directions and map pins, keyed by the main world SQL.
START TRANSACTION;
DELETE FROM `npc_text_locale` WHERE `Locale` = 'frFR' AND `ID` BETWEEN 601085 AND 601094;
INSERT INTO `npc_text_locale` (`ID`, `Locale`, `Text0_0`) VALUES
-- Hurlevent
(601085, 'frFR', 'Vous souhaitez donner une nouvelle allure à votre armure ? Le Tisse-dimension se tient près des'
 ' marchands de tissus du quartier commerçant.$B$BJ''ai marqué l''endroit sur votre carte. Que la Lumière vous garde.'),
-- Forgefer
(601086, 'frFR', 'Par la barbe de Magni, un bel acier mérite une belle finition ! Cherchez le Tisse-dimension'
 ' près de Ginny Longuebaie.$B$BJ''ai marqué l''endroit sur votre carte.'),
-- Darnassus
(601087, 'frFR', 'Même la lune ne présente pas le même visage à chaque nuit.$B$BSuivez le repère sur votre carte'
 ' jusqu''au Tisse-dimension, voyageur. Qu''Élune éclaire vos pas.'),
-- Exodar
(601088, 'frFR', 'La Lumière prend mille couleurs en traversant un cristal. Le Tisse-dimension peut donner un'
 ' nouvel éclat à votre armure.$B$BJ''ai marqué l''endroit sur votre carte. Que la Lumière vous guide.'),
-- Orgrimmar
(601089, 'frFR', 'Tu veux une armure qui fasse honneur à la Horde ? Va voir le Tisse-dimension près de Magenius.'
 '$B$BJ''ai marqué l''endroit. Lok''tar !'),
-- Pitons du Tonnerre
(601090, 'frFR', 'Le vent tourne et la mesa demeure. Ton armure aussi peut changer d''allure sans perdre sa force.'
 '$B$BLe Tisse-dimension se tient près de Hamuul Totem-runique. Que la Terre-Mère accompagne tes pas.'),
-- Fossoyeuse
(601091, 'frFR', 'Marre d''avoir l''air de tout juste sortir de terre ? À Fossoyeuse, ça arrive plus souvent'
 ' qu''ailleurs.$B$BJ''ai marqué le Tisse-dimension sur votre carte. Tâchez de ne rien perdre en chemin.'),
-- Lune-d'Argent
(601092, 'frFR', 'Un enchantement de bon goût peut faire des merveilles pour une armure mal choisie.'
 '$B$BLe Tisse-dimension se tient près de Zalle. J''ai marqué l''endroit sur votre carte.'),
-- Shattrath
(601093, 'frFR', 'Bien des peuples ont trouvé refuge à Shattrath, et chacun y a apporté son savoir-faire.'
 '$B$BLe Tisse-dimension se tient dans la Ville basse, près du marchand des vents Lathrai.'),
-- Dalaran
(601094, 'frFR', 'Changer l''apparence de l''acier sans troubler ses enchantements exige un sortilège délicat.'
 '$B$BLe Tisse-dimension se trouve en surface, près d''Abra Cadabra. J''ai marqué l''endroit sur votre carte.');

DELETE FROM `points_of_interest_locale` WHERE `locale` = 'frFR' AND `ID` BETWEEN 10110 AND 10119;
INSERT INTO `points_of_interest_locale` (`ID`, `locale`, `Name`, `VerifiedBuild`)
SELECT `ID`, 'frFR', 'Transmogrificateur', 0 FROM `points_of_interest` WHERE `ID` BETWEEN 10110 AND 10119;

DELETE FROM `gossip_menu_option_locale`
WHERE `Locale` = 'frFR' AND EXISTS (
    SELECT 1 FROM `gossip_menu_option` AS `menu`
    WHERE `menu`.`MenuID` = `gossip_menu_option_locale`.`MenuID`
      AND `menu`.`OptionID` = `gossip_menu_option_locale`.`OptionID`
      AND `menu`.`ActionMenuID` BETWEEN 601085 AND 601094
      AND `menu`.`ActionPoiID` = 10110 + `menu`.`ActionMenuID` - 601085
);
INSERT INTO `gossip_menu_option_locale` (`MenuID`, `OptionID`, `Locale`, `OptionText`)
SELECT `MenuID`, `OptionID`, 'frFR', 'Transmogrificateur'
FROM `gossip_menu_option`
WHERE `ActionMenuID` BETWEEN 601085 AND 601094 AND `ActionPoiID` = 10110 + `ActionMenuID` - 601085;
COMMIT;

DELETE FROM `module_string_locale` WHERE `module`='mod-transmog-plus' AND `locale`='frFR' AND `id` BETWEEN 1 AND 37;
INSERT INTO `module_string_locale` (`module`, `id`, `locale`, `string`)
SELECT `base`.`module`, `fr`.`id`, 'frFR', `fr`.`string`
FROM (
  SELECT 1 AS `id`, 'Apparence modifiée.' AS `string`
  UNION ALL SELECT 2, 'Objet source incompatible.'
  UNION ALL SELECT 3, 'Toutes les transmogrifications ont été supprimées.'
  UNION ALL SELECT 4, 'Emplacement masqué.'
  UNION ALL SELECT 5, 'Transmogrification supprimée.'
  UNION ALL SELECT 6, 'Vous n''avez pas assez d''argent.'
  UNION ALL SELECT 7, 'Supprimer toutes les transmogrifications'
  UNION ALL SELECT 8, 'Voulez-vous supprimer toutes les transmogrifications ?'
  UNION ALL SELECT 9, 'Retour'
  UNION ALL SELECT 10, 'Masquer cet emplacement'
  UNION ALL SELECT 11, 'Supprimer la transmogrification'
  UNION ALL SELECT 12, 'Page suivante'
  UNION ALL SELECT 13, 'Page précédente'
  UNION ALL SELECT 14, 'Aucune apparence compatible pour cet emplacement.'
  UNION ALL SELECT 15, 'a été ajouté à votre collection d''apparences.'
  UNION ALL SELECT 16, 'Gratuit'
  UNION ALL SELECT 17, 'Cet emplacement est vide.'
  UNION ALL SELECT 18, 'apparence(s) de votre équipement, de vos sacs et de votre banque ajoutée(s) à la collection.'
  UNION ALL SELECT 19, 'Allez voir un transmogrificateur pour modifier votre apparence.'
  UNION ALL SELECT 20, 'a été ajouté à votre collection d''illusions.'
  UNION ALL SELECT 21, 'a été ajouté à votre collection. Retrouvez-le dans l''onglet Sacs à dos.'
  UNION ALL SELECT 22, 'est déjà dans votre collection de sacs à dos.'
  UNION ALL SELECT 23, 'Les sacs à dos ne sont pas disponibles sur ce royaume.'
  UNION ALL SELECT 24, 'apparence(s) de druide débloquée(s). Retrouvez-les dans l''onglet Formes.'
  UNION ALL SELECT 25, 'apparence(s) de totem débloquée(s). Retrouvez-les dans l''onglet Totems.'
  UNION ALL SELECT 26, 'apparence(s) de démon débloquée(s). Retrouvez-les dans l''onglet Démons.'
  UNION ALL SELECT 27, 'est désormais disponible dans la fenêtre de transmogrification.'
  UNION ALL SELECT 28, 'Tapez {} pour ouvrir la fenêtre de transmogrification.'
  UNION ALL SELECT 29, 'Sac à dos du fermier de Micolline'
  UNION ALL SELECT 30, 'Sac à dos rohart'
  UNION ALL SELECT 31, 'Sac du pêcheur'
  UNION ALL SELECT 32, 'Sac à dos en écailles de dragon'
  UNION ALL SELECT 33, 'Sac de l''alpiniste'
  UNION ALL SELECT 34, 'Sac à dos kaldorei'
  UNION ALL SELECT 35, 'Sac du marchand rohart'
  UNION ALL SELECT 36, 'Sac à dos du voyageur radieux'
  UNION ALL SELECT 37, 'apparence(s) d''invocation débloquée(s). Retrouvez-les dans la fenêtre de transmogrification.'
) AS `fr`
INNER JOIN `module_string` AS `base` ON `base`.`module` = 'mod-transmog-plus' AND `base`.`id` = `fr`.`id`;

DELETE FROM `item_template_locale` WHERE `ID` = @ItemEntry AND `locale` = 'frFR';
INSERT INTO `item_template_locale` (`ID`, `locale`, `Name`, `Description`, `VerifiedBuild`)
SELECT @ItemEntry, 'frFR', 'Sac à dos du fermier de Micolline',
  'Une apparence de sac à dos pour votre collection de transmogrification.', 0
WHERE @ItemEntry IS NOT NULL;

UPDATE `spell_dbc` SET `Name_Lang_frFR` = CASE `ID`
  WHEN 90170 THEN 'Sac à dos visible : sac du marchand rohart'
  WHEN 90171 THEN 'Sac à dos visible : sac à dos rohart'
  WHEN 90172 THEN 'Sac à dos visible : sac du pêcheur'
  WHEN 90173 THEN 'Sac à dos visible : sac de l''alpiniste'
  WHEN 90174 THEN 'Sac à dos visible : sac à dos kaldorei'
  WHEN 90175 THEN 'Sac à dos visible : sac à dos en écailles de dragon'
  WHEN 90176 THEN 'Sac à dos visible : sac à dos du voyageur radieux'
  WHEN 90177 THEN 'Sac à dos visible : sac à dos du fermier de Micolline'
END
WHERE `ID` BETWEEN 90170 AND 90177 AND `Name_Lang_enUS` LIKE 'Visible Bag: %';

UPDATE `spell_dbc` SET `Name_Lang_frFR` = 'Apparence de sac à dos',
  `Description_Lang_frFR` = 'Ajoute le sac à dos du fermier de Micolline à votre collection et l''équipe aussitôt.'
WHERE `ID` = 90178 AND `Name_Lang_enUS` = 'Backpack Appearance';
