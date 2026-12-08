From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Tue, 08 Dec 2026 11:47:03 +0800
Subject: [PATCH v3] Input: atkbd - skip deactivate for all HONOR laptops
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-honor-v3-1-a98dd1ba78e9@linux.dev>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NwQ7CIBAFf8XsWUyBUIkn/8N4KLC1awwYaElN0
 38X6sUYj5O8mbdAwkiY4LRbIGKmRMEXkPsd2KHzN2TkCoNoRMtFc2RD8CEy1I5L2fKmVRLK9hm
 xp3nrXK4fTpO5ox2rXBcDpTHE13aUed39NjNnnBm0SkmJDpU7P8hP88FhhtrM4q8limV7o63V2
 mjsvq11Xd8DGk+q4gAAAA==
X-Change-ID: 20261207-honor-e8d133610653
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Hans de Goede <hansg@kernel.org>
Cc: linux-input@vger.kernel.org, Rey Sky <2649730335git@gmail.com>, 
 stable@kernel.org, Cryolitia PukNgae <cryolitia.pukngae@linux.dev>, 
 zhanjun@uniontech.com, Mingcong Bai <jeffbai@aosc.io>, 
 Kexy Biscuit <kexybiscuit@aosc.io>, kernel@uniontech.com, 
 Donglin Lyu <donglin_lyu@outlook.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796701634; l=2469;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=flTFCV782KFkUBQeeJsaUsGqxD1uiEk0e0CRDLUjiSc=;
 b=2sfMJQRQnFaGVLdZjnV4xGDXN9vKgHV5eVZfAqmiT2/NfeyYOfTUo1Jh5QBkwtjDRGvfgPvg8
 TIKsqZFlI+FBq3KVaGllBn2Gb4z1+FFdwlldT+68s5rOi7Ieddse9k2
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Several HONOR laptops require the atkbd_deactivate_fixup quirk for
their internal keyboards to work. In addition to the already quirked
BCC-N, FMB-P and ZQC-P models, the same issue has now been reported
on the XWC-P (HONOR MagicBook Pro 16 2026).

So far, no HONOR laptop has been found that does not require this
quirk. Since deactivating the keyboard during probe is not strictly
necessary, replace the model-specific HONOR entries with a single
vendor-wide quirk instead of adding individual models as they are
reported.

Fixes: 9cf6e24c9fbf17e52de9fff07f12be7565ea6d61 ("Input: atkbd - do not skip atkbd_deactivate() when skipping ATKBD_CMD_GETID")
Tested-by: Rey Sky <2649730335git@gmail.com> # XWC-P
Cc: stable@kernel.org
Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
Cc: zhanjun@uniontech.com
Cc: Mingcong Bai <jeffbai@aosc.io>
Cc: Kexy Biscuit <kexybiscuit@aosc.io>
Cc: kernel@uniontech.com
Cc: Donglin Lyu <donglin_lyu@outlook.com>
---
Changes in v3:
- Skip deactivate for all HONOR laptops instead of adding new one
- Link to v2: https://patch.msgid.link/20261207-honor-v2-1-cfb8cc88b8ea@linux.dev

Changes in v2:
- oversight
- Link to v1: https://patch.msgid.link/20261207-honor-v1-1-bec5533ede5d@linux.dev

To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
To: Hans de Goede <hansg@kernel.org>
Cc: linux-input@vger.kernel.org
---
 drivers/input/keyboard/atkbd.c | 16 ----------------
 1 file changed, 16 deletions(-)

diff --git a/drivers/input/keyboard/atkbd.c b/drivers/input/keyboard/atkbd.c
index 019cfa8553f9..87ba5f79ff6e 100644
--- a/drivers/input/keyboard/atkbd.c
+++ b/drivers/input/keyboard/atkbd.c
@@ -1908,22 +1908,6 @@ static const struct dmi_system_id atkbd_dmi_quirk_table[] __initconst = {
 	{
 		.matches = {
 			DMI_MATCH(DMI_SYS_VENDOR, "HONOR"),
-			DMI_MATCH(DMI_PRODUCT_NAME, "BCC-N"),
-		},
-		.callback = atkbd_deactivate_fixup,
-	},
-	{
-		.matches = {
-			DMI_MATCH(DMI_SYS_VENDOR, "HONOR"),
-			DMI_MATCH(DMI_PRODUCT_NAME, "FMB-P"),
-		},
-		.callback = atkbd_deactivate_fixup,
-	},
-	{
-		/* HONOR MagicBook Pro 14 2026 */
-		.matches = {
-			DMI_MATCH(DMI_SYS_VENDOR, "HONOR"),
-			DMI_MATCH(DMI_PRODUCT_NAME, "ZQC-P"),
 		},
 		.callback = atkbd_deactivate_fixup,
 	},

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261207-honor-e8d133610653

Best regards,
--  
Cryolitia PukNgae <cryolitia.pukngae@linux.dev>

