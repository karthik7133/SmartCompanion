const express = require('express');
const router = express.Router();
const emotionController = require('../controllers/emotionController');

// GET /api/emotions/daily/:elderId — last 7 days grouped by day
router.get('/daily/:elderId', emotionController.getDailyTrends);

// GET /api/emotions/weekly/:elderId — stored weekly summaries
router.get('/weekly/:elderId', emotionController.getWeeklySummaries);

module.exports = router;
