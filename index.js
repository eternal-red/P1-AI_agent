import * as dasha from "@dasha.ai/sdk"; // Import the Dasha SDK
import { getAvailableTimes, bookTime } from './cal.js'; //imports cal functions
const main = async () => {
  const args = process.argv.slice(2);
  const app = await dasha.deploy("./app");  // Deploy the Dasha application from the specified path

  //! define external apis here
  // function to get avaliable times of user between today and 7 days later
  app.setExternal("getVariables", async (args, conv) => {
    if (args.var_type=="name"){
      return caller_name; 
    }
    else if (args.var_type == "phone"){
      return caller_number; 
    }
    else return "not a variable";
  });
  app.setExternal("getAvailableTimes", async (args, conv) => {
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

      return { times: timesList || "No available times found." };
    } catch (err) {
      console.error("Error fetching times:", err);
      return { times: "Error fetching available times." };
    }
  });
  // function that actually books a meeting
  app.setExternal("scheduleMeeting", async (args, conv) => {
    // Use attendee info from arguments without default fallbacks
    const attendee = {
      name: args.name,
      email: args.email,
      phoneNumber: conv.phone,
      timeZone: "America/New_York" // Still keeping this as it's a required parameter
    };

    // Use the format to determine location type
    const location = { 
      type: args.format === "email" ? "google_meet" : "phone" 
    };
    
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
  //! end of external apis

  try{
    await app.start({ concurrency: 1 });  // Start the app with a concurrency of 1 (one conversation at a time)
    const conv = app.createConversation({ endpoint: process.sandbox.endpoint });  // Create a new conversation with the specified endpoint
    const result = await conv.execute();
    console.log(result.output);
    await app.stop();
    app.dispose();
  }
  catch(e) { throw e; }
}

main().catch(e=>console.log(e));
