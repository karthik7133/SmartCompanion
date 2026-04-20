const Message = require('../models/Message');
const EmotionLog = require('../models/EmotionLog');
const aiIntegrationService = require('../services/aiIntegrationService');
const fcmService = require('../services/fcmService');
const User = require('../models/User');

exports.sendMessage = async (req, res) => {
    try {
        const { text } = req.body;
        const senderId = req.dbUser ? req.dbUser._id : 'test_user';

        if (!text) {
            return res.status(400).json({ message: 'Message text is required' });
        }

        // 1. Retrieve history and call getPottiResponse
        const recentHistory = await Message.find({ userId: senderId }).sort({ timestamp: -1 }).limit(10);
        const chatHistory = recentHistory.reverse().map(m => ({
            role: m.senderId === 'AI' ? 'assistant' : 'user',
            content: m.text
        }));
        chatHistory.push({ role: 'user', content: text });

        const elder = await User.findById(senderId);
        const elderName = elder ? elder.name : "Karthik";

        const { reply, emotion } = await aiIntegrationService.getEmotionAndResponse(chatHistory, elderName, text);

        // 2. Save the elder's message
        const message = new Message({
            userId: senderId,
            senderId: senderId.toString(),
            text,
            emotionDetected: emotion
        });
        await message.save();

        // 2.5 Save the AI's reply
        const aiMessage = new Message({
            userId: senderId,
            senderId: 'AI',
            text: reply,
            emotionDetected: null
        });
        await aiMessage.save();

        // 3. Log emotion if it's significant
        const emotionLog = new EmotionLog({
            userId: senderId,
            emotion
        });
        await emotionLog.save();

        // 4. Trigger Alerts if emotion is negative
        const negativeEmotions = ['Sad', 'Lonely', 'Stressed', 'Emergency'];
        if (negativeEmotions.includes(emotion)) {
            // Find linked family members and notify them
            const elder = await User.findById(senderId).populate('linkedFamily');
            if (elder && elder.linkedFamily.length > 0) {
                const familyTokens = elder.linkedFamily
                    .map(f => f.fcmToken)
                    .filter(token => !!token);
                
                if (familyTokens.length > 0) {
                    await fcmService.sendAlert(
                        familyTokens,
                        'Alert: Emotional Milestone',
                        `${elder.name} is feeling ${emotion.toLowerCase()}. They might need a call.`
                    );
                }
            }
        }

        res.status(200).json({
            message: 'Message processed',
            emotionDetected: emotion,
            aiReply: reply
        });

    } catch (error) {
        console.error('Chat Error:', error);
        res.status(500).json({ message: 'Server error', error: error.message });
    }
};

exports.getChatHistory = async (req, res) => {
    try {
        const userId = req.dbUser._id;
        const messages = await Message.find({ userId: userId }).sort({ timestamp: -1 }).limit(50);
        res.status(200).json(messages);
    } catch (error) {
        res.status(500).json({ message: 'Server error', error: error.message });
    }
};
