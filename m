From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Tue, 15 Dec 2026 15:45:46 +0100
Subject: [PATCH v6 2/3] pwm: meson: Add optional bus clock for S4 PWM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-add-t7-sys-pwm-clk-v6-2-1424cd414ba5@aliel.fr>
References: <20261215-add-t7-sys-pwm-clk-v6-0-1424cd414ba5@aliel.fr>
In-Reply-To: <20261215-add-t7-sys-pwm-clk-v6-0-1424cd414ba5@aliel.fr>
To: =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <ukleinek@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: linux-pwm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2627;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=jqG/58ca2zlqbmOY2RYbvV6xQ9l9/+EjdsxweQhACc8=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7Zi0OqfOaJ5+c8XGNQvWC4ca//5n7GJl7nfkwBV8bqd3
 H6dmbwdpSwMYlwMsmKKLP1zLU+8u3z0zNc96ikwc1iZQIYwcHEKwETUChkZ/pzIb9U7ZyxlW7nD
 4vaZuMnp01fsV1/64Vjcrd0vOk8LPWH4H63bd2rTUflrj2Kmhp7btmCbRmWey93Pn2W3vT1XkLZ
 FngUA
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On some SoCs (e.g. T7), the PWM controller has a system clock that must
be enabled to access its registers, in addition to the per-channel
input clocks.

Look up the "bus" clock by name in the clocks returned by
devm_clk_bulk_get_all(), so it works regardless of its position in
clock-names, and enable it with a devm cleanup action. The clock is
optional: existing SoCs and device trees that do not provide it keep
working unchanged.

Only the remaining clocks are assigned to the PWM channels, and
probe fails if their number does not match the number of channels.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/pwm/pwm-meson.c | 40 ++++++++++++++++++++++++++++++++--------
 1 file changed, 32 insertions(+), 8 deletions(-)

diff --git a/drivers/pwm/pwm-meson.c b/drivers/pwm/pwm-meson.c
index 3a28c853089f..b544fa0ea384 100644
--- a/drivers/pwm/pwm-meson.c
+++ b/drivers/pwm/pwm-meson.c
@@ -554,25 +554,49 @@ static int meson_pwm_init_channels_meson8b_v2(struct pwm_chip *chip)
 	return meson_pwm_init_clocks_meson8b(chip, mux_parent_data);
 }
 
+static void meson_pwm_disable_clk(void *data)
+{
+	struct clk *clk = data;
+
+	clk_disable_unprepare(clk);
+}
+
 static int meson_pwm_init_channels_per_channel_clk(struct pwm_chip *chip)
 {
 	struct device *dev = pwmchip_parent(chip);
 	struct meson_pwm *meson = to_meson_pwm(chip);
 	struct clk_bulk_data *clks;
-	unsigned int i;
-	int num;
+	unsigned int i, ch = 0;
+	int num, ret;
 
 	num = devm_clk_bulk_get_all(dev, &clks);
 	if (num < 0)
 		return dev_err_probe(dev, num, "Failed to get clocks\n");
 
-	if (num != chip->npwm)
-		return dev_err_probe(dev, -EINVAL,
-				     "expected %u clocks, got %d\n",
-				     chip->npwm, num);
+	for (i = 0; i < num; i++) {
+		if (clks[i].id && !strcmp(clks[i].id, "bus")) {
+			ret = clk_prepare_enable(clks[i].clk);
+			if (ret)
+				return dev_err_probe(dev, ret,
+						     "Failed to enable bus clock\n");
+			ret = devm_add_action_or_reset(dev, meson_pwm_disable_clk,
+						       clks[i].clk);
+			if (ret)
+				return dev_err_probe(dev, ret,
+						     "Failed to add clk_disable action\n");
+			continue;
+		}
 
-	for (i = 0; i < chip->npwm; i++)
-		meson->channels[i].clk = clks[i].clk;
+		if (ch >= chip->npwm)
+			return dev_err_probe(dev, -EINVAL,
+					     "too many channel clocks\n");
+		meson->channels[ch++].clk = clks[i].clk;
+	}
+
+	if (ch != chip->npwm)
+		return dev_err_probe(dev, -EINVAL,
+				     "expected %u channel clocks, got %u\n",
+				     chip->npwm, ch);
 
 	return 0;
 }

-- 
2.56.1

