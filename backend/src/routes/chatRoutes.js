const express = require('express');
const router = express.Router();
const chatController = require('../controllers/chatController');
const { firebaseAuthCheck } = require('../middlewares/authMiddleware');
const { roleCheck } = require('../middlewares/roleMiddleware');

router.post('/send', firebaseAuthCheck, roleCheck(['elder']), chatController.sendMessage);
router.post('/send_test', chatController.sendMessage); // No auth for initial testing
router.get('/history', firebaseAuthCheck, chatController.getChatHistory);

module.exports = router;
