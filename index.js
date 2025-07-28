import * as dasha from "@dasha.ai/sdk"; // Import the Dasha SDK 
import { getAvailableTimes, bookTime } from './cal.js'; //imports cal functions
import { formatPhoneNumber } from './functions.js'; // Import the phone formatting function

const main = async () => {
  // Get the phone number from command line arguments if provided
  const args = process.argv.slice(2);
  const rawPhoneNumber = args[0];
  const phoneNumber = rawPhoneNumber ? formatPhoneNumber(rawPhoneNumber) : null;
  console.log(`Processing phone number: ${rawPhoneNumber} → ${phoneNumber}`);
  
  // Parse the JSON data from the command line
  let ProspectData = {"name":"Allen","company":"Tristar"}; //default
  if (args[1]) {
    try {
      ProspectData = JSON.parse(args[1]);
      console.log(`Parsed prospect data: ${JSON.stringify(ProspectData)}`);
    } catch (e) {
      console.error("Failed to parse prospect data:", e);
    }
  }
  
  const app = await dasha.deploy("./app");
  
  //! define external apis here
  app.setExternal("getVariables", async (args, conv) => {
    // Your existing implementation
    if (args.var_type=="name") {
      return caller_name; 
    } else if (args.var_type == "phone") {
      return conv.phone || ""; 
    } else return "not a variable";
  });
  
  app.setExternal("getAvailableTimes", async (args, conv) => {
    // Your exit = n// Your exit 
    const start = new Date(); 
    const end = new Date();
    end.setDate(start.getDate() + 7);
    const startDate = start.toISOString();
    const endDate = end.toISOString();
    try {
      const data = await getAvailableTimes(startDate, endDate);
      
      // Create a cleaner format with just the dates and times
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

      return timesList || "No available times found." ;
    } catch (err) {
      console.error("Error fetching times:", err);
      return { times: "Error fetching available times." };
    }
  });
  
  app.setExternal("scheduleMeeting", async (args, conv) => {
    // Your existing implementation for scheduling
    const attendee = {
      name: "Yuri",
      email: "yurixu@cmu.edu",
      phoneNumber: conv.phone || "",
      timeZone: args.timeZone || "America/New_York"
    };

    // Use the format to determine location type
    const location = args.location || "phone";
    
    const startTime = "2025-07-29T15:00:00.000Z";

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
  //! end of external apis

  await app.start({ concurrency: 1 });
  
  try {
    //! Adding all variables to conversation
    // Create conversation config based on whether we have a phone number
    const conversationConfig = phoneNumber
      ? { endpoint: `sip:${phoneNumber}@p1-agent-001.pstn.twilio.com` } // CLI mode with phone number
      : { endpoint: process.sandbox.endpoint }; // Playground mode
    console.log(`Creating conversation with endpoint: ${conversationConfig.endpoint}`);
    console.log(`Prospect Data: ${JSON.stringify(ProspectData)}`);
    conversationConfig.prospect_name = ProspectData.name;
    conversationConfig.prospect_company = ProspectData.company;
    const start= new Date(); 
    conversationConfig.today = start.toISOString();
    // Create and execute the conversation
    const conv = app.createConversation(conversationConfig);
    const result = await conv.execute();
    console.log(result.output);
  } catch(e) {
    console.error("Error executing conversation:", e);
  } finally {
    await app.stop();
    app.dispose();
  }
};

main().catch(e => console.log(e));
