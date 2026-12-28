-- Legacy unlocks, retained for migration from installations using character GUIDs.
CREATE TABLE IF NOT EXISTS `mod_transmog_plus_backpack_unlocks` (
    `Owner` int(10) unsigned NOT NULL,
    `BackpackId` int(10) unsigned NOT NULL,
    PRIMARY KEY (`Owner`, `BackpackId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Merge purchases, progression rewards and item unlocks without changing individual outfits.
CREATE TABLE IF NOT EXISTS `mod_transmog_plus_backpack_account_unlocks` (
    `AccountId` int(10) unsigned NOT NULL,
    `BackpackId` int(10) unsigned NOT NULL,
    PRIMARY KEY (`AccountId`, `BackpackId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT IGNORE INTO `mod_transmog_plus_backpack_account_unlocks` (`AccountId`, `BackpackId`)
SELECT DISTINCT c.`account`, u.`BackpackId`
FROM `mod_transmog_plus_backpack_unlocks` u
JOIN `characters` c ON c.`guid` = u.`Owner`
WHERE c.`account` <> 0;

-- The backpack a character wears; no row means none.
CREATE TABLE IF NOT EXISTS `mod_transmog_plus_backpack_choice` (
    `Owner` int(10) unsigned NOT NULL,
    `BackpackId` int(10) unsigned NOT NULL,
    PRIMARY KEY (`Owner`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Characters that were sent the backpack introduction letter (once each).
CREATE TABLE IF NOT EXISTS `mod_transmog_plus_backpack_mail` (
    `Owner` int(10) unsigned NOT NULL,
    PRIMARY KEY (`Owner`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
