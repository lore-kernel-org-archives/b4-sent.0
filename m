From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 13:25:44 -0600
Subject: [PATCH 2/2] media: i2c: ak7375: Add AK7371 VCM support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-ak7371-vcm-v1-2-cbd2bfee7e70@gmail.com>
References: <20270101-ak7371-vcm-v1-0-cbd2bfee7e70@gmail.com>
In-Reply-To: <20270101-ak7371-vcm-v1-0-cbd2bfee7e70@gmail.com>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Tianshu Qiu <tian.shu.qiu@intel.com>
Cc: linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798831542; l=1556;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=X2IRN1HGZjLFRXq42dxUOnIMwo6iPadh485NzetpQG8=;
 b=nd5EXjYsbpAdxxuSf73Jcuq6y2uIy/OLy3UxQQjgYa/rlWwJj+5Z9Nu2uCtVeEqHfVgEt0TMU
 wJKOzsfjGPSASgIbH0/FEnXwZIKaXVLUIdOwRBvo0d7499oaHpG3wZR
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add support for the Asahi Kasei AK7371 voice coil lens actuator (used on
the Motorola Moto X4 rear main camera). The AK7371 uses the same I2C
register interface and active/standby control register as the AK7375
with 10-bit position resolution (0..1023, left-shifted by 6).

Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
 drivers/media/i2c/ak7375.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/drivers/media/i2c/ak7375.c b/drivers/media/i2c/ak7375.c
index 1ece5708b4b2..3523baae9a73 100644
--- a/drivers/media/i2c/ak7375.c
+++ b/drivers/media/i2c/ak7375.c
@@ -51,6 +51,20 @@ static const struct ak73xx_chipdef ak7345_cdef = {
 	.power_delay_us	= 20000,
 };
 
+static const struct ak73xx_chipdef ak7371_cdef = {
+	.reg_position	= 0x0,
+	.reg_cont	= 0x2,
+	.shift_pos	= 6,	/* 10 bits position values, need to << 6 */
+	.mode_active	= 0x0,
+	.mode_standby	= 0x40,
+	.has_standby	= true,
+	.focus_pos_max	= 1023,
+	.focus_steps	= 1,
+	.ctrl_steps	= 32,
+	.ctrl_delay_us	= 1000,
+	.power_delay_us	= 10000,
+};
+
 static const struct ak73xx_chipdef ak7375_cdef = {
 	.reg_position	= 0x0,
 	.reg_cont	= 0x2,
@@ -329,6 +343,7 @@ static int __maybe_unused ak7375_vcm_resume(struct device *dev)
 
 static const struct of_device_id ak7375_of_table[] = {
 	{ .compatible = "asahi-kasei,ak7345", .data = &ak7345_cdef, },
+	{ .compatible = "asahi-kasei,ak7371", .data = &ak7371_cdef, },
 	{ .compatible = "asahi-kasei,ak7375", .data = &ak7375_cdef, },
 	{ /* sentinel */ }
 };

-- 
2.53.0

