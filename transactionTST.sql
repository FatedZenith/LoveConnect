/*
    Transaction Management for Dating App Version 1.0
    Section 2.5 — Transaction Management

    Run this file AFTER your main schema script and sample data.

    Contents:
        1. sp_SendMessage   — COMMIT, SAVEPOINT, ROLLBACK TO SAVEPOINT
        2. sp_BlockAccount  — COMMIT, ROLLBACK, data anomaly prevention
        3. Isolation Level Tests — READ UNCOMMITTED and REPEATABLE READ

    Note: The main schema already contains one transaction in DeleteAccount.
    These three scenarios complete the full ACID demonstration requirement.
*/

USE dAV1;


DROP PROCEDURE IF EXISTS dAV1.sp_SendMessage;
DROP PROCEDURE IF EXISTS dAV1.sp_BlockAccount;

/* ============================================================
   SCENARIO 1: Send Message
   
   Demonstrates: SAVEPOINT, ROLLBACK TO SAVEPOINT, COMMIT
   
   Problem this solves:
       Without a transaction, if the notification INSERT fails after
       the message INSERT succeeds, the message exists but the
       receiver is never notified — a partial write leaving
       inconsistent state (message with no notification).
   
   How SAVEPOINT helps here:
       The SAVEPOINT is placed before all writes. If match validation
       fails (users are not matched), we roll back just to the
       savepoint — no data is written — and raise a clean error.
       If all writes succeed, COMMIT makes both permanent together.
   ============================================================ */
DELIMITER $$

CREATE PROCEDURE dAV1.sp_SendMessage(
    IN p_senderID   INT,
    IN p_receiverID INT,
    IN p_content    LONGTEXT
)
BEGIN
    DECLARE v_matchExists INT DEFAULT 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

        SAVEPOINT before_send;

        -- Verify an active match exists between sender and receiver.
        -- Sending without a match would violate the app's core business rule.
        SELECT COUNT(*) INTO v_matchExists
        FROM dAV1.`Match`
        WHERE (accountID1 = p_senderID AND accountID2 = p_receiverID)
           OR (accountID1 = p_receiverID AND accountID2 = p_senderID);

        IF v_matchExists = 0 THEN
            -- Roll back to the savepoint and abort cleanly.
            -- No message row is written; no partial state is created.
            ROLLBACK TO SAVEPOINT before_send;
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Cannot send message: no active match between these users.';
        END IF;

        -- Step 1: Insert the message.
        INSERT INTO dAV1.Message (senderAccountID, receiverAccountID, Content)
        VALUES (p_senderID, p_receiverID, p_content);

        -- Step 2: Create a notification for the receiver.
        --         If this INSERT fails, the EXIT HANDLER rolls back Step 1 too.
        INSERT INTO dAV1.Notifications (accountID, Message)
        VALUES (p_receiverID,
                CONCAT('You have a new message from accountID ', p_senderID));

    COMMIT;
    -- Both the message and the notification are written atomically.
    -- Either both exist or neither does.

END$$




/* ============================================================
   SCENARIO 2: Block Account
   
   Demonstrates: COMMIT, ROLLBACK, data anomaly prevention
   
   Problem this solves (the anomaly):
       A block involves three related writes:
           1. Insert into BlockedAccounts
           2. Delete the active Match between the two users
           3. Delete their message history
       Without a transaction, a crash or error between any two
       steps leaves the database in an inconsistent state:
           - Block recorded but Match still active
             → blocked user still appears as a match
           - Match deleted but messages still visible
             → ghost conversation with no match
       The transaction guarantees all three succeed together
       or none of them are applied.
   ============================================================ */
DELIMITER $$

CREATE PROCEDURE dAV1.sp_BlockAccount(
    IN p_blockerID INT,
    IN p_blockedID INT
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;


    START TRANSACTION;

        -- Step 1: Record the block.
        INSERT INTO dAV1.BlockedAccounts (blockerID, blockedID)
        VALUES (p_blockerID, p_blockedID);

        -- Step 2: Remove any active match between these two accounts.
        --         Without this step, the blocked user would still appear
        --         in the matches list despite the block — a data anomaly.
        DELETE FROM dAV1.`Match`
        WHERE (accountID1 = p_blockerID AND accountID2 = p_blockedID)
           OR (accountID1 = p_blockedID AND accountID2 = p_blockerID);

        -- Step 3: Remove messages between these two accounts.
        --         Without this step, message history would persist
        --         even though the match and relationship no longer exist.
        DELETE FROM dAV1.Message
        WHERE (senderAccountID = p_blockerID AND receiverAccountID = p_blockedID)
           OR (senderAccountID = p_blockedID AND receiverAccountID = p_blockerID);

    COMMIT;
    -- All three writes are atomic. If Step 2 or Step 3 fails for any reason
    -- (e.g. FK constraint, deadlock), ROLLBACK undoes Step 1 as well,
    -- leaving the database exactly as it was before the block was attempted.

END$$

DELIMITER ;


/* ============================================================
   ISOLATION LEVEL TESTS

   Run each test in TWO separate MySQL connections simultaneously
   (two terminal tabs, or two MySQL Workbench sessions).
   The instructions label which session to run first.

   Test 1 — READ UNCOMMITTED: demonstrates a dirty read
   Test 2 — REPEATABLE READ:  demonstrates phantom read prevention
   ============================================================ */


/* ------------------------------------------------------------
   TEST 1: READ UNCOMMITTED — Dirty Read Demonstration

   A dirty read occurs when Session 2 reads data that Session 1
   has modified but not yet committed. If Session 1 then rolls
   back, Session 2 has acted on data that never permanently existed.

   In a dating app context:
       Session 1 updates a profile Age mid-transaction.
       Session 2 reads the new age before Session 1 commits.
       Session 1 rolls back — the age was never really changed.
       Session 2's read was based on data that doesn't exist.

   OBSERVED EFFECT: Session 2 returns Age = 99 even though
   Session 1 never committed that value.
   ------------------------------------------------------------ */

-- ═══ SESSION 1 (run first, do NOT commit yet) ═══



SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
START TRANSACTION;
UPDATE dAV1.Profile
SET Age = 99
WHERE accountID = 1;
-- Leave this transaction open. Switch to Session 2.




DELIMITER ;


-- ═══ SESSION 2 (run while Session 1 is still open) ═══

SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
START TRANSACTION;
SELECT Age
FROM dAV1.Profile
WHERE accountID = 1;
-- Returns 99 — a dirty read of Session 1's uncommitted change.
COMMIT;


-- ═══ SESSION 1 (now roll back) ═══
ROLLBACK;
-- Age returns to its original value.
-- Session 2 already read 99, which never permanently existed.
-- This is the dirty read problem at READ UNCOMMITTED.


DELIMITER ;


/* ------------------------------------------------------------
   TEST 2: REPEATABLE READ — Phantom Read Prevention

   At REPEATABLE READ, MySQL guarantees that rows read within a
   transaction will return the same result if re-read, even if
   another session inserts new rows between the two reads.

   In a dating app context:
       Session 1 counts matches for accountID 1.
       Session 2 inserts a new match for accountID 1 and commits.
       Session 1 re-counts — REPEATABLE READ returns the same count.
       This prevents the "phantom row" problem where the result set
       changes mid-transaction due to another session's commits.

   OBSERVED EFFECT: Session 1's second COUNT returns the same
   value as the first, even though Session 2 added a new row.
   ------------------------------------------------------------ */

-- ═══ SESSION 1 (run first, leave transaction open) ═══
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
START TRANSACTION;
SELECT COUNT(*) AS MatchCount
FROM dAV1.`Match`
WHERE accountID1 = 1 OR accountID2 = 1;
-- Note the count. Leave this transaction open. Switch to Session 2.


-- ═══ SESSION 2 (run while Session 1 is still open) ═══
INSERT INTO dAV1.`Match` (accountID1, accountID2)
VALUES (1, 99);   -- insert a new match for accountID 1
COMMIT;           -- this commit is visible to other sessions at READ COMMITTED
                  -- but NOT within Session 1's REPEATABLE READ snapshot


-- ═══ SESSION 1 (re-run the same count) ═══
SELECT COUNT(*) AS MatchCount
FROM dAV1.`Match`
WHERE accountID1 = 1 OR accountID2 = 1;
-- Returns the same count as before — Session 2's new row is invisible
-- inside this transaction's snapshot. No phantom read occurs.
COMMIT;


/* ------------------------------------------------------------
   Clean up the test row inserted by Session 2 after testing.
   ------------------------------------------------------------ */
DELETE FROM dAV1.`Match`
WHERE accountID1 = 1 AND accountID2 = 99;