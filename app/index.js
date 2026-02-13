const express = require('express');
const app = express();
const port = process.env.PORT || 80;

// Database configuration from environment variables (injected from Secrets Manager)
const dbConfig = {
  host: process.env.DATABASE_URL,
  username: process.env.DB_USERNAME,
  database: process.env.DB_NAME,
  port: process.env.DB_PORT
};

// Health check endpoint
app.get('/', (req, res) => {
  res.json({
    message: 'Hello World from ECS!',
    environment: process.env.ENVIRONMENT || 'unknown',
    timestamp: new Date().toISOString(),
    database: {
      connected: dbConfig.host ? true : false,
      host: dbConfig.host || 'not configured'
    }
  });
});

// Health check endpoint for ALB
app.get('/health', (req, res) => {
  res.status(200).json({ status: 'healthy' });
});

// Database info endpoint (for testing)
app.get('/db-info', (req, res) => {
  res.json({
    message: 'Database Configuration',
    host: dbConfig.host,
    database: dbConfig.database,
    port: dbConfig.port,
    username: dbConfig.username ? '***' : 'not set'
  });
});

app.listen(port, '0.0.0.0', () => {
  console.log(`Server running on port ${port}`);
  console.log(`Environment: ${process.env.ENVIRONMENT || 'unknown'}`);
  console.log(`Database: ${dbConfig.host || 'not configured'}`);
});

// Graceful shutdown
process.on('SIGTERM', () => {
  console.log('SIGTERM signal received: closing HTTP server');
  process.exit(0);
});

process.on('SIGINT', () => {
  console.log('SIGINT signal received: closing HTTP server');
  process.exit(0);
});
