From: Marco Mattiolo <marco.mattiolo@runbox.com>
Date: Fri, 04 Dec 2026 23:13:13 +0100
Subject: [PATCH 2/5] Input: s6sy761 - Add optional reset GPIO support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-crosshatch_touchscreen-v1-2-9f76ff10eab1@runbox.com>
References: <20261204-crosshatch_touchscreen-v1-0-9f76ff10eab1@runbox.com>
In-Reply-To: <20261204-crosshatch_touchscreen-v1-0-9f76ff10eab1@runbox.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@runbox.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2183;
 i=marco.mattiolo@runbox.com; h=from:subject:message-id;
 bh=1obWLZe8WcrcKNE9SH/ReI/ZDu5gsyriK2fSBj/Vk5k=;
 b=owEBbQKS/ZANAwAKAXOPlyqe18XHAcsmYgBrEzr/2RWEBk5JtWdn12+BPQoGuRw3A9iT7hq44
 6Jt74mPonWJAjMEAAEKAB0WIQQa0L7o5CIZYebcNTFzj5cqntfFxwUCaxM6/wAKCRBzj5cqntfF
 x007D/90kM/E6+m1wYRJQWjNOCt3DcgjZ4UFIvYfLrRMXrhi9IT92+FgwoDyKYjhCwEjH7wocVd
 DHmvIoVBM6PO2WKdPpeSTWPx95VrIm++oA7FV1nHxJJ7EuhDLbLke+x8I8alOJN6M3ks+MrRqaX
 kN6ihtI9MHCh2a9LjoprVgSvwZDP9XWlhTFHsc/dP0/YG4obCB26kWzj1kro2YOi5RBkFhyYLzW
 7XUobpbV8sVDGFirDISXiwufnR2sYx3BZNYMJoQi3d8ZaAddnkLllb+NHOVwD1BUIIUyenp1ZqU
 yXet9Mxvb0dHbDkirkXmkajY2V4WUnwJrgWnqdVvl8F71b4NKUYMjyIIpRo73qM4dMGTpYP9jL2
 CK+Oahn/eQ5CqFM6UbV59bhI2odtNrIcDVboC+X0I6Znu9bHE/jeQKfAQoMMOl8ElNE0wgIVX3P
 VnMUhEn45D5fEmyg47o0vQGYXgyp7yy9B6aGXbFpNKcm7OdSFHtaNWRqjjD2iA7irY6turv9EWQ
 lwyzgRl1ZxVjbRYRy4n7qQ1g/KpE6u7iYGIHzHOG9asizASB2tzpum/i4aaTcWIXPos+FF8B4Oc
 w1bH1XUusX6Bjuts2pHvQYEcQ+pr/etpsAQyOmL20OwEKkNj/V+vcw15blEWk4rSSAGoZrscIu3
 I74e7xNvhFRryPA==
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
index c6cc5cba577a..5972a3194a7d 100644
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

