From: =?utf-8?q?=C4=B0lkecan_Bozdo=C4=9Fan?= <ilkecan@protonmail.com>
Date: Sun, 27 Dec 2026 19:28:37 +0300
Subject: [PATCH 2/2] selftests/hid: test the D-pad in System Control
 collections
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261227-hid-system-control-dpad-v1-2-018ad89630cc@protonmail.com>
References: <20261227-hid-system-control-dpad-v1-0-018ad89630cc@protonmail.com>
In-Reply-To: <20261227-hid-system-control-dpad-v1-0-018ad89630cc@protonmail.com>
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Aseda Aboagye <aaboagye@chromium.org>, Carlos Llamas <cmllamas@google.com>, 
 Terry Tritton <terry.tritton@linaro.org>, Shuah Khan <shuah@kernel.org>
Cc: linux-input@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 =?utf-8?q?=C4=B0lkecan_Bozdo=C4=9Fan?= <ilkecan@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2702;
 i=ilkecan@protonmail.com; h=from:subject:message-id;
 bh=T5y0lBT9BJg4I4LfJC9tMVqeBy55yNCY3hTxcTGAsGc=;
 b=owJ4nJvAy8zAJdZ1b9rU1REyxxhPqyUxZBva/GT+ccTiftw6obbLFax+J49X7gqbfTCh0LlKu
 //rJGmrC/M6SlkYxLgYZMUUWRZmVBfIGM6e2Ss/nRVmDisTyBAGLk4BmEjHOYZ/Fo7OnEFZXaaF
 m6ZHGKTJCf048WrXlOZjU/ziejLV57deYfifcT/h5/wNpzi9uNK2u+69tmJbQ9rD+tUXtm4usdU
 z2f+eBQCrxkz1
X-Developer-Key: i=ilkecan@protonmail.com; a=openpgp;
 fpr=76CC66062AEBDD5C34CB1797FA2693580F3C44C5
X-Endpoint-Received: by B4 Relay for ilkecan@protonmail.com/default with auth_id=2008
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the System Control collection of a Keychron Q6 Max, whose usage
range includes the D-pad. Check that the kernel creates no hat axes for
it, since they make userspace take the keyboard for a joystick.

Also check that the power and "Do Not Disturb" keys are still mapped.

Signed-off-by: İlkecan Bozdoğan <ilkecan@protonmail.com>
---
 tools/testing/selftests/hid/tests/test_keyboard.py | 40 ++++++++++++++++++++++
 1 file changed, 40 insertions(+)

diff --git a/tools/testing/selftests/hid/tests/test_keyboard.py b/tools/testing/selftests/hid/tests/test_keyboard.py
index b3b2bdbf63b7..c7e6067b053d 100644
--- a/tools/testing/selftests/hid/tests/test_keyboard.py
+++ b/tools/testing/selftests/hid/tests/test_keyboard.py
@@ -483,3 +483,43 @@ class TestLEDKeyboard(BaseTest.TestKeyboard):
 class TestPrimaxKeyboard(BaseTest.TestKeyboard):
     def create_device(self):
         return PrimaxKeyboard()
+
+
+class TestSystemControlRange(base.BaseTestCase.TestUhid):
+    """
+    Some keyboards declare a range of System Control usages that includes the
+    D-pad. The D-pad must be ignored there, or userspace takes the keyboard for
+    a joystick.
+    """
+
+    def create_device(self):
+        # fmt: off
+        # Taken from a Keychron Q6 Max
+        report_descriptor = [
+            0x05, 0x01,                    # Usage Page (Generic Desktop)
+            0x09, 0x80,                    # Usage (System Control)
+            0xA1, 0x01,                    # Collection (Application)
+            0x85, 0x03,                    # .Report ID (3)
+            0x19, 0x01,                    # .Usage Minimum (1)
+            0x2A, 0xB7, 0x00,              # .Usage Maximum (183)
+            0x15, 0x01,                    # .Logical Minimum (1)
+            0x26, 0xB7, 0x00,              # .Logical Maximum (183)
+            0x95, 0x01,                    # .Report Count (1)
+            0x75, 0x10,                    # .Report Size (16)
+            0x81, 0x00,                    # .Input (Data,Arr,Abs)
+            0xC0,                          # End Collection
+        ]
+        # fmt: on
+        return base.UHIDTestDevice(
+            name=None, rdesc=report_descriptor, application="System Control"
+        )
+
+    def test_dpad_is_ignored(self):
+        evdev = self.uhdev.get_evdev()
+
+        assert not evdev.has(libevdev.EV_ABS.ABS_HAT0X)
+        assert not evdev.has(libevdev.EV_ABS.ABS_HAT0Y)
+
+        assert evdev.has(libevdev.EV_KEY.KEY_POWER)
+        # libevdev before 1.13.3 does not know the name KEY_DO_NOT_DISTURB
+        assert evdev.has(libevdev.evbit("EV_KEY", 0x24F))

-- 
2.56.1

