
import json
import urllib.request
import urllib.error

OLLAMA_URL = "http://localhost:11434/api/generate"

payload = {
    "model": "qwen2.5:3b",
    "prompt": "Explain tourism visitor statistics in one simple sentence.",
    "stream": False
}

print("VISITRWANDA INTELLIGENCE")
print("OLLAMA PYTHON CONNECTION TEST")
print("=" * 45)

try:
    request = urllib.request.Request(
        OLLAMA_URL,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST"
    )

    with urllib.request.urlopen(request, timeout=120) as response:
        result = json.loads(response.read().decode("utf-8"))

    print("\nAI RESPONSE:")
    print(result["response"])
    print("\nSUCCESS: Python is connected to Ollama.")

except urllib.error.URLError as error:
    print("\nCONNECTION FAILED:")
    print(error)
    print("Check that Ollama is running.")

except Exception as error:
    print("\nERROR:")
    print(error)
