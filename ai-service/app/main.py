from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from app.services.emotion_service import detect_emotion
from app.services.chatbot_service import generate_reply

app = FastAPI(title="Smart Elderly Companion AI Service")

# CORS configuration for cross-service communication
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

class MessageRequest(BaseModel):
    user_id: str
    text: str

@app.post("/analyze")
async def analyze_message(request: MessageRequest):
    """
    Analyzes user text for emotion and generates a stateful, empathetic response.
    """
    # 1. Detect emotion using the neural Transformer model
    emotion = detect_emotion(request.text)
    
    # 2. Generate context-aware reply using local Llama 3 and the user's conversational history
    reply = generate_reply(request.user_id, request.text, emotion)
    
    return {
        "emotion": emotion,
        "reply": reply
    }

@app.post("/emotion")
async def get_emotion_only(request: MessageRequest):
    """
    Returns only the emotion classification (fast, using DistilRoBERTa).
    """
    emotion = detect_emotion(request.text)
    return {"emotion": emotion}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
