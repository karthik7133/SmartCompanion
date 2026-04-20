import re

def clean_text(text: str) -> str:
    """
    Basic text cleaning for NLP tasks.
    """
    if not text:
        return ""
    
    # Remove extra whitespaces
    text = re.sub(r'\s+', ' ', text).strip()
    
    # You could add more steps here like removing special characters
    # or handling specific contractions if needed for your model.
    
    return text
