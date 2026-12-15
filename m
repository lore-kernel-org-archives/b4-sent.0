From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 01:43:12 +0100
Subject: [PATCH v4 4/4] test: button: add test for monitor subcommand
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-button-live-monitor-v4-4-c525e7dfac94@protonmail.com>
References: <20261215-b4-button-live-monitor-v4-0-c525e7dfac94@protonmail.com>
In-Reply-To: <20261215-b4-button-live-monitor-v4-0-c525e7dfac94@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, David Heidelberg <david@ixit.cz>, 
 Simon Glass <sjg@chromium.org>, Petr Hodina <petr.hodina@protonmail.com>, 
 Marek Vasut <marek.vasut+renesas@mailbox.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797295391; l=2955;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=oCzKcR3ZV9eaCJxkPWQAVgykANFI+APggxZticWUBv0=;
 b=ipXCT+zIYJP79dPex4nR5XmWWgWIgafjNdVB7Ftqv1eidxffpVMHcyEUaqOyExkqdLX5CKOtT
 A9H2Q8xUWG5DObjr/vA9UacYWB/5M3rcOBwNm1rrLjur663v5GptIqA
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Check that 'button monitor' shows the state next to each button: set the
GPIO behind button1 and check that its line reads 'on' then clear it and
check for 'off'. Also check that the command returns 0 after its timeout.

Check that a timeout of 0 runs until Ctrl-C is pressed using a raw
terminal so that the character reaches the command instead of killing
sandbox and that an invalid timeout is rejected.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 test/py/tests/test_button.py | 47 ++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 47 insertions(+)

diff --git a/test/py/tests/test_button.py b/test/py/tests/test_button.py
index f3f68169e14..8418da1085d 100644
--- a/test/py/tests/test_button.py
+++ b/test/py/tests/test_button.py
@@ -2,6 +2,8 @@
 
 """Tests for the button command"""
 
+import re
+
 import pytest
 
 @pytest.mark.boardspec('sandbox')
@@ -37,3 +39,48 @@ def test_button_return_code(ubman):
     response = ubman.run_command('button nonexistent-button; echo rc:$?')
     assert('not found' in response)
     assert('rc:1' in response)
+
+@pytest.mark.boardspec('sandbox')
+@pytest.mark.buildconfigspec('cmd_button')
+@pytest.mark.buildconfigspec('cmd_gpio')
+def test_button_monitor(ubman):
+    """Test the live monitor shows each button's state and exits on timeout"""
+
+    # Each line is the label padded to 15 characters, a space, then the state
+    ubman.run_command('gpio set a3; gpio input a3')
+    response = ubman.run_command('button monitor 200; echo rc:$?')
+    assert('Button monitor' in response)
+    assert(re.search(r'^button1 {9}on\b', response, re.M))
+    assert('button2' in response)
+    assert('rc:0' in response)
+
+    ubman.run_command('gpio clear a3; gpio input a3')
+    response = ubman.run_command('button monitor 200; echo rc:$?')
+    assert(re.search(r'^button1 {9}off\b', response, re.M))
+    assert('rc:0' in response)
+
+@pytest.mark.boardspec('sandbox')
+@pytest.mark.buildconfigspec('cmd_button')
+def test_button_monitor_ctrlc(ubman):
+    """Test that a timeout of 0 runs until Ctrl-C is pressed"""
+
+    # Use a raw terminal so the character reaches the command
+    # (sandbox turns Ctrl-C into SIGINT)
+    ubman.restart_uboot_with_flags(['-t', 'raw'])
+    try:
+        ubman.run_command('button monitor 0', wait_for_prompt=False)
+        ubman.wait_for('Ctrl-C to quit')
+        ubman.ctrlc()
+        response = ubman.run_command('echo alive')
+        assert('alive' in response)
+    finally:
+        ubman.restart_uboot()
+
+@pytest.mark.boardspec('sandbox')
+@pytest.mark.buildconfigspec('cmd_button')
+def test_button_monitor_bad_timeout(ubman):
+    """Test that an invalid monitor timeout is rejected"""
+
+    response = ubman.run_command('button monitor abc; echo rc:$?')
+    assert('Button monitor' not in response)
+    assert('rc:1' in response)

-- 
2.56.1

