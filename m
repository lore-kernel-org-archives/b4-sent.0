From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 20 Dec 2026 17:07:07 +0800
Subject: [PATCH] Input: hideep - check the reported key index
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-hideep-key-index-v1-1-d8ffed26162b@gmail.com>
X-B4-Tracking: v=1; b=H4sIALqaJ2sC/2WMywrCMBBFf6XM2oE0ohB/RVwkk6sZhVgSlUrpv
 5vo0uW5j7NQRVFUOgwLFby06j03GDcDSfL5AtbYmKyx+9Faw0kjMPENb9YcMbPbua0zgmjEUbt
 NBWedv8rj6cf1Ga6QR/f0RfAVHIrPknr0Z+w9resH9RDGRpwAAAA=
X-Change-ID: 20261220-hideep-key-index-959390ced0c9
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-input@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757626; l=1702;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=B8idosf1MSABSEt2ak8L9wjRakGJviFkGQ3Zq5L4Rpk=;
 b=8OD5lWBAMFCRwc4exyFV2x5G21IwUrreGSvl5yq2+/UWL9X3A180xpAQrOEMwDKpnJsl0UCXK
 XyoU+aRJvZOD2uTFGRdPLpg+5wDHvcmLv726ZkLHGG8En+X3bQmATQR
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A key index of 3 or more, from a faulty controller or a corrupted I2C
read, makes hideep_parse_and_report() read past ts->key_codes[] and take
the key code from dwz_info. If that value matches a declared key, user
space sees a key press that did not happen.

The index is the low nibble of the key byte, and key_codes[] has
HIDEEP_KEY_MAX (3) entries.

Skip key events whose index has no configured key code.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under UBSAN. Not tested on hardware.

Fixes: 842ff286166e ("Input: add support for HiDeep touchscreen")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/input/touchscreen/hideep.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/input/touchscreen/hideep.c b/drivers/input/touchscreen/hideep.c
index 9384657ece7e..adcd4cb126d1 100644
--- a/drivers/input/touchscreen/hideep.c
+++ b/drivers/input/touchscreen/hideep.c
@@ -741,9 +741,13 @@ static void hideep_parse_and_report(struct hideep_ts *ts)
 	key_count = min(key_count, HIDEEP_KEY_MAX);
 	for (i = 0; i < key_count; i++) {
 		u8 key_data = keys[i * 2];
+		u8 key_idx = key_data & HIDEEP_KEY_IDX_MASK;
+
+		if (key_idx >= ts->key_num)
+			continue;
 
 		input_report_key(ts->input_dev,
-				 ts->key_codes[key_data & HIDEEP_KEY_IDX_MASK],
+				 ts->key_codes[key_idx],
 				 key_data & HIDEEP_KEY_PRESSED_MASK);
 	}
 

---
base-commit: d8988f220cfd6574aeb34153ddaf561434866e4b
change-id: 20261220-hideep-key-index-959390ced0c9

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

