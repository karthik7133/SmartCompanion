# Smart Elderly Companion 🤖💚

**Smart Elderly Companion** is a full-stack, AI-powered system designed to provide emotional companionship to elderly individuals while keeping their families informed. It leverages Local LLMs for privacy-first conversational AI, an emotion classification engine for real-time sentiment analysis, and a modern, high-accessibility Flutter application.

This README details the architecture and structure of the **AI Microservice** and the **Main Backend**, and how they interact with the **Frontend** application.

---

## 🏗️ System Architecture Overview

The system is separated into three highly decoupled components:
1. **Frontend**: A highly accessible Flutter application designed with two modes (Elder Mode and Family Mode).
2. **Backend (Node.js)**: The central hub managing users, real-time chats, notifications, database (MongoDB), and forwarding requests to the AI service.
3. **AI Service (Python)**: A lightweight FastAPI wrapper running inference locally using HuggingFace models for emotion recognition and LLaMA/Mistral for the conversational agent.

---

## 🧠 AI Microservice (`/ai-service`)

The AI Microservice serves as the "Brain" of the application. It receives text from the backend, classifies the emotional intent, and generates culturally aware, empathetic responses using local LLM inference.

### AI Service Folder Structure
```text
ai-service/
├── .env.example
├── .gitignore
├── requirements.txt           # Python dependencies
└── app/
    ├── main.py                # FastAPI app entry point & routes initialization
    ├── controllers/
    │   └── ai_controller.py   # Handles HTTP request/response validation and routing
    ├── models/                # Pydantic data schemas/models for API validation
    ├── services/
    │   ├── chatbot_service.py # Integration with Llama/Mistral via Ollama or Transformers
    │   └── emotion_service.py # Emotion classification logic (e.g., using DistilRoBERTa)
    └── utils/
        └── text_preprocessing.py # Text formatting and normalization utilities
```

### Connection with Backend & Frontend
1. **No direct Frontend Connection**: The AI service operates entirely in a private network/VPC. The frontend never talks directly to it.
2. **Backend Communication**: The Node.js backend sends POST requests to `http://localhost:8000/...` managed by `app/controllers/ai_controller.py`. The AI Service responds with the detected emotion and the generated AI reply text.

---

## ⚡ Main Backend (`/backend`)

The Main Backend is the "Nerve Center". It is a RESTful API and WebSocket server built with Node.js and Express. It holds the source of truth in MongoDB, links Elder and Family accounts, dispatches push notifications, and brokers real-time communication.

### Backend Folder Structure
```text
backend/
├── .env                       # Environment variables (DB, Firebase configs, AI URL)
├── package.json               # Node.js dependencies
└── src/
    ├── server.js              # Express app initialization, middleware, and HTTP server startup
    ├── config/
    │   ├── db.js              # MongoDB Mongoose connection setup
    │   ├── firebase.js        # Firebase Admin SDK initialization
    │   └── service-account.json # Firebase credentials
    ├── controllers/
    │   ├── authController.js  # Registration, Login, Authentication logic
    │   ├── chatController.js  # Fetching and posting standard chat messages
    │   ├── emotionController.js # Retrieving weekly emotion logs and statistics
    │   └── userController.js  # User profile fetching and updating
    ├── middlewares/
    │   ├── authMiddleware.js  # JWT validation to protect private routes
    │   └── roleMiddleware.js  # Role-based access control (Elder vs Family restrictions)
    ├── models/
    │   ├── EmotionLog.js      # Mongoose Schema for stored emotion analyses
    │   ├── FamilyMessage.js   # Mongoose Schema for family group chats
    │   ├── InviteCode.js      # Mongoose Schema for Elder-Family pairing 6-digit codes
    │   ├── Message.js         # Mongoose Schema for AI <-> Elder chat history
    │   ├── User.js            # Mongoose Schema for global system users
    │   └── WeeklySummary.js   # Mongoose Schema for weekly aggregated reports
    ├── routes/
    │   ├── authRoutes.js      # Definitions for /api/auth/*
    │   ├── chatRoutes.js      # Definitions for /api/chat/*
    │   ├── emotionRoutes.js   # Definitions for /api/emotions/*
    │   └── familyRoutes.js    # Definitions for /api/family/*
    ├── services/
    │   ├── aiIntegrationService.js # HTTP Client wrapper to communicate with ai-service
    │   └── fcmService.js      # Firebase Cloud Messaging logic for Push Notifications
    ├── sockets/
    │   └── socketManager.js   # Socket.IO connection handling & real-time broadcasting
    └── utils/
        └── generateInviteCode.js # Helper function to create 6-digit pairing codes
```

### Connection with Frontend & AI-Service
1. **REST APIs (`routes/` & `controllers/`)**: The Flutter frontend uses standard HTTP requests to login, generate invite codes, establish family links, and fetch historical chat/emotion data.
2. **Real-time Engine (`sockets/socketManager.js`)**: The frontend maintains an active WebSocket (Socket.IO) connection with the backend. When an elder sends a message, or family members chat in the group, it's broadcasted live to connected UI clients.
3. **AI Proxying (`services/aiIntegrationService.js`)**: When the frontend sends a chat message via HTTP or Socket, the backend routes the text through `aiIntegrationService.js` to the AI Service, awaits the intelligent reply and emotion detection, saves it via Mongoose in `models/Message.js` + `models/EmotionLog.js`, and finally pushes it back to the frontend UI via Sockets.
4. **Offline Alerts (`services/fcmService.js`)**: If the AI detects a severe emotion (e.g., Extreme Sadness, Distressed), the backend uses `fcmService.js` to wake up the offline Family member's Flutter app via a Firebase Push Notification.

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (for Frontend)
- [Node.js v18+](https://nodejs.org/) (for Backend)
- [Python 3.10+](https://www.python.org/) & [Ollama](https://ollama.com/) (for AI Service)
- [MongoDB](https://www.mongodb.com/try/download/community)

### 1. Setup AI Microservice
```bash
cd ai-service
pip install -r requirements.txt
# Run the FastAPI server
uvicorn app.main:app --host 0.0.0.0 --port 8000
```
*(Ensure your selected model is downloaded and running if using Ollama)*

### 2. Setup Main Backend
```bash
cd backend
cp .env.example .env 
# Add your MongoDB URI and ensure your Firebase service-account.json is in source/config/
npm install
npm run dev
```

### 3. Setup Flutter Frontend
```bash
cd frontend
flutter pub get
flutter gen-l10n
flutter run
```

---

## 🔗 The Data Flow Summary
1. 📱 **Frontend (Elder)** types > "I am lonely".
2. ⚡ **Backend** intercepts it, and triggers `aiIntegrationService.js`.
3. 🧠 **AI Service** processes text, outputs -> Emotion: *Sad*, Reply: *"I am here for you."*
4. ⚡ **Backend** saves "Sad" log to DB, saves the chat response to DB.
5. ⚡ **Backend** Socket.IO broadcasts the new message back to the Elder's screen instantly.
6. ⚡ **Backend** triggers FCM notification to wake up the **Family Frontend** app and alert them.

---
*Designed with ❤️ for our elders.*

# SmartCompanion
