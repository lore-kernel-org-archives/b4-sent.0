From: Joe <joe@sudmix.de>
Date: Sun, 13 Dec 2026 15:50:56 +0100
Subject: [PATCH v2 5/6] auto-t: add SAE test for a changed password
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-sae-ask-again-v2-v2-5-0867ff984377@sudmix.de>
References: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
In-Reply-To: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
To: iwd@lists.linux.dev
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797173485; l=3077;
 i=joe@sudmix.de; s=default; h=from:subject:message-id;
 bh=BojeVYoYqYtSE7aLJIEQjxAn2wzqSbou02gF2OPlEU8=;
 b=Sq7w3Z37czQKV8fg8oP2qtTje9lhWiMyfzP9Vqxm3s0obSndZ03UrY/M4xoENFsoXhif16Egr
 pa6Wmw9KyWHDFBjJrT+DFlQoz53b06hhsqFUxpPvgFVwkQXnHTM0gPI
X-Developer-Key: i=joe@sudmix.de; a=ed25519;
 pk=vaX11uVm57me/1N8otNmzMMnsE+f0U3/Hi9TCPbnvZM=
X-Endpoint-Received: by B4 Relay for joe@sudmix.de/default with auth_id=1151
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A known WPA3 network whose password was changed on the AP: the first
Connect() fails with the saved passphrase, the next one asks the
agent and connects. The AP rejects our Confirm here.
---
 autotests/testSAE/password_changed_test.py     | 74 ++++++++++++++++++++++++++
 autotests/testSAE/profiles/ssidSAE.psk.changed |  2 +
 2 files changed, 76 insertions(+)

diff --git a/autotests/testSAE/password_changed_test.py b/autotests/testSAE/password_changed_test.py
new file mode 100755
index 0000000..346fccb
--- /dev/null
+++ b/autotests/testSAE/password_changed_test.py
@@ -0,0 +1,74 @@
+#!/usr/bin/python3
+
+import unittest
+import sys
+
+sys.path.append('../util')
+import iwd
+from iwd import IWD
+from iwd import PSKAgent
+from iwd import NetworkType
+from hostapd import HostapdCLI
+
+class Test(unittest.TestCase):
+
+    def validate_ask_again(self):
+        # A known network whose password was changed on the AP
+        IWD.copy_to_storage("profiles/ssidSAE.psk.changed", name="ssidSAE.psk")
+        self.hostapd.wait_for_event("AP-ENABLED")
+
+        wd = IWD(True)
+        psk_agent = PSKAgent("secret123")
+        wd.register_psk_agent(psk_agent)
+
+        devices = wd.list_devices(1)
+        self.assertIsNotNone(devices)
+        device = devices[0]
+
+        network = device.get_ordered_network('ssidSAE')
+        self.assertEqual(network.type, NetworkType.psk)
+
+        condition = 'not obj.connected'
+        wd.wait_for_object_condition(network.network_object, condition)
+
+        # The saved passphrase is used and fails
+        with self.assertRaises(iwd.FailedEx):
+            network.network_object.connect()
+
+        self.assertEqual(psk_agent.passphrases, ["secret123"])
+
+        # The next Connect asks the agent instead of retrying the saved one
+        network.network_object.connect()
+
+        self.assertEqual(psk_agent.passphrases, [])
+
+        condition = 'obj.state == DeviceState.connected'
+        wd.wait_for_object_condition(device, condition)
+
+        device.disconnect()
+
+        condition = 'not obj.connected'
+        wd.wait_for_object_condition(network.network_object, condition)
+
+        wd.unregister_psk_agent(psk_agent)
+
+    def test_ask_again_after_rejected_confirm(self):
+        # The AP rejects our Confirm
+        self.validate_ask_again()
+
+    def setUp(self):
+        self.hostapd.default()
+
+    def tearDown(self):
+        IWD.clear_storage()
+
+    @classmethod
+    def setUpClass(cls):
+        cls.hostapd = HostapdCLI(config='ssidSAE.conf')
+
+    @classmethod
+    def tearDownClass(cls):
+        IWD.clear_storage()
+
+if __name__ == '__main__':
+    unittest.main(exit=True)
diff --git a/autotests/testSAE/profiles/ssidSAE.psk.changed b/autotests/testSAE/profiles/ssidSAE.psk.changed
new file mode 100644
index 0000000..ae5caf4
--- /dev/null
+++ b/autotests/testSAE/profiles/ssidSAE.psk.changed
@@ -0,0 +1,2 @@
+[Security]
+Passphrase=secret-before-change

-- 
2.53.0

