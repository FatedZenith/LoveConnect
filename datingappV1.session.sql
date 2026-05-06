/* 
    SQL Script for Dating App Version 1.0
    03/15/2026
    This script creates the database schema for a dating application, including tables for accounts, 
    profiles, photos, messages, conversations, notifications, likes, matches, preferences, blocked accounts, 
    reports, locations, and payments. It also includes a trigger for automatic matching and a stored
    procedure for recording likes and determining matches.
*/


CREATE SCHEMA dAV1;


CREATE TABLE dAV1.Account (
    accountID INT IDENTITY(1,1) NOT NULL
        CONSTRAINT PK_Account PRIMARY KEY,
    Username NVARCHAR(50) NOT NULL UNIQUE,
    Email NVARCHAR(100) NOT NULL UNIQUE,
        CONSTRAINT CHK_Email CHECK (Email LIKE '%@%.%'),  -- Basic email format check
    PasswordHash NVARCHAR(255) NOT NULL,
    FirstName NVARCHAR(50) NULL,
    LastName NVARCHAR(50) NULL,
    CreatedDate DATETIME NOT NULL
        CONSTRAINT dAPP_Acc_CreatedDate DEFAULT GETDATE(),
    LastLogin DATETIME NULL
);


CREATE TABLE dAV1.Profile (
    profileID INT IDENTITY(1,1) NOT NULL
        CONSTRAINT PK_Profile PRIMARY KEY,           -- ← Simple PK
    accountID INT NOT NULL UNIQUE,  -- 1:1 with Account
    Content NVARCHAR(MAX) NOT NULL,
    CreatedDate DATETIME NOT NULL CONSTRAINT DF_Profile_CreatedDate DEFAULT GETDATE(),
    Bio NVARCHAR(500) NULL,
    Age INT NULL,
    Gender NVARCHAR(20) NULL,
    ProfilePicture NVARCHAR(255) NULL,
    CONSTRAINT check_age CHECK (Age >= 18 AND Age <= 100),  -- Age constraint   
    FOREIGN KEY (accountID) REFERENCES dAV1.Account(accountID) ON DELETE CASCADE
);

CREATE TABLE dAV1.Photos (
    photoID      INT IDENTITY(1,1) NOT NULL
        CONSTRAINT PK_Photos PRIMARY KEY,           -- ← Simple PK
    profileID    INT NOT NULL,
    PhotoURL     NVARCHAR(255) NOT NULL,
    UploadedDate DATETIME NOT NULL CONSTRAINT DF_Photos_UploadedDate DEFAULT GETDATE(),
    CONSTRAINT FK_Photos_Profile FOREIGN KEY (profileID)
        REFERENCES dAV1.Profile(profileID) ON DELETE CASCADE
);

CREATE TABLE dAV1.Message (
    messageID         INT IDENTITY(1,1) NOT NULL
        CONSTRAINT PK_Message PRIMARY KEY,
    senderAccountID   INT NOT NULL,
    receiverAccountID INT NOT NULL,
    Content           NVARCHAR(MAX) NOT NULL,
    SentDate          DATETIME NOT NULL CONSTRAINT DF_Message_SentDate DEFAULT GETDATE(),
    -- ← NO CASCADE on either FK; dual cascade to same table causes Msg 1785
    -- Account deletion should be handled via sp_DeleteAccount or soft-delete
    CONSTRAINT FK_Message_Sender   FOREIGN KEY (senderAccountID)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION,
    CONSTRAINT FK_Message_Receiver FOREIGN KEY (receiverAccountID)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION
);

CREATE TABLE dAV1.Conversation (
    conversationID INT IDENTITY(1,1) NOT NULL
        CONSTRAINT PK_Conversation PRIMARY KEY,
    accountID1     INT NOT NULL,
    accountID2     INT NOT NULL,
    -- ← NO CASCADE on either; same dual-path issue
    CONSTRAINT FK_Conversation_Account1 FOREIGN KEY (accountID1)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION,
    CONSTRAINT FK_Conversation_Account2 FOREIGN KEY (accountID2)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION
);


CREATE TABLE dAV1.Notifications (
    notificationID INT IDENTITY(1,1) NOT NULL
        CONSTRAINT PK_Notifications PRIMARY KEY,    -- ← Simple PK
    accountID INT NOT NULL,
    Message NVARCHAR(255) NOT NULL,
    IsRead BIT NOT NULL CONSTRAINT DF_Notifications_IsRead DEFAULT 0,
    CreatedDate DATETIME NOT NULL CONSTRAINT DF_Notifications_CreatedDate DEFAULT GETDATE(),
    CONSTRAINT FK_Notifications_Account FOREIGN KEY (accountID)
        REFERENCES dAV1.Account(accountID) ON DELETE CASCADE
);


CREATE TABLE dAV1.Likes (
    likerID INT NOT NULL,           -- Who liked
    likedID INT NOT NULL,           -- Who was liked
    LikedDate DATETIME NOT NULL CONSTRAINT DF_Likes_LikedDate DEFAULT GETDATE(),
    action  NVARCHAR(10) NOT NULL CONSTRAINT DF_Likes_action DEFAULT 'like',  -- 'like'/'pass'
    CONSTRAINT PK_Likes PRIMARY KEY (likerID, likedID),  --Composite = WEAK ENTITY
    CONSTRAINT CK_Likes_action CHECK (action IN ('like', 'pass'))
    CONSTRAINT FK_Likes_Liker FOREIGN KEY (likerID) REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION,
    CONSTRAINT FK_Likes_Liked FOREIGN KEY (likedID) REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION
);


CREATE TABLE dAV1.Match (
    matchID INT IDENTITY(1,1) NOT NULL
        CONSTRAINT PK_Match PRIMARY KEY (matchID),
    accountID1 INT NOT NULL,
    accountID2 INT NOT NULL,
    MatchedDate DATETIME NOT NULL CONSTRAINT DF_Match_MatchedDate DEFAULT GETDATE(),
    CONSTRAINT FK_Match_Account1 FOREIGN KEY (accountID1)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION,
    CONSTRAINT FK_Match_Account2 FOREIGN KEY (accountID2)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION
);



CREATE TABLE dAV1.Preferences (
    preferenceID INT IDENTITY(1,1) NOT NULL,
    accountID INT NOT NULL,
    MinAge INT NULL,
    MaxAge INT NULL,
    PreferredGender NVARCHAR(20),
    PRIMARY KEY (accountID, preferenceID),  -- Composite PK
    FOREIGN KEY (accountID) REFERENCES dAV1.Account(accountID) ON DELETE CASCADE
);


CREATE TABLE dAV1.BlockedAccounts (
    blockerID INT NOT NULL,         -- Who blocked
    blockedID INT NOT NULL,         -- Who was blocked
    BlockedDate DATETIME NOT NULL CONSTRAINT DF_BlockedAccounts_BlockedDate DEFAULT GETDATE(),
    CONSTRAINT PK_BlockedAccounts PRIMARY KEY (blockerID, blockedID),
    CONSTRAINT FK_Blocked_Blocker FOREIGN KEY (blockerID)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION,
    CONSTRAINT FK_Blocked_Blocked FOREIGN KEY (blockedID)
        REFERENCES dAV1.Account(accountID) ON DELETE NO ACTION
);


CREATE TABLE dAV1.Report (
    reportID INT IDENTITY(1,1) NOT NULL,
    accountID INT NOT NULL,          -- Reporter
    reportedAccountID INT NOT NULL,   -- The account being reported
    Reason NVARCHAR(255),
    PRIMARY KEY (accountID, reportID),  -- Composite PK
    FOREIGN KEY (accountID) REFERENCES dAV1.Account(accountID),
    FOREIGN KEY (reportedAccountID) REFERENCES dAV1.Account(accountID)
);


CREATE TABLE dAV1.Location (
    locationID    INT IDENTITY(1,1) NOT NULL
        CONSTRAINT PK_Location PRIMARY KEY,         -- ← Simple PK
    accountID INT NOT NULL,
    Latitude FLOAT NULL,
    Longitude FLOAT NULL,
    Country NVARCHAR(50)  NULL,
    StateProvince NVARCHAR(100) NULL,
    UpdatedDate   DATETIME NOT NULL CONSTRAINT DF_Location_UpdatedDate DEFAULT GETDATE(),
    CONSTRAINT FK_Location_Account FOREIGN KEY (accountID)
        REFERENCES dAV1.Account(accountID) ON DELETE CASCADE
);

CREATE TABLE dAV1.Payment (
    paymentID INT IDENTITY(1,1) NOT NULL
        CONSTRAINT PK_Payment PRIMARY KEY,         
    accountID INT NOT NULL,
    Amount DECIMAL(10, 2) NOT NULL,
    PaymentDate DATETIME NOT NULL CONSTRAINT DF_Payment_PaymentDate DEFAULT GETDATE(),
    CONSTRAINT FK_Payment_Account FOREIGN KEY (accountID)
     REFERENCES dAV1.Account(accountID) ON DELETE CASCADE
);

/* 
    Trigger to automatically create a match when two users like each other.
    It checks for mutual likes and ensures that a match is only created once per pair of users.
*/
CREATE TRIGGER dAV1.trg_AutoMatch
ON dAV1.Likes AFTER INSERT
AS BEGIN
    INSERT INTO dAV1.Match (accountID1, accountID2)
    SELECT i.likerID, i.likedID
    FROM INSERTED i
    WHERE EXISTS (
        SELECT 1 FROM dAV1.Likes
        WHERE likerID = i.likedID 
          AND likedID = i.likerID 
          AND action = 'like'
          AND i.action = 'like'   

    )
    AND NOT EXISTS (
        SELECT 1 FROM dAV1.Match
        WHERE (accountID1 = i.likerID AND accountID2 = i.likedID)
           OR (accountID1 = i.likedID AND accountID2 = i.likerID)
    );
END;

/* 
    Stored procedure to record a like or pass action and determine if it results in a match.
    It validates input, checks for existing interactions, and returns whether a match was created.
*/
CREATE PROCEDURE dAV1.sp_RecordLike
    @likerID INT, @likedID INT, @action NVARCHAR(10),
    @isMatch BIT OUTPUT
AS BEGIN
    SET NOCOUNT ON;
    SET @isMatch = 0;  -- safe default

    IF @action NOT IN ('like', 'pass')
    BEGIN
        RAISERROR('Invalid action. Must be ''like'' or ''pass''.', 16, 1); RETURN;
    END

    IF @likerID = @likedID
    BEGIN
        RAISERROR('Users cannot like themselves.', 16, 1); RETURN;
    END

    IF EXISTS (SELECT 1 FROM dAV1.Likes WHERE likerID = @likerID AND likedID = @likedID)
    BEGIN
        RAISERROR('Interaction already recorded.', 16, 1); RETURN;
    END

    BEGIN TRY
        INSERT INTO dAV1.Likes (likerID, likedID, action)
        VALUES (@likerID, @likedID, @action);

        SET @isMatch = CASE WHEN EXISTS (
            SELECT 1 FROM dAV1.Match
            WHERE (accountID1 = @likerID AND accountID2 = @likedID)
               OR (accountID1 = @likedID AND accountID2 = @likerID)
        ) THEN 1 ELSE 0 END;
    END TRY
    BEGIN CATCH
        DECLARE @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();
        RAISERROR(@ErrorMessage, 16, 1);
    END CATCH
END;


/* 
    Stored procedure to retrieve the conversation history between two users.
    It returns all messages exchanged between the specified users, ordered by the date they were sent.
*/
CREATE PROCEDURE dAV1.sp_GetConversation
    @currentUserID INT,
    @otherUserID   INT
AS BEGIN
    SET NOCOUNT ON;
    SELECT messageID, senderAccountID, receiverAccountID, Content, SentDate
    FROM dAV1.Message
    WHERE (senderAccountID = @currentUserID AND receiverAccountID = @otherUserID)
       OR (senderAccountID = @otherUserID   AND receiverAccountID = @currentUserID)
    ORDER BY SentDate ASC;
END


/* 
    Stored procedure to retrieve the discovery feed for a user based on their preferences.
    It filters potential matches by age, gender, and excludes users who have already been liked or blocked by the current user.
*/
CREATE PROCEDURE dAV1.sp_GetDiscoveryFeed
    @currentUserID INT
AS BEGIN
    SET NOCOUNT ON;

    -- Get latest preference row for this user
    DECLARE @minAge INT, @maxAge INT, @preferredGender NVARCHAR(20);
    SELECT TOP 1
        @minAge          = MinAge,
        @maxAge          = MaxAge,
        @preferredGender = PreferredGender
    FROM dAV1.Preferences
    WHERE accountID = @currentUserID
    ORDER BY preferenceID DESC;    -- ← Fixed: was joining accountID to preferenceID (wrong!)

    SELECT p.accountID, p.Bio, p.Age, p.Gender, p.ProfilePicture
    FROM dAV1.Profile p
    WHERE p.accountID != @currentUserID
    AND p.accountID NOT IN (
        SELECT likedID FROM dAV1.Likes WHERE likerID = @currentUserID
    )
    AND p.accountID NOT IN (
        SELECT blockedID FROM dAV1.BlockedAccounts WHERE blockerID = @currentUserID
    )
    AND (@minAge IS NULL OR p.Age >= @minAge)
    AND (@maxAge IS NULL OR p.Age <= @maxAge)
    AND (@preferredGender IS NULL OR p.Gender = @preferredGender);
END;


/* 
    Stored procedure to delete a user account and all related data.
    It first removes any matches involving the account to avoid foreign key issues, then deletes the account itself.
*/  
CREATE PROCEDURE dAV1.DeleteAccount
    @accountID INT
AS
BEGIN
    BEGIN TRANSACTION;
    BEGIN TRY
        -- Step 1: Remove related matches first
        DELETE FROM dAV1.Match
        WHERE accountID1 = @accountID OR accountID2 = @accountID;

        -- Step 2: Now delete the account
        DELETE FROM dAV1.Account
        WHERE accountID = @accountID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        THROW; -- Re-raises the error
    END CATCH
END;



-- Views for simplified data retrieval
CREATE VIEW dAV1.vw_DiscoveryFeed AS
SELECT p.accountID, p.Bio, p.Age, p.Gender, p.ProfilePicture
FROM dAV1.Profile p;


-- Shows BOTH profiles per match
-- This view allows us to easily retrieve the profiles of both users involved in a match, along with the date they matched.
CREATE VIEW dAV1.vw_MatchesWithProfiles AS
SELECT 
    m.accountID1,
    m.accountID2,
    p1.Bio           AS Bio1,
    p1.ProfilePicture AS ProfilePicture1,
    p2.Bio           AS Bio2,
    p2.ProfilePicture AS ProfilePicture2,
    m.MatchedDate
FROM dAV1.Match m
JOIN dAV1.Profile p1 ON p1.accountID = m.accountID1
JOIN dAV1.Profile p2 ON p2.accountID = m.accountID2;





