From: Rong Chen <rong.chen@amlogic.com>
Date: Tue, 22 Dec 2026 17:50:32 +0800
Subject: [PATCH v2] mmc: meson-gx: Add reset for Response Mode Error Mask
 (RMEM)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-a4_mmc-v2-1-f0fe847ece2a@amlogic.com>
X-B4-Tracking: v=1; b=H4sIAOdHKmsC/2XMQQ7CIBCF4as0sxYDiI268h6mMTCM7SRSGjBE0
 3B3sVuX/8vLt0KmxJTh0q2QqHDmOLfQuw5wsvNIgn1r0FL3SmkprLmHgMJ7487u0KOTEtp5SfT
 g9wbdhtYT51dMn80t6rf+EUUJJY72ZNChR4t0teEZR8Y9xgBDrfUL1arg9J4AAAA=
X-Change-ID: 20261120-a4_mmc-dd4b9b36cb00
To: Ulf Hansson <ulfh@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: linux-mmc@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Rong Chen <rong.chen@amlogic.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797933046; l=1820;
 i=rong.chen@amlogic.com; s=20261116; h=from:subject:message-id;
 bh=7dC81XOKrXGCyv9Nh5foFQM1eruslkR0ghYs4wKXEUI=;
 b=D+R4/LCepHRi2uq0b4zRcqQ1n/XtLWFaajaqRIIIwLM5EIQyR5vFiFEkFca0IBDiQCo/NKHH5
 WIr965V1eIyBRSPwljQsp25sPM8PmOBVKHHTCvzPK3jjPGWk5Rksq4O
X-Developer-Key: i=rong.chen@amlogic.com; a=ed25519;
 pk=vFtPE1jHKfpAuk10u/dq9u25ZzVsUM3t2Sew8vz0YWc=
X-Endpoint-Received: by B4 Relay for rong.chen@amlogic.com/20261116 with auth_id=1539
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For T7 and older SoC families, the RMEM has no effect. Starting from
the SoC family A4, RMEM acts as an interrupt mask for the device status
field received in R1/R1b responses.

By clearing RMEM to zero, we mask these status bits from triggering
unwanted hardware interrupts, leaving all device status validation
to be handled by the software stack. This prevents controller hangs
caused by spurious IRQs under specific device states, where the
unexpected interrupt would block the MMC controller from completing
data transmission on the bus.

Cc: stable@vger.kernel.org # v6.10+
Signed-off-by: Rong Chen <rong.chen@amlogic.com>
---
Changes in v2:
- Clarify that this is a real bug fix with reproduced hang issue.
- Add Cc: stable tag for backporting to stable kernels.
- Link to v1: https://lore.kernel.org/r/20261120-a4_mmc-v1-1-5a84cbcdcace@amlogic.com
---
 drivers/mmc/host/meson-gx-mmc.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/mmc/host/meson-gx-mmc.c b/drivers/mmc/host/meson-gx-mmc.c
index 49df33bbd8e5..9d9b00b199b6 100644
--- a/drivers/mmc/host/meson-gx-mmc.c
+++ b/drivers/mmc/host/meson-gx-mmc.c
@@ -113,6 +113,7 @@
 #define SD_EMMC_CMD_RSP1 0x60
 #define SD_EMMC_CMD_RSP2 0x64
 #define SD_EMMC_CMD_RSP3 0x68
+#define SD_EMMC_CMD_RMEM 0x150
 
 #define SD_EMMC_RXD 0x94
 #define SD_EMMC_TXD 0x94
@@ -1086,6 +1087,9 @@ static void meson_mmc_cfg_init(struct meson_host *host)
 	cfg |= CFG_ERR_ABORT;
 
 	writel(cfg, host->regs + SD_EMMC_CFG);
+
+	/* ignore status in response */
+	writel(0x0, host->regs + SD_EMMC_CMD_RMEM);
 }
 
 static int meson_mmc_card_busy(struct mmc_host *mmc)

---
base-commit: d2616724e01132376c78872b8324f38659af9f28
change-id: 20261120-a4_mmc-dd4b9b36cb00

Best regards,
-- 
Rong Chen <rong.chen@amlogic.com>

