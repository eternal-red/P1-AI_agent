// Imports default features
//import "./hello.dsl";
import "./conversation_analyzer.dsl";
import "./prompts.dsl";
import "./prompts2.dsl";
import "./voicemail.dsl";
import "./interruptions.dsl";
import "./types.dsl";
import "commonReactions/all.dsl";

//! global variables
context {
    // variables for speech and llm parameters
    isLabellingEnabled: boolean = true;
    isFastVmDetectionEnabled: boolean = false;
    isTalkFirstEnabled: boolean = true;
    defVADPauseLength: number = 0.8;
    // fillerStartDelay: $isFirstTurn ? 10.0 : 1.0
    input endpoint: string = "";
    top_p: number = 0.1;
    input openAiApiKey: string? = null;
    //starting and ending convo
    finished: boolean = false;
    isFirstTurn: boolean = true;
    dialogueTimer: string = "";
    maxDialogueDuration: number = 5*60*1000;
    
    // Global Variables (don't make null possible types, messes up print statements)
    //variables about P1 company
    agent_name: string = "Eddie Dao";
    company: string = "PeregrineOne";
    // variables about prospect info
    //name: string = "unknown";
    //email: string = "unknown";
    //phoneNumber: string = "";
    format: string = "";

    // progression variables. (They mark how far along we are in the conversation and how we're expected to respond)
    first: boolean = true; // Used to determine if this is the first time the user is being asked for their information
    found_time: boolean = false; // Used to determine if the user has found a time
    scheduled: boolean = false; // Used to determine if the user has scheduled a meeting
    log_string: string = "";
    times: string = "";
    startTime: string = "";
    ticker: string = "1";
    state: string = "";
}
//!! external functions (just wrappers, see index.js for defenition)
external function getAvailableTimes(): string;
external function scheduleMeeting(name: string, email: string, format: string, startTime: string): string;
//! (start of) knowledge database of answereable questions
/**
*  Get information about the avalability of our sales agents
*  @param startDate the start of when the user wants to meet
*  @param endDate the end of when the user wants to meet
*  @returns list of available times in user's timezone
*/
function find_a_time(): string{
    return external getAvailableTimes();
}
/**
*  Get information about the pricing of the AI Leads Qualifier Product
*  @param question the prospective asked
*  @returns answer to their question
*/
function getProductPricing(question: string): string {
    if (question == "summary of pricing") return `we have three options to choose from. Tier 1, Tier2, and Tier3. Which one
    are you thinking of using?`;
    if (question == "detailed overview of pricing") return `We have three subscription tiers. At the first tier it costs $10
    per month for access to our leads database. You can get up to 25,000 contacts. If you want to configure an AI agent to
    qualify leads, it costs eight cents per minute.`;
    return `Hey! so I don't really know the details on that. However, I can connect you with one of our sales agent 
    that deso right now or you could schedule an appointment if that's easier.`;
}

/**
*  Get Information about the Company
*  @param question-type
*  @returns answer to question
*/
function getCompanyInfo(question: string): string {
    if (question == "location") return `The company is based in Pittsburgh. However, we are fully able to assist you digitally.
    We can handle conversation flow setups and trouble shoot any issues you have, as well as implement any new features you
    guys are looking at.`;
    if (question == "hours") return `We typically respond betwen 9-5 on weekdays. We respond to all requests quickly through email or by appointment. I can provide you our email or send you a link to schedule an appointment if you would like.`;
    return "I don't seem to know that, but I can connect you with someone that can. Would you like to speak to a sales rep?";
}

//! (end of) knowledge database of answereable questions

start node root 
{
    do {
        // setup any global variable and parameter variations here

        // setup phone call and it's parameters
        #trackEvent("Captured");
        #connectSafe($endpoint, options: { cache_tts_before_connect: "false", vad: "asap_v1" });
        #trackEvent("Connected");
        #log(#getConnectOptions());
        set $dialogueTimer = #startTimer($maxDialogueDuration);
        if (#getConnectOptions().options.sip_domain is null) digression disable hello;
        if ($isFastVmDetectionEnabled) goto vm;
        else if ($isTalkFirstEnabled) goto greeting;
        else wait *;
    }
    transitions {
        vm: goto vm;
        greeting: goto greeting;
        proceed: goto greeting on true;
    }
}

// say hello
node greeting {
  do {
    #log("the prospect name is: "+ $prospect_info.name);
    $.checkSmartInterruption();
    #sayText("Hey! " + $prospect_info.name + " it's " +$agent_info.name + " from " + $agent_info.company + " How are you doing today?",interruptible: true);
    wait *;
    }
    transitions {
        analyzeResponse: goto analyzeResponse on true;
    }
}

node analyzeResponse {
  do {
    #log("Analyzing prospect's response...");
    $.checkSmartInterruption();
    //! (start of) askGPT block
    var classificationPrompt = "You are a classifier. Classify the user's message. " +
    "If they asked how the assistant is doing, reply with: 'asked_about_ai'. " +
    "If they only answered how they are doing, reply with: 'answered_only'. " +
    "If it's something else, reply: 'other'. Do not say anything else.";
    var classification = #askGPT(
        classificationPrompt + " User said: " + #getMessageText(),
        gptOptions: $default_gptOptions
    ).responseText;
    #log(classification);
    //! (end of) askGPT block
    if (classification == "asked_about_ai") {
      #sayText("My day is good, thanks for asking.", interruptible: true);
      goto main;
    } else if (classification == "answered_only") {
      #sayText("Good to hear!", interruptible: true);
      goto main;
    } else {
      #sayText("Great!", interruptible: true);
      goto main;
    }
  }
  transitions {
    main: goto main_loop;
  }
}

//! script loop (main loop)
node main_loop
{
    do {
        #log("Started main node...");
        $convlog.push({role: "user", message: #getMessageText()});
        $.checkSmartInterruption();
        
        //! forcemove to meeting node
        var clientAgreePrompt = `You are a meeting intent classifier. 
        Determine if this user message is AGREEING to a meeting that was proposed earlier.
        Reply with "yes" if they're clearly agreeing to schedule/book a meeting, or "no" otherwise.
        Examples of agreement: "Yes, let's meet", "That works for me", "I'd like to schedule a time", etc.
        User message:` + #getMessageText();
        
        var clientAgreeing = #askGPT(clientAgreePrompt, gptOptions: $default_gptOptions).responseText;
        #log("Client agreement check: " + clientAgreeing);
        
        if (clientAgreeing.toLowerCase().indexOf("yes") != -1) {
            #log("Client agreed to meeting, transitioning to closing");
            set $state = "closing";
            goto closing;
        }
        
        //! (start of) script query
        // if script is not over if statement?
        var a = #answerWithGPT($script, interruptible: true, gptOptions: $default_gptOptions,
            sayOptions: $default_sayOptions);
        $convlog.push({role: "assistant", message: a.saidPhrase});

        // Check if agent response is proposing a meeting
        var scheduleCheckPrompt = `You are a message classifier. 
        Determine if this message is PROPOSING to schedule or book a meeting, or asking about availability.
        Reply with only "yes" if it's proposing a meeting or "no" if it's not.
        Message:` + a.saidPhrase;
        
        var isScheduling = #askGPT(scheduleCheckPrompt, gptOptions: $default_gptOptions).responseText;
        #log("Agent scheduling proposal check: " + isScheduling);
        
        if (isScheduling.toLowerCase().indexOf("yes") != -1) {
            #log("Detected scheduling intent in agent response, transitioning to closing");
            set $state = "closing";
            goto closing;
        }

        /**
        *  Enters branch if the LLM used a function
        *  Gets the Knowledge from KB and formulates an answer in context with it
        */
        if (a.functionCalled) {
          #log("KB was accessed. Generating contextual response...");
          var composedPrompt = "You are samantha, a friendly assistant at PeregrineOne an AI leads company." +
          "The user asked:" + #getMessageText() + 
          "and got the result:" + a.saidPhrase +
          "Now, use relevant parts from the results to create an answer to the user's question.";
          #log("after...");
          var refined = #answerWithGPT(composedPrompt, interruptible: true, gptOptions: $default_gptOptions);
          //wait
          #sayText("anyways", interruptible: true);
          //$convlog.push({role: "assistant", message: refined.saidPhrase});
          goto main_loop;
        }

        // interruption handling
        $.handleInterruption(a.interrupted);
        if ($isFirstTurn) set $isFirstTurn = false;
        wait *;
        
        //wrapping up whole conversation
        if ($finished) {
            $.onExit();
            #trackEvent("GPT", #getVisitCount("main_loop").toString());
            exit;
        }
    }
    transitions {
      closing: goto closing;
      self: goto main_loop on true;
      main_loop: goto main_loop;
      test_node: goto test_node;
    } 
}
node test_node {
  do {
    #log("got to test node");
    exit;
  }
  
}
//prospect interested in scheduling a meeting
node closing {
    do {
      #log("Started closing node...");
        $.checkSmartInterruption();
        //get avaliable times from calander (should run only once)
        if ($first == true){
          set $first=false;
          set $times = external getAvailableTimes();
        }
        //answer questions about meeting?
        if ($found_time == false){goto find_a_time;}
        if ($scheduled == false){goto get_info;}
        #sayText("Well, thanks for your time, I hope your call goes well! ... bye!", interruptible: true);
        exit;
        //wait so we dont hang up on them?
        exit;
    }
    transitions {
        find_a_time: goto find_a_time;
        get_info: goto getInfo;
        self: goto closing on true;
    }
}

//tries to find a time that works for both
node find_a_time {
    do {
      //wait then ask what time works? 
      #log("Started find_a_time node...");
      $.checkSmartInterruption();
      
      // Format the available times into ranges
      if ($first == true) {
        set $first = false;
        set $times = external getAvailableTimes();
        
        // Process time data into ranges using GPT
        var formatPrompt = $timeFormatPrompt + "Here are the client times: " + $times;        
        var formattedTimes = #askGPT(formatPrompt, gptOptions: $default_gptOptions).responseText;
        set $times = formattedTimes;
        //#log("Formatted times: " + $times);
      }
      
      // Create an enhanced time selection prompt
      set $timeFormatPrompt = $timePrompt + "the avaliable times are: " + $times;
      
      var a = #answerWithGPT($timePrompt, interruptible: true, gptOptions: $default_gptOptions,
          sayOptions: $default_sayOptions);
      
      #log("finished running find_a_time answergpt");
      
      // checking if booking is sucessful
      var classificationPrompt = `You are a classifier. Determine if this agent message confirms a meeting time has been successfully agreed upon. If so say "yes" otherwise say "no". Message: ` + a.saidPhrase;
      var classification = #askGPT(
          classificationPrompt,
          gptOptions: $default_gptOptions
      ).responseText;
      #log(classification);
      
      // actual check
      if (classification == "yes"){
        // Extract the agreed upon time
        var timeExtractionPrompt = `Extract the specific meeting time agreed upon in this conversation. 
        Return ONLY the date and time in ISO 8601 format (YYYY-MM-DDTHH:MM:00.000Z).
        Examples:
        - "Monday at 2pm" → 2025-07-21T14:00:00.000Z
        - "Next Thursday at 10:30" → 2025-07-24T10:30:00.000Z
        - "July 22nd at 3pm" → 2025-07-22T15:00:00.000Z
        
        DO NOT include any explanation, just the formatted datetime string.
        
        Message:` + a.saidPhrase;
        
        var extractedTime = #askGPT(timeExtractionPrompt, gptOptions: $default_gptOptions).responseText;
        set $startTime = extractedTime.trim();
        #log("Extracted meeting time: " + $startTime);
        
        goto sucessful;
      }
      $convlog.push({role: "assistant", message: a.saidPhrase});
      wait *;
    }
    transitions {
        retry: goto find_a_time on true; //ai is confused
        sucessful: goto getInfo; //we got a time that works for both the client and prospective
    }
    onexit {
        sucessful: do {
            set $found_time = true;
        }
    }
}

node getInfo {
  do {
    #log("Started getInfo node...");
    $.checkSmartInterruption();
    // Wait for the prospect's response
    #log("getting prospect info..."); 
    set $infoScript = $infoScript + "the client name is: " + $prospect_info.name + `if the name given is "unknown" then ignore it`;
    #answerWithGPT($infoScript, interruptible: true, gptOptions: $default_gptOptions,
      sayOptions: $default_sayOptions); 
    
    // Check for name in the user's message
    var nameExtractionPrompt = `
      You are a name extractor.
      If the following text contains a person's name, extract ONLY the name.
      If no name is found, respond with "NO_NAME_FOUND".
      Be precise and extract only the actual name, nothing else.
      Text:`+ #getMessageText();
    
    var new_name = #askGPT(nameExtractionPrompt, gptOptions: $default_gptOptions).responseText.trim();
    if (new_name != "NO_NAME_FOUND" ) {set $prospect_info.name = new_name;}
    #log("Name extraction result: " + new_name);
    // Check for email in the user's message
    var emailExtractionPrompt = `
      You are an email extractor.
      If the following text contains an email address, extract ONLY the email.
      If no email is found, respond with "NO_EMAIL_FOUND".
      Be precise and extract only the valid email address, nothing else.
      Text:` + #getMessageText();
    
    var new_email = #askGPT(emailExtractionPrompt, gptOptions: $default_gptOptions).responseText.trim();
    if (new_email != "NO_EMAIL_FOUND") {set $prospect_info.email = new_email;}
    #log("Email extraction result: " + new_email);
    if ($prospect_info.name != "unknown" && $prospect_info.email != "unknown"){
      //answerWithGPT confirm name
      external scheduleMeeting($prospect_info.name, $prospect_info.email, "email", $startTime);
      #sayText("great! I just sent you the email.", interruptible: true);
      goto sucessful;
    }

    wait *;
  }
  transitions {
      self: goto getInfo on true; //ai is confused
      sucessful: goto closing;
      failed: goto closing on #messageHasSentiment("negative"); //! don't redirect to closing
  }
  onexit {
      sucessful: do {
          set $scheduled = true;
      }
  }
}

global digression main_loop_dig
{
    conditions { on true tags: onclosed; }
    do {
        $.onExit();
        #trackEvent("GPT", #getVisitCount("main_loop").toString());
        #trackEvent("UserHangup");
        exit;
    }
}

digression wait_on_user 
{
  conditions{on #messageHasIntent("short_wait");}
  do {
    #sayText("that's fine, I'll wait",interruptible: true);
    set $state = "waiting";
    #waitForSpeech(10000);
    return;
  }
}

digression close {
  conditions{on #messageHasIntent("book_meeting") priority 1000;}
  do {
    #log("entered close digression");
    set $state = "closing";    
    goto closing;
  }
  transitions {closing: goto closing;}
}

digression dialogue_duration_time_exceeded
{
    conditions {
        on #isTimerExpired($dialogueTimer) tags: ontick;
    }
    do {
        set $status = "TimeOut";
        #log("DIALOGUE TIMER EXCEEDED");
        #trackEvent("DialogueTimerExceeded");
        exit;
    }
}
