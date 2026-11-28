#!/usr/bin/env python3
"""Minimal stdio app-server for notification delivery tests."""
import json
import sys
import threading
import time

lock = threading.Lock()
used_percent = 20
notification_sent = False
redeemed = False
attempts = {}


def send(message):
    with lock:
        sys.stdout.write(json.dumps(message) + "\n")
        sys.stdout.flush()


def notify():
    global used_percent
    time.sleep(0.25)
    send({"method": "account/rateLimits/updated", "params": {
        "rateLimits": {"limitId": "codex_other", "primary": {
            "usedPercent": 91, "windowDurationMins": 300
        }}
    }})
    time.sleep(0.1)
    used_percent = 33
    send({"method": "account/rateLimits/updated", "params": {
        "rateLimits": {"limitId": "codex", "primary": {
            "usedPercent": used_percent, "windowDurationMins": 300
        }}
    }})


for line in sys.stdin:
    message = json.loads(line)
    method = message.get("method")
    if method == "initialize":
        send({"id": message["id"], "result": {}})
    elif method == "account/rateLimits/read":
        send({"id": message["id"], "result": {"rateLimitsByLimitId": {
            "codex": {
                "primary": {"usedPercent": used_percent, "windowDurationMins": 300},
                "secondary": {"usedPercent": 40, "windowDurationMins": 10080}
            }
        }, "rateLimitResetCredits": {"availableCount": 0 if redeemed else 1, "credits": [] if redeemed else [{
            "id": "fake-credit", "title": "Reinicio de prueba", "status": "available",
            "resetType": "codexRateLimits", "expiresAt": 1999999999
        }]}}})
        if not notification_sent:
            notification_sent = True
            threading.Thread(target=notify, daemon=True).start()
    elif method == "account/rateLimitResetCredit/consume":
        params = message["params"]
        assert params["creditId"] == "fake-credit"
        assert params["idempotencyKey"]
        key = params["idempotencyKey"]
        outcome = attempts.get(key, "alreadyRedeemed" if redeemed else "reset")
        attempts[key] = outcome
        redeemed = True
        send({"id": message["id"], "result": {"outcome": outcome}})
