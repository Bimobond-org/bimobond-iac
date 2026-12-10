import json
import os
import ssl
import sys
import threading
import time
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class Conflict(Exception):
    pass


def user_from_cert(cert):
    if not cert:
        return None
    for rdn in cert.get("subject", ()):
        for key, value in rdn:
            if key == "commonName":
                return value
    return None


def is_deleting(pod):
    return "deletionTimestamp" in pod.get("metadata", {})


def is_finished(pod):
    return pod.get("status", {}).get("phase") in ("Succeeded", "Failed")


def is_ready(pod):
    status = pod.get("status", {})
    return (
        not is_deleting(pod)
        and status.get("phase") == "Running"
        and any(c.get("type") == "Ready" and c.get("status") == "True" for c in status.get("conditions", []))
    )


class Starter:
    def __init__(self, kube, users, template, timeout=180, poll=2, clock=time.monotonic, sleep=time.sleep, log=print):
        self.kube = kube
        self.users = users
        self.template = json.dumps(template)
        self.timeout = timeout
        self.poll = poll
        self.clock = clock
        self.sleep = sleep
        self.log = log
        self.locks = {}
        self.locks_guard = threading.Lock()

    def _lock(self, user):
        with self.locks_guard:
            return self.locks.setdefault(user, threading.Lock())

    def _event(self, event, user, name, started):
        self.log(json.dumps({"event": event, "user": user, "pod": name, "seconds": round(self.clock() - started, 1)}))

    def _render(self, user, name):
        body = json.loads(self.template.replace("__USER__", user))
        body["metadata"]["name"] = name
        body["metadata"].setdefault("labels", {})["user"] = user
        return body

    def _wait(self, name, deadline, done):
        while True:
            pod = self.kube.get_pod(name)
            if done(pod):
                return True
            if self.clock() >= deadline:
                return False
            self.sleep(self.poll)

    def start(self, user):
        if user not in self.users:
            self.log(json.dumps({"event": "refused", "user": user, "reason": "unknown user"}))
            return 403, {"error": "unknown user"}
        name = f"chrome-{user}"
        port = {"port": self.users[user]}
        started = self.clock()
        deadline = started + self.timeout
        with self._lock(user):
            pod = self.kube.get_pod(name)
            if pod is not None and is_ready(pod):
                return 200, port
            if pod is not None and (is_finished(pod) or is_deleting(pod)):
                if not is_deleting(pod):
                    self.kube.delete_pod(name)
                    self._event("delete", user, name, started)
                if not self._wait(name, deadline, lambda p: p is None):
                    self._event("timeout", user, name, started)
                    return 504, {"error": "old session did not stop in time"}
                pod = None
            if pod is None:
                try:
                    self.kube.create_pod(self._render(user, name))
                    self._event("start", user, name, started)
                except Conflict:
                    pass
            if self._wait(name, deadline, lambda p: p is not None and is_ready(p)):
                self._event("ready", user, name, started)
                return 200, port
            self._event("timeout", user, name, started)
            self.kube.delete_pod(name)
            self._event("delete", user, name, started)
            return 504, {"error": "session not ready in time"}


class Kube:
    def __init__(self, api, namespace, sa_dir="/var/run/secrets/kubernetes.io/serviceaccount"):
        self.base = f"{api}/api/v1/namespaces/{namespace}/pods"
        self.sa_dir = sa_dir
        self.context = ssl.create_default_context(cafile=f"{sa_dir}/ca.crt")

    def _call(self, method, path="", body=None):
        with open(f"{self.sa_dir}/token") as f:
            token = f.read().strip()
        data = json.dumps(body).encode() if body is not None else None
        request = urllib.request.Request(self.base + path, data=data, method=method)
        request.add_header("Authorization", f"Bearer {token}")
        request.add_header("Content-Type", "application/json")
        with urllib.request.urlopen(request, context=self.context, timeout=15) as response:
            return json.loads(response.read() or b"{}")

    def get_pod(self, name):
        try:
            return self._call("GET", f"/{name}")
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            raise

    def create_pod(self, body):
        try:
            self._call("POST", body=body)
        except urllib.error.HTTPError as e:
            if e.code == 409:
                raise Conflict() from e
            raise

    def delete_pod(self, name):
        try:
            self._call("DELETE", f"/{name}")
        except urllib.error.HTTPError as e:
            if e.code != 404:
                raise


class StartServer(ThreadingHTTPServer):
    daemon_threads = True

    def __init__(self, address, handler, log=print):
        super().__init__(address, handler)
        self.log = log

    def handle_error(self, request, client_address):
        error = sys.exc_info()[1]
        if isinstance(error, ssl.SSLError):
            event, reason = "refused", error.reason or type(error).__name__
        else:
            event, reason = "error", type(error).__name__
        self.log(json.dumps({"event": event, "client": client_address[0], "reason": reason}))


class Handler(BaseHTTPRequestHandler):
    timeout = 30

    def do_POST(self):
        if self.path != "/start":
            status, body = 404, {"error": "not found"}
        else:
            status, body = self.server.starter.start(user_from_cert(self.connection.getpeercert()))
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, format, *args):
        pass


def main():
    env = os.environ
    sa_dir = env.get("SA_DIR", "/var/run/secrets/kubernetes.io/serviceaccount")
    with open(f"{sa_dir}/namespace") as f:
        namespace = f.read().strip()
    with open(env["USERS_FILE"]) as f:
        users = json.load(f)
    with open(env["TEMPLATE_FILE"]) as f:
        template = json.load(f)
    kube = Kube(env["KUBE_API"], namespace, sa_dir)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.minimum_version = ssl.TLSVersion.TLSv1_2
    context.verify_mode = ssl.CERT_REQUIRED
    context.load_verify_locations(env["TLS_CA"])
    context.load_cert_chain(env["TLS_CRT"], env["TLS_KEY"])
    log = lambda line: print(line, flush=True)
    server = StartServer(("0.0.0.0", int(env.get("PORT", "8443"))), Handler, log=log)
    server.starter = Starter(kube, users, template, timeout=int(env.get("READY_TIMEOUT", "180")), log=log)
    server.socket = context.wrap_socket(server.socket, server_side=True, do_handshake_on_connect=False)
    server.serve_forever()


if __name__ == "__main__":
    main()
