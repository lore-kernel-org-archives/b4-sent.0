From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Mon, 14 Dec 2026 20:59:15 +0100
Subject: [PATCH v5 2/3] pwm: meson: Add optional bus clock for S4 PWM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-add-t7-sys-pwm-clk-v5-2-72108de3dd4e@aliel.fr>
References: <20261214-add-t7-sys-pwm-clk-v5-0-72108de3dd4e@aliel.fr>
In-Reply-To: <20261214-add-t7-sys-pwm-clk-v5-0-72108de3dd4e@aliel.fr>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1701;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=0HwKzkCNvDzRKsuMkaInzOKUTcvSEaeotS3UiTUc04c=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7aC18zUXRdb9h99urd0H6dIe8mPoMart2/eX2glXBFh+
 /NRnMz7jlIWBjEuBlkxRZb+uZYn3l0+eubrHvUUmDmsTCBDGLg4BWAi3JqMDBO+fkhbUvq93Nuh
 2fGQhLKEp7gy182QCJ6DyQlTE3bqazMyvI+1LHy7ynHXos3pVzx6BdfukXwU8/xsp+qJ6pXvlq/
 9zAsA
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On some SoCs (e.g. T7), the PWM controller has a system clock that must
be enabled to access its registers, in addition to the per-channel
input clocks.

Get and enable it with devm_clk_get_optional_enabled() using the
"bus" name. The clock is optional, so existing SoCs and device trees
that do not provide it keep working unchanged.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/pwm/pwm-meson.c | 15 ++++++++++++---
 1 file changed, 12 insertions(+), 3 deletions(-)

diff --git a/drivers/pwm/pwm-meson.c b/drivers/pwm/pwm-meson.c
index 3a28c853089f..9ddcb6d56b41 100644
--- a/drivers/pwm/pwm-meson.c
+++ b/drivers/pwm/pwm-meson.c
@@ -559,20 +559,29 @@ static int meson_pwm_init_channels_per_channel_clk(struct pwm_chip *chip)
 	struct device *dev = pwmchip_parent(chip);
 	struct meson_pwm *meson = to_meson_pwm(chip);
 	struct clk_bulk_data *clks;
+	struct clk *bus_clk;
 	unsigned int i;
 	int num;
 
+	bus_clk = devm_clk_get_optional_enabled(dev, "bus");
+	if (IS_ERR(bus_clk))
+		return dev_err_probe(dev, PTR_ERR(bus_clk), "Failed to get bus clock\n");
+
 	num = devm_clk_bulk_get_all(dev, &clks);
 	if (num < 0)
 		return dev_err_probe(dev, num, "Failed to get clocks\n");
 
-	if (num != chip->npwm)
+	if (num != chip->npwm + (bus_clk ? 1 : 0))
 		return dev_err_probe(dev, -EINVAL,
 				     "expected %u clocks, got %d\n",
-				     chip->npwm, num);
+				     chip->npwm + (bus_clk ? 1 : 0), num);
+
+	for (i = 0; i < chip->npwm; i++) {
+		if (clks[i].id && !strcmp(clks[i].id, "bus"))
+			continue;
 
-	for (i = 0; i < chip->npwm; i++)
 		meson->channels[i].clk = clks[i].clk;
+	}
 
 	return 0;
 }

-- 
2.56.1

