From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Mon, 07 Dec 2026 15:18:46 +0800
Subject: [PATCH] Input: atkbd - skip deactivate for HONOR XWC-P's internal
 keyboard
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-honor-v1-1-bec5533ede5d@linux.dev>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNz3Yz8vPwi3VSLFENjYzNDAzNTYyWg2oKi1LTMCrA50bEQfnFpUlZ
 qcglIs1JtLQB4Nmf1aQAAAA==
X-Change-ID: 20261207-honor-e8d133610653
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Hans de Goede <hansg@kernel.org>
Cc: linux-input@vger.kernel.org, Rey Sky <2649730335git@gmail.com>, 
 stable@kernel.org, Cryolitia PukNgae <cryolitia.pukngae@linux.dev>, 
 zhanjun@uniontech.com, Mingcong Bai <jeffbai@aosc.io>, 
 Kexy Biscuit <kexybiscuit@aosc.io>, kernel@uniontech.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796627936; l=2030;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=Bu15Ey1P+G/lMOEVGQRNBBlsSuX3wzt4WgYKoEhRJ+s=;
 b=4Rh4befxYYOAp07IM4c3T1W5FOms0tiCfcGp0dt2rANZUxPYA/h16mvx99gcBQyFqCz2MwDYt
 UMD9AobV4ZIBiUrK3+txsZgP8ez0m5K28q84JRtBUW3CYDL3sPZZJyF
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After commit 9cf6e24c9fbf17e52de9fff07f12be7565ea6d61 ("Input: atkbd -
do not skip atkbd_deactivate() when skipping ATKBD_CMD_GETID"), HONOR
XWC-P, aka HONOR MagicBook 16 2026's internal keyboard stops
working. Adding the atkbd_deactivate_fixup quirk fixes it.

DMI: HONOR XWC-P/XWC-P-PCB, BIOS 1.09 03/19/2026

Fixes: 9cf6e24c9fbf17e52de9fff07f12be7565ea6d61 ("Input: atkbd - do not skip atkbd_deactivate() when skipping ATKBD_CMD_GETID")
Tested-by: Rey Sky <2649730335git@gmail.com>
Cc: stable@kernel.org
Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
We have encountered the same issue across a vast number of HONOR-manufactured laptops—in fact, it appears to affect their entire product lineup (we have yet to find a single model that does not require this quirk). As it stands, the keyboards on these devices do not work out-of-the-box with the kernel. Should we consider applying this quirk to the entire HONOR brand, rather than waiting for individual user reports and adding them one by one?

Cc: zhanjun@uniontech.com
Cc: Mingcong Bai <jeffbai@aosc.io>
Cc: Kexy Biscuit <kexybiscuit@aosc.io>
Cc: kernel@uniontech.com
---
 drivers/input/keyboard/atkbd.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/drivers/input/keyboard/atkbd.c b/drivers/input/keyboard/atkbd.c
index 019cfa8553f9..9e77abcf6031 100644
--- a/drivers/input/keyboard/atkbd.c
+++ b/drivers/input/keyboard/atkbd.c
@@ -1919,6 +1919,14 @@ static const struct dmi_system_id atkbd_dmi_quirk_table[] __initconst = {
 		},
 		.callback = atkbd_deactivate_fixup,
 	},
+	{
+		/* HONOR MagicBook Pro 16 2026 */
+		.matches = {
+			DMI_MATCH(DMI_SYS_VENDOR, "HONOR"),
+			DMI_MATCH(DMI_PRODUCT_NAME, "XWC-P"),
+		},
+		.callback = atkbd_deactivate_fixup,
+	},
 	{
 		/* HONOR MagicBook Pro 14 2026 */
 		.matches = {

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261207-honor-e8d133610653

Best regards,
--  
Cryolitia PukNgae <cryolitia.pukngae@linux.dev>

