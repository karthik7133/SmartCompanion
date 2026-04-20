import re
import torch
from transformers import pipeline

# Load high-fidelity emotion detection model (7-class classification)
try:
    device_id = 0 if torch.cuda.is_available() else -1
    classifier = pipeline(
        "text-classification",
        model="j-hartmann/emotion-english-distilroberta-base",
        top_k=1,
        device=device_id
    )
    device_name = "GPU" if device_id == 0 else "CPU"
    print(f"AI Service: Emotion classification model loaded successfully on {device_name}.")
except Exception as e:
    print(f"AI Service Error: Failed to load Transformer model: {e}")
    classifier = None

# --- Keyword Boost Layer ---
# Catches colloquial, mixed-language, and shorthand emotion words
# that confuse the transformer model. Checked BEFORE neural inference.
KEYWORD_MAP = {
    'Sad': [
        'sad', 'sadness', 'upset', 'cry', 'crying', 'tears', 'depressed',
        'depression', 'unhappy', 'miserable', 'miss', 'missing', 'lonely',
        'alone', 'grief', 'grieve', 'hurt', 'broken', 'pain', 'sorrow',
        'hopeless', 'worthless', 'helpless', 'lost', 'empty', 'numb',
        # colloquial / transliterated
        'dukha', 'dukh', 'rona', 'ro', 'udaas', 'bechaini',
    ],
    'Happy': [
        'happy', 'happiness', 'joy', 'joyful', 'excited', 'great', 'wonderful',
        'fantastic', 'amazing', 'love', 'loving', 'blessed', 'cheerful',
        'delighted', 'thrilled', 'grateful', 'thankful', 'smile', 'laugh',
        # colloquial
        'khushi', 'anand', 'mast', 'badhiya',
    ],
    'Stressed': [
        'stress', 'stressed', 'anxiety', 'anxious', 'worried', 'worry',
        'nervous', 'panic', 'scared', 'fear', 'afraid', 'angry', 'anger',
        'frustrated', 'frustrating', 'overwhelmed', 'exhausted', 'tired',
        'pressure', 'tension',
        # colloquial
        'tension', 'takleef', 'pareshaan',
    ],
    'Emergency': [
        'help', 'emergency', 'fallen', 'fall', 'chest pain', 'breathe',
        'breathing', 'heart', 'faint', 'fainted', 'unconscious', 'ambulance',
        'hospital', 'doctor', 'call 911', 'call 112',
    ],
}

def _keyword_detect(text: str):
    """
    Fast regex-based keyword scan. Returns emotion label if a keyword is found,
    otherwise returns None to let the neural model decide.
    """
    text_lower = text.lower()
    # Check in priority order: Emergency > Stressed > Sad > Happy
    for emotion in ['Emergency', 'Stressed', 'Sad', 'Happy']:
        for kw in KEYWORD_MAP[emotion]:
            # Word-boundary match to avoid false positives (e.g. 'miserable' ≠ 'miss')
            if re.search(r'\b' + re.escape(kw) + r'\b', text_lower):
                print(f"AI Service: Keyword '{kw}' matched → {emotion}")
                return emotion
    return None


def detect_emotion(text: str) -> str:
    """
    Two-stage emotion detection:
    1. Keyword boost layer (catches colloquial/mixed-language input)
    2. DistilRoBERTa neural model (for nuanced text)
    """
    # Stage 1: keyword check
    keyword_result = _keyword_detect(text)
    if keyword_result:
        return keyword_result

    # Stage 2: neural inference
    if not classifier:
        return "Neutral"

    try:
        results = classifier(text)
        raw_label = results[0][0]['label'].lower()
        score = results[0][0]['score']

        print(f"AI Service: Neural model → label={raw_label}, score={score:.2f}")

        mapping = {
            'joy': 'Happy',
            'love': 'Happy',
            'sadness': 'Sad',
            'anger': 'Stressed',
            'fear': 'Stressed',
            'surprise': 'Neutral',
            'neutral': 'Neutral',
        }

        # Only trust neural result if confidence is reasonable (> 0.4)
        if score < 0.4:
            print("AI Service: Low confidence, defaulting to Neutral")
            return "Neutral"

        return mapping.get(raw_label, 'Neutral')

    except Exception as e:
        print(f"AI Service: Inference error: {e}")
        return "Neutral"
