const mongoose = require('mongoose');

const familyMessageSchema = new mongoose.Schema({
    roomId: {          // = elder's MongoDB _id (shared room for elder + all linked family)
        type: String,
        required: true,
        index: true,
    },
    senderId: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
        required: true,
    },
    senderName: {
        type: String,
        required: true,
    },
    senderRole: {
        type: String,
        enum: ['elder', 'family'],
    },
    text: {
        type: String,
        required: true,
    },
    timestamp: {
        type: Date,
        default: Date.now,
    },
}, { timestamps: true });

module.exports = mongoose.model('FamilyMessage', familyMessageSchema);
