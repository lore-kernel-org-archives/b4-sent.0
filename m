From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Fri, 11 Dec 2026 13:01:26 +0800
Subject: [PATCH RFC 1/2] Input: introduce MSC_UNICODE character events
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-input-v1-1-f241b15db982@linux.dev>
References: <20261211-input-v1-0-f241b15db982@linux.dev>
In-Reply-To: <20261211-input-v1-0-f241b15db982@linux.dev>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, Dexuan Cui <decui@microsoft.com>, 
 Harry Cutts <hcutts@chromium.org>, 
 Peter Hutterer <peter.hutterer@who-t.net>, linux-input@vger.kernel.org, 
 linux-doc@vger.kernel.org, zhanjun@uniontech.com, kernel@uniontech.com, 
 Qingyan Li <soragoto@soragoto.io>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796965287; l=3285;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=3ztd0gN49FVK1uU0w4koyfhTceAUuBpR2EePvD09z28=;
 b=cr2oxZm8Ftg78/eWurY3oWWBAEIyTefAlj7qQ2r+FYTqZt4+BO73mRIvQXzxG7TS9Q56Qes+F
 KdmGQaatYBhDattKE2Zrem7Lltz+tM7hfUOClBj2oe19BGa0TgNggJQ
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A programmable input device can already have a resolved character,
rather than a physical key. Translating it to a keycode would depend
on the receiving system's keymap and modifier state.

Introduce an input-only EV_MSC event carrying a Unicode scalar value.
Validate the range in the input core, drop invalid values, preserve
duplicate events and bypass the device's output event callback.

Document the event semantics, including the distinction between the
input event packet boundary and string submission.

Suggested-by: Qingyan Li <soragoto@soragoto.io>
---
 Documentation/input/event-codes.rst    | 17 +++++++++++++++++
 drivers/input/input.c                  | 10 +++++++++-
 include/uapi/linux/input-event-codes.h |  1 +
 3 files changed, 27 insertions(+), 1 deletion(-)

diff --git a/Documentation/input/event-codes.rst b/Documentation/input/event-codes.rst
index 77a6c9b3956d..31ede44acc0c 100644
--- a/Documentation/input/event-codes.rst
+++ b/Documentation/input/event-codes.rst
@@ -299,6 +299,23 @@ A few EV_MSC codes have special meaning:
     unknown.  If the device does not provide this information, the driver must
     not provide it to user space.
 
+* MSC_UNICODE:
+
+  - Reports the submission of one Unicode scalar value, in the range
+    U+0000 to U+10FFFF excluding U+D800 to U+DFFF (surrogate code points).
+    Negative and out-of-range values and surrogate code points are
+    discarded by the input core. NUL, control characters, unassigned
+    code points and noncharacters are not reserved by this interface.
+    The value is not an encoded UTF-8 byte, UTF-16 code unit or keycode.
+  - Each event represents a separate submission, even if the same value
+    is reported consecutively. There is no release or autorepeat state.
+    Consumers interpret the value without applying a keyboard layout or
+    modifier state. The events are delivered only to input handlers,
+    not to the device's event callback.
+  - A device advertises this capability using the MSC_UNICODE bit in
+    its EV_MSC capabilities. SYN_REPORT delimits input event packets as
+    usual; it does not provide atomic submission of a string.
+
 EV_LED
 ------
 
diff --git a/drivers/input/input.c b/drivers/input/input.c
index 4e732519d057..fe88c43c1f7c 100644
--- a/drivers/input/input.c
+++ b/drivers/input/input.c
@@ -271,8 +271,16 @@ static int input_get_disposition(struct input_dev *dev,
 		break;
 
 	case EV_MSC:
-		if (is_event_supported(code, dev->mscbit, MSC_MAX))
+		if (!is_event_supported(code, dev->mscbit, MSC_MAX))
+			break;
+
+		if (code == MSC_UNICODE) {
+			if (value >= 0 && value <= 0x10ffff &&
+			    (value < 0xd800 || value > 0xdfff))
+				disposition = INPUT_PASS_TO_HANDLERS;
+		} else {
 			disposition = INPUT_PASS_TO_ALL;
+		}
 
 		break;
 
diff --git a/include/uapi/linux/input-event-codes.h b/include/uapi/linux/input-event-codes.h
index 4217950e5d16..9e090ee5f638 100644
--- a/include/uapi/linux/input-event-codes.h
+++ b/include/uapi/linux/input-event-codes.h
@@ -965,6 +965,7 @@
 #define MSC_RAW			0x03
 #define MSC_SCAN		0x04
 #define MSC_TIMESTAMP		0x05
+#define MSC_UNICODE		0x06
 #define MSC_MAX			0x07
 #define MSC_CNT			(MSC_MAX+1)
 

-- 
2.56.1

