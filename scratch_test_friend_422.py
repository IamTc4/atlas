import requests
import json

payload = {
    "language": "hi",
    "audio": "data:audio/wav;base64,UklGRgA=",
    "city": "Mumbai",
    "state": "MH",
    "district": "Pune",
    "history": []
}

resp = requests.post("http://127.0.0.1:8000/api/v1/friend/process-query", json=payload)
print(resp.status_code)
print(resp.text)
