From: Simon Meng <ghoker51@protonmail.com>
Date: Thu, 17 Dec 2026 20:19:41 +0800
Subject: [PATCH 2/2] mtd: rawnand: meson: wait for NAND reset to complete
 before READID
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-meson-nand-reset-v1-2-7b14549199e5@protonmail.com>
References: <20261217-b4-meson-nand-reset-v1-0-7b14549199e5@protonmail.com>
In-Reply-To: <20261217-b4-meson-nand-reset-v1-0-7b14549199e5@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Dario Binacchi <dario.binacchi@amarulasolutions.com>, 
 Michael Trimarchi <michael@amarulasolutions.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Arseniy Krasnov <avkrasnov@salutedevices.com>, u-boot-amlogic@groups.io, 
 Simon Meng <ghoker51@protonmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1689;
 i=ghoker51@protonmail.com; s=lx06-pgp; h=from:subject:message-id;
 bh=7XcKs70kSgbOvAVRUJ+ty9WYzuEIJ4ZJU0N2mnmV6XY=;
 b=owEBiQJ2/ZANAwAIAbb8b0UVDum0AcsmYgBrI9NiDk+ryQtxS6BTZM4rzpfPj9TTU/A4+j/cp
 MWUs/MTsMmJAk8EAAEIADkWIQQqIafb7oLS167ZbQ62/G9FFQ7ptAUCayPTYhsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwyLDIACgkQtvxvRRUO6bTPkg//WF6hchvYUuxbf1dxcnA5ZeeClroe4Id
 usgcgRBy++GKVDMc0aCu9jih2rItTC5u0qv+a32LEqFeUplAW3fak8lKn9wULwVmZHqT4Vj5bbz
 65G+cxGA1zMFD0AbWIcnxlaVSuW3ddcfORZk8/3oPH79TZIQd8qbyyhy4tcCwq7J4UjbF35e08V
 im4wqQlFAChOs7Uvo2dbr5WVdESVX95r0jLjgIrW6mdZdLsr9ysuTf/Y3KI1XdCJEf9XETtRndc
 0+j6oFCuIbqFV52frIZ2KsX9+E0X7LXs4hSK8jeZLfZBfUa9cNlitpzjRGE3lA14iPIvollfRpa
 y2mKn2b8pEtKy+y5ydj6HAoAse27s9FCYX2xCvSqaz4HHlUO89cMqU6RPHSdu/le9/xdjFXCJsz
 s5seRK2ro323Ok1he+wZunmDB5wjog19gD9Clb8UclnG6ljVPbJ+i/QsWLC+VXKZboFlod6FKOy
 lgyV2xnf8xbu40UXC/bmUC/r9NLeOWXvX1vehM9VzS2q3VHEwDY8QuX27qOSzoqmy4yAgsqMBT+
 L9UgVCtCgp66ZHu23ldmz+eNS/O1C2XRhEBytq2FqZ9rRyHSertcLnHh31/1OwJn30zulmxiqjD
 A/VyCZL56FCVTFkQ0f3THIM8hLOQwIq6vtJvb9qZr5N0cvQwEjxs=
X-Developer-Key: i=ghoker51@protonmail.com; a=openpgp;
 fpr=2A21A7DBEE82D2D7AED96D0EB6FC6F45150EE9B4
X-Endpoint-Received: by B4 Relay for ghoker51@protonmail.com/lx06-pgp with auth_id=1910
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nand_reset_op() issues RESET without address cycles. This skips the
wait in meson_nfc_nand_cmd_function(), allowing nand_scan_ident() to
send READID while the chip is still busy resetting. Identification can
then fail with -ENODEV.

On a Xiaomi LX06 with a Toshiba TC58BVG0S3, back-to-back RESET and
READID returned 00 ff instead of 98 f1 in all 1000 iterations. A
downstream fix that waited for ready after RESET had no failures in
1000 iterations during the same boot.

Allow tWB and drain the command pipeline before polling NAND status.
Leave status mode once the chip is ready, as for READ0 and PARAM.

Fixes: c2e8c4d09a7a ("mtd: rawnand: Meson NAND controller support")
Signed-off-by: Simon Meng <ghoker51@protonmail.com>
---
 drivers/mtd/nand/raw/meson_nand.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/drivers/mtd/nand/raw/meson_nand.c b/drivers/mtd/nand/raw/meson_nand.c
index 3017b994..34295c72 100644
--- a/drivers/mtd/nand/raw/meson_nand.c
+++ b/drivers/mtd/nand/raw/meson_nand.c
@@ -851,6 +851,19 @@ static void meson_nfc_nand_cmd_function(struct mtd_info *mtd, unsigned int comma
 			nand_wait_ready(mtd);
 			nand_exit_status_op(chip);
 		}
+	} else if (command == NAND_CMD_RESET) {
+		struct meson_nfc *nfc = nand_get_controller_data(chip);
+
+		/* Allow tWB after RESET before polling the status register. */
+		meson_nfc_cmd_idle(nfc, NAND_TWB_TIME_CYCLE);
+		meson_nfc_drain_cmd(nfc);
+		if (meson_nfc_wait_cmd_finish(nfc, CMD_DRAIN_TIMEOUT_US)) {
+			dev_err(nfc->dev, "Timed out sending NAND RESET\n");
+			return;
+		}
+
+		nand_wait_ready(mtd);
+		nand_exit_status_op(chip);
 	}
 }
 

-- 
2.56.1

