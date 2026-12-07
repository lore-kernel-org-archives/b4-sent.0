From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 07 Dec 2026 13:31:38 +0100
Subject: [PATCH v2] media: i2c: ov13858: clamp minimum analogue and digital
 gain to 1x
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-ov13858-min-gain-v2-1-ca4c3bf897f2@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NzQrCMBCEX6Xs2Ug26U/05HtIDzFu2xXbSFKDU
 vrupnr3MvDBzDcLRApMEY7FAoESR/ZTBrUrwA126knwNTMoqWpUshE+oTaVESNPorc5yDit0Za
 lRAN59gjU8eurPLc/js/Ljdy8ebbGwHH24f39TLj1/ugTChQHRZWsddeYsj71o+X73vkR2nVdP
 7tXxuzCAAAA
X-Change-ID: 20261207-ov13858-min-gain-e8c331a44018
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Hans de Goede <hansg@kernel.org>, Sergey Lebedev <lsa.uz@pm.me>, 
 George Neacsu <geocausa@gmail.com>, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796646698; l=2092;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=QwEa7MLt+cHAAOGRuwtsv4FTSqAeHbhF9+uclkUue20=;
 b=LZbGqDgOaQeWeQHzc6iIPTgunircSLOLbriIITUHUUl8jDUhVusOmHrnc5vpSD5rbRNN7JNwt
 52iuGDi1nZlASti22AKRtWAkKhJ1tJjzM+X6wNJcRhMmI05YvBGDazJ
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

OV13858_ANA_GAIN_MIN and OV13858_DGTL_GAIN_MIN are both set to 0, even
though unity gain (1.0x) on the OV13858 is 0x80 (128, Q7 fixed-point in
register 0x3508) for analogue gain and 1024 (0x400, Q10 fixed-point in
MWB registers 0x5100/0x5102/0x5104) for digital gain.

When an auto-exposure / auto-gain loop such as libcamera's SoftISP AGC
queries V4L2_CID_ANALOGUE_GAIN or V4L2_CID_DIGITAL_GAIN minimum and
drives gain toward 0 in bright scenes, the sensor outputs black frames.

Clamp OV13858_ANA_GAIN_MIN to 0x80 and OV13858_DGTL_GAIN_MIN to 1024,
matching ov13b10 and ov08x40. Verified on a Microsoft Surface Pro X SQ2
(SC8180X).

Fixes: 5fcf092e0c9f ("[media] ov13858: add support for OV13858 sensor")
Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
Changes in v2:
- Rebase onto media-committers/next (Sergey Lebedev).
- Link to v1: https://patch.msgid.link/20261207-ov13858-min-gain-v1-1-92e5063f7846@gmail.com
---
 drivers/media/i2c/ov13858.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/media/i2c/ov13858.c b/drivers/media/i2c/ov13858.c
index c084a95333d6..56a2331bfd29 100644
--- a/drivers/media/i2c/ov13858.c
+++ b/drivers/media/i2c/ov13858.c
@@ -65,7 +65,7 @@
 
 /* Analog gain control */
 #define OV13858_REG_ANALOG_GAIN		0x3508
-#define OV13858_ANA_GAIN_MIN		0
+#define OV13858_ANA_GAIN_MIN		0x80
 #define OV13858_ANA_GAIN_MAX		0x07c0
 #define OV13858_ANA_GAIN_STEP		1
 #define OV13858_ANA_GAIN_DEFAULT	0x80
@@ -74,7 +74,7 @@
 #define OV13858_REG_B_MWB_GAIN		0x5100
 #define OV13858_REG_G_MWB_GAIN		0x5102
 #define OV13858_REG_R_MWB_GAIN		0x5104
-#define OV13858_DGTL_GAIN_MIN		0
+#define OV13858_DGTL_GAIN_MIN		1024	/* Min = 1 X */
 #define OV13858_DGTL_GAIN_MAX		16384	/* Max = 16 X */
 #define OV13858_DGTL_GAIN_DEFAULT	1024	/* Default gain = 1 X */
 #define OV13858_DGTL_GAIN_STEP		1	/* Each step = 1/1024 */

---
base-commit: c0aa6ecff92a8ec912bcc57c13982f8339def315
change-id: 20261207-ov13858-min-gain-e8c331a44018

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

