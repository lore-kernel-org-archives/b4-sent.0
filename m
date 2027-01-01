From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Fri, 01 Jan 2027 14:09:24 +0800
Subject: [PATCH v3 1/2] Input: stmpe-keypad - size the keymap for 12 rows
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-stmpe-keypad-keymap-v3-1-62ca78e3e65d@gmail.com>
References: <20270101-stmpe-keypad-keymap-v3-0-62ca78e3e65d@gmail.com>
In-Reply-To: <20270101-stmpe-keypad-keymap-v3-0-62ca78e3e65d@gmail.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: linux-input@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-stm32@st-md-mailman.stormreply.com, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798783763; l=1822;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=hLcXd4SQWtaS0Bfd8Wl23L4wi58bZWngytMgJIK4jo4=;
 b=vkMMbAShLOqlW6Fv0VgQ56UDlPP7HXjvqmCX9OZ9YwK6ZH7yQDpWWT3wo8qPi/LX9vvh2hKIi
 YqDadlYMMHGAmax9TtpYgLezugQbKMiWQVYT1WBfZoC3YaY0Fh2oEQO
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

STMPE2401 and STMPE2403 support 12 rows, but keypad->keymap[] has room
for 8. If the device tree has keys in rows 8 to 11,
matrix_keypad_build_keymap() writes them past the end of the array at
probe.

Size the keymap for 12 rows, and reject a matrix larger than the chip
supports. STMPE1801 has no entry in stmpe_keypad_variants[], so its
keypad is now rejected at probe.

Reproduced in a userspace harness under AddressSanitizer. Not tested
on hardware.

Fixes: a4164863e150 ("Input: stmpe - enforce device tree only mode")
Reported-by: Sashiko <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/all/20260804151530.8D0881F000E9@smtp.kernel.org/
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/input/keyboard/stmpe-keypad.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/input/keyboard/stmpe-keypad.c b/drivers/input/keyboard/stmpe-keypad.c
index c295caeecfe0..f58438bc77ec 100644
--- a/drivers/input/keyboard/stmpe-keypad.c
+++ b/drivers/input/keyboard/stmpe-keypad.c
@@ -43,7 +43,7 @@
 #define STMPE_KEYPAD_MAX_DEBOUNCE	127
 #define STMPE_KEYPAD_MAX_SCAN_COUNT	15
 
-#define STMPE_KEYPAD_MAX_ROWS		8
+#define STMPE_KEYPAD_MAX_ROWS		12
 #define STMPE_KEYPAD_MAX_COLS		8
 #define STMPE_KEYPAD_ROW_SHIFT		3
 #define STMPE_KEYPAD_KEYMAP_MAX_SIZE \
@@ -365,6 +365,12 @@ static int stmpe_keypad_probe(struct platform_device *pdev)
 	if (error)
 		return error;
 
+	if (rows > keypad->variant->max_rows ||
+	    cols > keypad->variant->max_cols) {
+		dev_err(&pdev->dev, "invalid matrix size %ux%u\n", rows, cols);
+		return -EINVAL;
+	}
+
 	error = matrix_keypad_build_keymap(NULL, NULL, rows, cols,
 					   keypad->keymap, input);
 	if (error)

-- 
2.34.1

