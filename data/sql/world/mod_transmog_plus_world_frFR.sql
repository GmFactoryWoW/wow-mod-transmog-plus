-- French localization for mod-transmog-plus. Apply after the module's world SQL.
SET @NpcEntry := (SELECT `entry` FROM `creature_template` WHERE `entry`=190012 AND `ScriptName`='npc_transmogrifier');
SET @ItemEntry := (SELECT `entry` FROM `item_template` WHERE `entry`=27621 AND `ScriptName`='transmog_backpack_unlock');

UPDATE `creature_template_locale` SET `Name` = 'Tisse-dimension', `VerifiedBuild` = 0
WHERE `entry` = @NpcEntry AND `locale` = 'frFR' AND `Name` = 'Warpweaver';

DELETE FROM `npc_text_locale` WHERE `ID` = 601084 AND `Locale` = 'frFR' AND @NpcEntry IS NOT NULL;
INSERT INTO `npc_text_locale` (`ID`, `Locale`, `Text0_0`)
SELECT 601084, 'frFR', 'Bonjour, $N. Souhaitez-vous modifier l''apparence de votre équipement ?'
WHERE @NpcEntry IS NOT NULL;

DELETE FROM `module_string_locale` WHERE `module`='mod-transmog-plus' AND `locale`='frFR' AND `id` BETWEEN 1 AND 36;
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
