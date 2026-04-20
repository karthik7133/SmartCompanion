// backend/src/services/aiIntegrationService.js
const fetch = require('node-fetch'); // Make sure to npm install node-fetch if you haven't

/**
 * Sends the chat history to the local Ollama AI and retrieves Potti's response.
 * @param {Array} chatHistory - Array of message objects { role: 'user'|'assistant', content: '...' }
 * @param {String} elderName - The elder's name to personalize the system prompt
 */
const getPottiResponse = async (chatHistory, elderName = "Karthik") => {
    // 1. ROLLING MEMORY WINDOW: Keep only the last 5 messages.
    const recentHistory = chatHistory.slice(-5); 

    // 2. IRONCLAD SYSTEM PROMPT: Force her to focus only on the newest message.
    const systemInstruction = {
        role: 'system',
        content: `You are Potti, a caring AI companion. 
        The user's name is ${elderName}. You can occasionally call him 'Eeevandi' to show affection. 
        Under no circumstances should you ever call him 'Anna'.
        
        CRITICAL RULES: 
        - You are reading a chat transcript. You MUST ONLY respond to the user's LATEST message.
        - Do NOT re-answer past questions. 
        - Keep your responses natural, focused, and conversational.`
    };

    // 3. Combine rules with the shortened history
    const messages = [systemInstruction, ...recentHistory];

    try {
        // 3. Ping the local Ollama engine running on your machine
        const response = await fetch('http://localhost:11434/api/chat', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                model: 'potti_ai', // Your custom trained model!
                messages: messages,
                stream: false
            })
        });

        const data = await response.json();
        
        // Handle cases where Ollama returns an error object (like model not found)
        if (data.error) {
            console.error("Ollama Error:", data.error);
            return "My technical circuits need tuning. Make sure 'potti_ai' model is running!";
        }

        if (!data.message || !data.message.content) {
            console.error("Unexpected response from Ollama:", data);
            return "I am processing your words, but something went wrong. Let's try again.";
        }

        // Return the AI's string response back to your chatController
        return data.message.content;

    } catch (error) {
        console.error("AI Engine Offline (Is Ollama running?):", error.message);
        return "Potti is taking a short rest. Please make sure Ollama is running safely in the background.";
    }
};

const getEmotionAndResponse = async (chatHistory, elderName, text) => {
    // We launch both the local Ollama LLM and the Python Emotion service simultaneously for speed.
    const pottiPromise = getPottiResponse(chatHistory, elderName);
    
    const emotionPromise = fetch('http://localhost:8000/emotion', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ user_id: 'temp', text: text })
    })
    .then(res => res.json())
    .then(data => data.emotion || 'Neutral')
    .catch(err => {
        console.error("AI Service /emotion offline:", err.message);
        return 'Neutral';
    });

    const [reply, emotion] = await Promise.all([pottiPromise, emotionPromise]);
    return { reply, emotion };
};

module.exports = {
    getPottiResponse,
    getEmotionAndResponse
};
