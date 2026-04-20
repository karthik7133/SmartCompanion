const admin = require('../config/firebase');
const User = require('../models/User');

const firebaseAuthCheck = async (req, res, next) => {
    try {
        const authHeader = req.headers.authorization;

        // --- DEV BYPASS (for invite/link routes that don't use ID tokens) ---
        // These routes rely on MongoDB userId directly (e.g. invite generation)
        if (!authHeader || !authHeader.startsWith('Bearer ')) {
            const devMongoId = (req.body && req.body.userId) || (req.query && req.query.userId);
            const devFirebaseUid = (req.body && req.body.firebaseUid) || (req.query && req.query.firebaseUid);

            if (devMongoId) {
                console.warn(`[AUTH] No token — looking up by MongoDB ID: ${devMongoId}`);
                const dbUser = await User.findById(devMongoId).catch(() => null);
                if (dbUser) {
                    req.user = { uid: dbUser.firebaseUid };
                    req.dbUser = dbUser;
                    return next();
                }
            }

            if (devFirebaseUid) {
                console.warn(`[AUTH] No token — looking up by firebaseUid: ${devFirebaseUid}`);
                const dbUser = await User.findOne({ firebaseUid: devFirebaseUid }).catch(() => null);
                if (dbUser) {
                    req.user = { uid: dbUser.firebaseUid };
                    req.dbUser = dbUser;
                    return next();
                }
            }

            return res.status(401).json({ message: 'Unauthorized: No token provided' });
        }

        // --- DEV BYPASS via Bearer token (e.g. DEV_BYPASS_<mongoId>) ---
        const idToken = authHeader.split('Bearer ')[1];
        if (idToken && idToken.startsWith('DEV_BYPASS_')) {
            const devId = idToken.replace('DEV_BYPASS_', '');
            console.warn(`[AUTH] DEV_BYPASS token — looking up MongoDB ID: ${devId}`);
            const dbUser = await User.findById(devId).catch(() => null);
            if (dbUser) {
                req.user = { uid: dbUser.firebaseUid };
                req.dbUser = dbUser;
                return next();
            }
            return res.status(401).json({ message: 'Unauthorized: DEV_BYPASS user not found' });
        }

        // --- REAL FIREBASE AUTH ---
        const decodedToken = await admin.auth().verifyIdToken(idToken);
        req.user = decodedToken;

        const dbUser = await User.findOne({ firebaseUid: decodedToken.uid });
        if (dbUser) req.dbUser = dbUser;

        next();
    } catch (error) {
        console.error('[AUTH] Firebase token error:', error.message);
        res.status(401).json({ message: 'Unauthorized: Invalid or expired token', error: error.message });
    }
};

module.exports = { firebaseAuthCheck };
