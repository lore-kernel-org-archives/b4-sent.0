From: Joe <joe@sudmix.de>
Date: Sun, 13 Dec 2026 15:50:57 +0100
Subject: [PATCH v2 6/6] auto-t: test SAE password change, early Confirm
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-sae-ask-again-v2-v2-6-0867ff984377@sudmix.de>
References: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
In-Reply-To: <20261213-sae-ask-again-v2-v2-0-0867ff984377@sudmix.de>
To: iwd@lists.linux.dev
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797173485; l=1446;
 i=joe@sudmix.de; s=default; h=from:subject:message-id;
 bh=uWrxns29JVj/slrSOhi/tI1ybPI59u7TdwmP4e4R7yA=;
 b=frX8QmbjlVHjEy3xtQOCfu6gq09aQ9IBvVOdWhnagg1QCDJwCQcvlnrzfqUZF7j4KXKT7KfAo
 cJbUE218EHqCYyhFoP5OOlO93NzU+/fDQW9Sf1hZrpC7h7XBUUUnXrg
X-Developer-Key: i=joe@sudmix.de; a=ed25519;
 pk=vaX11uVm57me/1N8otNmzMMnsE+f0U3/Hi9TCPbnvZM=
X-Endpoint-Received: by B4 Relay for joe@sudmix.de/default with auth_id=1151
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The same with an AP that sends its Confirm without waiting for ours
(sae_confirm_immediate=1). Its Confirm does not verify, and its
rejection of ours never reaches iwd. HostapdCLI.set_value() needs a
default in the config to restore, hence sae_confirm_immediate=0
(hostapd's default) in ssidSAE.conf.
---
 autotests/testSAE/password_changed_test.py | 6 ++++++
 autotests/testSAE/ssidSAE.conf             | 1 +
 2 files changed, 7 insertions(+)

diff --git a/autotests/testSAE/password_changed_test.py b/autotests/testSAE/password_changed_test.py
index 346fccb..259edc4 100755
--- a/autotests/testSAE/password_changed_test.py
+++ b/autotests/testSAE/password_changed_test.py
@@ -56,6 +56,12 @@ class Test(unittest.TestCase):
         # The AP rejects our Confirm
         self.validate_ask_again()
 
+    def test_ask_again_after_unverified_confirm(self):
+        # The AP sends its Confirm without waiting for ours, which then
+        # does not verify
+        self.hostapd.set_value('sae_confirm_immediate', '1')
+        self.validate_ask_again()
+
     def setUp(self):
         self.hostapd.default()
 
diff --git a/autotests/testSAE/ssidSAE.conf b/autotests/testSAE/ssidSAE.conf
index 4ec254a..0faa4d8 100644
--- a/autotests/testSAE/ssidSAE.conf
+++ b/autotests/testSAE/ssidSAE.conf
@@ -9,3 +9,4 @@ sae_password=secret123
 sae_groups=19
 ieee80211w=2
 sae_pwe=0
+sae_confirm_immediate=0

-- 
2.53.0

