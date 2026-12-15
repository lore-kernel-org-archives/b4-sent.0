From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 14 Dec 2026 21:29:13 -0600
Subject: [PATCH] Input: spaceball - zero the driver state on allocation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-kbug-l2855-v1-1-4c683af63ae7@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAAm0IGsC/yXMTQ5AMBBA4avIrDXR+itXEQutKYMgLSIRd1csv
 8V7Fzi0hA7K4AKLBzlaZg8eBqD7Zu6QUesNIhIZFzxho9o7NgmZpkxJaUwRFybTOfhgtWjo/GZ
 V/dvtakC9vQe47weQZO8/bgAAAA==
X-Change-ID: 20261214-kbug-l2855-b88ff939f6c7
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797305354; l=1667;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=VjPLQR9eUv7LDY5pg6qjGemYiaf+Z59jMVQjJ2vXOHA=;
 b=nkFrXLvQ36WeI0q8JnhwQOLsOQM2x+4DK3GLnhgheaopzh3cE/1DOVGF55vSglIG95qi3GeUV
 PzuQ04eZ0/BBXz58tK7nZAUUbOMBfeaiTfBFkONVYDZf/AJY7+D/m6C
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

spaceball_connect() allocates struct spaceball with kmalloc_obj() and
never sets idx or escape before serio_open() enables the receive
handler. The first bytes received are then stored at data[idx++] with
an uninitialized signed idx, which can write before the buffer.

Allocate the structure with kzalloc_obj() so both fields start at zero.

Found by a static analysis tool.

Fixes: 17dd3f0f7aa7 ("[PATCH] drivers/input/joystick: convert to dynamic input_dev allocation")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/input/joystick/spaceball.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/input/joystick/spaceball.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/input/joystick/spaceball.c b/drivers/input/joystick/spaceball.c
index 1af299a41d13..8f0ab32fc082 100644
--- a/drivers/input/joystick/spaceball.c
+++ b/drivers/input/joystick/spaceball.c
@@ -199,7 +199,7 @@ static int spaceball_connect(struct serio *serio, struct serio_driver *drv)
 	if ((id = serio->id.id) > SPACEBALL_MAX_ID)
 		return -ENODEV;
 
-	spaceball = kmalloc_obj(*spaceball);
+	spaceball = kzalloc_obj(*spaceball);
 	input_dev = input_allocate_device();
 	if (!spaceball || !input_dev)
 		goto fail1;

---
base-commit: 4d9765c05ced135d791044b37822c17e99acfc69
change-id: 20261214-kbug-l2855-b88ff939f6c7

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

