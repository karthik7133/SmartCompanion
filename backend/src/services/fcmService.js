const admin = require('firebase-admin');

/**
 * Send emergency alert to multiple tokens (family members)
 */
exports.sendAlert = async (tokens, title, body) => {
    try {
        if (!tokens || tokens.length === 0) return;
        const response = await admin.messaging().sendEachForMulticast({
            notification: { title, body },
            tokens,
        });
        console.log(`[FCM] Alert sent: ${response.successCount} success, ${response.failureCount} failed`);
        return response;
    } catch (error) {
        console.error('[FCM] sendAlert error:', error.message);
    }
};

/**
 * Send a family group chat message notification to offline members
 */
exports.sendChatNotification = async (tokens, senderName, text, roomId) => {
    try {
        if (!tokens || tokens.length === 0) return;
        const response = await admin.messaging().sendEachForMulticast({
            notification: {
                title: `💬 ${senderName}`,
                body: text.length > 80 ? text.substring(0, 77) + '...' : text,
            },
            data: {
                type: 'family_chat',
                roomId: roomId || '',
            },
            tokens,
        });
        console.log(`[FCM] Chat notification: ${response.successCount} delivered`);
        return response;
    } catch (error) {
        console.error('[FCM] sendChatNotification error:', error.message);
    }
};

/**
 * Send notification to a single token
 */
exports.sendToToken = async (token, title, body, data = {}) => {
    if (!token) return;
    try {
        await admin.messaging().send({
            notification: { title, body },
            data,
            token,
        });
    } catch (error) {
        console.error('[FCM] sendToToken error:', error.message);
    }
};
