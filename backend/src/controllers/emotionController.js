const EmotionLog = require('../models/EmotionLog');
const WeeklySummary = require('../models/WeeklySummary');

/**
 * GET /api/emotions/daily/:elderId
 * Returns last 7 days of emotion logs grouped by date.
 * Also triggers weekly rotation if 7+ days of data exist.
 */
exports.getDailyTrends = async (req, res) => {
    try {
        const { elderId } = req.params;
        const sevenDaysAgo = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);

        // Run weekly rotation check in background
        _rotateWeeklyData(elderId);

        const logs = await EmotionLog.find({
            userId: elderId,
            createdAt: { $gte: sevenDaysAgo },
        }).sort({ createdAt: 1 });

        // Group by date string (YYYY-MM-DD)
        const grouped = {};
        for (const log of logs) {
            const dateStr = log.createdAt.toISOString().split('T')[0];
            if (!grouped[dateStr]) {
                grouped[dateStr] = { Happy: 0, Sad: 0, Stressed: 0, Neutral: 0, Emergency: 0 };
            }
            if (grouped[dateStr][log.emotion] !== undefined) {
                grouped[dateStr][log.emotion]++;
            }
        }

        // Fill in missing days with zeros
        const result = [];
        for (let i = 6; i >= 0; i--) {
            const d = new Date();
            d.setDate(d.getDate() - i);
            const key = d.toISOString().split('T')[0];
            result.push({ date: key, ...(grouped[key] || { Happy: 0, Sad: 0, Stressed: 0, Neutral: 0, Emergency: 0 }) });
        }

        res.json({ daily: result });
    } catch (err) {
        console.error('[Emotion] getDailyTrends error:', err);
        res.status(500).json({ message: 'Server error' });
    }
};

/**
 * GET /api/emotions/weekly/:elderId
 * Returns all stored weekly summaries for this elder (most recent first).
 */
exports.getWeeklySummaries = async (req, res) => {
    try {
        const { elderId } = req.params;
        const summaries = await WeeklySummary.find({ elderId }).sort({ weekEnd: -1 }).limit(4);
        res.json({ summaries });
    } catch (err) {
        console.error('[Emotion] getWeeklySummaries error:', err);
        res.status(500).json({ message: 'Server error' });
    }
};

/**
 * Internal: Check if 7+ days of logs exist. If so, create a WeeklySummary,
 * delete those old logs, then start fresh.
 */
async function _rotateWeeklyData(elderId) {
    try {
        const oldest = await EmotionLog.findOne({ userId: elderId }).sort({ createdAt: 1 });
        if (!oldest) return;

        const ageMs = Date.now() - oldest.createdAt.getTime();
        const ageDays = ageMs / (1000 * 60 * 60 * 24);

        if (ageDays < 7) return; // Not a full week yet

        const weekStart = oldest.createdAt;
        const weekEnd = new Date(weekStart.getTime() + 7 * 24 * 60 * 60 * 1000);

        const logs = await EmotionLog.find({
            userId: elderId,
            createdAt: { $gte: weekStart, $lt: weekEnd },
        });

        if (logs.length === 0) return;

        // Aggregate emotion counts
        const counts = { Happy: 0, Sad: 0, Stressed: 0, Neutral: 0, Emergency: 0 };
        for (const log of logs) {
            if (counts[log.emotion] !== undefined) counts[log.emotion]++;
        }

        // Find dominant emotion
        const dominant = Object.entries(counts).sort((a, b) => b[1] - a[1])[0][0];

        // Save weekly summary
        await WeeklySummary.create({
            elderId,
            weekStart,
            weekEnd,
            emotionCounts: counts,
            dominantEmotion: dominant,
            totalMessages: logs.length,
        });

        // Delete those logs
        await EmotionLog.deleteMany({
            userId: elderId,
            createdAt: { $gte: weekStart, $lt: weekEnd },
        });

        console.log(`[Emotion] Weekly rotation complete for elder ${elderId}. Dominant: ${dominant}`);
    } catch (err) {
        console.error('[Emotion] _rotateWeeklyData error:', err.message);
    }
}
