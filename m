From: dingdang66686 <dingdang66686@gmail.com>
Date: Wed, 30 Dec 2026 02:29:32 +0800
Subject: [PATCH RFC 3/3] media: ipu-bridge: Add the OVTI5678 sensor
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-ov5678-v1-3-91feaab34ca3@gmail.com>
References: <20261230-ov5678-v1-0-91feaab34ca3@gmail.com>
In-Reply-To: <20261230-ov5678-v1-0-91feaab34ca3@gmail.com>
To: linux-media@vger.kernel.org
Cc: devicetree@vger.kernel.org, Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Dan Scally <dan.scally@ideasonboard.com>, Hans de Goede <hansg@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Quentin Schulz <quentin.schulz@theobroma-systems.com>, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798568987; l=970;
 i=dingdang66686@gmail.com; s=ov5678; h=from:subject:message-id;
 bh=c7P4lC7Y9mYh2vyoMM0ce0TFwdOKo5xZyALTeyiTkHI=;
 b=qXmJL3hKPDauTSlCERY7Cgoywoq2z9A9yRGTXACK9TszIwO/oRK8FG+SmW2o4oJr1RFqEQlN1
 j75wJTid4r4ABLfP1KM5sFXZ5xjTGrqaZaH4pshDCjX29RSAVn7WQuO
X-Developer-Key: i=dingdang66686@gmail.com; a=ed25519;
 pk=EQpZiCg1Nea/9BNwQR6rqssB9v/HaQ7bP4C+vk4NhBQ=
X-Endpoint-Received: by B4 Relay for dingdang66686@gmail.com/ov5678 with auth_id=2041
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The front camera on the Lenovo Yoga Duet 7 (82MA) is enumerated
as OVTI5678. Supply its 450 MHz link frequency so the bridge can
create the CSI-2 endpoint for the ov5675 driver.

Signed-off-by: dingdang66686 <dingdang66686@gmail.com>
---
 drivers/media/pci/intel/ipu-bridge.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/media/pci/intel/ipu-bridge.c b/drivers/media/pci/intel/ipu-bridge.c
index 2a38c4b..459e4f5 100644
--- a/drivers/media/pci/intel/ipu-bridge.c
+++ b/drivers/media/pci/intel/ipu-bridge.c
@@ -117,6 +117,8 @@ static const struct ipu_sensor_config ipu_supported_sensors[] = {
 	IPU_SENSOR_CONFIG("OVTI2680", 1, 331200000),
 	/* Omnivision OV5675 */
 	IPU_SENSOR_CONFIG("OVTI5675", 1, 450000000),
+	/* Omnivision OV5678 */
+	IPU_SENSOR_CONFIG("OVTI5678", 1, 450000000),
 	/* Omnivision OV5693 */
 	IPU_SENSOR_CONFIG_MATCH_FL("OVTI5693", ipu6_ov5693_ncont_clk,
 				   IPU_BR_FL_CSI2_CLK_NONCONTINUOUS,

-- 
2.98.0

