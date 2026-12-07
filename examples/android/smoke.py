#!/usr/bin/env python3
"""Exercise the Android SDK against a running sandbox workspace."""
import argparse
import os
import re
import shlex
import subprocess
import time
import xml.etree.ElementTree as ET

PACKAGE = "ai.topics.chat.demo"
ACTIVITY = PACKAGE + "/.MainActivity"
QUESTION = "Where can I meet my driver at the airport?"
RESPONSE = "Head to the signed rideshare pickup area outside arrivals."


class Device:
    def __init__(self, adb, serial):
        self.adb = [adb, "-s", serial]

    def command(self, *args):
        return subprocess.check_output(self.adb + list(args), text=True, timeout=30)

    def shell(self, *args):
        return self.command("shell", shlex.join(args))

    def open(self, url, key):
        self.shell("am", "force-stop", PACKAGE)
        self.shell("am", "start", "-n", ACTIVITY,
                   "--es", "topics_base_url", url, "--es", "topics_publishable_key", key)

    def dump(self):
        path = "/sdcard/topics-chat-smoke.xml"
        self.shell("uiautomator", "dump", path)
        return list(ET.fromstring(self.shell("cat", path)).iter("node"))

    def wait(self, name, attr="text", partial=False):
        for _ in range(7):
            try:
                nodes = self.dump()
            except (subprocess.CalledProcessError, ET.ParseError):
                time.sleep(0.5)
                continue
            node = next((node for node in nodes if (
                name in node.get(attr, "") if partial else name == node.get(attr)
            )), None)
            if node is not None:
                return node
            time.sleep(0.25)
        raise AssertionError(f"Android UI did not show {name!r}")

    def tap(self, node):
        x1, y1, x2, y2 = (int(value) for value in re.findall(r"\d+", node.get("bounds", "")))
        self.shell("input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))

    def capture(self, path):
        with open(path, "wb") as screenshot:
            subprocess.run(self.adb + ["exec-out", "screencap", "-p"], stdout=screenshot, check=True, timeout=10)


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--adb", default="adb")
    parser.add_argument("--device", required=True)
    parser.add_argument("--base-url", default="http://127.0.0.1:4370")
    parser.add_argument("--capture")
    args = parser.parse_args()
    key = os.environ.get("TOPICS_ANDROID_APP_KEY")
    if not key:
        parser.error("Set TOPICS_ANDROID_APP_KEY to a sandbox application's publishable key.")
    device = Device(args.adb, args.device)
    device.open(args.base_url, key)
    device.tap(device.wait("New conversation", "content-desc"))
    assert not any(node.get("content-desc") == "Real-time" for node in device.dump()), "Sandbox unexpectedly shows Real-time"
    device.tap(device.wait("Chat tools", "content-desc"))
    labels = {node.get("text") for node in device.dump()}
    expected = {"Photo", "Document", "Voice note", "Screen snapshot", "Video frames", "Reasoning"}
    assert expected <= labels, f"Missing enabled Android tools: {expected - labels}"
    device.tap(device.wait("Reasoning"))
    device.tap(device.wait("ai.topics.chat.demo:id/topics_chat_input", "resource-id"))
    device.shell("input", "text", QUESTION.replace(" ", "%s"))
    device.tap(device.wait("Send message", "content-desc"))
    device.wait(RESPONSE, partial=True)
    device.tap(device.wait("Conversations", "content-desc"))
    device.wait("New conversation", "content-desc")
    device.tap(device.wait(QUESTION, partial=True))
    device.wait(RESPONSE, partial=True)
    if args.capture:
        device.capture(args.capture)
    print("Android SDK: native feature menu, composer, and completed sandbox reply verified.")

    device.open(args.base_url, key)
    saved = device.wait(QUESTION, partial=True)
    device.tap(saved)
    device.wait(RESPONSE, partial=True)
    print("Android SDK: saved conversation recovered after restarting the app.")


if __name__ == "__main__":
    run()
