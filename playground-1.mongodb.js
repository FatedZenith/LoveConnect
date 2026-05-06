/* global use, db */
// MongoDB Playground
// To disable this template go to Settings | MongoDB | Use Default Template For Playground.
// Make sure you are connected to enable completions and to be able to run a playground.
// Use Ctrl+Space inside a snippet or a string literal to trigger completions.
// The result of the last command run in a playground is shown on the results panel.
// By default the first 20 documents will be returned with a cursor.
// Use 'console.log()' to print to the debug output.
// For more documentation on playgrounds please refer to
// https://www.mongodb.com/docs/mongodb-vscode/playgrounds/

// Select the database to use.
use('mongodbVSCodePlaygroundDB');
db.user_profiles_nosql.drop();

// Switch to dating app database
 
// Document 1: A user with full profile and preferences
db.user_profiles_nosql.insertOne({
    user_id: 1,
    display_name: "Alex_M",
    age: 28,
    gender: "Male",
    location: {
        city: "Saint Cloud",
        state: "Minnesota",
        geo:{
             type: "Point",
            coordinates: [-94.1624, 45.5608]
        }
    },
    bio: "Outdoor enthusiast who loves hiking and photography. Looking for someone who enjoys weekend adventures.",
    physical_attributes: {
        height: 72,
        body_type: "Athletic",
        ethnicity: "Mixed"
    },
    preferences: {
        smoking: "Never",
        drinking: "Socially",
        dietary: ["Vegetarian"],
        pets: ["Dogs", "Cats"],
        relationship_type: "Long-term"
    },
    interests: [
        { name: "Hiking", proficiency: "Expert" },
        { name: "Photography", proficiency: "Intermediate" },
        { name: "Cooking", proficiency: "Beginner" }
    ],
    search_preferences: {
        age_range: { min: 25, max: 35 },
        distance_max: 50,
        gender_preference: "Female"
    },
    activity_log: [
        { action: "profile_view", timestamp: new Date("2026-02-01T14:23:00Z") },
        { action: "swipe_right", target_user: 73, timestamp: new Date("2026-02-01T14:25:00Z") }
    ],
    created_at: new Date("2026-01-15T10:30:00Z"),
    updated_at: new Date("2026-02-01T14:25:00Z")
});
 
// Document 2: A user with minimal profile (demonstrates schema flexibility)
db.user_profiles_nosql.insertOne({
    user_id: 2,
    display_name: "Jordan_K",
    age: 24,
    gender: "Non-binary",
    location: {
        city: "Minneapolis",
        state: "Minnesota",
        geo: {
        type: "Point",
        coordinates: [-93.2650, 44.9778]
    }
    },
    bio: "Coffee addict and bookworm. Let's talk about your favorite novel.",
    interests: [
        { name: "Reading", proficiency: "Expert" },
        { name: "Coffee", proficiency: "Expert" }
    ],
    // Note: No physical_attributes, no preferences, no search_preferences
    // MongoDB allows this; SQL would require NULLs in dozens of columns
    activity_log: [],
    created_at: new Date("2026-01-20T08:15:00Z"),
    updated_at: new Date("2026-01-20T08:15:00Z")
});
 
 
// REQUIRED QUERY 1: INSERT (add new profile)
/*
    Insert a new user profile with full nested structure.
*/
 
db.user_profiles_nosql.insertOne({
    user_id: 3,
    display_name: "Sarah_L",
    age: 31,
    gender: "Female",
    location: {
        city: "Chicago",
        state: "Illinois", 
        geo: {
            type: "Point",
            coordinates: [-87.6298, 41.8781]
        }
    },
    bio: "Tech professional who loves yoga and trying new restaurants.",
    physical_attributes: {
        height: 65,
        body_type: "Average"
    },
    preferences: {
        smoking: "Never",
        drinking: "Occasionally",
        dietary: ["Vegan", "Gluten-Free"],
        pets: ["Dogs"],
        relationship_type: "Casual"
    },
    interests: [
        { name: "Yoga", proficiency: "Advanced" },
        { name: "Cooking", proficiency: "Intermediate" },
        { name: "Traveling", proficiency: "Intermediate" }
    ],
    search_preferences: {
        age_range: { min: 28, max: 40 },
        distance_max: 25,
        gender_preference: "Male"
    },
    activity_log: [
        { action: "profile_created", timestamp: new Date() }
    ],
    created_at: new Date(),
    updated_at: new Date()

});
 
// Verify the insert
db.user_profiles_nosql.findOne({ user_id: 3 });
 
 


// REQUIRED QUERY 2: FIND (retrieve profiles by criteria)
/*
    Find all users in Minnesota who have "Hiking" as an interest
    and are between ages 25-35.
*/
  
 
db.user_profiles_nosql.find({
    "location.state": "Minnesota",
    "interests.name": "Hiking",
    age: { $gte: 25, $lte: 35 }
});
 
// Find with projection (only return specific fields)
db.user_profiles_nosql.find(
    {
        "location.state": "Minnesota",
        "interests.name": "Hiking",
        age: { $gte: 25, $lte: 35 }
    },
    {
        display_name: 1,
        age: 1,
        bio: 1,
        "location.city": 1,
        _id: 0
    }
);



// REQUIRED QUERY 3: FILTER (complex filtering)
/*
    Find users who:
        - Are vegetarian or vegan
        - Don't smoke
        - Have pets (dogs specifically)
        - Are within a specific geographic radius
 
    This query demonstrates MongoDB's strength with nested
    arrays and complex boolean logic.
*/
 
db.user_profiles_nosql.find({
    "preferences.dietary": { $in: ["Vegetarian", "Vegan"] },
    "preferences.smoking": "Never",
    "preferences.pets": "Dogs",
   "location.geo": {
    $geoWithin: {
        $box: [[-95.0, 44.5], [-93.0, 46.0]]
    }
}
});
 
// Filter with sorting and limit (discovery feed use case)
db.user_profiles_nosql.find({
    "preferences.smoking": "Never",
    age: { $gte: 25, $lte: 35 }
})
.sort({ updated_at: -1 })  // most recently active first
.limit(20);
 
 

// REQUIRED QUERY 4: UPDATE (modify existing profile)
//    Update a user's search preferences and log the activity.

db.user_profiles_nosql.updateOne(
    { user_id: 1 },
    {
        $set: {
            "search_preferences.age_range": { min: 28, max: 38 },
            "search_preferences.distance_max": 75,
            updated_at: new Date()
        },
        $push: {
            activity_log: {
                action: "preferences_updated",
                timestamp: new Date()
            }
        }
    }
);
 
// Verify the update
db.user_profiles_nosql.findOne(
    { user_id: 1 },
    { search_preferences: 1, activity_log: 1 }
);
 


// REQUIRED QUERY 5: AGGREGATE (analytics)
  //  Find the most common interests across all users. 
db.user_profiles_nosql.aggregate([
    { $unwind: "$interests" },
    {
        $group: {
            _id: "$interests.name",
            user_count: { $sum: 1 }
        }
    },
    { $sort: { user_count: -1 } },
    { $limit: 10 }
]);
 
// Advanced aggregate: Average age by gender with preference breakdown
db.user_profiles_nosql.aggregate([
    {
        $group: {
            _id: "$gender",
            avg_age: { $avg: "$age" },
            total_users: { $sum: 1 },
            relationship_types: { $push: "$preferences.relationship_type" }
        }
    },
    { $sort: { avg_age: 1 } }
]);
 
 

// BONUS QUERY: GEOSPATIAL (location-based discovery)
/*
    MongoDB supports geospatial queries natively.
    Find users within 50 miles of a specific point.
 
    First, create a 2dsphere index on coordinates:
*/
 
db.user_profiles_nosql.createIndex({ "location.geo": "2dsphere" });
 
// Then query within radius (50 miles = ~80,467 meters)
db.user_profiles_nosql.find({
    "location.geo": {
        $near: {
            $geometry: {
                type: "Point",
                coordinates: [-94.1624, 45.5608]  // Saint Cloud, MN
            },
            $maxDistance: 80467  // meters
        }
    }
});
 
 
// Compound index for discovery feed queries (age + gender + location)
db.user_profiles_nosql.createIndex({
    age: 1,
    gender: 1,
    "location.state": 1
});

// $geoWithin in Query 3
db.user_profiles_nosql.find({
    "preferences.dietary": { $in: ["Vegetarian", "Vegan"] },
    "preferences.smoking": "Never",
    "preferences.pets": "Dogs",
    "location.geo": {
        $geoWithin: {
            $box: [[-95.0, 44.5], [-93.0, 46.0]]
        }
    }
});
 
// Index on interests for filtering (supports $in queries)
db.user_profiles_nosql.createIndex({ "interests.name": 1 });
 
// Geospatial index for location-based matching
db.user_profiles_nosql.createIndex({ "location.geo": "2dsphere" });
 
// Index on user_id for lookups from MySQL (foreign key equivalent)
db.user_profiles_nosql.createIndex({ user_id: 1 }, { unique: true });
 
 
// Verify indexes were created
db.user_profiles_nosql.getIndexes();