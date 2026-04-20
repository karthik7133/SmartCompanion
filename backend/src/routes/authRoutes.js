const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');
const { firebaseAuthCheck } = require('../middlewares/authMiddleware');

// Public or general auth routes
router.post('/login', firebaseAuthCheck, authController.registerOrLogin);

module.exports = router;
