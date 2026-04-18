"""
test_agent_reasoning.py — CLI tool to test the Agentic AI Health Navigator.
Usage: python test_agent_reasoning.py
"""

import os
from dotenv import load_dotenv
from services.nlp_service import parse_utterance

# Load env variables
load_dotenv()

def test_interaction():
    print("--- Swasthya Saathi Agentic AI Tester ---")
    
    api_key = os.getenv("GOOGLE_API_KEY")
    if not api_key or api_key == "YOUR_GEMINI_API_KEY_HERE":
        print("⚠️ ERROR: GOOGLE_API_KEY is not set in .env")
        print("Please visit https://aistudio.google.com/ to get your key.")
        return

    history = []
    print("\nState: I am an Agentic AI. You can talk to me in Hindi, Marathi or English.")
    print("Try asking about schemes, finding hospitals, or reporting symptoms.")
    
    while True:
        user_input = input("\nYou: ")
        if user_input.lower() in ["exit", "quit", "bye"]:
            break
            
        print("\n[Thinking...]")
        result = parse_utterance(user_input, mode="citizen", chat_history=history)
        
        if result.get("is_agentic"):
            response = result["agent_response"]
            print(f"\nAgent: {response}")
            history.append({"role": "human", "content": user_input})
            history.append({"role": "ai", "content": response})
        else:
            print(f"\nFallback Mode: Intent={result.get('intent')}")

if __name__ == "__main__":
    test_interaction()
