From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 07 Dec 2026 08:50:18 +0100
Subject: [PATCH] media: i2c: ov13858: clamp minimum analogue and digital
 gain to 1x
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-ov13858-min-gain-v1-1-92e5063f7846@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNz3fwyQ2MLUwvd3Mw83fREIJFqkWxsbJhoYmJgaKEE1FZQlJqWWQE
 2MjoWwi8uTcpKTS4BmaNUWwsAEMAk63QAAAA=
X-Change-ID: 20261207-ov13858-min-gain-e8c331a44018
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Hans de Goede <hansg@kernel.org>, Sergey Lebedev <lsa.uz@pm.me>, 
 George Neacsu <geocausa@gmail.com>, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796629818; l=2154;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=z1QAV9SSlevNE8F0xILgB617r6inS5ASnu3PHcnzx4g=;
 b=YZJpH9hG093damSk0Vtd22qw2qONbW+XHP91mdBmnZ2lD6BpR/BPUzMS0/Wrk2MfYloviOSbU
 Rosi9N1eq4PDFFocpcM8NeZrQWZ0MejNej42zK4T4ZJ/ZPWMWRLi5px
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
Note: Sergey Lebedev's in-flight patch ("media: i2c: ov13858: cap
analogue gain at 15.5x", [1]) touches the adjacent OV13858_ANA_GAIN_MAX
line.

[1] https://lore.kernel.org/linux-media/20261129090413.57128-1-lsa.uz@pm.me/
---
 drivers/media/i2c/ov13858.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/media/i2c/ov13858.c b/drivers/media/i2c/ov13858.c
index f3f12e8f00de..a4823b4b703b 100644
--- a/drivers/media/i2c/ov13858.c
+++ b/drivers/media/i2c/ov13858.c
@@ -62,7 +62,7 @@
 
 /* Analog gain control */
 #define OV13858_REG_ANALOG_GAIN		0x3508
-#define OV13858_ANA_GAIN_MIN		0
+#define OV13858_ANA_GAIN_MIN		0x80
 #define OV13858_ANA_GAIN_MAX		0x1fff
 #define OV13858_ANA_GAIN_STEP		1
 #define OV13858_ANA_GAIN_DEFAULT	0x80
@@ -71,7 +71,7 @@
 #define OV13858_REG_B_MWB_GAIN		0x5100
 #define OV13858_REG_G_MWB_GAIN		0x5102
 #define OV13858_REG_R_MWB_GAIN		0x5104
-#define OV13858_DGTL_GAIN_MIN		0
+#define OV13858_DGTL_GAIN_MIN		1024	/* Min = 1 X */
 #define OV13858_DGTL_GAIN_MAX		16384	/* Max = 16 X */
 #define OV13858_DGTL_GAIN_DEFAULT	1024	/* Default gain = 1 X */
 #define OV13858_DGTL_GAIN_STEP		1	/* Each step = 1/1024 */

---
base-commit: 4843f6873f7c4835e62f2c73ba0fd538e57a2f22
change-id: 20261207-ov13858-min-gain-e8c331a44018

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

