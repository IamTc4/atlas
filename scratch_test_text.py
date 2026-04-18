import requests
import json
resp = requests.post("http://127.0.0.1:8000/api/v1/friend/process-text", json={"language": "en", "text": "I have chest pain and need help right now."})
print(json.dumps(resp.json(), indent=2))
