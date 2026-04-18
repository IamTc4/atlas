"""
train_intent_model.py — Multilingual Intent Classification Model
Trains a lightweight TF-IDF + Logistic Regression model for edge AI.
Recognizes intents like scheme_inquiry, symptom_report, pregnancy_support, facility_finder.
"""

import os
import pickle
import numpy as np
import pandas as pd
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import Pipeline
from sklearn.model_selection import train_test_split
from sklearn.metrics import classification_report, accuracy_score

# ─── Training Data Configuration ──────────────────────────────────────────────
# We build a robust synthetic dataset simulating translated/native text

DATA = {
    "scheme_inquiry": [
        # English
        "what government schemes are available for me",
        "i need financial help from the government",
        "is there any scheme for poor people",
        "tell me about benefit programs",
        "how to get the scheme card",
        "am i eligible for the health scheme",
        "government money scheme",
        "ration card benefits",
        # Hindi
        "mere liye kaun si sarkari yojana hai",
        "mujhe yojana ka labh chahiye",
        "kya garibon ke liye koi yojana hai",
        "sarkari madad kaise milegi",
        "mujhe card banwana hai",
        "sarkari yojana ke bare mein batao",
        "सरकार से पैसे कैसे मिलेंगे",
        "कोई योजना है क्या",
        # Marathi
        "majhyasathi konti sarkari yojana ahe",
        "mala yojana baddal mahiti hava aahe",
        "garibansathi yojana ahe ka",
        "mala government madat pahije",
        # Tamil
        "enakku arasu thittam thevai",
        "sugathara urimai"
    ],
    "pregnancy_support": [
        # English
        "i am pregnant and need help",
        "six months pregnant",
        "when is my baby due",
        "maternity benefits",
        "care for pregnant mothers",
        "i just had a baby",
        "antenatal care inquiry",
        # Hindi
        "main garbhvati hoon",
        "mera baccha hone wala hai",
        "pregnancy ke time kya karna chahiye",
        "main 6 mahine se garbhvati hoon",
        "delivery ka kharcha",
        "mai pregnant hu",
        "गर्भवती महिला",
        # Marathi
        "mi garbhvati aahe",
        "mala baal honar aahe",
        "delivery chya veli kay karave",
        "kiti aathavde garbhvati ahe",
        # Tamil
        "naan karpamaga irukkiren",
        "kuzhandhai pirappu"
    ],
    "symptom_report": [
        # English
        "i have severe stomach pain",
        "feeling very sick and vomiting",
        "i am bleeding",
        "high fever since yesterday",
        "my feet are swelling",
        "i have a severe headache",
        "water is leaking",
        "i'm experiencing convulsions",
        # Hindi
        "mujhe bahut dard ho raha hai",
        "ulti aa rahi hai aur bukhar hai",
        "khoon beh raha hai",
        "mero paon mein sujan hai",
        "sir dard",
        "tabiyat theek nahi hai",
        "sir mein bahut dard ho raha hai",
        "मुझे बुखार है",
        # Marathi
        "mala khoop tras hotoy",
        "ulati hot ahe",
        "paayat sujan aali aahe",
        "raktasrav hot ahe",
        "doke dukhate aahe",
        # Tamil
        "enakku vali irukirathu",
        "vayitru vali"
    ],
    "facility_finder": [
        # English
        "where is the nearest hospital",
        "i need to see a doctor",
        "find a clinic near me",
        "where should i go for delivery",
        "is there a phc nearby",
        "health centre location",
        "primary health center",
        # Hindi
        "nazdeek aspatal kahan hai",
        "doctor ko dikhana hai",
        "aas pass koi dawakhana hai",
        "delivery ke liye kahan jau",
        "najdiki phc kahan padega",
        "sarkari aspatal kahan par hai",
        "सबसे पास का अस्पताल",
        # Marathi
        "javalche rugnalay kuthe aahe",
        "doctor kade jayche ahe",
        "javalcha davakhana",
        "sarkari rugnalay shodhayche",
        # Tamil
        "arugil ulla maruthuvamanai",
        "doctor engu irukkiraar"
    ]
}

MODEL_FILE = "ml_models/intent_model.pkl"

def augment_data(data_dict, multiplier=5):
    """Simple data augmentation by duplicating and very slight variations to increase mass."""
    records = []
    for intent, examples in data_dict.items():
        for ex in examples:
            records.append({'text': ex, 'intent': intent})
            # Augment
            for _ in range(multiplier):
                records.append({'text': f"listen {ex} please", 'intent': intent})
                records.append({'text': f"{ex} batao", 'intent': intent})
                records.append({'text': f"hello {ex}", 'intent': intent})
    return pd.DataFrame(records)


def train_intent_model():
    os.makedirs("ml_models", exist_ok=True)
    
    # 1. Prepare Data
    print("Generating multi-lingual synthetic dataset...")
    df = augment_data(DATA, multiplier=10)
    
    # Shuffle
    df = df.sample(frac=1, random_state=42).reset_index(drop=True)
    
    X = df['text']
    y = df['intent']
    
    X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42)
    
    # 2. Define ML Pipeline
    # Using TF-IDF bigrams and Logistic Regression for highly robust text classification
    pipeline = Pipeline([
        ('tfidf', TfidfVectorizer(ngram_range=(1, 2), min_df=2, max_df=0.9, stop_words=None)),
        ('clf', LogisticRegression(C=1.0, class_weight='balanced', solver='lbfgs', multi_class='multinomial'))
    ])
    
    # 3. Train
    print("\nTraining TF-IDF Logistic Regression pipeline...")
    pipeline.fit(X_train, y_train)
    
    # 4. Evaluate
    y_pred = pipeline.predict(X_test)
    acc = accuracy_score(y_test, y_pred)
    print(f"\nIntent Model trained. Test Accuracy: {acc:.3f}")
    print("\nClassification Report:")
    print(classification_report(y_test, y_pred))
    
    # 5. Save model
    with open(MODEL_FILE, "wb") as f:
        pickle.dump(pipeline, f)
        
    print(f"\nAI Pipeline saved to: {MODEL_FILE}")
    print("Ready to integrate with services/nlp_service.py!")

if __name__ == "__main__":
    train_intent_model()
