const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");
const { GoogleGenerativeAI } = require("@google/generative-ai");

admin.initializeApp();

// Key lives in functions/.env (excluded from git).
// During local CLI analysis process.env is empty — guard is checked at call time.
const API_KEY = process.env.GEMINI_API_KEY || "";
const genAI = API_KEY ? new GoogleGenerativeAI(API_KEY) : null;

// Models tried in order — first available one wins.
// gemini-2.5-flash is the recommended primary as of mid-2025.
const MODEL_PRIORITY = [
    "gemini-2.5-flash",
    "gemini-2.5-flash-lite",
    "gemini-1.5-pro",
    "gemini-1.5-flash",
];

async function generateWithFallback(prompt) {
    if (!genAI) throw new Error("AI service unavailable: GEMINI_API_KEY not configured.");
    let lastError;
    for (const modelName of MODEL_PRIORITY) {
        try {
            const model = genAI.getGenerativeModel({ model: modelName });
            const result = await model.generateContent(prompt);
            const text = result.response.text();
            if (!text) throw new Error("Empty response");
            return text;
        } catch (err) {
            lastError = err;
        }
    }
    throw lastError;
}

// ─── AI: Async Firestore Trigger ───────────────────────────────────────────

exports.processAiRequest = functions.firestore
    .document("ai_requests/{requestId}")
    .onCreate(async (snapshot) => {
        const data = snapshot.data();
        const { prompt, type, userId } = data;

        // Guard: userId must be present (Firestore rule also enforces this)
        if (!userId || !prompt) {
            return snapshot.ref.update({
                status: "error",
                error: !userId ? "Missing userId" : "Missing prompt",
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
        }

        try {
            await snapshot.ref.update({
                status: "processing",
                startedAt: admin.firestore.FieldValue.serverTimestamp(),
            });

            let systemInstruction = "You are a legal expert specializing in Indian Family Law.";

            if (type === "alimony") {
                systemInstruction += " Analyze financial details for Alimony strategy based on Rajnesh v. Neha guidelines.";
            } else if (type === "draft") {
                systemInstruction += " Generate professional, court-ready legal documents in formal language (Petition, Notice, Affidavit).";
            } else if (type === "summary") {
                systemInstruction += " Analyze the provided incident or transcript and provide a court-ready legal summary with Key Facts and Legal Relevance.";
            } else if (type === "rag") {
                systemInstruction = "You are a legal research assistant for Indian family law. Provide structured legal information based ONLY on the provided legal texts, case laws, and community insights. Do not give final legal advice.";
            } else if (type === "case") {
                systemInstruction += " Analyze the user's case description and match it with the most suitable lawyer specialization.";
            }

            const text = await generateWithFallback(`${systemInstruction}\n\nInput:\n${prompt}`);

            return snapshot.ref.update({
                response: text,
                status: "completed",
                completedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
        } catch (error) {
            console.error("Gemini Error:", error);
            return snapshot.ref.update({
                status: "error",
                error: error.message,
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
        }
    });

// ─── AI: Callable (Synchronous) ────────────────────────────────────────────

exports.analyzeLegalCase = functions.https.onCall(async (data, context) => {
    if (!context.auth) {
        throw new functions.https.HttpsError("unauthenticated", "Only logged-in users can use AI features.");
    }

    const { prompt, type } = data;
    if (!prompt) {
        throw new functions.https.HttpsError("invalid-argument", "Prompt/Data is required.");
    }

    try {
        let systemInstruction = "You are a legal expert specializing in Indian Family Law.";

        if (type === "alimony") {
            systemInstruction += " Analyze financial details for Alimony strategy based on Rajnesh v. Neha guidelines.";
        } else if (type === "draft") {
            systemInstruction += " Generate professional, court-ready legal documents in formal language (Petition, Notice, Affidavit).";
        } else if (type === "summary") {
            systemInstruction += " Analyze the provided incident or transcript and provide a court-ready legal summary with Key Facts and Legal Relevance.";
        } else if (type === "rag") {
            systemInstruction = "You are a legal research assistant for Indian family law. Provide structured legal information based ONLY on the provided legal texts, case laws, and community insights. Do not give final legal advice.";
        } else if (type === "case") {
            systemInstruction += " Analyze the user's case description and match it with the most suitable lawyer specialization.";
        }

        const text = await generateWithFallback(`${systemInstruction}\n\nInput:\n${prompt}`);

        return { text, status: "success" };
    } catch (error) {
        console.error("Gemini Error:", error);
        throw new functions.https.HttpsError("internal", "AI Analysis failed: " + error.message);
    }
});

// ─── Public API: Approved Blog Posts for Website ──────────────────────────

exports.getApprovedBlogs = functions.https.onRequest(async (req, res) => {
    // Allow lexaniai.com (and dev localhost) to call this
    const allowed = ["https://lexaniai.com", "https://www.lexaniai.com", "http://localhost:3000"];
    const origin = req.headers.origin || "";
    if (allowed.includes(origin)) {
        res.set("Access-Control-Allow-Origin", origin);
    } else {
        res.set("Access-Control-Allow-Origin", "https://lexaniai.com");
    }
    res.set("Access-Control-Allow-Methods", "GET");
    res.set("Cache-Control", "public, max-age=300"); // cache 5 min

    if (req.method === "OPTIONS") {
        res.status(204).send("");
        return;
    }
    if (req.method !== "GET") {
        res.status(405).json({ error: "Method not allowed" });
        return;
    }

    try {
        const snapshot = await admin
            .firestore()
            .collection("blog_posts")
            .where("isApproved", "==", true)
            .orderBy("createdAt", "desc")
            .limit(50)
            .get();

        const blogs = snapshot.docs.map((doc) => {
            const d = doc.data();
            return {
                id: doc.id,
                title: d.title || "",
                content: d.content || "",
                category: d.category || "General",
                tags: d.tags || [],
                authorName: d.authorName || "",
                authorRole: d.authorRole || "",
                coverImageUrl: d.coverImageUrl || null,
                createdAt: d.createdAt ? d.createdAt.toDate().toISOString() : null,
                estimatedReadMins: Math.max(1, Math.ceil((d.content || "").split(" ").length / 200)),
            };
        });

        res.status(200).json({ blogs });
    } catch (error) {
        console.error("getApprovedBlogs error:", error);
        res.status(500).json({ error: "Failed to fetch blogs" });
    }
});

// ─── Push Notification Helper ──────────────────────────────────────────────

async function sendPushAndNotification({ userId, title, body, type }) {
    const userDoc = await admin.firestore().collection("users").doc(userId).get();
    if (!userDoc.exists) return;

    const fcmToken = userDoc.data().fcmToken;

    // Write in-app notification (for the bell icon screen)
    await admin.firestore().collection("notifications").add({
        userId,
        title,
        body,
        type,
        isRead: false,
        createdAt: new Date().toISOString(),
    });

    // Push to device if token is available
    if (fcmToken) {
        try {
            await admin.messaging().send({
                token: fcmToken,
                notification: { title, body },
                data: { type },
                android: {
                    notification: {
                        channelId: "lexani_default",
                        priority: "high",
                    },
                },
            });
        } catch (e) {
            console.error("FCM send failed for", userId, e.message);
        }
    }
}

// ─── Trigger 1: New connection request (lawyer → litigant) ─────────────────

exports.onConnectionRequest = functions.firestore
    .document("connectionRequests/{requestId}")
    .onCreate(async (snapshot) => {
        const { toUid, fromName, fromRole } = snapshot.data();
        if (!toUid) return null;

        await sendPushAndNotification({
            userId: toUid,
            title: "New Connection Request",
            body: `${fromName} (${fromRole}) wants to connect with you.`,
            type: "connection_request",
        });
        return null;
    });

// ─── Trigger 2: Connection request accepted / rejected (litigant → lawyer) ─

exports.onConnectionRequestUpdate = functions.firestore
    .document("connectionRequests/{requestId}")
    .onUpdate(async (change) => {
        const before = change.before.data();
        const after = change.after.data();

        if (before.status === after.status) return null;
        if (!after.fromUid) return null;

        if (after.status === "accepted") {
            await sendPushAndNotification({
                userId: after.fromUid,
                title: "Connection Accepted",
                body: "Your connection request was accepted. You can now communicate.",
                type: "connection_accepted",
            });
        } else if (after.status === "rejected") {
            await sendPushAndNotification({
                userId: after.fromUid,
                title: "Connection Request Declined",
                body: "Your connection request was not accepted at this time.",
                type: "connection_rejected",
        });
        }
        return null;
    });

// ─── Trigger 3: Admin approves / rejects a professional ────────────────────

exports.onAdvisorApplicationUpdate = functions.firestore
    .document("users/{uid}")
    .onUpdate(async (change, context) => {
        const before = change.before.data();
        const after = change.after.data();

        if (before.advisorApplicationStatus === after.advisorApplicationStatus) return null;

        const uid = context.params.uid;

        if (after.advisorApplicationStatus === "approved") {
            await sendPushAndNotification({
                userId: uid,
                title: "Profile Approved!",
                body: "Your professional profile is verified. You can now connect with clients.",
                type: "approval",
            });
        } else if (after.advisorApplicationStatus === "rejected") {
            await sendPushAndNotification({
                userId: uid,
                title: "Profile Review Update",
                body: "Your professional profile requires changes. Please review and resubmit.",
                type: "approval",
            });
        }
        return null;
    });
