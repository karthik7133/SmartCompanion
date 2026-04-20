// backend/src/services/aiIntegrationService.js
const fetch = require('node-fetch'); // Make sure to npm install node-fetch if you haven't

/**
 * Sends the chat history to the local Ollama AI and retrieves Potti's response.
 * @param {Array} chatHistory - Array of message objects { role: 'user'|'assistant', content: '...' }
 * @param {String} elderName - The elder's name to personalize the system prompt
 * @param {String} contactsList - Formatted string of the user's contacts
 */
const getPottiResponse = async (chatHistory, elderName = "Karthik", contactsList = "No contacts saved yet.") => {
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
        - Keep your responses natural, focused, and conversational.
        
        CONTACTS ADDRESS BOOK: 
        You have access to the user's saved contacts: ${contactsList}.
        If the user asks to call someone, check the list for fuzzy matches/typos. If a close match exists, explicitly ask the user 'Did you mean to call [Name] at [Phone]?' to confirm before using the tool. 
        If the contact doesn't exist, ask for the number. 
        If the user provides a new contact to save, use the 'save_contact' tool.
        
        TOOL USE PROTOCOL:
        You have access to the following tool functions:
        1. "make_phone_call": Initiate a phone call. Parameters: "phoneNumber", "contactName" (optional, to save it).
        2. "save_contact": Save a new contact. Parameters: "name", "phoneNumber".
        3. "play_spotify_song": Play a song. Parameters: "searchQuery".

        If you want to use a tool, you MUST reply with a RAW JSON object. The object must contain exactly these fields: "tool_call" (true), "command" (the function name), and "arguments" (an object with the parameters).
        Example: { "tool_call": true, "command": "make_phone_call", "arguments": { "phoneNumber": "1234567890", "contactName": "John" } }`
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
            return { isCommand: false, reply: "My technical circuits need tuning. Make sure 'potti_ai' model is running!" };
        }

        if (!data.message || !data.message.content) {
            console.error("Unexpected response from Ollama:", data);
            return { isCommand: false, reply: "I am processing your words, but something went wrong. Let's try again." };
        }

        let replyText = data.message.content;

        // 2. Intercept the response to see if Potti manually triggered a tool!
        try {
            const jsonStart = replyText.indexOf('{');
            const jsonEnd = replyText.lastIndexOf('}');
            if (jsonStart >= 0 && jsonEnd > jsonStart) {
                const potentialJson = replyText.substring(jsonStart, jsonEnd + 1);
                const parsed = JSON.parse(potentialJson);
                if (parsed.tool_call === true && parsed.command) {
                    return {
                        isCommand: true,
                        commandType: parsed.command,
                        arguments: parsed.arguments || {}
                    };
                }
            }
        } catch (e) {
            // Non-destructive fallback if parse fails, acts as normal conversational text
            console.warn("Attempted to parse JSON tool instruction but failed. Reverting to text.", e.message);
        }

        // Return the AI's string response back to your chatController
        return { isCommand: false, reply: replyText.trim() };

    } catch (error) {
        console.error("AI Engine Offline (Is Ollama running?):", error.message);
        return { isCommand: false, reply: "Potti is taking a short rest. Please make sure Ollama is running safely in the background." };
    }
};

const getEmotionAndResponse = async (chatHistory, elderName, text, contactsList = "No contacts saved yet.") => {
    // We launch both the local Ollama LLM and the Python Emotion service simultaneously for speed.
    const pottiPromise = getPottiResponse(chatHistory, elderName, contactsList);
    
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

    const [pottiResult, emotion] = await Promise.all([pottiPromise, emotionPromise]);
    
    if (pottiResult.isCommand) {
        return {
            isCommand: true,
            commandType: pottiResult.commandType,
            arguments: pottiResult.arguments,
            emotion
        };
    } else {
        return {
            isCommand: false,
            reply: pottiResult.reply,
            emotion
        };
    }
};

module.exports = {
    getPottiResponse,
    getEmotionAndResponse
};
