const express = require('express');
const cors = require('cors');
const http = require('http'); // Required for Socket.io
require('dotenv').config();

const connectDB = require('./config/db');
require('./config/firebase'); // Initializes firebase admin
const { initSocket } = require('./sockets/socketManager');

const authRoutes = require('./routes/authRoutes');
const chatRoutes = require('./routes/chatRoutes');
const familyRoutes = require('./routes/familyRoutes');
const emotionRoutes = require('./routes/emotionRoutes');

const app = express();
const server = http.createServer(app); // Create HTTP server

// Middleware
app.use(cors({
    origin: '*', // Allow all for local testing
    methods: ['GET', 'POST', 'PUT', 'DELETE'],
    allowedHeaders: ['Content-Type', 'Authorization']
}));
app.use(express.json());

// Initialize Socket.io
initSocket(server);

// Database Connection
connectDB();

// Routes
app.use('/api/auth', authRoutes);
app.use('/api/chat', chatRoutes);
app.use('/api/family', familyRoutes);
app.use('/api/emotions', emotionRoutes);

// Health Check
app.get('/health', (req, res) => {
    res.status(200).json({ status: 'OK', message: 'Main Backend API is running' });
});

const PORT = process.env.PORT || 3000;
server.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
});
