From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 29 Dec 2026 15:25:42 +0800
Subject: [PATCH] Input: stmpe-keypad - ignore key data outside the keymap
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-stmpe-keypad-keymap-v1-1-7dc35b62b826@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHVgM2sC/22MSw7CMAxEr1J5TaTUfApcpWLhpIYa1BDFBbWqe
 ncS2LIavdHMW0A5CSucqwUSv0XlGTLUmwp8T+HGRrrMgBYPNeLJ6DhENg+eI3UlBooGjw3b/c5
 uG/SQnzHxVaavtb38WF/uzn4sqrJwpGxcouD7Uv2Tlgms6wc6l775ogAAAA==
X-Change-ID: 20261229-stmpe-keypad-keymap-287e0540372c
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, linux-input@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, 
 linux-stm32@st-md-mailman.stormreply.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798529141; l=1504;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=8bezBvFkivUNHkqmIS06TuI1ZeVcvCuw06824vaGqh4=;
 b=YcJA0PlkezF1PUXfNDsR1/fjzXXg2spZU02i+6ZC6Vj1LqzSMtzV3wNo20fQzepJDyGIhNyKL
 EVgRK4CPgHuB3vRJBVlYglBOQ/VgM3RGHTI+782T/O9aOOW1fXco2iI
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the keypad controller reports a key in row 8 or higher, the
interrupt handler reads past the end of keypad->keymap[]. The value
read there can show up as a key event that did not happen. A faulty
chip or a corrupted bus read can give such a row.

The handler skips only row 15 (no key). Rows 8 to 14 give scan codes
64 to 119, and the keymap has 64 entries.

Skip key data whose scan code is outside the keymap.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under AddressSanitizer. Not tested
on hardware.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/input/keyboard/stmpe-keypad.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/input/keyboard/stmpe-keypad.c b/drivers/input/keyboard/stmpe-keypad.c
index c295caeecfe0..353aed923a6d 100644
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

---
base-commit: 295899b6fd1b6aac9399e15c3b5d8265c9282389
change-id: 20261229-stmpe-keypad-keymap-287e0540372c

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

