const User = require('../models/User');

exports.getProfile = async (req, res) => {
    try {
        const user = await User.findById(req.dbUser._id).populate('linkedFamily linkedElder');
        res.status(200).json(user);
    } catch (error) {
        res.status(500).json({ message: 'Server error', error: error.message });
    }
};

exports.updateFcmToken = async (req, res) => {
    try {
        const { fcmToken } = req.body;
        if (!fcmToken) {
            return res.status(400).json({ message: 'FCM token is required' });
        }

        await User.findByIdAndUpdate(req.dbUser._id, { fcmToken });
        res.status(200).json({ message: 'FCM token updated successfully' });
    } catch (error) {
        res.status(500).json({ message: 'Server error', error: error.message });
    }
};

exports.getLinkedUsers = async (req, res) => {
    try {
        const user = req.dbUser;
        let linkedUsers = [];

        if (user.role === 'elder') {
            const fullUser = await User.findById(user._id).populate('linkedFamily');
            linkedUsers = fullUser.linkedFamily;
        } else {
            const fullUser = await User.findById(user._id).populate('linkedElder');
            linkedUsers = fullUser.linkedElder ? [fullUser.linkedElder] : [];
        }

        res.status(200).json(linkedUsers);
    } catch (error) {
        res.status(500).json({ message: 'Server error', error: error.message });
    }
};
