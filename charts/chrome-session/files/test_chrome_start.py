import contextlib
import copy
import io
import json
import ssl
import unittest

import chrome_start

TEMPLATE = {
    "apiVersion": "v1",
    "kind": "Pod",
    "metadata": {"labels": {"app": "chrome-session"}},
    "spec": {
        "restartPolicy": "Never",
        "containers": [{"name": "chrome", "env": [{"name": "VNC_PW_SECRET", "value": "kasmvnc-__USER__"}]}],
    },
}

USERS = {"bimo": 7001, "sara": 7002}


def pod(phase, ready=False, deleting=False):
    p = {
        "metadata": {"name": "chrome-bimo"},
        "status": {"phase": phase, "conditions": [{"type": "Ready", "status": "True" if ready else "False"}]},
    }
    if deleting:
        p["metadata"]["deletionTimestamp"] = "2026-12-10T00:00:00Z"
    return p


class FakeKube:
    def __init__(self, existing=None, ready_after=None, linger=0, conflict=False):
        self.pods = {}
        if existing is not None:
            self.pods["chrome-bimo"] = existing
        self.ready_after = ready_after
        self.linger = linger
        self.conflict = conflict
        self.created = []
        self.deleted = []
        self.gets = 0

    def get_pod(self, name):
        self.gets += 1
        p = self.pods.get(name)
        if p is None:
            return None
        if p.get("_gone_after") is not None:
            if p["_gone_after"] <= 0:
                del self.pods[name]
                return None
            p["_gone_after"] -= 1
        if p.get("_ready_in") is not None:
            if p["_ready_in"] <= 0:
                p["status"] = pod("Running", ready=True)["status"]
            else:
                p["_ready_in"] -= 1
        return {k: v for k, v in p.items() if not k.startswith("_")}

    def create_pod(self, body):
        if self.conflict:
            self.conflict = False
            self.pods[body["metadata"]["name"]] = dict(pod("Pending"), _ready_in=self.ready_after)
            raise chrome_start.Conflict()
        if body["metadata"]["name"] in self.pods:
            raise chrome_start.Conflict()
        self.created.append(copy.deepcopy(body))
        self.pods[body["metadata"]["name"]] = dict(pod("Pending"), _ready_in=self.ready_after)

    def delete_pod(self, name):
        self.deleted.append(name)
        p = self.pods.get(name)
        if p is not None:
            p["metadata"]["deletionTimestamp"] = "now"
            p["_gone_after"] = self.linger


class FakeClock:
    def __init__(self):
        self.now = 0.0

    def time(self):
        return self.now

    def sleep(self, seconds):
        self.now += seconds


class StarterTest(unittest.TestCase):
    def make(self, kube):
        self.clock = FakeClock()
        self.lines = []
        return chrome_start.Starter(
            kube, USERS, TEMPLATE, timeout=180, poll=2,
            clock=self.clock.time, sleep=self.clock.sleep, log=self.lines.append,
        )

    def events(self):
        return [json.loads(line)["event"] for line in self.lines]

    def test_unknown_user_is_refused(self):
        kube = FakeKube()
        status, body = self.make(kube).start("mallory")
        self.assertEqual(status, 403)
        self.assertEqual(kube.created, [])
        self.assertEqual(kube.gets, 0)
        entry = json.loads(self.lines[0])
        self.assertEqual(len(self.lines), 1)
        self.assertEqual((entry["event"], entry["user"], entry["reason"]), ("refused", "mallory", "unknown user"))

    def test_running_ready_pod_returns_port_without_create(self):
        kube = FakeKube(existing=pod("Running", ready=True))
        status, body = self.make(kube).start("bimo")
        self.assertEqual((status, body), (200, {"port": 7001}))
        self.assertEqual(kube.created, [])
        self.assertEqual(kube.deleted, [])

    def test_completed_pod_is_deleted_then_recreated(self):
        for phase in ("Succeeded", "Failed"):
            with self.subTest(phase=phase):
                kube = FakeKube(existing=pod(phase), ready_after=1, linger=2)
                status, body = self.make(kube).start("bimo")
                self.assertEqual((status, body), (200, {"port": 7001}))
                self.assertEqual(kube.deleted, ["chrome-bimo"])
                self.assertEqual(len(kube.created), 1)

    def test_no_pod_creates_from_template_and_waits_for_ready(self):
        kube = FakeKube(ready_after=3)
        status, body = self.make(kube).start("bimo")
        self.assertEqual((status, body), (200, {"port": 7001}))
        created = kube.created[0]
        self.assertEqual(created["metadata"]["name"], "chrome-bimo")
        self.assertEqual(created["metadata"]["labels"], {"app": "chrome-session", "user": "bimo"})
        self.assertNotIn("__USER__", json.dumps(created))
        self.assertIn("kasmvnc-bimo", json.dumps(created))
        self.assertEqual(TEMPLATE["metadata"]["labels"], {"app": "chrome-session"})

    def test_not_ready_in_time_is_deleted_and_returns_504(self):
        kube = FakeKube(ready_after=10_000)
        status, body = self.make(kube).start("bimo")
        self.assertEqual(status, 504)
        self.assertEqual(kube.deleted, ["chrome-bimo"])
        self.assertGreaterEqual(self.clock.now, 180)
        self.assertLess(self.clock.now, 190)

    def test_create_conflict_waits_for_the_existing_pod(self):
        kube = FakeKube(ready_after=2, conflict=True)
        status, body = self.make(kube).start("bimo")
        self.assertEqual((status, body), (200, {"port": 7001}))
        self.assertEqual(kube.deleted, [])

    def test_logs_one_json_line_per_event(self):
        kube = FakeKube(existing=pod("Succeeded"), ready_after=1)
        self.make(kube).start("bimo")
        self.assertEqual(self.events(), ["delete", "start", "ready"])
        for line in self.lines:
            entry = json.loads(line)
            self.assertEqual(entry["user"], "bimo")
            self.assertEqual(entry["pod"], "chrome-bimo")
            self.assertIn("seconds", entry)

        kube = FakeKube(ready_after=10_000)
        self.make(kube).start("bimo")
        self.assertEqual(self.events(), ["start", "timeout", "delete"])


class UserFromCertTest(unittest.TestCase):
    def test_cn_is_the_user(self):
        cert = {"subject": ((("organizationName", "x"),), (("commonName", "bimo"),))}
        self.assertEqual(chrome_start.user_from_cert(cert), "bimo")

    def test_no_cert_or_no_cn_is_none(self):
        self.assertIsNone(chrome_start.user_from_cert(None))
        self.assertIsNone(chrome_start.user_from_cert({"subject": ((("organizationName", "x"),),)}))


class ServerErrorTest(unittest.TestCase):
    def test_refused_handshake_is_one_json_line(self):
        lines = []
        server = chrome_start.StartServer(("127.0.0.1", 0), chrome_start.Handler, log=lines.append)
        self.addCleanup(server.server_close)
        error = ssl.SSLError()
        error.reason = "PEER_DID_NOT_RETURN_A_CERTIFICATE"
        stderr = io.StringIO()
        with contextlib.redirect_stderr(stderr):
            try:
                raise error
            except ssl.SSLError:
                server.handle_error(None, ("10.101.0.2", 50000))
        self.assertEqual(stderr.getvalue(), "")
        self.assertEqual(len(lines), 1)
        self.assertEqual(
            json.loads(lines[0]),
            {"event": "refused", "client": "10.101.0.2", "reason": "PEER_DID_NOT_RETURN_A_CERTIFICATE"},
        )

    def test_other_errors_are_one_json_line(self):
        lines = []
        server = chrome_start.StartServer(("127.0.0.1", 0), chrome_start.Handler, log=lines.append)
        self.addCleanup(server.server_close)
        try:
            raise ConnectionResetError()
        except ConnectionResetError:
            server.handle_error(None, ("10.101.0.2", 50000))
        self.assertEqual(json.loads(lines[0]), {"event": "error", "client": "10.101.0.2", "reason": "ConnectionResetError"})


if __name__ == "__main__":
    unittest.main()
