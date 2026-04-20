from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from app.services import emotion_service, chatbot_service

router = APIRouter()

class AnalysisRequest(BaseModel):
    text: str

class AnalysisResponse(BaseModel):
    emotion: str
    reply: str

@router.post("/analyze", response_model=AnalysisResponse)
async def analyze_text(request: AnalysisRequest):
    try:
        if not request.text:
            raise HTTPException(status_code=400, detail="Text is required")
        
        # 1. Detect emotion
        emotion = emotion_service.detect_emotion(request.text)
        
        # 2. Generate empathetic reply
        reply = chatbot_service.generate_reply(request.text, emotion)
        
        return AnalysisResponse(emotion=emotion, reply=reply)
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
