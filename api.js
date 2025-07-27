import express from 'express';
import cors from 'cors';
import * as dasha from "@dasha.ai/sdk";
import { getAvailableTimes, bookTime } from './cal.js';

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
    
    // Initialize variables from data payload
    const caller_name = data?.name || "unknown";
    const company_name = data?.company || "unknown";
    
    // Deploy the Dasha app
    const dashaApp = await dasha.deploy("./app");
    
    // Set up external APIs
    dashaApp.setExternal("getVariables", async (args, conv) => {
      if (args.var_type == "name") {
        return caller_name;
      } else if (args.var_type == "company") {
        return company_name;
      } else if (args.var_type == "phone") {
        return conv.phone || phone;
      } else return "not a variable";
    });
    
    // Copy the existing external API implementations
    dashaApp.setExternal("getAvailableTimes", async (args, conv) => {
      const start = new Date();
      const end = new Date();
      end.setDate(start.getDate() + 7);
      const startDate = start.toISOString();
      const endDate = end.toISOString();
      
      try {
        const data = await getAvailableTimes(startDate, endDate);
        
        const timesList = Object.entries(data.data)
          .map(([date, slots]) => {
            const dayName = new Date(date).toLocaleDateString('en-US', { weekday: 'long' });
            const formatted = slots.map(slot => 
              new Date(slot.start).toLocaleTimeString('en-US', { 
                hour: 'numeric', 
                minute: '2-digit',
                hour12: true 
              })
            ).join(", ");
            return `${dayName}, ${date}: ${formatted}`;
          })
          .join("\n");

        return timesList || "No available times found.";
      } catch (err) {
        console.error("Error fetching times:", err);
        return "Error fetching available times.";
      }
    });
    
    dashaApp.setExternal("scheduleMeeting", async (args, conv) => {
      const attendee = {
        name: args.name,
        email: args.email,
        phoneNumber: conv.phone || phone,
        timeZone: args.timeZone || "America/New_York"
      };

      const location = args.location || "phone";
      const startTime = args.startTime;

      try {
        const result = await bookTime(startTime, attendee, location);
        return { 
          output: `Success! Meeting scheduled with ${attendee.name} at ${attendee.email}`,
          booking_id: result.uid || "unknown"
        };
      } catch (err) {
        console.error("Booking failed:", err);
        return { output: "Failed to schedule meeting." };
      }
    });
    
    // Start the Dasha app
    await dashaApp.start({ concurrency: 1 });
    
    // Create the conversation
    const conversationConfig = { 
      endpoint: phone,
      phone: phone
    };
    
    console.log(`Creating conversation with endpoint: ${conversationConfig.endpoint}`);
    
    // Execute the conversation
    const conv = dashaApp.createConversation(conversationConfig);
    
    // Execute asynchronously so we can respond to the API request immediately
    conv.execute()
      .then(result => {
        console.log(`Call completed with result:`, result.output);
      })
      .catch(err => {
        console.error(`Call failed:`, err);
      })
      .finally(() => {
        // Clean up
        dashaApp.stop().then(() => dashaApp.dispose());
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

