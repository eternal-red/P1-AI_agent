# AI Agents

Intelligent voice agent system that automates phone conversations for prospecting, lead qualification, and meeting scheduling. The system conducts natural conversations, handles objections and interruptions, detects voicemail, and seamlessly books meetings through calendar integration.

## What It Does

**Automated Outreach at Scale**
- Makes concurrent phone calls to multiple prospects
- Conducts human-like conversations using AI
- Qualifies leads through interactive dialogue
- Schedules meetings automatically when prospects are interested

**Intelligent Conversation Handling**
- Detects and adapts to answering machines and voicemail
- Handles interruptions and off-topic responses gracefully
- Recognizes when someone says they're not interested
- Manages callback requests and scheduling preferences

**Calendar Integration**
- Fetches real-time availability from your calendar
- Books meetings directly during the conversation
- Sends confirmations and meeting details
- Supports multiple time zones

**Data Tracking**
- Records all conversation outcomes
- Stores prospect information and call metrics
- Tracks meeting bookings and follow-ups
- Provides batch processing reports

## Prerequisites

- Node.js (v16+)
- Cal.com account and API key
- Supabase credentials
- Twilio account

## Installation

```bash
git clone https://github.com/PeregrineOne-AI/ai-agents.git
cd ai-agents
npm install
```

Create `.env` file:
```env
VITE_SUPABASE_URL=your_supabase_url
VITE_SUPABASE_ANON_KEY=your_supabase_anon_key
PORT=3000
```

## Usage

**Single call:**
```bash
node index.js +1234567890 '{"name": "John", "company": "Acme"}'
```

**Batch calls:**
```bash
node index.js --file prospects.json
```

**API server:**
```bash
npm start
```
