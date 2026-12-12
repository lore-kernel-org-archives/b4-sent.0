From: Marco Mattiolo <marco.mattiolo@runbox.com>
Date: Sat, 12 Dec 2026 19:23:19 +0100
Subject: [PATCH v2 3/5] Input: s6sy761 - Add mode-switch support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-crosshatch_touchscreen-v2-3-fddfb2c4ab62@runbox.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1634;
 i=marco.mattiolo@runbox.com; h=from:subject:message-id;
 bh=UXQW47q91HuojzmHcLtOaT5usWsZ3KybwEwpwCGk2TI=;
 b=owEBbQKS/ZANAwAKAXOPlyqe18XHAcsmYgBrHZEg38hlklltfOmuETnHkaLVjplzf5LubbLDb
 cLbDmDCW6KJAjMEAAEKAB0WIQQa0L7o5CIZYebcNTFzj5cqntfFxwUCax2RIAAKCRBzj5cqntfF
 x7RJD/9+HDmhSex6dEtlHF7r9f/iD8HhbnDcIp+VXuG/SDweidx8o6Up/TU0FkevmgL1z9XIdXO
 SfYi8kwKGEVGYBpUZghnnW0DFDD8lNVkibjB37cGH6Z0TxqT6JXvenSBFc9AFwgY2h0Pbu8Q+LF
 Sj4Mj7lNm0binwFcCLzi0aV86OCH4Mp+DKwaMREDVFP3f7Of2ci1HDd/V5APn1vasewuIgKB5c1
 P/pvCdwcXEKS2sDK0yMlqLjd5uWWXI9JDwun/MbwDe+Yjn8yMqC746LwDMWS/WXIkRjUWWnEdI5
 HOLHLQYX20W1YR0UjQl+fSmiqYlP2hz7dKQ4xC3ShozTy1UrmPLL3P/pQHyvgXbNqysaDHbEWqA
 7SUNdOJV68WVrHE2Ch5ErTW1TbDX0F3YYUewCkK6BPcdNar5gHZGy1JwGxH1D+esSNcZY2Qgpff
 p8YbntRebaKH7foQpgnPgjFzv8+vgTpVOGhuem15twMEU/EP2PyufuqjjUYycXee8btQfRS28a7
 P9DAhQsGh4O21Z96bxOWoMc4ZLpUeTqeULFQnVqpqtu2NcNtucknoHXjDCcirR+5hY7vV9XkpqU
 IbFATmwzYfAkEG4fYD4M8JTXt0YSQ/cdk9CSRv/JuGff/ijt95levLvcQi5CAR9LGrhAsNjKJhw
 /sh1WVdP/xZj4CQ==
X-Developer-Key: i=marco.mattiolo@runbox.com; a=openpgp;
 fpr=1AD0BEE8E4221961E6DC3531738F972A9ED7C5C7
X-Endpoint-Received: by B4 Relay for marco.mattiolo@runbox.com/default with auth_id=1746
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Pixel 3 XL the touch I2C bus can be driven either by the AP or
by the SLPI sensor DSP, selected by a GPIO. Take the optional
"mode-switch-gpios" line and assert it at probe, before the first I2C
access, so the AP owns the bus. Handing the bus back to the SLPI for
low-power touch is not supported.

Suggested-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Marco Mattiolo <marco.mattiolo@runbox.com>
---
 drivers/input/touchscreen/s6sy761.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/drivers/input/touchscreen/s6sy761.c b/drivers/input/touchscreen/s6sy761.c
index 5972a3194a7dc..7f2730e306999 100644
--- a/drivers/input/touchscreen/s6sy761.c
+++ b/drivers/input/touchscreen/s6sy761.c
@@ -407,6 +407,7 @@ static void s6sy761_power_off(void *data)
 static int s6sy761_probe(struct i2c_client *client)
 {
 	struct s6sy761_data *sdata;
+	struct gpio_desc *gpiod;
 	unsigned int max_x, max_y;
 	int err;
 
@@ -436,6 +437,16 @@ static int s6sy761_probe(struct i2c_client *client)
 		return dev_err_probe(&client->dev, PTR_ERR(sdata->reset_gpio),
 				     "Failed to get reset GPIO\n");
 
+	/*
+	 * Some boards share the touch I2C bus between the AP and the SLPI
+	 * sensor DSP; make the AP the bus master before talking to the chip.
+	 */
+	gpiod = devm_gpiod_get_optional(&client->dev, "mode-switch",
+					GPIOD_OUT_HIGH);
+	if (IS_ERR(gpiod))
+		return dev_err_probe(&client->dev, PTR_ERR(gpiod),
+				     "Failed to get mode-switch GPIO\n");
+
 	err = devm_add_action_or_reset(&client->dev, s6sy761_power_off, sdata);
 	if (err)
 		return err;

-- 
2.53.0

