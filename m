From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:22:24 +0000
Subject: [PATCH v2 2/3] Input: synaptics-rmi4 - keep supplies on in suspend
 if wakeup is enabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-rmi4-wakeup-v2-2-a8e05f66d2ff@enser.io>
References: <20261224-b4-rmi4-wakeup-v2-0-a8e05f66d2ff@enser.io>
In-Reply-To: <20261224-b4-rmi4-wakeup-v2-0-a8e05f66d2ff@enser.io>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, "Jason A. Donenfeld" <Jason@zx2c4.com>, 
 Matthias Schiffer <matthias.schiffer@ew.tq-group.com>, 
 Vincent Huang <vincent.huang@tw.synaptics.com>, 
 Abel Vesa <abelvesa@kernel.org>, Casey Connolly <casey.connolly@linaro.org>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Roman Vivchar <rva333@protonmail.com>, linux-input@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082543; l=2595;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=C91/m+vYOhdtXw6LqOAO2w5SGlQULfjQ00Gzo0vASnY=;
 b=nJSkGGP7v86uXYwmo+Y3WqQ8uvYNbq1hUSpzSjY6xNPFi1QtynpH1C5Kg82sRsKoeWACDGPK5
 xB1Nka79CRnBTzg3krOzKEiFKMYfIYmR01Md7lQO3PKLeO9Cr5kaMsN
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rmi_i2c_suspend() arms the attention interrupt for wakeup through
rmi_driver_suspend(..., true), and F01 selects its wakeup sleep mode,
but the function then disables the vdd and vio supplies. An unpowered
controller cannot report a touch, so the wakeup it has just armed can
never come from the user.

On a OnePlus 6T (S3706B, falling-edge attention GPIO, vio from a
GPIO-controlled fixed regulator) with the touchscreen marked as a
wakeup source, cutting the supplies also raised one attention
interrupt, and every s2idle ended after 3 to 4 seconds with nobody
touching the phone.

Keep the supplies on in system suspend when the device may wake the
system, as edt-ft5x06 does, and skip the matching re-enable and startup
delay on resume. A device that may not wake is powered down as before.
The cost is the controller's sleep current while suspended, which was
not measured.

Loic Poulain posted the same suspend and resume change in 2021 [1],
together with an unconditional device_init_wakeup(); it was not
applied. Here wakeup capability still comes from the "wakeup-source"
property.

[1] https://lore.kernel.org/all/1637085699-1914-1-git-send-email-loic.poulain@linaro.org/

Fixes: 946c8432aab0 ("Input: synaptics-rmi4 - support regulator supplies")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/input/rmi4/rmi_i2c.c | 17 ++++++++++-------
 1 file changed, 10 insertions(+), 7 deletions(-)

diff --git a/drivers/input/rmi4/rmi_i2c.c b/drivers/input/rmi4/rmi_i2c.c
index b0b36ddb2760..b522f2fd73d9 100644
--- a/drivers/input/rmi4/rmi_i2c.c
+++ b/drivers/input/rmi4/rmi_i2c.c
@@ -296,8 +296,9 @@ static int rmi_i2c_suspend(struct device *dev)
 	if (ret)
 		dev_warn(dev, "Failed to resume device: %d\n", ret);
 
-	regulator_bulk_disable(ARRAY_SIZE(rmi_i2c->supplies),
-			       rmi_i2c->supplies);
+	if (!device_may_wakeup(dev))
+		regulator_bulk_disable(ARRAY_SIZE(rmi_i2c->supplies),
+				       rmi_i2c->supplies);
 
 	return ret;
 }
@@ -308,12 +309,14 @@ static int rmi_i2c_resume(struct device *dev)
 	struct rmi_i2c_xport *rmi_i2c = i2c_get_clientdata(client);
 	int ret;
 
-	ret = regulator_bulk_enable(ARRAY_SIZE(rmi_i2c->supplies),
-				    rmi_i2c->supplies);
-	if (ret)
-		return ret;
+	if (!device_may_wakeup(dev)) {
+		ret = regulator_bulk_enable(ARRAY_SIZE(rmi_i2c->supplies),
+					    rmi_i2c->supplies);
+		if (ret)
+			return ret;
 
-	msleep(rmi_i2c->startup_delay);
+		msleep(rmi_i2c->startup_delay);
+	}
 
 	ret = rmi_driver_resume(rmi_i2c->xport.rmi_dev, true);
 	if (ret)

-- 
2.56.1

