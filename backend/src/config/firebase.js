const admin = require('firebase-admin');
const fs = require('fs');

if (process.env.FIREBASE_SERVICE_ACCOUNT_KEY_PATH && fs.existsSync(process.env.FIREBASE_SERVICE_ACCOUNT_KEY_PATH)) {
    const serviceAccount = require(require('path').resolve(process.env.FIREBASE_SERVICE_ACCOUNT_KEY_PATH));
    
    admin.initializeApp({
        credential: admin.credential.cert(serviceAccount)
    });
    console.log('Firebase Admin initialized successfully.');
} else {
    // Providing a dummy initialization for testing before credentials are provided so the server can start
    console.warn('Firebase Service Account Key not found. Firebase Admin will NOT fail, but FCM and Auth token verification won\'t work until credentials are provided.');
    admin.initializeApp({
        credential: admin.credential.cert({
            projectId: "dummy-project",
            clientEmail: "dummy@dummy.com",
            privateKey: "-----BEGIN PRIVATE KEY-----\nMIIEvAIBADANBgkqhkiG9w0BAQEFAASC...dummy...KEY-----\n"
        })
    });
}

module.exports = admin;
