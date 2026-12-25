"""Example API: GET /health, and POST /orders to put the request body on the queue."""

import json
import os
import signal
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import boto3

MAX_BODY = 100_000  # bytes

sqs = boto3.client("sqs")
QUEUE_URL = os.environ["ORDERS_QUEUE_URL"]  # set by .infra/main.tf


class Handler(BaseHTTPRequestHandler):
    def reply(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/health":
            self.reply(200, {"status": "ok"})
        else:
            self.reply(404, {"error": "not found"})

    def do_POST(self):
        if self.path != "/orders":
            return self.reply(404, {"error": "not found"})
        length = int(self.headers.get("Content-Length") or 0)
        if not 0 < length <= MAX_BODY:
            return self.reply(400, {"error": "body must be 1 to 100000 bytes"})
        try:
            body = self.rfile.read(length).decode()
            sent = sqs.send_message(QueueUrl=QUEUE_URL, MessageBody=body)
        except Exception as error:
            print(f"send failed: {error}")
            return self.reply(500, {"error": "could not queue the order"})
        self.reply(202, {"id": sent["MessageId"]})


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))  # stop quickly when ECS asks
    ThreadingHTTPServer(("", 8080), Handler).serve_forever()
