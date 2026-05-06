CREATE DATABASE IF NOT EXISTS datingApp_TEST;
USE datingApp_TEST;


/* 
    SQL Script for Dating App Version 1.0
    03/15/2026
    This script creates the database schema for a dating application, including tables for accounts, 
    profiles, photos, messages, conversations, notifications, likes, matches, preferences, blocked accounts, 
    reports, locations, and payments. It also includes a trigger for automatic matching and a stored
    procedure for recording likes and determining matches.
*/



DROP SCHEMA IF EXISTS dAV1;
CREATE SCHEMA dAV1;
USE dAV1;



CREATE TABLE dAV1.Account (
    accountID INT NOT NULL AUTO_INCREMENT,
    Username VARCHAR(50) NOT NULL UNIQUE,
    Email VARCHAR(100) NOT NULL UNIQUE,
        CONSTRAINT CHK_Email CHECK (Email LIKE '%@%.%'),  -- Basic email format check
    PasswordHash VARCHAR(255) NOT NULL,
    FirstName VARCHAR(50) NULL,
    LastName VARCHAR(50) NULL,
    CreatedDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT PK_Account PRIMARY KEY(accountID),
    LastLogin DATETIME NULL
);



CREATE TABLE dAV1.Profile (
    profileID INT NOT NULL AUTO_INCREMENT,           -- ← Simple PK
    accountID INT NOT NULL UNIQUE,  -- 1:1 with Account
    Content LONGTEXT NOT NULL,
    CreatedDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Bio VARCHAR(500) NULL,
    Age INT NULL,
    Gender VARCHAR(20) NULL,
    ProfilePicture VARCHAR(255) NULL,
    CONSTRAINT PK_Profile PRIMARY KEY (profileID), -- ← Simple PK
    CONSTRAINT check_age CHECK (Age >= 18 AND Age <= 100),  -- Age constraint   
    FOREIGN KEY (accountID) REFERENCES dAV1.Account(accountID) ON DELETE CASCADE
);


CREATE TABLE dAV1.Photos (
    photoID      INT NOT NULL AUTO_INCREMENT,
    profileID    INT NOT NULL,
    PhotoURL     VARCHAR(255) NOT NULL,
    UploadedDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT PK_Photos PRIMARY KEY (photoID),           -- ← Simple PK
    CONSTRAINT FK_Photos_Profile FOREIGN KEY (profileID)
        REFERENCES dAV1.Profile(profileID) ON DELETE CASCADE
);


CREATE TABLE dAV1.Message (
    messageID         INT NOT NULL AUTO_INCREMENT,
    senderAccountID   INT NOT NULL,
    receiverAccountID INT NOT NULL,
    Content           LONGTEXT NOT NULL,
    SentDate          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT PK_Message PRIMARY KEY (messageID),
    -- ← NO CASCADE on either FK; dual cascade to same table causes issues
    -- Account deletion should be handled via sp_DeleteAccount or soft-delete
    CONSTRAINT FK_Message_Sender   FOREIGN KEY (senderAccountID)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION,
    CONSTRAINT FK_Message_Receiver FOREIGN KEY (receiverAccountID)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION
);


CREATE TABLE dAV1.Conversation (
    conversationID INT NOT NULL AUTO_INCREMENT,
    accountID1     INT NOT NULL,
    accountID2     INT NOT NULL,
    CONSTRAINT PK_Conversation PRIMARY KEY (conversationID),
    -- ← NO CASCADE on either; same dual-path issue
    CONSTRAINT FK_Conversation_Account1 FOREIGN KEY (accountID1)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION,
    CONSTRAINT FK_Conversation_Account2 FOREIGN KEY (accountID2)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION
);



CREATE TABLE dAV1.Notifications (
    notificationID INT NOT NULL AUTO_INCREMENT,  
    accountID INT NOT NULL,
    Message VARCHAR(255) NOT NULL,
    IsRead TINYINT(1) NOT NULL DEFAULT 0,
    CreatedDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT PK_Notifications PRIMARY KEY (notificationID), 
    CONSTRAINT FK_Notifications_Account FOREIGN KEY (accountID)
        REFERENCES dAV1.Account(accountID) ON DELETE CASCADE
);



CREATE TABLE dAV1.Likes (
    likerID INT NOT NULL,           -- Who liked
    likedID INT NOT NULL,           -- Who was liked
    LikedDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `action` VARCHAR(10) NOT NULL DEFAULT 'like',  -- 'like'/'pass'
    CONSTRAINT PK_Likes PRIMARY KEY (likerID, likedID),  -- Composite = WEAK ENTITY
    CONSTRAINT CK_Likes_action CHECK (`action` IN ('like', 'pass')),
    CONSTRAINT FK_Likes_Liker FOREIGN KEY (likerID) REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION,
    CONSTRAINT FK_Likes_Liked FOREIGN KEY (likedID) REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION
);




CREATE TABLE dAV1.`Match` (
    matchID INT NOT NULL AUTO_INCREMENT,
    accountID1 INT NOT NULL,
    accountID2 INT NOT NULL,
    MatchedDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT PK_Match PRIMARY KEY (matchID),
    CONSTRAINT FK_Match_Account1 FOREIGN KEY (accountID1)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION,
    CONSTRAINT FK_Match_Account2 FOREIGN KEY (accountID2)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION
);




CREATE TABLE dAV1.Preferences (
    preferenceID INT NOT NULL AUTO_INCREMENT,
    accountID INT NOT NULL,
    MinAge INT NULL,
    MaxAge INT NULL,
    PreferredGender VARCHAR(20),
    PRIMARY KEY (accountID, preferenceID),  -- Composite PK
    KEY(preferenceID),
    FOREIGN KEY (accountID) REFERENCES dAV1.Account(accountID) ON DELETE CASCADE
);



CREATE TABLE dAV1.BlockedAccounts (
    blockerID INT NOT NULL,         -- Who blocked
    blockedID INT NOT NULL,         -- Who was blocked
    BlockedDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT PK_BlockedAccounts PRIMARY KEY (blockerID, blockedID),
    CONSTRAINT FK_Blocked_Blocker FOREIGN KEY (blockerID)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION,
    CONSTRAINT FK_Blocked_Blocked FOREIGN KEY (blockedID)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION
);



CREATE TABLE dAV1.Report (
    reportID INT NOT NULL AUTO_INCREMENT,
    accountID INT NOT NULL,          -- Reporter
    reportedAccountID INT NOT NULL,   -- The account being reported
    Reason VARCHAR(255),
    PRIMARY KEY (accountID, reportID),  -- Composite PK
    KEY(reportID),
    FOREIGN KEY (accountID) REFERENCES dAV1.Account(accountID),
    FOREIGN KEY (reportedAccountID) REFERENCES dAV1.Account(accountID)
);



CREATE TABLE dAV1.Location (
    locationID    INT NOT NULL AUTO_INCREMENT,
    accountID INT NOT NULL,
    Latitude FLOAT NULL,
    Longitude FLOAT NULL,
    Country VARCHAR(50)  NULL,
    StateProvince VARCHAR(100) NULL,
    UpdatedDate   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT PK_Location PRIMARY KEY(locationID),
    CONSTRAINT FK_Location_Account FOREIGN KEY (accountID)
        REFERENCES dAV1.Account(accountID) ON DELETE CASCADE
);


CREATE TABLE dAV1.Payment (
    paymentID INT NOT NULL AUTO_INCREMENT,        
    accountID INT NOT NULL,
    Amount DECIMAL(10, 2) NOT NULL,
    PaymentDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT PK_Payment PRIMARY KEY(paymentID), 
    CONSTRAINT FK_Payment_Account FOREIGN KEY (accountID)
     REFERENCES dAV1.Account(accountID) ON DELETE CASCADE
);


/*
    Supertype/Subtype hierarchy for subscription tier management.
    Subscription is the supertype; FreeUser, PremiumUser, and PlatinumUser are the subtypes.
    Each subtype table shares the same subscriptionID as its primary key (referencing Subscription),
    and stores only the attributes specific to that tier.
    This follows the table-per-subtype (TPS) inheritance pattern.
*/

CREATE TABLE dAV1.Subscription (
    subscriptionID   INT NOT NULL AUTO_INCREMENT,
    accountID        INT NOT NULL UNIQUE,               -- 1:1 with Account
    SubscriptionType VARCHAR(10) NOT NULL DEFAULT 'Free',
    StartDate        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    EndDate          DATETIME NULL,                     -- NULL = no expiry (Free tier)
    Status           VARCHAR(10) NOT NULL DEFAULT 'Active',
    CONSTRAINT PK_Subscription PRIMARY KEY (subscriptionID),
    CONSTRAINT CHK_Subscription_Type CHECK (SubscriptionType IN ('Free', 'Premium', 'Platinum')),
    CONSTRAINT CHK_Subscription_Status CHECK (Status IN ('Active', 'Inactive', 'Cancelled')),
    CONSTRAINT FK_Subscription_Account FOREIGN KEY (accountID)
        REFERENCES dAV1.Account(accountID) ON DELETE CASCADE
);


CREATE TABLE dAV1.FreeUser (
    subscriptionID    INT NOT NULL,
    DailySwipeLimit   INT NOT NULL DEFAULT 50,
    CanSeeLikes       TINYINT(1) NOT NULL DEFAULT 0,    -- 0 = false
    ProfileBoostCount INT NOT NULL DEFAULT 0,
    CONSTRAINT PK_FreeUser PRIMARY KEY (subscriptionID),
    CONSTRAINT FK_FreeUser_Subscription FOREIGN KEY (subscriptionID)
        REFERENCES dAV1.Subscription(subscriptionID) ON DELETE CASCADE
);


CREATE TABLE dAV1.PremiumUser (
    subscriptionID    INT NOT NULL,
    DailySwipeLimit   INT NOT NULL DEFAULT 200,
    CanSeeLikes       TINYINT(1) NOT NULL DEFAULT 1,    -- 1 = true
    ProfileBoostCount INT NOT NULL DEFAULT 3,
    SuperLikeCount    INT NOT NULL DEFAULT 5,
    CONSTRAINT PK_PremiumUser PRIMARY KEY (subscriptionID),
    CONSTRAINT FK_PremiumUser_Subscription FOREIGN KEY (subscriptionID)
        REFERENCES dAV1.Subscription(subscriptionID) ON DELETE CASCADE
);


CREATE TABLE dAV1.PlatinumUser (
    subscriptionID    INT NOT NULL,
    DailySwipeLimit   INT NULL,                         -- NULL = unlimited
    CanSeeLikes       TINYINT(1) NOT NULL DEFAULT 1,
    ProfileBoostCount INT NOT NULL DEFAULT 10,
    SuperLikeCount    INT NULL,                         -- NULL = unlimited
    ReadReceipts      TINYINT(1) NOT NULL DEFAULT 1,
    CONSTRAINT PK_PlatinumUser PRIMARY KEY (subscriptionID),
    CONSTRAINT FK_PlatinumUser_Subscription FOREIGN KEY (subscriptionID)
        REFERENCES dAV1.Subscription(subscriptionID) ON DELETE CASCADE
);


/*
    Trigger to automatically insert a row into the correct subtype table
    whenever a new Subscription row is created.
    This ensures the supertype and its subtype stay in sync on insert.
*/
DELIMITER $$
CREATE TRIGGER dAV1.trg_SubtypeInsert
AFTER INSERT ON dAV1.Subscription
FOR EACH ROW
BEGIN
    IF NEW.SubscriptionType = 'Free' THEN
        INSERT INTO dAV1.FreeUser (subscriptionID)
        VALUES (NEW.subscriptionID);
    ELSEIF NEW.SubscriptionType = 'Premium' THEN
        INSERT INTO dAV1.PremiumUser (subscriptionID)
        VALUES (NEW.subscriptionID);
    ELSEIF NEW.SubscriptionType = 'Platinum' THEN
        INSERT INTO dAV1.PlatinumUser (subscriptionID)
        VALUES (NEW.subscriptionID);
    END IF;
END$$


/*
    Stored procedure to upgrade or downgrade a user's subscription tier.
    It removes the old subtype row and inserts the correct new one,
    then updates the supertype with the new type, dates, and status.
    Note: trg_SubtypeInsert only fires on INSERT to Subscription, not UPDATE,
    so the new subtype row must be inserted manually here.
*/
DELIMITER $$

CREATE PROCEDURE dAV1.sp_UpgradeSubscription(
    IN  p_accountID INT,
    IN  p_newType   VARCHAR(10)
)
BEGIN
    DECLARE v_subscriptionID INT;
    DECLARE v_currentType    VARCHAR(10);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RESIGNAL;

    IF p_newType NOT IN ('Free', 'Premium', 'Platinum') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid subscription type. Must be Free, Premium, or Platinum.';
    END IF;

    -- Retrieve current subscription info for this account
    SELECT subscriptionID, SubscriptionType
    INTO   v_subscriptionID, v_currentType
    FROM   dAV1.Subscription
    WHERE  accountID = p_accountID;

    -- Remove old subtype row
    IF v_currentType = 'Free' THEN
        DELETE FROM dAV1.FreeUser    WHERE subscriptionID = v_subscriptionID;
    ELSEIF v_currentType = 'Premium' THEN
        DELETE FROM dAV1.PremiumUser WHERE subscriptionID = v_subscriptionID;
    ELSEIF v_currentType = 'Platinum' THEN
        DELETE FROM dAV1.PlatinumUser WHERE subscriptionID = v_subscriptionID;
    END IF;

    -- Update the supertype record
    UPDATE dAV1.Subscription
    SET SubscriptionType = p_newType,
        StartDate        = CURRENT_TIMESTAMP,
        EndDate          = CASE
                               WHEN p_newType = 'Free' THEN NULL
                               ELSE DATE_ADD(CURRENT_TIMESTAMP, INTERVAL 30 DAY)
                           END,
        Status           = 'Active'
    WHERE subscriptionID = v_subscriptionID;

    -- Insert new subtype row manually (trigger won't fire on UPDATE)
    IF p_newType = 'Free' THEN
        INSERT INTO dAV1.FreeUser (subscriptionID)
        VALUES (v_subscriptionID);
    ELSEIF p_newType = 'Premium' THEN
        INSERT INTO dAV1.PremiumUser (subscriptionID)
        VALUES (v_subscriptionID);
    ELSEIF p_newType = 'Platinum' THEN
        INSERT INTO dAV1.PlatinumUser (subscriptionID)
        VALUES (v_subscriptionID);
    END IF;

END$$


/* 
    Trigger to automatically create a match when two users like each other.
    It checks for mutual likes and ensures that a match is only created once per pair of users.
*/
DELIMITER $$
CREATE TRIGGER dAV1.trg_AutoMatch
AFTER INSERT ON dAV1.Likes
FOR EACH ROW
BEGIN
    DECLARE v_mutualLike INT DEFAULT 0;
    DECLARE v_matchExists INT DEFAULT 0;
    SELECT COUNT(*) INTO v_mutualLike
    FROM dAV1.Likes
    WHERE likerID = NEW.likedID
      AND likedID = NEW.likerID
      AND `action` = 'like';
    SELECT COUNT(*) INTO v_matchExists
    FROM dAV1.`Match`
    WHERE (accountID1 = NEW.likerID AND accountID2 = NEW.likedID)
    OR (accountID1 = NEW.likedID AND accountID2 = NEW.likerID);
    IF NEW.`action` = 'like' AND v_mutualLike > 0 AND v_matchExists = 0 THEN
        INSERT INTO dAV1.`Match` (accountID1, accountID2)
        VALUES (NEW.likerID, NEW.likedID);
    END IF;
END$$




/* 
    Stored procedure to record a like or pass action and determine if it results in a match.
    It validates input, checks for existing interactions, and returns whether a match was created.
*/
DELIMITER $$

CREATE PROCEDURE dAV1.sp_RecordLike(
    IN  p_likerID INT,
    IN  p_likedID INT,
    IN  p_action  VARCHAR(10),
    OUT p_isMatch TINYINT(1)
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RESIGNAL;

    SET p_isMatch = 0;  -- safe default

    IF p_action NOT IN ('like', 'pass') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid action. Must be ''like'' or ''pass''.';
    END IF;

    IF p_likerID = p_likedID THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Users cannot like themselves.';
    END IF;

    IF EXISTS (SELECT 1 FROM dAV1.Likes WHERE likerID = p_likerID AND likedID = p_likedID) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Interaction already recorded.';
    END IF;

    INSERT INTO dAV1.Likes (likerID, likedID, `action`)
    VALUES (p_likerID, p_likedID, p_action);

    SET p_isMatch = CASE WHEN EXISTS (
        SELECT 1 FROM dAV1.`Match`
        WHERE (accountID1 = p_likerID AND accountID2 = p_likedID)
           OR (accountID1 = p_likedID AND accountID2 = p_likerID)
    ) THEN 1 ELSE 0 END;
END$$





/* 
    Stored procedure to retrieve the conversation history between two users.
    It returns all messages exchanged between the specified users, ordered by the date they were sent.
*/
 DELIMITER $$

CREATE PROCEDURE dAV1.sp_GetConversation(
    IN p_currentUserID INT,
    IN p_otherUserID   INT
)
BEGIN
    SELECT messageID, senderAccountID, receiverAccountID, Content, SentDate
    FROM dAV1.Message
    WHERE (senderAccountID = p_currentUserID AND receiverAccountID = p_otherUserID)
       OR (senderAccountID = p_otherUserID   AND receiverAccountID = p_currentUserID)
    ORDER BY SentDate ASC;
END$$

-- DELIMITER ;



/* 
    Stored procedure to retrieve the discovery feed for a user based on their preferences.
    It filters potential matches by age, gender, and excludes users who have already been liked or blocked by the current user.
*/
DELIMITER $$

CREATE PROCEDURE dAV1.sp_GetDiscoveryFeed(
    IN p_currentUserID INT
)
BEGIN
    DECLARE v_minAge INT;
    DECLARE v_maxAge INT;
    DECLARE v_preferredGender VARCHAR(20);

    -- Get latest preference row for this user
    SELECT MinAge, MaxAge, PreferredGender
    INTO   v_minAge, v_maxAge, v_preferredGender
    FROM dAV1.Preferences
    WHERE accountID = p_currentUserID
    ORDER BY preferenceID DESC
    LIMIT 1;

    SELECT p.accountID, p.Bio, p.Age, p.Gender, p.ProfilePicture
    FROM dAV1.Profile p
    WHERE p.accountID != p_currentUserID
    AND p.accountID NOT IN (
        SELECT likedID FROM dAV1.Likes WHERE likerID = p_currentUserID
    )
    AND p.accountID NOT IN (
        SELECT blockedID FROM dAV1.BlockedAccounts WHERE blockerID = p_currentUserID
    )
    AND (v_minAge IS NULL OR p.Age >= v_minAge)
    AND (v_maxAge IS NULL OR p.Age <= v_maxAge)
    AND (v_preferredGender IS NULL OR p.Gender = v_preferredGender);
END$$


-- DELIMITER ;



/* 
    Stored procedure to delete a user account and all related data.
    It first removes any matches involving the account to avoid foreign key issues, then deletes the account itself.
*/  
DELIMITER $$

CREATE PROCEDURE dAV1.DeleteAccount(
    IN p_accountID INT
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;  -- Re-raises the error
    END;

    START TRANSACTION;

        -- Step 1: Remove related matches first
        DELETE FROM dAV1.`Match`
        WHERE accountID1 = p_accountID OR accountID2 = p_accountID;

        -- Step 2: Now delete the account
        DELETE FROM dAV1.Account
        WHERE accountID = p_accountID;

    COMMIT;
END$$
-- DELIMITER ;



DELIMITER $$
-- Views for simplified data retrieval
CREATE OR REPLACE VIEW dAV1.vw_DiscoveryFeed AS
SELECT p.accountID, p.Bio, p.Age, p.Gender, p.ProfilePicture
FROM dAV1.Profile p;


-- Shows BOTH profiles per match
-- This view allows us to easily retrieve the profiles of both users involved in a match, along with the date they matched.

-- DELIMITER ;

DELIMITER $$

CREATE VIEW dAV1.vw_MatchesWithProfiles AS
SELECT 
    m.accountID1,
    m.accountID2,
    p1.Bio           AS Bio1,
    p1.ProfilePicture AS ProfilePicture1,
    p2.Bio           AS Bio2,
    p2.ProfilePicture AS ProfilePicture2,
    m.MatchedDate
FROM dAV1.`Match` m
JOIN dAV1.Profile p1 ON p1.accountID = m.accountID1
JOIN dAV1.Profile p2 ON p2.accountID = m.accountID2;

-- DELIMITER ;
