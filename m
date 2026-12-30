From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Wed, 30 Dec 2026 16:34:55 +0800
Subject: [PATCH v2 1/2] Input: stmpe-keypad - size the keymap for 12 rows
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-stmpe-keypad-keymap-v2-1-6ffdc4d740d6@gmail.com>
References: <20261230-stmpe-keypad-keymap-v2-0-6ffdc4d740d6@gmail.com>
In-Reply-To: <20261230-stmpe-keypad-keymap-v2-0-6ffdc4d740d6@gmail.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 linux-arm-kernel@lists.infradead.org, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 linux-stm32@st-md-mailman.stormreply.com, linux-input@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798619694; l=1690;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=SYdALsdBABWtMws/a90QnAAF0TIM7dOpINp8ogA/KBo=;
 b=RW+KrOZq/HRb2iyUOHTeDhsbqOFB2BTw/+VytbZPp/wXvDdkX6dS5Kkzqqc8pulYq8wEb7w1A
 5eNPaG9Bi8BDiG/DcssJ4gwAWUTnQHqTRPCmUHWMeTz+X/Jh4CL1CJP
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

STMPE2401 and STMPE2403 support 12 rows, but keypad->keymap[] has room
for 8. If the device tree has keys in rows 8 to 11,
matrix_keypad_build_keymap() writes them past the end of the array at
probe.

Size the keymap for 12 rows, and reject a larger matrix.

Reproduced in a userspace harness under AddressSanitizer. Not tested
on hardware.

Fixes: a4164863e150 ("Input: stmpe - enforce device tree only mode")
Reported-by: Sashiko <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/all/20260804151530.8D0881F000E9@smtp.kernel.org/
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/input/keyboard/stmpe-keypad.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/input/keyboard/stmpe-keypad.c b/drivers/input/keyboard/stmpe-keypad.c
index c295caeecfe0..70ef4a5813a2 100644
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
@@ -365,6 +365,11 @@ static int stmpe_keypad_probe(struct platform_device *pdev)
 	if (error)
 		return error;
 
+	if (rows > STMPE_KEYPAD_MAX_ROWS || cols > STMPE_KEYPAD_MAX_COLS) {
+		dev_err(&pdev->dev, "invalid matrix size %ux%u\n", rows, cols);
+		return -EINVAL;
+	}
+
 	error = matrix_keypad_build_keymap(NULL, NULL, rows, cols,
 					   keypad->keymap, input);
 	if (error)

-- 
2.34.1

