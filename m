From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Wed, 30 Dec 2026 16:34:56 +0800
Subject: [PATCH v2 2/2] Input: stmpe-keypad - ignore key data outside the
 keymap
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-stmpe-keypad-keymap-v2-2-6ffdc4d740d6@gmail.com>
References: <20261230-stmpe-keypad-keymap-v2-0-6ffdc4d740d6@gmail.com>
In-Reply-To: <20261230-stmpe-keypad-keymap-v2-0-6ffdc4d740d6@gmail.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 linux-arm-kernel@lists.infradead.org, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 linux-stm32@st-md-mailman.stormreply.com, linux-input@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798619694; l=1379;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=3Xwa+qfEMI7jtnnLEIfZ/hYN00yWmv+QUlllyU89GFQ=;
 b=YhPiALIfymXGNQmhdXcWxUklIeAaoYPMD4hxPmosu2k2GeprVMmqe6HJMgnO2934S38fgryH6
 V6eJs9QIq9OCY9qH0uZff1K5i7+CZmAXw43QLEPiLnTiUTgbas3Wed3
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the keypad controller reports a key in row 12, 13 or 14, the
interrupt handler reads past the end of keypad->keymap[]. The value
read there can show up as a key event that did not happen. A faulty
chip or a corrupted bus read can give such a row.

The handler skips only row 15 (no key). Rows 12 to 14 give scan codes
96 to 119, and the keymap has 96 entries.

Skip key data whose scan code is outside the keymap.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 76f10845318b ("input: Add STMPE keypad driver")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/input/keyboard/stmpe-keypad.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/input/keyboard/stmpe-keypad.c b/drivers/input/keyboard/stmpe-keypad.c
index 70ef4a5813a2..617c9f6adaa3 100644
--- a/drivers/input/keyboard/stmpe-keypad.c
+++ b/drivers/input/keyboard/stmpe-keypad.c
@@ -184,6 +184,9 @@ static irqreturn_t stmpe_keypad_irq(int irq, void *dev)
 			== STMPE_KPC_DATA_NOKEY_MASK)
 			continue;
 
+		if (code >= STMPE_KEYPAD_KEYMAP_MAX_SIZE)
+			continue;
+
 		input_event(input, EV_MSC, MSC_SCAN, code);
 		input_report_key(input, keypad->keymap[code], !up);
 		input_sync(input);

-- 
2.34.1

