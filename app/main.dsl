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

    // variables passed from index.js
    input endpoint: string;
    input prospect_name: string;
    input prospect_company: string;
    input today: string;

    top_p: number = 0.1;
    input openAiApiKey: string? = null;
    //starting and ending convo
    finished: string? = null;
    isFirstTurn: boolean = true;
    dialogueTimer: string = "";
    maxDialogueDuration: number = 5*60*1000;
    
    // Global Variables (don't make null possible types, messes up print statements)
    //variables about P1 company
   
    agent_name: string = "Samantha";
    company: string = "PeregrineOne";
    background: string = ""; 
    // variables about prospect info
    format: string = "";

    // progression variables. (They mark how far along we are in the conversation and how we're expected to respond)
    first: boolean = true; // Used to determine if this is the first time the user is being asked for their information
    found_time: boolean = false; // Used to determine if the user has found a time
    scheduled: boolean = false; // Used to determine if the user has scheduled a meeting
    log_string: string = "";
    times: string = "";
    startTime: string = "";
    ticker: string = "1";
    state: string = "opening";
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
function get_times(): string{
    var times = external getAvailableTimes();
    return times;
}

/**
*  Get information about the pricing of the AI Leads Qualifier Product
*  @param question the prospective asked
*  @returns answer to their question
*/
function getProductPricing(): string {
  var default_sayOptions: sayOptions = {
    interruptDelay: 0.3,     // Reduce from 2.0 to 0.3 seconds
    fillerTexts: ["um"],
    fillerSpeed: 1.0,
    fillerDelay: 2.0,
    fillerStartDelay: 1.0
  };

  var default_gptOptions: gptOptions = {
    model: "openai/gpt-4o-mini",
    openai_apikey: null,
    allow_function_name_in_response: false, // is this real or did vlad make this up?
    top_p: 0.1
  };
    var KB = "respond politely" + #getMessageText(); // + $product_KB + $KB_background
    #answerWithGPT(KB, interruptible: true, gptOptions: default_gptOptions,
            sayOptions: default_sayOptions); //should i pass it through 2 gpts?
    return "success";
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
        set $prospect_info.name = $prospect_name;
        set $prospect_info.company = $prospect_company;
        var vars_prompt = \
        "### Variables:" + \
        "prospectcompanyName: " + $prospect_info.company + \
        "prospectName: " + $prospect_info.name;
        set $background = vars_prompt + $background_novars;
        // setup phone call and it's parameters
        #trackEvent("Captured");
        #connectSafe($endpoint, options: { cache_tts_before_connect: "false", vad: "asap_v1", sip_fromUser: "+6155732530" });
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
    #log("the prospect name is: "+ $prospect_info.name + " and works at: " + $prospect_info.company);
    $.checkSmartInterruption();
    //! need to tune this 
    #waitForSpeech(1300);
    #sayText("Hey! " + $prospect_info.name + " it's " +$agent_info.name + " from " + $agent_info.company + " How are you doing today?",interruptible: true);
    wait *;
    }
    transitions {
        respond: goto to_script on true;
    }
}

// a response to prospect to bridge to the script
// tried (answerWithGPT) but having trouble keeping it brief
node to_script {
  do {
    set $state = "to_script";
    #log("Analyzing prospect's response...");
    $.checkSmartInterruption();
    // necessary in case digression grabs control flow
    var sayOnce = 0;
    var classification = "";
    if (sayOnce == 0){
      set classification = #askGPT(
          $introductionPrompt + " User said: " + #getMessageText(),
          gptOptions: $default_gptOptions
      ).responseText;
      set sayOnce = 1;
    }
    #log(classification);
    if (classification == "reciprocal") {
        #sayText("I'm doing well, thanks for asking.", interruptible: true);
        goto main;
    } 
    if (classification == "positive") {
      #sayText("Glad to hear that.", interruptible: true);
      goto main;
    } 
    if (classification == "negative") {
      #sayText("Sorry to hear that. I'll keep this brief.", interruptible: true);
      goto main;
    } 
    if (classification == "inquiry") {
      #sayText("Totally fair — I'm reaching out to quickly share something I think could be helpful for you.", interruptible: true);
      goto main;
    } 
    #sayText("Thanks for picking up. I'll keep this quick.", interruptible: true);
    goto main;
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
        set $state = "main_loop";
        $convlog.push({role: "user", message: #getMessageText()});
        $.checkSmartInterruption();
        
        //! forcemove to meeting node
        // CHANGE: Use clientAgreePrompt from prompts2.dsl
        var clientAgreeing = #askGPT($clientAgreePrompt + #getMessageText(), 
            gptOptions: $default_gptOptions).responseText;
        #log("Client agreement check: " + clientAgreeing);
        
        //! (start of) script query
        // if script is not over if statement?
        var a = #answerWithGPT($script, interruptible: true, gptOptions: $default_gptOptions,
            sayOptions: $default_sayOptions);
        $convlog.push({role: "assistant", message: a.saidPhrase});

        // Check if agent response is proposing a meeting
        // CHANGE: Use scheduleCheckPrompt from prompts2.dsl
        var isScheduling = #askGPT($scheduleCheckPrompt + a.saidPhrase, 
            gptOptions: $default_gptOptions).responseText;
        #log("Agent scheduling proposal check: " + isScheduling);
        if ((clientAgreeing.toLowerCase().indexOf("yes") != -1) and (isScheduling.toLowerCase().indexOf("yes") != -1)) {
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
          
          // CHANGE: Use kbResponsePrompt from prompts2.dsl
          var composedPrompt = $kbResponsePrompt + "The user asked:" + #getMessageText() + "and got the result:" + a.saidPhrase;
          
          var refined = #answerWithGPT(composedPrompt, interruptible: true, 
              gptOptions: $default_gptOptions);
          //wait
          #sayText("anyways", interruptible: true);
          //$convlog.push({role: "assistant", message: refined.saidPhrase});
          goto main_loop;
        }

        // interruption handling
        $.handleInterruption(a.interrupted);
        if ($isFirstTurn) set $isFirstTurn = false;
        wait *;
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
      set $state = "closing";
        $.checkSmartInterruption();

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
        // formatting json
        set $times = external getAvailableTimes();
        // Process time data into ranges using GPT
        var formatPrompt = $timeFormatPrompt + $times;        
        set $times = #askGPT(formatPrompt, gptOptions: $default_gptOptions).responseText;
        #log("Formatted times: " +  $times);
      }
      
      // Create an enhanced time selection prompt
      set $timeFormatPrompt = $timePrompt + $times + "this is today:" + $today ;
      
      var a = #answerWithGPT($timePrompt, interruptible: true, gptOptions: $default_gptOptions,
          sayOptions: $default_sayOptions);
      
      #log("finished running find_a_time answergpt");
      
      // checking if booking is sucessful
      // CHANGE: Use meetingConfirmPrompt from prompts2.dsl
      var classification = #askGPT($meetingConfirmPrompt + a.saidPhrase,
          gptOptions: $default_gptOptions).responseText;
      #log(classification);
      
      // actual check
      if (classification == "yes"){
        // CHANGE: Use timeExtractionPrompt from prompts2.dsl
        var extractedTime = #askGPT($timeExtractionPrompt + a.saidPhrase, 
            gptOptions: $default_gptOptions).responseText;
        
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
    // CHANGE: Use nameExtractionPrompt from prompts2.dsl
    var new_name = #askGPT($nameExtractionPrompt + #getMessageText(), 
        gptOptions: $default_gptOptions).responseText.trim();
    if (new_name != "NO_NAME_FOUND" ) {set $prospect_info.name = new_name;}
    #log("Name extraction result: " + new_name);
    // Check for email in the user's message
    // CHANGE: Use emailExtractionPrompt from prompts2.dsl
    var new_email = #askGPT($emailExtractionPrompt + #getMessageText(), 
        gptOptions: $default_gptOptions).responseText.trim();
    if (new_email != "NO_EMAIL_FOUND") {set $prospect_info.email = new_email;}
    #log("Email extraction result: " + new_email);
    if ($prospect_info.name != "unknown" && $prospect_info.email != "unknown"){
      //answerWithGPT confirm name
      external scheduleMeeting($prospect_info.name, $prospect_info.email, $global_vars.meeting_method, $startTime);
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

digression whoami {
  conditions { on #messageHasIntent("who_are_you");}
  do {
    // CHANGE: Use whoamiPrompt from prompts2.dsl
    var prompt = $whoamiPrompt + $background;
    #answerWithGPT(prompt, interruptible: true, gptOptions: $default_gptOptions,
          sayOptions: $default_sayOptions);
    return;
  }
}

digression handle_anger {
  conditions { on !#messageHasSentiment("positive"); }
  do {
    #log("Negative sentiment detected - checking if angry...");
    
    // CHANGE: Use angerPrompt from prompts2.dsl
    var isAngry = #askGPT($angerPrompt + #getMessageText(), 
        gptOptions: $default_gptOptions).responseText.trim();
    
    if (isAngry == "YES") {
      #log("Strong anger detected in message");
      #sayText("I understand you might be frustrated. Let me help address your concerns.", interruptible: true);
    } else {
      #log("Negative sentiment but not strong anger - continuing normally");
      if($state == "to_script"){goto to_script;}
      if ($state == "main_loop"){ goto main_loop;}
      if ($state == "closing"){goto closing;}
    }
    return;
  }
  transitions {
    main_loop: goto main_loop;
    closing: goto closing;
    to_script: goto to_script;
  }
}