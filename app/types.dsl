library

// parameters for the llm (the actual default settings)
type gptOptions = {
  model: string;
  openai_apikey: string?;
  top_p: number;
};

// parameters for the tts
type sayOptions = {
  interruptDelay: number;
  fillerTexts: ["um"];
  fillerSpeed: number;
  fillerDelay: number;
  fillerStartDelay: number;
};

// parameters for the llm api function (uses default settings)
type default_answerGPT = {
  prompt: string;
  interruptable: boolean;
  gptOptions: gptOptions;
};

type person_info = {
    name: string;
    email: string;
    phone: string;
    company: string;
};

type global_vars = {
  meeting_method: string; // Method of meeting, e.g., "email", "google_meet"
  timezone_prospect: string; // Default timezone for the prospect
};

context {
  input default_sayOptions: sayOptions = {
    interruptDelay: 0.3,     // Reduce from 2.0 to 0.3 seconds
    fillerTexts: ["um"],
    fillerSpeed: 1.0,
    fillerDelay: 2.0,
    fillerStartDelay: 1.0
  };

  input default_gptOptions: gptOptions = {
    model: "openai/gpt-4o-mini",
    openai_apikey: null,
    top_p: 0.1
  };

  input prospect_info: person_info = {
    name: "Allen Gu",
    email: "unknown",
    phone: "+1234567890",
    company: "CMU"
  };

  input agent_info: person_info = {
    name: "Samantha",
    email: "sam@gmail.com",
    phone:"+1234567890",
    company: "PeregrineOne"
  };

  global_vars: global_vars = {
    meeting_method: "email", 
    timezone_prospect: "America/New_York" // Default timezone for the prospect
  };
}

