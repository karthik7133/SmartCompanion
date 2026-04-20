const mongoose = require('mongoose');

const userSchema = new mongoose.Schema({
    firebaseUid: {
        type: String,
        required: true,
        unique: true
    },
    role: {
        type: String,
        enum: ['elder', 'family'],
        required: true
    },
    name: {
        type: String,
        required: true
    },
    phone: {
        type: String,
        required: true
    },
    linkedFamily: [{
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User'
    }],
    linkedElder: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User'
    },
    fcmToken: {
        type: String
    }
}, {
    timestamps: true
});

module.exports = mongoose.model('User', userSchema);
