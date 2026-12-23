"""Small deterministic HTTP inference probe; never starts, stops or reloads a model.
Run the same command against each already-running server. Stdout is JSONL.
--tokens describes total prompt tokens, not the server's configured context size.
"""
import argparse
import hashlib
import json
import time
import urllib.request

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--port", type=int, default=8090)
    p.add_argument("--tokens", type=int, default=64)
    p.add_argument("--predict", type=int, default=16)
    p.add_argument("--repeats", type=int, default=3)
    p.add_argument("--timeout", type=int, default=3600, help="loopback read timeout in seconds, including long prefill")
    a = p.parse_args()
    if not 1 <= a.timeout <= 14400:
        p.error("timeout must be between 1 and 14400 seconds")
    if not (4 <= a.tokens <= 32768 and 1 <= a.predict <= 1024 and a.repeats >= 1):
        p.error("invalid token budget, output length, or repeats")
    base = "http://127.0.0.1:%d" % a.port
    op = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    def request(path, data=None):
        body = None if data is None else json.dumps(data).encode()
        return op.open(urllib.request.Request(base + path, data=body, headers={"Content-Type":"application/json"}), timeout=a.timeout)
    with request("/health") as r:
        if json.load(r).get("status") != "ok":
            raise RuntimeError("server not ready")
    with request("/slots") as r:
        slots = json.load(r)
    if not slots or any(s.get("is_processing", True) for s in slots):
        raise RuntimeError("server busy or slot state unavailable; not queuing work")
    nctx = min(s["n_ctx"] for s in slots)
    if a.tokens + a.predict > nctx:
        p.error("prompt and completion exceed current slot context")
    text = "Arithmetic warm-up. " + "The record contains a triangle. " * (a.tokens // 4 + 4)
    tail = " Question: what is two plus two? Answer:"
    def tokenize(t, special):
        with request("/tokenize", {"content":t, "add_special":special}) as r:
            return json.load(r)["tokens"]
    head = tokenize(text, True)
    end = tokenize(tail, False)
    tokens = head[:max(0, a.tokens - len(end))] + end
    if len(tokens) != a.tokens:
        p.error("requested token count is too small")
    for i in range(a.repeats):
        cfg = {"prompt":tokens, "n_predict":a.predict, "seed":42, "temperature":0, "top_k":1,
               "cache_prompt":False, "stream":True, "ignore_eos":True}
        started = time.perf_counter()
        first = None
        output = bytearray()
        timings = {}
        stopped = False
        with request("/completion",cfg) as r:
            for raw in r:
                if not raw.startswith(b"data:"):
                    continue
                val = raw[5:].strip()
                if val == b"[DONE]": break
                event = json.loads(val)
                if "error" in event: raise RuntimeError(str(event["error"])[:300])
                piece = event.get("content","")
                if piece:
                    first = first if first is not None else time.perf_counter()
                    output.extend(piece.encode("utf-8"))
                if event.get("stop"):
                    timings = event.get("timings",{})
                    if event.get("truncated"): raise RuntimeError("prompt truncated")
                    stopped = True
        if not stopped or not timings or first is None:
            raise RuntimeError("server did not return a complete measurable response")
        if timings.get("cache_n") != 0 or timings.get("prompt_n") != len(tokens) or timings.get("predicted_n") != a.predict:
            raise RuntimeError("server token counts do not match the uncached fixed-length request")
        print(json.dumps({"run":i+1,"slot_ctx":nctx,"input_tokens":len(tokens),"seed":42,
            "temperature":0,"ttft_visible_s":round(first-started,4),"wall_s":round(time.perf_counter()-started,4),
            "output_sha256":hashlib.sha256(output).hexdigest(),"timings":timings}), flush=True)

if __name__ == "__main__":
    main()
