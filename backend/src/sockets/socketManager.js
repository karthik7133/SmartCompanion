const socketIO = require('socket.io');
const aiIntegrationService = require('../services/aiIntegrationService');
const Message = require('../models/Message');
const EmotionLog = require('../models/EmotionLog');
const User = require('../models/User');
const FamilyMessage = require('../models/FamilyMessage');
const fcmService = require('../services/fcmService');

let io;
const userSocketMap = new Map(); // Stores userId -> socketId mapping

const initSocket = (server) => {
    io = socketIO(server, {
        cors: {
            origin: "*",
            methods: ["GET", "POST"]
        }
    });

    io.on('connection', (socket) => {
        const userId = socket.handshake.query.userId;

        if (userId) {
            userSocketMap.set(userId, socket.id);
            console.log(`User connected: ${userId} (${socket.id})`);
        }

        socket.on('disconnect', () => {
            if (userId) {
                userSocketMap.delete(userId);
                console.log(`User disconnected: ${userId}`);
            }
        });

        // Basic Ping-Pong for testing
        socket.on('ping', () => {
            socket.emit('pong', { message: 'Connection active!' });
        });

        // ─────────────────────────────────────────────────────────────
        // ELDER AI CHAT HANDLER
        // ─────────────────────────────────────────────────────────────
        socket.on('send_message', async (data) => {
            try {
                const { text, timestamp } = data;
                console.log(`[Chat] Message from elder ${userId}: "${text}"`);

                if (!text || !userId) {
                    console.warn('[Chat] Missing text or userId, skipping.');
                    return;
                }

                // 1. Fetch recent chat history to context using userId
                const recentHistory = await Message.find({ userId }).sort({ timestamp: -1 }).limit(10);
                const chatHistory = recentHistory.reverse().map(m => ({
                    role: m.senderId === 'AI' ? 'assistant' : 'user',
                    content: m.text
                }));
                // Append current message
                chatHistory.push({ role: 'user', content: text });

                // 2. Fetch elder to get personalize name
                const elder = await User.findById(userId).populate('linkedFamily');
                const elderName = elder ? elder.name : "Karthik";

                // 3. Get both AI contextual reply and emotion classification
                const { reply, emotion } = await aiIntegrationService.getEmotionAndResponse(chatHistory, elderName, text);
                console.log(`[Chat] AI Reply: "${reply}", Emotion: ${emotion}`);

                // 2. Save elder's message to private AI chat DB
                const message = new Message({ userId, senderId: userId.toString(), text, emotionDetected: emotion });
                await message.save();

                // 2.5 Save AI reply to DB
                const aiMessage = new Message({ userId, senderId: 'AI', text: reply, emotionDetected: null });
                await aiMessage.save();

                // 3. Log emotion
                const emotionLog = new EmotionLog({ userId, emotion });
                await emotionLog.save();

                // 4. (Elder is already fetched above)

                // 5. Check and send alerts for negative emotions
                if (elder && elder.linkedFamily && elder.linkedFamily.length > 0) {
                    const negativeEmotions = ['Sad', 'Lonely', 'Stressed', 'Emergency'];
                    const allFamilyTokens = elder.linkedFamily.map(f => f.fcmToken).filter(t => !!t);
                    
                    if (negativeEmotions.includes(emotion) && allFamilyTokens.length > 0) {
                        await fcmService.sendAlert(
                            allFamilyTokens,
                            'Alert: Emotional Milestone',
                            `${elder.name} is feeling ${emotion.toLowerCase()}. They might need a call.`
                        );
                    }
                }

                // Only emit the AI reply — the Flutter client adds the elder's
                // own message optimistically, so we must NOT echo it back.
                socket.emit('receive_message', {
                    senderId: 'AI',
                    text: reply,
                    emotionDetected: null,
                    timestamp: new Date().toISOString(),
                });

            } catch (err) {
                console.error('[Chat] send_message error:', err.message);
                socket.emit('receive_message', {
                    senderId: 'AI',
                    text: "I'm here with you. Could you tell me more about how you're feeling?",
                    emotionDetected: null,
                    timestamp: new Date().toISOString(),
                });
            }
        });

        // ─────────────────────────────────────────────────────────────
        // FAMILY GROUP CHAT HANDLER (family member sends message)
        // ─────────────────────────────────────────────────────────────
        socket.on('send_family_message', async (data) => {
            try {
                const { text, roomId, senderName } = data;
                if (!text || !userId || !roomId) return;

                console.log(`[FamilyChat] From family ${userId} in room ${roomId}: "${text}"`);

                // Handle elder vs family role
                const userObj = await User.findById(userId);
                const actualRole = userObj ? userObj.role : 'family';

                // Persist message
                const savedMsg = await FamilyMessage.create({
                    roomId,
                    senderId: userId.toString(),
                    senderName: senderName || 'Family Member',
                    senderRole: actualRole,
                    text,
                });

                const payload = {
                    roomId,
                    senderId: userId.toString(),
                    senderName: senderName || 'Family Member',
                    senderRole: actualRole,
                    text,
                    emotionDetected: null,
                    timestamp: savedMsg.timestamp.toISOString(),
                };

                const offlineFCMTokens = [];
                const elder = await User.findById(roomId).populate('linkedFamily');

                // Broadcast to elder (roomId = elderId)
                const elderSocketId = userSocketMap.get(roomId);
                if (elderSocketId) {
                    io.to(elderSocketId).emit('receive_family_message', payload);
                } else if (elder && elder.fcmToken) {
                    offlineFCMTokens.push(elder.fcmToken);
                }

                // Broadcast to other online family members
                if (elder && elder.linkedFamily) {
                    elder.linkedFamily.forEach(f => {
                        if (f._id.toString() === userId) return; // skip sender
                        const familySocketId = userSocketMap.get(f._id.toString());
                        if (familySocketId) {
                            io.to(familySocketId).emit('receive_family_message', payload);
                        } else if (f.fcmToken) {
                            offlineFCMTokens.push(f.fcmToken);
                        }
                    });
                }

                if (offlineFCMTokens.length > 0) {
                    await fcmService.sendChatNotification(
                        offlineFCMTokens,
                        senderName || 'Family Member',
                        text,
                        roomId
                    );
                }

                // Echo back to sender removed to prevent optimistic UI duplication
                // (Flutter app already adds the message locally)

            } catch (err) {
                console.error('[FamilyChat] send_family_message error:', err.message);
            }
        });

        // ─────────────────────────────────────────────────────────────
        // CALL FOR HELP (Emergency)
        // ─────────────────────────────────────────────────────────────
        socket.on('call_for_help', async (data) => {
            try {
                console.log(`[Help] Emergency alert from user ${userId}`);
                const elder = await User.findById(userId).populate('linkedFamily');
                if (elder && elder.linkedFamily && elder.linkedFamily.length > 0) {
                    const familyTokens = elder.linkedFamily.map(f => f.fcmToken).filter(t => !!t);
                    if (familyTokens.length > 0) {
                        await fcmService.sendAlert(
                            familyTokens,
                            '🚨 EMERGENCY ALERT',
                            `${elder.name} is calling for help! Please check on them immediately.`
                        );
                    }
                    elder.linkedFamily.forEach(f => {
                        const familySocketId = userSocketMap.get(f._id.toString());
                        if (familySocketId) {
                            io.to(familySocketId).emit('emergency_alert', {
                                elderName: elder.name,
                                timestamp: new Date().toISOString(),
                            });
                        }
                    });
                }
                socket.emit('help_sent', { message: 'Your family has been alerted!' });
            } catch (err) {
                console.error('[Help] call_for_help error:', err.message);
            }
        });
    });

    return io;
};

const getIO = () => {
    if (!io) throw new Error('Socket.io not initialized');
    return io;
};

const sendToUser = (userId, event, data) => {
    const socketId = userSocketMap.get(userId);
    if (socketId) {
        io.to(socketId).emit(event, data);
        return true;
    }
    return false;
};

module.exports = { initSocket, getIO, sendToUser };
