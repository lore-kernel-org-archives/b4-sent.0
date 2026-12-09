From: =?utf-8?q?Beno=C3=AEt_Perrin?= <benoit.perrin@m4x.org>
Date: Wed, 09 Dec 2026 13:09:25 +0100
Subject: [PATCH BlueZ 2/2] test: Cover A2DP Open collision
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-a2dp-open-collision-v1-2-20d53f68519e@m4x.org>
References: <20261209-a2dp-open-collision-v1-0-20d53f68519e@m4x.org>
In-Reply-To: <20261209-a2dp-open-collision-v1-0-20d53f68519e@m4x.org>
To: Linux Bluetooth <linux-bluetooth@vger.kernel.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796818355; l=9379;
 i=benoit.perrin@m4x.org; s=20261209; h=from:subject:message-id;
 bh=7EoqcyTaUFUe5ZwwWzfYzqgmbrejGzMJOjF2JNa4arU=;
 b=Qrx/kKI19WJm/0VifuK58ouGAG+uDnQ7ut1pRvGcFNVGP7OB4UDlB+89QNZ+jbMYYKghc1wMN
 xbHSsAUHJ/ZCF09du++N7lxw3VTeZI16QmiRwk0dR5ropzKeIgD1I7j
X-Developer-Key: i=benoit.perrin@m4x.org; a=ed25519;
 pk=HULaTzCz1QTCbYwWJQ2w9pdGDSb2y5p16zHkLPREngU=
X-Endpoint-Received: by B4 Relay for benoit.perrin@m4x.org/20261209 with auth_id=1811
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add test_a2dp_open_collision, where a scripted A2DP Sink sends an Open
for the stream before accepting the one of the source and leaves the
transport channel to it, so that the stream is aborted, which left the
service connecting.

Assisted-by: Claude:claude-fable-5-2
---
 doc/functional-a2dp.rst      |  36 ++++++++
 test/functional/test_a2dp.py | 201 ++++++++++++++++++++++++++++++++++++++++++-
 2 files changed, 235 insertions(+), 2 deletions(-)

diff --git a/doc/functional-a2dp.rst b/doc/functional-a2dp.rst
index 367992159..c86367d99 100644
--- a/doc/functional-a2dp.rst
+++ b/doc/functional-a2dp.rst
@@ -166,3 +166,39 @@ test_a2dp_reconnect_pending_disconnect
 	central failed with ``Connection refused``. Without the pause the
 	two events are rarely pending at the same time, mostly under the
 	slower timing of User Mode Linux.
+
+test_a2dp_open_collision
+------------------------
+
+:Setup: As above, except the peripheral is scripted: host1 registers
+	the A2DP Sink SDP record as an external profile
+	(``org.bluez.ProfileManager1.RegisterProfile``) and accepts the
+	AVDTP channels on an L2CAP socket, with no endpoint registered in
+	`bluetoothd`. It answers the first ``AVDTP_OPEN`` it receives only
+	after sending an ``AVDTP_OPEN`` for the same stream, and never
+	connects the transport channel itself.
+
+:Steps:
+	1. Pair and trust as above, host1 running `bluetoothctl` for its
+	   agent only.
+	2. Central: ``connect <peripheral bdaddr>``.
+	3. Wait for the central to connect the transport channel.
+
+:Expected:
+	1. ``Pairing successful`` and ``trust succeeded`` on both hosts.
+	2. The stream is configured, both sides send ``AVDTP_OPEN`` and
+	   accept the one of the other, and none connects the transport
+	   channel: the central aborts the stream after 6 seconds and the
+	   connection attempt fails.
+	3. The policy plugin of the central connects A2DP again after 2
+	   seconds, and the stream is opened.
+
+:Notes: Regression test for the A2DP Sink service of the central being
+	left connecting once the stream was aborted, as its setup had
+	completed when the remote Open was accepted: ``Connect()`` got no
+	reply until the link was lost, and then kept failing with
+	``br-connection-busy`` until ``Disconnect()`` was called.
+
+	The policy plugin only retries A2DP for devices which also have
+	AVRCP, which is why `bluetoothd` on host1 is left with its AVRCP
+	records.
diff --git a/test/functional/test_a2dp.py b/test/functional/test_a2dp.py
index c07a2b2a1..ed51f79b8 100644
--- a/test/functional/test_a2dp.py
+++ b/test/functional/test_a2dp.py
@@ -4,12 +4,25 @@
 Tests for A2DP using bluetoothctl in VM instances
 """
 
+import logging
 import signal
+import socket
 import subprocess
 
+import dbus
 import pytest
-
-from pytest_bluezenv import Bluetoothd, Pexpect, find_exe, host_config
+from gi.repository import GLib
+
+from pytest_bluezenv import (
+    Bluetoothd,
+    HostPlugin,
+    Pexpect,
+    find_exe,
+    get_dbus,
+    host_config,
+    mainloop_wrap,
+    wait_until,
+)
 from pytest_bluezenv.utils import bluez_src_dir
 
 pytestmark = [pytest.mark.vm]
@@ -236,3 +249,187 @@ def test_a2dp_reconnect_pending_disconnect(a2dp_hosts):
         pending.pop(idx)
 
     sink.expect(TRANSPORT_RE)
+
+
+AVDTP_PSM = 25
+
+AVDTP_DISCOVER = 0x01
+AVDTP_GET_CAPABILITIES = 0x02
+AVDTP_SET_CONFIGURATION = 0x03
+AVDTP_OPEN = 0x06
+AVDTP_ABORT = 0x0A
+AVDTP_GET_ALL_CAPABILITIES = 0x0C
+
+AVDTP_COMMAND = 0
+AVDTP_ACCEPT = 2
+
+# An audio sink endpoint, with Media Transport and all of SBC as its
+# capabilities
+AVDTP_SEID = 1
+AVDTP_SEPS = bytes([AVDTP_SEID << 2, 0x08])
+AVDTP_CAPS = bytes([0x01, 0x00, 0x07, 0x06, 0x00, 0x00, 0xFF, 0xFF, 0x02, 0x40])
+
+A2DP_SINK_RECORD = """<?xml version="1.0" encoding="UTF-8" ?>
+<record>
+  <attribute id="0x0001">
+    <sequence><uuid value="0x110b"/></sequence>
+  </attribute>
+  <attribute id="0x0004">
+    <sequence>
+      <sequence><uuid value="0x0100"/><uint16 value="0x0019"/></sequence>
+      <sequence><uuid value="0x0019"/><uint16 value="0x0103"/></sequence>
+    </sequence>
+  </attribute>
+  <attribute id="0x0005">
+    <sequence><uuid value="0x1002"/></sequence>
+  </attribute>
+  <attribute id="0x0009">
+    <sequence>
+      <sequence><uuid value="0x110d"/><uint16 value="0x0103"/></sequence>
+    </sequence>
+  </attribute>
+</record>
+"""
+
+
+class AvdtpSink(HostPlugin):
+    """
+    Host plugin acting as an A2DP Sink device with scripted AVDTP
+    signalling: the SDP record is registered as an external profile and
+    the channels are accepted on an L2CAP socket, bluetoothd having no
+    endpoint.
+
+    The first Open received collides with an Open sent for the same
+    stream, as when a device opens the stream on its own, and the
+    transport channel is left to the peer to connect.
+    """
+
+    name = "avdtp_sink"
+    depends = [Bluetoothd()]
+
+    def presetup(self, config):
+        if not hasattr(socket, "BTPROTO_L2CAP"):
+            pytest.skip(reason="Python has no support for Bluetooth sockets")
+
+    @mainloop_wrap
+    def setup(self, impl):
+        self.log = logging.getLogger(self.name)
+        self.collide = True
+        self.int_seid = 0
+        self.pending_open = False
+        self.transports = []
+
+        self.bus = get_dbus(private=True)
+        manager = dbus.Interface(
+            self.bus.get_object("org.bluez", "/org/bluez"),
+            "org.bluez.ProfileManager1",
+        )
+        manager.RegisterProfile(
+            dbus.ObjectPath("/avdtp_sink"),
+            A2DP_SINK_UUID,
+            {"Role": "server", "ServiceRecord": A2DP_SINK_RECORD},
+        )
+
+        self.server = socket.socket(
+            socket.AF_BLUETOOTH, socket.SOCK_SEQPACKET, socket.BTPROTO_L2CAP
+        )
+        self.server.bind((socket.BDADDR_ANY, AVDTP_PSM))
+        self.server.listen(1)
+        self.watch = GLib.io_add_watch(self.server.fileno(), GLib.IO_IN, self._accept)
+
+    @mainloop_wrap
+    def teardown(self):
+        GLib.source_remove(self.watch)
+        self.server.close()
+
+    def _accept(self, fd, cond):
+        chan, _ = self.server.accept()
+
+        if self.pending_open:
+            self.log.info("Transport channel connected")
+            self.pending_open = False
+            self.transports.append(chan)
+        else:
+            self.log.info("Signalling channel connected")
+            GLib.io_add_watch(
+                chan.fileno(), GLib.IO_IN | GLib.IO_HUP, self._signal, chan
+            )
+
+        return True
+
+    def _send(self, chan, label, msg_type, signal, params=b""):
+        chan.send(bytes([label << 4 | msg_type, signal]) + params)
+
+    def _signal(self, fd, cond, chan):
+        try:
+            data = chan.recv(1024)
+        except OSError:
+            data = b""
+
+        if len(data) < 2:
+            self.log.info("Signalling channel disconnected")
+            self.pending_open = False
+            chan.close()
+            return False
+
+        label, msg_type, signal = data[0] >> 4, data[0] & 0x03, data[1] & 0x3F
+        params = data[2:]
+
+        # Reply to the Open sent below
+        if msg_type != AVDTP_COMMAND:
+            return True
+
+        reply = b""
+
+        if signal == AVDTP_DISCOVER:
+            reply = AVDTP_SEPS
+        elif signal in (AVDTP_GET_CAPABILITIES, AVDTP_GET_ALL_CAPABILITIES):
+            reply = AVDTP_CAPS
+        elif signal == AVDTP_SET_CONFIGURATION:
+            self.int_seid = params[1] >> 2
+        elif signal == AVDTP_OPEN:
+            if self.collide:
+                self.log.info("Open collision")
+                self.collide = False
+                self._send(
+                    chan, 0, AVDTP_COMMAND, AVDTP_OPEN, bytes([self.int_seid << 2])
+                )
+            self.pending_open = True
+        elif signal == AVDTP_ABORT:
+            self.pending_open = False
+
+        self._send(chan, label, AVDTP_ACCEPT, signal, reply)
+        return True
+
+    def opened(self):
+        """
+        Return whether the peer has connected the transport channel of a
+        stream.
+        """
+        return bool(self.transports)
+
+
+# The policy plugin only connects A2DP again for the devices which have
+# AVRCP, so bluetoothd is left with its AVRCP records on host1
+@host_config(
+    [Bluetoothd(), Pexpect()],
+    [Bluetoothd(), Pexpect(), AvdtpSink()],
+)
+def test_a2dp_open_collision(hosts):
+    host0, host1 = hosts
+
+    source = start_bluetoothctl(host0, "a2dp-source-sbc.bt")
+
+    # The sink is scripted, bluetoothctl is its agent only
+    sink = host1.pexpect.spawn([find_exe("client", "bluetoothctl")])
+    sink.send("power on\n")
+    sink.expect("Changing power on succeeded")
+
+    pair(host0, source, host1, sink)
+
+    source.send(f"connect {host1.bdaddr}\n")
+
+    # Both sides have sent Open and wait for the other one to connect the
+    # transport channel, so the stream is aborted. The policy plugin then
+    # connects again, without collision this time.
+    wait_until(host1.avdtp_sink.opened)

-- 
2.53.0

