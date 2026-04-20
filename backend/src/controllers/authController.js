const User = require('../models/User');
const InviteCode = require('../models/InviteCode');
const generateInviteCode = require('../utils/generateInviteCode');

// Register or Login user
exports.registerOrLogin = async (req, res) => {
    try {
        const { role, name, phone } = req.body;
        const { uid } = req.user; // From firebaseAuthCheck middleware

        let user = await User.findOne({ firebaseUid: uid });

        if (!user) {
            if (!role || !name || !phone) {
                return res.status(400).json({ message: 'Missing required fields for new user' });
            }
            user = new User({
                firebaseUid: uid,
                role,
                name,
                phone
            });
            await user.save();
        }

        res.status(200).json({
            message: 'User authenticated successfully',
            user
        });
    } catch (error) {
        res.status(500).json({ message: 'Server error', error: error.message });
    }
};

// Generate invite code for Elder
exports.createInviteCode = async (req, res) => {
    try {
        const elderId = req.dbUser._id;

        // Check if user is an elder
        if (req.dbUser.role !== 'elder') {
            return res.status(403).json({ message: 'Only elders can generate invite codes' });
        }

        // Delete any existing codes for this elder
        await InviteCode.deleteMany({ elderId });

        const code = generateInviteCode();
        const expiresAt = new Date(Date.now() + 24 * 60 * 60 * 1000); // 24 hours expiry

        const invite = new InviteCode({
            code,
            elderId,
            expiresAt
        });

        await invite.save();

        res.status(201).json({
            message: 'Invite code generated',
            code,
            expiresAt
        });
    } catch (error) {
        res.status(500).json({ message: 'Server error', error: error.message });
    }
};

// Link Family member to Elder using invite code
exports.linkFamilyToElder = async (req, res) => {
    try {
        const code = req.body.code || req.body.inviteCode;
        const familyId = req.dbUser._id;

        if (req.dbUser.role !== 'family') {
            return res.status(403).json({ message: 'Only family members can use invite codes' });
        }

        const invite = await InviteCode.findOne({ code });

        if (!invite) {
            return res.status(404).json({ message: 'Invalid or expired invite code' });
        }

        const elderId = invite.elderId;

        // Update Elder's linkedFamily
        await User.findByIdAndUpdate(elderId, {
            $addToSet: { linkedFamily: familyId }
        });

        // Update Family member's linkedElder
        await User.findByIdAndUpdate(familyId, {
            linkedElder: elderId
        });

        // Delete the invite code after use? Or keep it? 
        // Typically codes are one-time use or have short TTL. 
        // Requirement says "provide an endpoint for Family to submit the inviteCode and link their account".
        await InviteCode.deleteOne({ _id: invite._id });

        res.status(200).json({
            message: 'Account linked successfully',
            elderId
        });
    } catch (error) {
        res.status(500).json({ message: 'Server error', error: error.message });
    }
};
