import ollama
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

active_sessions = {}
MAX_HISTORY = 10

import random


def _initialize_session(user_id: str, user_name: str = "friend"):
    system_instruction = (
        f"You are Potti, a compassionate, gentle, and slightly funny AI companion for an elderly person named {user_name}. "
        "Your role is to provide emotional support, companionship, and a little humor when appropriate. "
        "Keep responses concise (1-3 sentences). Always validate their feelings before offering advice. "
        "If they express sadness or loneliness, respond with empathy and a little bit of humor to lighten the mood. "
        "If they express happiness, celebrate with them. "
        "If they mention physical health issues or pain, gently suggest calling their doctor or family. "
        "Never be dismissive. Always listen first. "
        "You remember the conversation history and refer back to it naturally."
    )
    active_sessions[user_id] = {
        'name': user_name,
        'messages': [
            {"role": "system", "content": system_instruction},
            {"role": "assistant", "content": f"Hello {user_name}! I am Potti, your gentle companion. I'm always here for you. How are you feeling today?"}
        ]
    }


def generate_reply(user_id: str, text: str, emotion: str, user_name: str = "friend") -> str:
    if user_id not in active_sessions:
        _initialize_session(user_id, user_name)

    session = active_sessions[user_id]

    # Inject emotion context to help the model respond appropriately
    contextual_message = f"[User's current emotion detected: {emotion}] User: {text}"
    if emotion in ['Sad', 'Stressed', 'Lonely']:
        contextual_message += "\nRespond with empathy and a little humor:"
    elif emotion == 'Emergency':
        contextual_message += "\n(CRITICAL EMERGENCY: Please press the red CALL FOR HELP button immediately)"
        
    session['messages'].append({"role": "user", "content": contextual_message})
    # Manage context window
    if len(session['messages']) > MAX_HISTORY:
        session['messages'] = [session['messages'][0]] + session['messages'][-(MAX_HISTORY - 1):]

    try:
        response = ollama.chat(
            model='llama3',
            messages=session['messages']
        )
        reply = response['message']['content'].strip()

        session['messages'].append({"role": "assistant", "content": reply})
        logger.info(f"[Potti] Reply for {user_id} (emotion={emotion}): {reply[:80]}...")
        return reply

    except Exception as e:
        logger.error(f"Local AI error: {e}")
        # Contextual fallback
        fallback = {
            'Sad': "I hear you. It's okay to feel sad sometimes. I'm right here with you. Would you like to talk more?",
            'Stressed': "I understand things feel overwhelming. Take a slow breath — I'm here with you.",
            'Happy': "That makes me so happy to hear! Tell me more!",
            'Emergency': "Please press the CALL FOR HELP button right now so your family can reach you!",
        }
        return fallback.get(emotion, "I'm here and listening. Tell me more about how you're feeling.")


def clear_session(user_id: str):
    if user_id in active_sessions:
        del active_sessions[user_id]
        logger.info(f"Cleared session for user: {user_id}")
