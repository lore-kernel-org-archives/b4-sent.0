From: Marco Mattiolo <marco.mattiolo@runbox.com>
Date: Sat, 12 Dec 2026 19:23:18 +0100
Subject: [PATCH v2 2/5] Input: s6sy761 - Add optional reset GPIO support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-crosshatch_touchscreen-v2-2-fddfb2c4ab62@runbox.com>
References: <20261212-crosshatch_touchscreen-v2-0-fddfb2c4ab62@runbox.com>
In-Reply-To: <20261212-crosshatch_touchscreen-v2-0-fddfb2c4ab62@runbox.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@runbox.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2185;
 i=marco.mattiolo@runbox.com; h=from:subject:message-id;
 bh=v8IL2Pfch7klV0BxDHtlrGQkhtvc4Xd8g7a/vZzzYOY=;
 b=owEBbQKS/ZANAwAKAXOPlyqe18XHAcsmYgBrHZEg8DimIHNjVu+N+p2qQkTExwb99D5VazFUB
 OIlnkIeaeiJAjMEAAEKAB0WIQQa0L7o5CIZYebcNTFzj5cqntfFxwUCax2RIAAKCRBzj5cqntfF
 x/IiEACoDLbLYTy+ZeJdzLo4q6g1lBUMli7tvh+Znp1SDQBKFJ2J7nMivYU4XvdcTOXNF1U5s1q
 9rv1fSejMZPbWRSHwaWLv6uGTIrfVyk7Kdp7oC2CbYsdOTBpnC+MDaE9h4VWQGXbQFrjvwjzmgI
 Tb5+jPT0a73OO940FR/YiZ3ux5JLfzXvh/+5x7s6ypQyiunVC/m0GfFlakiCG2WYFserF/VQwsi
 dSz/E4dUtrgEv15Ypnd4Ws1LFUnuGcbOFpcL8QGy2QR7GyQofmA7uKnwRnW3wzqAZysKon8JZuP
 wpSl1JSL/zkln4NHPuf3EkNfo95EcmkoeWWdWbVV8T+llfdXrnFknzlOGgti5L+oKlWMB1v8t/y
 s66jyfpG93MeakzNoh8an0l+9AWITeBVeehWKa5BYTEF5SfEOTFFAOYCBuTpoLPBg2/J9PpcU/a
 TMThe5oYWjGcPxT5e0X/RxTP7lhTEck5DrFQJ2Gra3uyvWS5+RmrZ9Az390YNLEpzKdyl1+9TZR
 1SKOmwkSCZstcC/InICPtDuqB3pT9vGHlQ33st8r+GxQd+S8b/UA+k971X0KqMzzNFyGWqOWRs8
 rbrXQsT///AdAhg1XeHWRShQ3uTp47/N6hiHzHFokwBcpZsj3CvsC1YwUKNLT32DUOkjKemNt5Z
 ICYo0ZxC4tKkx7Q==
X-Developer-Key: i=marco.mattiolo@runbox.com; a=openpgp;
 fpr=1AD0BEE8E4221961E6DC3531738F972A9ED7C5C7
X-Endpoint-Received: by B4 Relay for marco.mattiolo@runbox.com/default with auth_id=1746
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add support for an optional "reset-gpios" property. If present, the
controller is held in reset from probe until its supplies are enabled,
released before the existing 140 ms boot wait, and put back into reset
before the supplies are disabled.

Suggested-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Marco Mattiolo <marco.mattiolo@runbox.com>
---
 drivers/input/touchscreen/s6sy761.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/drivers/input/touchscreen/s6sy761.c b/drivers/input/touchscreen/s6sy761.c
index c6cc5cba577a1..5972a3194a7dc 100644
--- a/drivers/input/touchscreen/s6sy761.c
+++ b/drivers/input/touchscreen/s6sy761.c
@@ -6,6 +6,7 @@
 
 #include <linux/unaligned.h>
 #include <linux/delay.h>
+#include <linux/gpio/consumer.h>
 #include <linux/i2c.h>
 #include <linux/input/mt.h>
 #include <linux/input/touchscreen.h>
@@ -102,6 +103,7 @@ struct s6sy761_data {
 	struct i2c_client *client;
 	struct regulator_bulk_data regulators[2];
 	struct input_dev *input;
+	struct gpio_desc *reset_gpio;
 	struct touchscreen_properties prop;
 
 	u8 data[S6SY761_EVENT_SIZE * S6SY761_EVENT_COUNT];
@@ -301,6 +303,8 @@ static int s6sy761_power_on(struct s6sy761_data *sdata)
 	if (ret)
 		return ret;
 
+	/* release the optional reset line, then wait for the boot */
+	gpiod_set_value_cansleep(sdata->reset_gpio, 0);
 	msleep(140);
 
 	/* double check whether the touch is functional */
@@ -395,6 +399,7 @@ static void s6sy761_power_off(void *data)
 	if (!sdata->powered_up)
 		return;
 
+	gpiod_set_value_cansleep(sdata->reset_gpio, 1);
 	regulator_bulk_disable(ARRAY_SIZE(sdata->regulators), sdata->regulators);
 	sdata->powered_up = false;
 }
@@ -425,6 +430,12 @@ static int s6sy761_probe(struct i2c_client *client)
 	if (err)
 		return err;
 
+	sdata->reset_gpio = devm_gpiod_get_optional(&client->dev, "reset",
+						    GPIOD_OUT_HIGH);
+	if (IS_ERR(sdata->reset_gpio))
+		return dev_err_probe(&client->dev, PTR_ERR(sdata->reset_gpio),
+				     "Failed to get reset GPIO\n");
+
 	err = devm_add_action_or_reset(&client->dev, s6sy761_power_off, sdata);
 	if (err)
 		return err;

-- 
2.53.0

