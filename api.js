import express from 'express';
import cors from 'cors';
import { spawn, execSync } from 'child_process';
import dotenv from 'dotenv';

// Load environment variables
dotenv.config();

// Initialize Express app
const app = express();
const PORT = process.env.PORT || 3000;

// Add Dasha account with API key at startup
function setupDashaAccount() {
  try {
    const apiKey = process.env.DASHA_API_KEY;
    if (!apiKey) {
      console.error('DASHA_API_KEY not found in environment variables');
      return false;
    }
    
    // Find the dasha executable path
    const dashaBinPath = process.env.DASHA_PATH || '/usr/local/bin/dasha';
    
    console.log('Setting up Dasha account with API key...');
    console.log(`Using Dasha executable at: ${dashaBinPath}`);
    
    try {
      // Check if dasha is accessible
      execSync(`which dasha`, { stdio: 'pipe' });
      
      // Add the account (may give warning if already exists)
      execSync(`dasha account add --api-key ${apiKey}`, { stdio: 'inherit' });
      
      // Explicitly select the "default" account
      console.log('Setting "default" as the current account...');
      execSync(`dasha account use default`, { stdio: 'inherit' });
      
      // Verify current account
      const currentAccount = execSync('dasha account show', { encoding: 'utf8' });
      console.log('Current account:', currentAccount.trim());
    } catch (e) {
      console.log('Dasha command not found in PATH, trying with npm...');
      // Alternative: run through npx
      execSync(`npx @dasha/cli account add --api-key ${apiKey}`, { stdio: 'inherit' });
      execSync(`npx @dasha/cli account use default`, { stdio: 'inherit' });
    }
    
    console.log('Dasha account setup completed successfully');
    return true;
  } catch (error) {
    console.error('Failed to add Dasha account:', error);
    console.log('Try installing Dasha CLI globally: npm install -g @dasha/cli');
    return false;
  }
}

// Initialize authentication before setting up routes
const dashaReady = setupDashaAccount();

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
    if (!dashaReady) {
      return res.status(500).json({
        success: false,
        error: 'Dasha authentication not configured'
      });
    }
    
    const { phone, data } = req.body;
    
    if (!phone) {
      return res.status(400).json({ 
        success: false, 
        error: 'Phone number is required' 
      });
    }
    
    console.log(`Received request to call ${phone} with data:`, data);
    
    // Execute index.js with the phone number as an argument
    const childProcess = spawn('node', ['index.js', phone, data]);
    
    // Log output from the child process
    childProcess.stdout.on('data', (data) => {console.log(`index.js output: ${data}`);});   
    childProcess.stderr.on('data', (data) => {console.error(`index.js error: ${data}`);});
    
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

