import requests
resp = requests.post("http://127.0.0.1:8000/api/v1/friend/process-query", json={"language": "en"})
print("JSON test:", resp.text)
