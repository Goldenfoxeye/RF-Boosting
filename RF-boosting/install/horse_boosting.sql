-- Optional: the resource also creates this table automatically on start.
CREATE TABLE IF NOT EXISTS `horseboosting_xp` (
    `citizenid` VARCHAR(50) NOT NULL,
    `xp` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`citizenid`)
);
