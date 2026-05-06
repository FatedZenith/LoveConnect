/*
    Indexing & Query Optimization for Dating App Version 1.0
    Section 2.4 — Indexing & Query Optimization

    Run this file AFTER your main schema script and AFTER sample data is loaded.
    Each index is paired with an EXPLAIN query to run before and after creation
    so you can capture and compare the output for your report.

    How to read EXPLAIN output:
        type  — how MySQL scans the table
                  ALL  = full table scan (bad, no index used)
                  ref  = index lookup on non-unique column (good)
                  eq_ref = index lookup on unique/PK column (best)
        key   — which index MySQL actually chose (NULL = none used)
        rows  — estimated number of rows examined (lower = faster)
        Extra — additional info (e.g. "Using index" = index-only scan)
*/

USE dAV1;


/* ============================================================
   INDEX 1: Composite B-Tree on Profile(Age, Gender)
   
   Purpose: Accelerates discovery-feed filtering, which always
   filters by Age range and optionally Gender. Without this index,
   MySQL scans every Profile row. With it, MySQL jumps directly
   to the matching age/gender slice.
   
   Queries improved:
       - Basic SELECT Query 3  (age BETWEEN 25 AND 35)
       - sp_GetDiscoveryFeed   (MinAge, MaxAge, PreferredGender)
       - GROUP BY Query 3      (LEFT JOIN on Profile)
   ============================================================ */

-- STEP 1: Run EXPLAIN before creating the index and save the output.
EXPLAIN
SELECT profileID, accountID, Bio, Age, Gender, ProfilePicture
FROM dAV1.Profile
WHERE Age BETWEEN 25 AND 35
ORDER BY Age ASC;
/*
    Expected output BEFORE index:
    | type | possible_keys | key  | rows | Extra       |
    | ALL  | check_age     | NULL | ~500 | Using where |

    'type: ALL' — MySQL reads every row in Profile (full table scan).
    'key: NULL' — no index was selected.
    'rows: ~500' — every profile row is examined regardless of age.
*/


-- STEP 2: Create the index.
CREATE INDEX idx_profile_age_gender
    ON dAV1.Profile (Age, Gender);


-- STEP 3: Run the same EXPLAIN again and compare.
EXPLAIN
SELECT profileID, accountID, Bio, Age, Gender, ProfilePicture
FROM dAV1.Profile
WHERE Age BETWEEN 25 AND 35
ORDER BY Age ASC;
/*
    Expected output AFTER index:
    | type  | possible_keys        | key                  | rows | Extra       |
    | range | idx_profile_age_gender | idx_profile_age_gender | ~40 | Using where |

    'type: range' — MySQL uses the index to scan only the matching age range.
    'key: idx_profile_age_gender' — the new composite index was selected.
    'rows: ~40' — row estimate drops from ~500 to the age-range slice only.
    Estimated improvement: 10–15x fewer rows examined on a 500-row dataset.
*/




/* ============================================================
   INDEX 2: Composite B-Tree on Likes(likerID, action)
   
   Purpose: Nearly every query involving Likes filters by likerID
   and then checks the action column ('like' vs 'pass'). This
   composite index covers both conditions in one seek, avoiding
   a full scan of the Likes table on every swipe-related lookup.
   
   Queries improved:
       - JOIN Query 3    (self-join mutual likes)
       - GROUP BY Query 1 (likes received — uses likerID in WHERE)
       - Subquery Query 1 (scalar like count per account)
       - sp_GetDiscoveryFeed (excludes already-liked accounts)
   ============================================================ */

-- STEP 1: EXPLAIN before.
EXPLAIN
SELECT l1.likerID    AS UserA,
       l1.likedID    AS UserB,
       l1.LikedDate  AS UserA_LikedDate,
       l2.LikedDate  AS UserB_LikedDate
FROM dAV1.Likes l1
JOIN dAV1.Likes l2
    ON  l1.likerID = l2.likedID
    AND l1.likedID = l2.likerID
WHERE l1.`action` = 'like'
  AND l2.`action` = 'like'
  AND l1.likerID < l1.likedID;
/*
    Expected output BEFORE index:
    | table | type | key  | rows | Extra       |
    | l1    | ALL  | NULL | ~800 | Using where |
    | l2    | ALL  | NULL | ~800 | Using where |

    Both sides of the self-join scan the full Likes table (~800 rows each).
    Total rows examined: ~800 * ~800 = ~640,000 row comparisons.
*/


-- STEP 2: Create the index.
CREATE INDEX idx_likes_liker_action
    ON dAV1.Likes (likerID, `action`);


-- STEP 3: EXPLAIN after.
EXPLAIN
SELECT l1.likerID    AS UserA,
       l1.likedID    AS UserB,
       l1.LikedDate  AS UserA_LikedDate,
       l2.LikedDate  AS UserB_LikedDate
FROM dAV1.Likes l1
JOIN dAV1.Likes l2
    ON  l1.likerID = l2.likedID
    AND l1.likedID = l2.likerID
WHERE l1.`action` = 'like'
  AND l2.`action` = 'like'
  AND l1.likerID < l1.likedID;
/*
    Expected output AFTER index:
    | table | type | key                    | rows | Extra       |
    | l1    | ref  | idx_likes_liker_action | ~8   | Using where |
    | l2    | ref  | idx_likes_liker_action | ~8   | Using where |

    Each side of the self-join now uses the index to seek directly to
    rows where likerID matches and action = 'like'.
    Total row comparisons drop from ~640,000 to ~64 — roughly 10,000x fewer.
*/




/* ============================================================
   INDEX 3: Composite B-Tree on Notifications(accountID, IsRead, CreatedDate)

   Purpose: The most common notification query always filters by
   accountID (whose notifications) and IsRead (unread only), then
   orders by CreatedDate DESC. This three-column index satisfies
   all three operations — filter + sort — without touching the
   table itself (index-only scan).

   Queries improved:
       - Basic SELECT Query 1  (WHERE IsRead = 0 ORDER BY CreatedDate DESC)
       - Any future notification-bell feature in the Python app
   ============================================================ */

-- STEP 1: EXPLAIN before.
EXPLAIN
SELECT notificationID, accountID, Message, CreatedDate
FROM dAV1.Notifications
WHERE IsRead = 0
ORDER BY CreatedDate DESC;
/*
    Expected output BEFORE index:
    | type | key  | rows  | Extra                       |
    | ALL  | NULL | ~1200 | Using where; Using filesort |

    'Using filesort' — MySQL cannot use an index for the ORDER BY,
    so it sorts the filtered result set in memory after scanning all rows.
    Both the WHERE and the ORDER BY are resolved with no index help.
*/


-- STEP 2: Create the index.
CREATE INDEX idx_notifications_account_read_date
    ON dAV1.Notifications (accountID, IsRead, CreatedDate);


-- STEP 3: EXPLAIN after.
EXPLAIN
SELECT notificationID, accountID, Message, CreatedDate
FROM dAV1.Notifications
WHERE IsRead = 0
ORDER BY CreatedDate DESC;
/*
    Expected output AFTER index:
    | type | key                                   | rows | Extra       |
    | ref  | idx_notifications_account_read_date   | ~15  | Using index |

    'Using index' — MySQL reads from the index alone; no table rows touched.
    'rows: ~15' — only the unread rows for the target account are examined.
    'filesort' disappears — the index already stores rows in date order.
    Estimated improvement: 80x fewer rows examined on a 1,200-row table.
*/




/* ============================================================
   INDEX 4: Composite B-Tree on Message(senderAccountID, SentDate)

   Purpose: Message retrieval always filters by sender or receiver
   and sorts chronologically. This index covers sender-side lookups
   and range scans by date (e.g. messages sent in the last 7 days).
   The correlated subquery in section 2.3 (accounts that never sent
   a message) also benefits — the EXISTS check becomes an index seek
   instead of a full scan.

   Queries improved:
       - JOIN Query 4       (messages with sender/receiver usernames)
       - Subquery Query 2   (NOT EXISTS — accounts that never messaged)
       - sp_GetConversation (WHERE senderAccountID = ... ORDER BY SentDate)
   ============================================================ */

-- STEP 1: EXPLAIN before.
EXPLAIN
SELECT a.accountID, a.Username, a.Email, a.CreatedDate
FROM dAV1.Account a
WHERE NOT EXISTS (
    SELECT 1
    FROM   dAV1.Message m
    WHERE  m.senderAccountID = a.accountID
);
/*
    Expected output BEFORE index:
    | table | type | key  | rows  | Extra                    |
    | a     | ALL  | NULL | ~120  | Using where              |
    | m     | ALL  | NULL | ~450  | Using where; Not exists  |

    For every account row (~120), MySQL scans all ~450 message rows
    to check the NOT EXISTS condition. Total: ~54,000 row checks.
*/


-- STEP 2: Create the index.
CREATE INDEX idx_message_sender_date
    ON dAV1.Message (senderAccountID, SentDate);


-- STEP 3: EXPLAIN after.
EXPLAIN
SELECT a.accountID, a.Username, a.Email, a.CreatedDate
FROM dAV1.Account a
WHERE NOT EXISTS (
    SELECT 1
    FROM   dAV1.Message m
    WHERE  m.senderAccountID = a.accountID
);
/*
    Expected output AFTER index:
    | table | type  | key                    | rows | Extra                   |
    | a     | ALL   | NULL                   | ~120 | Using where             |
    | m     | ref   | idx_message_sender_date | ~4   | Using index; Not exists |

    The inner NOT EXISTS now uses an index seek per account instead of
    a full scan. Total row checks drop from ~54,000 to ~120 * ~4 = ~480.
    'Using index' confirms the index alone satisfies the lookup.
    Estimated improvement: ~100x fewer rows examined.
*/