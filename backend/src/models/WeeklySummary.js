const mongoose = require('mongoose');

const weeklySummarySchema = new mongoose.Schema({
    elderId: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
        required: true,
        index: true,
    },
    weekStart: { type: Date, required: true },
    weekEnd:   { type: Date, required: true },
    emotionCounts: {
        Happy:     { type: Number, default: 0 },
        Sad:       { type: Number, default: 0 },
        Stressed:  { type: Number, default: 0 },
        Neutral:   { type: Number, default: 0 },
        Emergency: { type: Number, default: 0 },
    },
    dominantEmotion: { type: String },
    totalMessages:   { type: Number, default: 0 },
}, { timestamps: true });

module.exports = mongoose.model('WeeklySummary', weeklySummarySchema);
