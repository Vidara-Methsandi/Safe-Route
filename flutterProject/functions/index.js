/**
 * Import function triggers from their respective submodules:
 *
 * const {onCall} = require("firebase-functions/v2/https");
 * const {onDocumentWritten} = require("firebase-functions/v2/firestore");
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

const { setGlobalOptions } = require("firebase-functions");
const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

/**
 * Cloud Function: Notify nearby users about hazards
 */
exports.notifyNearbyUsers = functions.firestore
    .document("hazards/{hazardId}")
    .onCreate(async (snap) => {
        const hazard = snap.data();
        const hazardLat = hazard.latitude;
        const hazardLng = hazard.longitude;

        // Get all users
        const usersSnapshot = await admin.firestore().collection("users").get();
        const tokensToNotify = [];

        usersSnapshot.forEach((doc) => {
            const user = doc.data();
            if (user.latitude && user.longitude && user.fcmToken) {
                const distance = getDistanceFromLatLonInKm(
                    hazardLat,
                    hazardLng,
                    user.latitude,
                    user.longitude,
                );
                if (distance <= 10) {
                    tokensToNotify.push(user.fcmToken);
                }
            }
        });

        // Send notification
        const payload = {
            notification: {
                title: "Nearby Hazard Alert!",
                body: `A ${hazard.hazardType} was reported near you.`,
            },
        };

        if (tokensToNotify.length > 0) {
            await admin.messaging().sendToDevice(tokensToNotify, payload);
        }
    });

/**
 * Helper function to calculate distance between two geo points
 * @param {number} lat1 - Latitude of point 1
 * @param {number} lon1 - Longitude of point 1
 * @param {number} lat2 - Latitude of point 2
 * @param {number} lon2 - Longitude of point 2
 * @returns {number} Distance in kilometers
 */
function getDistanceFromLatLonInKm(lat1, lon1, lat2, lon2) {
    /**
     * Convert degrees to radians
     * @param {number} deg - Degrees
     * @returns {number} Radians
     */
    function deg2rad(deg) {
        return deg * (Math.PI / 180);
    }

    const R = 6371; // Radius of Earth in km
    const dLat = deg2rad(lat2 - lat1);
    const dLon = deg2rad(lon2 - lon1);
    const a =
        Math.sin(dLat / 2) * Math.sin(dLat / 2) +
        Math.cos(deg2rad(lat1)) *
            Math.cos(deg2rad(lat2)) *
            Math.sin(dLon / 2) *
            Math.sin(dLon / 2);
    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    return R * c; // Distance in km
}

// Cost control
setGlobalOptions({ maxInstances: 10 });
