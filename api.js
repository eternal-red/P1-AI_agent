import express from 'express';
import cors from 'cors';
import { spawn } from 'child_process';

// Initialize Express app
const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
app.use(cors());
app.use(express.json());

// Default route
app.get('/', (req, res) => {
  res.send('Dasha Agent API is running');
});

// Agent route - handles POST requests with phone and data
app.post('/agent', async (req, res) => {
  try {
    const { phone, data } = req.body;
    
    if (!phone) {
      return res.status(400).json({ 
        success: false, 
        error: 'Phone number is required' 
      });
    }
    
    console.log(`Received request to call ${phone} with data:`, data);
    
    // Execute index.js with the phone number as an argument
    const childProcess = spawn('node', ['index.js', phone]);
    
    // Log output from the child process
    childProcess.stdout.on('data', (data) => {
      console.log(`index.js output: ${data}`);
    });
    
    childProcess.stderr.on('data', (data) => {
      console.error(`index.js error: ${data}`);
    });
    
    // Return immediate success response
    return res.json({
      success: true,
      message: `Call initiated to ${phone}`
    });
    
  } catch (error) {
    console.error('Error processing request:', error);
    return res.status(500).json({ 
      success: false, 
      error: error.message || 'Failed to process request'
    });
  }
});

// Start the server
app.listen(PORT, () => {
  console.log(`API server running on port ${PORT}`);
});

