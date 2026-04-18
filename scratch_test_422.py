import requests

resp = requests.post("http://127.0.0.1:8000/api/v1/speech/transcribe")
print(resp.status_code)
print(resp.text)
