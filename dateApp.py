"""
Dating App Database Application
Section 2.7 — Application Programming Component

Connects to MySQL (dAV1) and MongoDB (mongodbVSCodePlaygroundDB).
Demonstrates SELECT, INSERT, UPDATE, DELETE with prepared statements
and at least one programmatic transaction.
"""


import os
import bcrypt
from datetime import datetime
from dotenv import load_dotenv
import mysql.connector
from pymongo import MongoClient
from pymongo.errors import DuplicateKeyError
from pathlib import Path

# Load credentials from .env file (keeps passwords out of source code)
load_dotenv(dotenv_path=Path(__file__).parent / ".env")

# DATABASE CONNECTION HELPERS
def get_mysql_connection():
    """
    Returns a new MySQL connection using credentials from .env.
    Caller is responsible for closing the connection.
    """
    return mysql.connector.connect(
        host=os.getenv("MYSQL_HOST", "127.0.0.1"),
        port=int(os.getenv("MYSQL_PORT", 3306)),
        user=os.getenv("MYSQL_USER", "root"),
        password=os.getenv("MYSQL_PASSWORD", ""),
        database=os.getenv("MYSQL_DATABASE", "dAV1")
    )


def get_mongo_collection():
    """
    Returns the MongoDB user_profiles_nosql collection.
    """
    client = MongoClient(os.getenv("MONGO_URI", "mongodb://localhost:27017/"))
    db = client[os.getenv("MONGO_DATABASE", "mongodbVSCodePlaygroundDB")]
    return db["user_profiles_nosql"]


def print_divider(title):
    print(f"\n{'=' * 60}")
    print(f"  {title}")
    print('=' * 60)


def print_row(label, value):
    print(f"  {label:<25} {value}")



# FEATURE 1: REGISTER USER (INSERT + Transaction)
def register_user(username, email, password, first_name, last_name,
                  age, gender, bio):
    """
    Registers a new user account and profile.

    Demonstrates:
        - INSERT with prepared statements (SQL injection prevention)
        - Programmatic transaction (COMMIT / ROLLBACK)
        - bcrypt password hashing (security requirement)
        - Hybrid write: MySQL for account, MongoDB for rich profile
    """
    print_divider("FEATURE 1: Register New User")

    conn = get_mysql_connection()
    cursor = conn.cursor(prepared=True)

    try:
        # Hash password with bcrypt before storing
        password_hash = bcrypt.hashpw(
            password.encode("utf-8"), bcrypt.gensalt()
        ).decode("utf-8")

        # --- START TRANSACTION ---
        conn.start_transaction()

        # Step 1: INSERT into Account (prepared statement)
        cursor.execute(
            """
            INSERT INTO Account
                (Username, Email, PasswordHash, FirstName, LastName, CreatedDate)
            VALUES (%s, %s, %s, %s, %s, %s)
            """,
            (username, email, password_hash, first_name, last_name,
             datetime.now())
        )
        account_id = cursor.lastrowid
        print(f"  [MySQL] Account created   → accountID = {account_id}")

        # Step 2: INSERT into Profile (prepared statement)
        cursor.execute(
            """
            INSERT INTO Profile
                (accountID, Content, Bio, Age, Gender, CreatedDate)
            VALUES (%s, %s, %s, %s, %s, %s)
            """,
            (account_id, bio, bio, age, gender, datetime.now())
        )
        print(f"  [MySQL] Profile created   → accountID = {account_id}")

        # Step 3: INSERT into Subscription (default = Free tier)
        cursor.execute(
            """
            INSERT INTO Subscription
                (accountID, SubscriptionType, StartDate, Status)
            VALUES (%s, 'Free', %s, 'Active')
            """,
            (account_id, datetime.now())
        )
        print(f"  [MySQL] Subscription set  → Free tier")

        # COMMIT — all three inserts succeed together or not at all
        conn.commit()
        print(f"  [MySQL] Transaction COMMITTED successfully")

        # Step 4: Write rich profile to MongoDB (hybrid write)
        collection = get_mongo_collection()
        collection.insert_one({
            "user_id": account_id,
            "display_name": username,
            "age": age,
            "gender": gender,
            "bio": bio,
            "location": {},
            "interests": [],
            "preferences": {},
            "activity_log": [
                {"action": "profile_created", "timestamp": datetime.now()}
            ],
            "created_at": datetime.now(),
            "updated_at": datetime.now()
        })
        print(f"  [MongoDB] Profile document inserted → user_id = {account_id}")
        print(f"\nUser '{username}' registered successfully (accountID = {account_id})")
        return account_id

    except mysql.connector.IntegrityError as e:
        conn.rollback()
        print(f"ROLLBACK — Duplicate username or email: {e}")
        return None

    except Exception as e:
        conn.rollback()
        print(f"ROLLBACK — Unexpected error: {e}")
        return None

    finally:
        cursor.close()
        conn.close()



# FEATURE 2: GET DISCOVERY FEED (SELECT)
def get_discovery_feed(account_id, limit=5):
    """
    Retrieves potential matches for a given user based on their
    stored preferences, excluding already-liked and blocked users.

    Demonstrates:
        - SELECT with prepared statements
        - JOIN across multiple tables (Profile, Preferences)
        - Subqueries via parameterized IN exclusion logic
        - Meaningful formatted output
    """
    print_divider("FEATURE 2: Discovery Feed")

    conn = get_mysql_connection()
    cursor = conn.cursor(prepared=True, dictionary=True)

    try:
        # Fetch user's stored preferences first
        cursor.execute(
            """
            SELECT MinAge, MaxAge, PreferredGender
            FROM Preferences
            WHERE accountID = %s
            ORDER BY preferenceID DESC
            LIMIT 1
            """,
            (account_id,)
        )
        prefs = cursor.fetchone()

        min_age = prefs["MinAge"] if prefs and prefs["MinAge"] else 18
        max_age = prefs["MaxAge"] if prefs and prefs["MaxAge"] else 99
        gender_filter = prefs["PreferredGender"] if prefs and prefs["PreferredGender"] else None

        print(f"  Preferences for accountID {account_id}:")
        print_row("Age range:", f"{min_age} – {max_age}")
        print_row("Gender preference:", gender_filter if gender_filter else "Any")
        print()

        # Build discovery feed query — excludes liked and blocked accounts
        query = """
            SELECT p.accountID, p.Bio, p.Age, p.Gender, p.ProfilePicture
            FROM Profile p
            WHERE p.accountID != %s
            AND p.Age BETWEEN %s AND %s
            AND p.accountID NOT IN (
                SELECT likedID FROM Likes WHERE likerID = %s AND `action` = 'like'
            )
            AND p.accountID NOT IN (
                SELECT blockedID FROM BlockedAccounts WHERE blockerID = %s
            )
            {}
            LIMIT %s
        """.format("AND p.Gender = %s" if gender_filter else "")

        params = (
            (account_id, min_age, max_age, account_id, account_id,
             gender_filter, limit)
            if gender_filter
            else (account_id, min_age, max_age, account_id, account_id, limit)
        )

        cursor.execute(query, params)
        results = cursor.fetchall()

        if not results:
            print("  No profiles found matching your preferences.")
        else:
            print(f"  Found {len(results)} profile(s):\n")
            for i, row in enumerate(results, start=1):
                print(f"  Profile {i}:")
                print_row("  Account ID:", row["accountID"])
                print_row("  Age:", row["Age"])
                print_row("  Gender:", row["Gender"])
                print_row("  Bio:", str(row["Bio"])[:60] + "...")
                print()

        return results

    except Exception as e:
        print(f"Error fetching discovery feed: {e}")
        return []

    finally:
        cursor.close()
        conn.close()



# FEATURE 3: SEND MESSAGE (INSERT + Transaction)
def send_message(sender_id, receiver_id, content):
    """
    Sends a message between two matched users.

    Demonstrates:
        - INSERT with prepared statements
        - Transaction with SAVEPOINT
        - Business rule enforcement (match must exist before messaging)
        - Hybrid write: message to MySQL, activity log to MongoDB
    """
    print_divider("FEATURE 3: Send Message")

    conn = get_mysql_connection()
    cursor = conn.cursor(prepared=True)

    try:
        conn.start_transaction()

        # SAVEPOINT before any writes
        cursor.execute("SAVEPOINT before_message")

        # Verify an active match exists between sender and receiver
        cursor.execute(
            """
            SELECT COUNT(*) FROM `Match`
            WHERE (accountID1 = %s AND accountID2 = %s)
               OR (accountID1 = %s AND accountID2 = %s)
            """,
            (sender_id, receiver_id, receiver_id, sender_id)
        )
        match_count = cursor.fetchone()[0]

        if match_count == 0:
            # Roll back to savepoint — no writes occurred
            cursor.execute("ROLLBACK TO SAVEPOINT before_message")
            conn.rollback()
            print(f"No active match between accountID {sender_id} "
                  f"and accountID {receiver_id}. Message not sent.")
            return False

        # INSERT the message
        cursor.execute(
            """
            INSERT INTO Message
                (senderAccountID, receiverAccountID, Content, SentDate)
            VALUES (%s, %s, %s, %s)
            """,
            (sender_id, receiver_id, content, datetime.now())
        )
        message_id = cursor.lastrowid
        print(f"  [MySQL] Message inserted  → messageID = {message_id}")

        # INSERT a notification for the receiver
        cursor.execute(
            """
            INSERT INTO Notifications
                (accountID, Message, IsRead, CreatedDate)
            VALUES (%s, %s, 0, %s)
            """,
            (receiver_id,
             f"New message from accountID {sender_id}",
             datetime.now())
        )
        print(f"  [MySQL] Notification sent → accountID = {receiver_id}")

        conn.commit()
        print(f"  [MySQL] Transaction COMMITTED successfully")

        # Log activity in MongoDB (non-transactional, fire-and-forget)
        collection = get_mongo_collection()
        collection.update_one(
            {"user_id": sender_id},
            {
                "$push": {
                    "activity_log": {
                        "action": "message_sent",
                        "target_user": receiver_id,
                        "timestamp": datetime.now()
                    }
                },
                "$set": {"updated_at": datetime.now()}
            }
        )
        print(f"  [MongoDB] Activity log updated → user_id = {sender_id}")
        print(f"\nMessage sent successfully (messageID = {message_id})")
        return True

    except Exception as e:
        conn.rollback()
        print(f"ROLLBACK — Error sending message: {e}")
        return False

    finally:
        cursor.close()
        conn.close()




# FEATURE 4: UPDATE PROFILE (UPDATE)
def update_profile(account_id, bio=None, age=None, gender=None):
    """
    Updates one or more profile fields for a given account.

    Demonstrates:
        - Dynamic UPDATE with prepared statements
        - Only updates fields that were actually provided
        - Hybrid update: MySQL for core fields, MongoDB for rich profile
    """
    print_divider("FEATURE 4: Update Profile")

    # Build update only for fields that were passed in
    updates = {}
    if bio is not None:
        updates["Bio"] = bio
    if age is not None:
        updates["Age"] = age
    if gender is not None:
        updates["Gender"] = gender

    if not updates:
        print("  No fields provided to update.")
        return False

    conn = get_mysql_connection()
    cursor = conn.cursor(prepared=True)

    try:
        # Build SET clause dynamically from provided fields
        set_clause = ", ".join([f"{key} = %s" for key in updates.keys()])
        values = list(updates.values()) + [account_id]

        cursor.execute(
            f"UPDATE Profile SET {set_clause} WHERE accountID = %s",
            values
        )
        conn.commit()

        rows_affected = cursor.rowcount
        print(f"  [MySQL] Profile updated   → {rows_affected} row(s) affected")
        print(f"  Fields updated: {', '.join(updates.keys())}")

        # Mirror updates to MongoDB
        mongo_updates = {}
        if bio is not None:
            mongo_updates["bio"] = bio
        if age is not None:
            mongo_updates["age"] = age
        if gender is not None:
            mongo_updates["gender"] = gender
        mongo_updates["updated_at"] = datetime.now()

        collection = get_mongo_collection()
        result = collection.update_one(
            {"user_id": account_id},
            {
                "$set": mongo_updates,
                "$push": {
                    "activity_log": {
                        "action": "profile_updated",
                        "fields": list(updates.keys()),
                        "timestamp": datetime.now()
                    }
                }
            }
        )
        print(f"  [MongoDB] Profile synced  → matched = {result.matched_count}, "
              f"modified = {result.modified_count}")
        print(f"\n Profile updated for accountID = {account_id}")
        return True

    except Exception as e:
        conn.rollback()
        print(f"Error updating profile: {e}")
        return False

    finally:
        cursor.close()
        conn.close()


# FEATURE 5: DELETE / DEACTIVATE ACCOUNT (DELETE)
def delete_account(account_id):
    """
    Soft-deletes an account by calling the existing DeleteAccount
    stored procedure from the main schema.

    Demonstrates:
        - Calling a stored procedure from Python
        - Transaction executed programmatically
        - DELETE via stored procedure (handles FK constraint order)
        - Cleanup in MongoDB
    """
    print_divider("FEATURE 5: Delete Account")

    conn = get_mysql_connection()
    cursor = conn.cursor()

    try:
        # Call the stored procedure defined in the main schema
        # DeleteAccount handles: DELETE Match rows → DELETE Account row
        cursor.callproc("DeleteAccount", [account_id])
        conn.commit()

        print(f"  [MySQL] Stored procedure DeleteAccount executed")
        print(f"  [MySQL] Account and related data removed → accountID = {account_id}")

        # Remove profile from MongoDB
        collection = get_mongo_collection()
        result = collection.delete_one({"user_id": account_id})
        print(f"  [MongoDB] Profile document deleted → {result.deleted_count} document(s) removed")
        print(f"\n Account {account_id} successfully deleted")
        return True

    except Exception as e:
        conn.rollback()
        print(f"Error deleting account: {e}")
        return False

    finally:
        cursor.close()
        conn.close()


# FEATURE 6: VIEW MATCH HISTORY (SELECT with JOIN)
def get_match_history(account_id):
    """
    Retrieves all matches for a given account including the
    other user's profile details.

    Demonstrates:
        - SELECT with multi-table JOIN (Account + Profile + Match)
        - Prepared statements on complex queries
        - Formatted tabular output
    """
    print_divider("FEATURE 6: Match History")

    conn = get_mysql_connection()
    cursor = conn.cursor(prepared=True, dictionary=True)

    try:
        cursor.execute(
            """
            SELECT
                m.matchID,
                m.MatchedDate,
                a.accountID  AS MatchedAccountID,
                a.Username   AS MatchedUsername,
                p.Age        AS MatchedAge,
                p.Gender     AS MatchedGender,
                p.Bio        AS MatchedBio
            FROM `Match` m
            JOIN Account a ON a.accountID = CASE
                WHEN m.accountID1 = %s THEN m.accountID2
                ELSE m.accountID1
            END
            JOIN Profile p ON p.accountID = a.accountID
            WHERE m.accountID1 = %s OR m.accountID2 = %s
            ORDER BY m.MatchedDate DESC
            """,
            (account_id, account_id, account_id)
        )
        matches = cursor.fetchall()

        if not matches:
            print(f"  No matches found for accountID = {account_id}")
        else:
            print(f"  Matches for accountID {account_id} "
                  f"({len(matches)} total):\n")
            for match in matches:
                print(f"  Match ID: {match['matchID']}")
                print_row("  Matched on:", str(match["MatchedDate"])[:10])
                print_row("  Username:", match["MatchedUsername"])
                print_row("  Age:", match["MatchedAge"])
                print_row("  Gender:", match["MatchedGender"])
                print_row("  Bio:", str(match["MatchedBio"])[:60] + "...")
                print()

        return matches

    except Exception as e:
        print(f"Error fetching match history: {e}")
        return []

    finally:
        cursor.close()
        conn.close()



# FEATURE 7: RECORD A LIKE (Calls Stored Procedure)
def record_like(liker_id, liked_id, action="like"):
    """
    Records a like or pass action by calling the existing
    sp_RecordLike stored procedure from the main schema.

    Demonstrates:
        - Calling a stored procedure with OUT parameter
        - Reading output parameters from Python
        - Business rule enforcement (no self-likes, no duplicates)
    """
    print_divider("FEATURE 7: Record Like / Pass")

    conn = get_mysql_connection()
    cursor = conn.cursor()

    try:
        # sp_RecordLike has an OUT parameter p_isMatch
        # Call it with a placeholder for the output
        cursor.callproc("sp_RecordLike", [liker_id, liked_id, action, 0])

        # Retrieve the OUT parameter value
        cursor.execute("SELECT @_sp_RecordLike_3")
        is_match = cursor.fetchone()[0]
        conn.commit()

        print(f"  [MySQL] Like recorded:")
        print_row("  Liker ID:", liker_id)
        print_row("  Liked ID:", liked_id)
        print_row("  Action:", action)

        if is_match:
            print(f"\n It's a MATCH between accountID {liker_id} "
                  f"and accountID {liked_id}!")
        else:
            print(f"\nAction recorded. No match yet.")

        return bool(is_match)

    except mysql.connector.Error as e:
        print(f"Error recording like: {e.msg}")
        return False

    finally:
        cursor.close()
        conn.close()

""" 
# MAIN — Run all features as a demonstration
if __name__ == "__main__":
    print("\n" + "=" * 60)
    print("  Dating App Database — Application Demo")
    print("  Section 2.7 — Application Programming Component")
    print("=" * 60)

    # ----------------------------------------------------------
    # Demo 1: Register a new user
    # ----------------------------------------------------------
    new_id = register_user(
        username="demo_user101",
        email="demo101@matchconnect.com",
        password="SecurePass123!",
        first_name="Demo",
        last_name="User",
        age=27,
        gender="Male",
        bio="Just a demo account testing the system."
    )

    # ----------------------------------------------------------
    # Demo 2: Discovery feed (uses existing accountID 1)
    # Adjust account_id to one that exists in your sample data
    # ----------------------------------------------------------
    get_discovery_feed(account_id=1, limit=3)

    # ----------------------------------------------------------
    # Demo 3: Match history for existing account
    # ----------------------------------------------------------
    get_match_history(account_id=1)

    # ----------------------------------------------------------
    # Demo 4: Record a like between two existing accounts
    # Adjust IDs to ones that exist in your sample data
    # ----------------------------------------------------------
    record_like(liker_id=2, liked_id=3, action="like")

    # ----------------------------------------------------------
    # Demo 5: Send a message (requires an active match)
    # Adjust IDs to a matched pair in your sample data
    # ----------------------------------------------------------
    send_message(
        sender_id=1,
        receiver_id=2,
        content="Hey! Saw we matched, would love to chat."
    )

    # ----------------------------------------------------------
    # Demo 6: Update a profile
    # ----------------------------------------------------------
    update_profile(
        account_id=1,
        bio="Updated bio from the Python application.",
        age=29
    )

    # ----------------------------------------------------------
    # Demo 7: Delete the demo account we created
    # (only runs if registration succeeded)
    # ----------------------------------------------------------
    if new_id:
        delete_account(account_id=new_id)

    print("\n" + "=" * 60)
    print("  Demo complete.")
    print("=" * 60 + "\n") """