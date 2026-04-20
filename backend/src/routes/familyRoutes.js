const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');
const userController = require('../controllers/userController');
const { firebaseAuthCheck } = require('../middlewares/authMiddleware');
const { roleCheck } = require('../middlewares/roleMiddleware');
const FamilyMessage = require('../models/FamilyMessage');

// Elder specific: Generate Invite Code
router.post('/invite/create', firebaseAuthCheck, roleCheck(['elder']), authController.createInviteCode);

// Family specific: Submit Invite Code to link
router.post('/invite/submit', firebaseAuthCheck, roleCheck(['family']), authController.linkFamilyToElder);

// General Profile info
router.get('/profile', firebaseAuthCheck, userController.getProfile);
router.post('/fcm-token', async (req, res) => {
    try {
        const { fcmToken, userId, firebaseUid } = req.body;
        if (!fcmToken) return res.status(400).json({ message: 'FCM token is required' });

        let user = null;
        if (userId) {
            user = await require('../models/User').findByIdAndUpdate(userId, { fcmToken }, { returnDocument: 'after' });
        } else if (firebaseUid) {
            user = await require('../models/User').findOneAndUpdate({ firebaseUid }, { fcmToken }, { returnDocument: 'after' });
        }
        if (!user) return res.status(404).json({ message: 'User not found' });
        console.log(`[FCM] Token updated for user ${user._id}`);
        res.status(200).json({ message: 'FCM token updated successfully' });
    } catch (error) {
        res.status(500).json({ message: 'Server error', error: error.message });
    }
});
router.get('/linked', firebaseAuthCheck, userController.getLinkedUsers);

// Family group chat history — GET /api/family/chat/:roomId?limit=50
router.get('/chat/:roomId', firebaseAuthCheck, async (req, res) => {
    try {
        const { roomId } = req.params;
        const limit = parseInt(req.query.limit) || 50;
        const messages = await FamilyMessage.find({ roomId })
            .sort({ timestamp: -1 })
            .limit(limit);
        res.json(messages.reverse());
    } catch (err) {
        console.error('[FamilyChat] history error:', err.message);
        res.status(500).json({ message: 'Server error' });
    }
});

module.exports = router;
