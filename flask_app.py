"""
Dating App — Flask Web Application
Section 2.7 — Application Programming Component (UI Layer)
"""

from flask import (
    Flask, render_template, request,
    redirect, url_for, session, jsonify, flash
)
import bcrypt
import os
from dotenv import load_dotenv

# Import your existing database functions from app.py
from dateApp import (
    get_mysql_connection,
    get_mongo_collection,
    get_discovery_feed,
    get_match_history,
    record_like,
    send_message,
    update_profile,
    register_user,
)

load_dotenv()

application = Flask(__name__)
application.secret_key = os.getenv("FLASK_SECRET", "dating_app_secret_key_2026")


# ============================================================
# HELPER — get logged-in account info
# ============================================================

def get_current_user():
    """Returns account row for the logged-in user or None."""
    if "account_id" not in session:
        return None
    conn = get_mysql_connection()
    cursor = conn.cursor(dictionary=True)
    cursor.execute(
        "SELECT accountID, Username, Email, FirstName FROM Account WHERE accountID = %s",
        (session["account_id"],)
    )
    user = cursor.fetchone()
    cursor.close()
    conn.close()
    return user


# ============================================================
# ROUTE: Login
# ============================================================

@application.route("/", methods=["GET", "POST"])
@application.route("/login", methods=["GET", "POST"])
def login():
    if "account_id" in session:
        return redirect(url_for("feed"))

    error = None
    if request.method == "POST":
        email = request.form.get("email", "").strip()
        password = request.form.get("password", "")

        if not email or not password:
            error = "Please enter both email and password."
        else:
            conn = get_mysql_connection()
            cursor = conn.cursor(dictionary=True)
            cursor.execute(
                "SELECT accountID, Username, PasswordHash FROM Account WHERE Email = %s",
                (email,)
            )
            account = cursor.fetchone()
            cursor.close()
            conn.close()

            if account and bcrypt.checkpw(
                password.encode("utf-8"),
                account["PasswordHash"].encode("utf-8")
            ):
                session["account_id"] = account["accountID"]
                session["username"] = account["Username"]
                return redirect(url_for("feed"))
            else:
                error = "Invalid email or password."

    return render_template("login.html", error=error)


# ============================================================
# ROUTE: Register
# ============================================================

@application.route("/register", methods=["GET", "POST"])
def register():
    if "account_id" in session:
        return redirect(url_for("feed"))

    error = None
    if request.method == "POST":
        username   = request.form.get("username", "").strip()
        email      = request.form.get("email", "").strip()
        password   = request.form.get("password", "")
        first_name = request.form.get("first_name", "").strip()
        last_name  = request.form.get("last_name", "").strip()
        age        = request.form.get("age", "")
        gender     = request.form.get("gender", "")
        bio        = request.form.get("bio", "").strip()

        if not all([username, email, password, age, gender]):
            error = "Please fill in all required fields."
        elif not age.isdigit() or int(age) < 18:
            error = "You must be 18 or older to register."
        else:
            new_id = register_user(
                username, email, password,
                first_name, last_name,
                int(age), gender, bio
            )
            if new_id:
                session["account_id"] = new_id
                session["username"] = username
                return redirect(url_for("feed"))
            else:
                error = "Username or email already taken. Please try again."

    return render_template("register.html", error=error)


# ============================================================
# ROUTE: Discovery Feed
# ============================================================

@application.route("/feed")
def feed():
    if "account_id" not in session:
        return redirect(url_for("login"))

    account_id = session["account_id"]
    profiles   = get_discovery_feed(account_id, limit=10)

    # Each accountID maps to a list of photos in their folder.
    # First photo is the card thumbnail; all photos load in the gallery.
    photo_map = {
        3: ["images/Marcus/main.PNG",  "images/Marcus/p1.PNG",  "images/Marcus/p2.PNG"],
        4: ["images/Devon/main.PNG",   "images/Devon/p1.PNG",   "images/Devon/p2.PNG"],
        5: ["images/Jordan/main.PNG",  "images/Jordan/p1.PNG",  "images/Jordan/p2.PNG"],
        6: ["images/Andre/main.PNG",   "images/Andre/p1.PNG",   "images/Andre/p2.PNG"],
        7: ["images/Kayla/main.PNG",   "images/Kayla/p1.PNG",   "images/Kayla/p2.PNG"],
        8: ["images/Simone/main.PNG",  "images/Simone/p1.PNG",  "images/Simone/p2.PNG"],
    }
    fallback = ["images/Marcus/main.PNG"]

    for profile in profiles:
        photos = photo_map.get(profile["accountID"], fallback)
        profile["photo"]  = photos[0]
        profile["photos"] = photos
        if not profile.get("Bio"):
            profile["Bio"] = "No bio yet."

    return render_template(
        "feed.html",
        profiles=profiles,
        username=session.get("username", "User")
    )


# ============================================================
# ROUTE: Like / Pass (AJAX endpoint)
# ============================================================

@application.route("/swipe", methods=["POST"])
def swipe():
    if "account_id" not in session:
        return jsonify({"error": "Not logged in"}), 401

    data      = request.json
    liked_id  = data.get("liked_id")
    action    = data.get("action", "like")  # 'like' or 'pass'

    if not liked_id:
        return jsonify({"error": "Missing liked_id"}), 400

    is_match = record_like(
        liker_id=session["account_id"],
        liked_id=liked_id,
        action=action
    )

    return jsonify({
        "success": True,
        "match": bool(is_match),
        "liked_id": liked_id
    })


# ============================================================
# ROUTE: Matches List
# ============================================================

@application.route("/matches")
def matches():
    if "account_id" not in session:
        return redirect(url_for("login"))

    account_id = session["account_id"]
    match_list = get_match_history(account_id)

    photo_map = {
        3: "images/Marcus/main.PNG",
        4: "images/Devon/main.PNG",
        5: "images/Jordan/main.PNG",
        6: "images/Andre/main.PNG",
        7: "images/Kayla/main.PNG",
        8: "images/Simone/main.PNG",
    }
    fallback = "images/Marcus/main.PNG"
    for match in match_list:
        match["photo"] = photo_map.get(match["MatchedAccountID"], fallback)

    return render_template(
        "matches.html",
        matches=match_list,
        username=session.get("username", "User")
    )


# ============================================================
# ROUTE: Send Message (AJAX endpoint)
# ============================================================

@application.route("/message", methods=["POST"])
def message():
    if "account_id" not in session:
        return jsonify({"error": "Not logged in"}), 401

    data        = request.json
    receiver_id = data.get("receiver_id")
    content     = data.get("content", "").strip()

    if not receiver_id or not content:
        return jsonify({"error": "Missing receiver or content"}), 400

    success = send_message(
        sender_id=session["account_id"],
        receiver_id=receiver_id,
        content=content
    )

    return jsonify({"success": success})


# ============================================================
# ROUTE: Potential Matches (everyone you liked)
# ============================================================
 
@application.route("/potential")
def potential():
    if "account_id" not in session:
        return redirect(url_for("login"))
 
    account_id = session["account_id"]
    conn   = get_mysql_connection()
    cursor = conn.cursor(dictionary=True)
 
    try:
        # Everyone the logged-in user swiped YES on
        cursor.execute(
            """
            SELECT a.accountID, a.Username, p.Age, p.Gender, p.Bio,
                   l.LikedDate,
                   -- Check if they liked you back (mutual = match)
                   EXISTS (
                       SELECT 1 FROM Likes l2
                       WHERE l2.likerID = %s
                         AND l2.likedID = a.accountID
                         AND l2.`action` = 'like'
                   ) AS liked_you_back
            FROM Likes l
            JOIN Account a ON l.likedID = a.accountID
            LEFT JOIN Profile p ON a.accountID = p.accountID
            WHERE l.likerID = %s
              AND l.`action` = 'like'
            ORDER BY l.LikedDate DESC
            """,
            (account_id, account_id)
        )
        liked_profiles = cursor.fetchall()
    except Exception as e:
        liked_profiles = []
        print(f"Error fetching potential matches: {e}")
    finally:
        cursor.close()
        conn.close()
 
    photo_map = {
        3: "images/Marcus/main.PNG",
        4: "images/Devon/main.PNG",
        5: "images/Jordan/main.PNG",
        6: "images/Andre/main.PNG",
        7: "images/Kayla/main.PNG",
        8: "images/Simone/main.PNG",
    }
    fallback = "images/Marcus/main.PNG"
 
    for profile in liked_profiles:
        profile["photo"] = photo_map.get(profile["accountID"], fallback)
        if not profile.get("Bio"):
            profile["Bio"] = "No bio yet."
 
    return render_template(
        "potential.html",
        profiles=liked_profiles,
        username=session.get("username", "User")
    )
 
 
 
# ============================================================
# ROUTE: Unlike (removes a like so profile returns to feed)
# ============================================================
 
@application.route("/unlike", methods=["POST"])
def unlike():
    if "account_id" not in session:
        return jsonify({"error": "Not logged in"}), 401
 
    data      = request.json
    liked_id  = data.get("liked_id")
 
    if not liked_id:
        return jsonify({"error": "Missing liked_id"}), 400
 
    conn   = get_mysql_connection()
    cursor = conn.cursor()
 
    try:
        conn.start_transaction()
 
        # Remove the like row — profile will reappear in discover feed
        cursor.execute(
            "DELETE FROM Likes WHERE likerID = %s AND likedID = %s",
            (session["account_id"], liked_id)
        )
 
        # Also remove any match that existed between these two
        cursor.execute(
            """
            DELETE FROM `Match`
            WHERE (accountID1 = %s AND accountID2 = %s)
               OR (accountID1 = %s AND accountID2 = %s)
            """,
            (session["account_id"], liked_id,
             liked_id, session["account_id"])
        )
 
        conn.commit()
        return jsonify({"success": True})
 
    except Exception as e:
        conn.rollback()
        return jsonify({"success": False, "error": str(e)})
 
    finally:
        cursor.close()
        conn.close()
 
 
# ============================================================
# ROUTE: Unmatch
# ============================================================
 
@application.route("/unmatch", methods=["POST"])
def unmatch():
    if "account_id" not in session:
        return jsonify({"error": "Not logged in"}), 401
 
    data       = request.json
    match_id   = data.get("match_id")
    matched_id = data.get("matched_account_id")
 
    if not match_id:
        return jsonify({"error": "Missing match_id"}), 400
 
    conn   = get_mysql_connection()
    cursor = conn.cursor()
 
    try:
        conn.start_transaction()
 
        cursor.execute(
            "DELETE FROM `Match` WHERE matchID = %s",
            (match_id,)
        )
 
        cursor.execute(
            "DELETE FROM Message WHERE (senderAccountID = %s AND receiverAccountID = %s) OR (senderAccountID = %s AND receiverAccountID = %s)",
            (session["account_id"], matched_id, matched_id, session["account_id"])
        )
 
        conn.commit()
        return jsonify({"success": True})
 
    except Exception as e:
        conn.rollback()
        return jsonify({"success": False, "error": str(e)})
 
    finally:
        cursor.close()
        conn.close()
 
 
# ============================================================
# ROUTE: Logout
# ============================================================
 
@application.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("login"))
 
 
# ============================================================
# RUN
# ============================================================
 
if __name__ == "__main__":
    application.run(debug=True, port=5000)
 