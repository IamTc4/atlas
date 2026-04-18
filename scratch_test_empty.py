import requests
resp = requests.post("http://127.0.0.1:8000/api/v1/friend/process-query", headers={"Content-Type": "application/json"}, data="")
print("Empty body test:", resp.text)
