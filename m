From: Mayank Raut <msingh2127@gmail.com>
Date: Sat, 19 Dec 2026 10:50:08 +0000
Subject: [PATCH 2/2] irqchip/meson-gpio: Add support for Amlogic SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-sc2-irqchip-v1-2-597cbd5e5f05@gmail.com>
References: <20261219-sc2-irqchip-v1-0-597cbd5e5f05@gmail.com>
In-Reply-To: <20261219-sc2-irqchip-v1-0-597cbd5e5f05@gmail.com>
To: Thomas Gleixner <tglx@kernel.org>, Radu Rendec <radu@rendec.net>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Heiner Kallweit <hkallweit1@gmail.com>, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797677426; l=1395;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=ihDelxdaC7JLcMHTOYzb+YQ3/EzJg7tTHzXXZ1dIVF0=;
 b=lvr9rm7GW9EQA0k/SB6+dfA8SMsOv0sAa34Hf9bPTJGGyGdoiuvh9KgGIEOadLQ5HfJa+X5Ii
 ebKhStj9sH5CYyw+ZJNYIVNR45+F0cRMNs+Fft+M6WCQjTFr3U+DLaF
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SC2 (S905X4) GPIO interrupt controller uses the S4 register layout
with 87 GPIO lines (S4: 82), matching the SC2 pin controller.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 drivers/irqchip/irq-meson-gpio.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/irqchip/irq-meson-gpio.c b/drivers/irqchip/irq-meson-gpio.c
index e0329ef5e4a2..bad609a2aff3 100644
--- a/drivers/irqchip/irq-meson-gpio.c
+++ b/drivers/irqchip/irq-meson-gpio.c
@@ -200,6 +200,10 @@ static const struct meson_gpio_irq_params s4_params = {
 	INIT_MESON_S4_COMMON_DATA(82)
 };
 
+static const struct meson_gpio_irq_params sc2_params = {
+	INIT_MESON_S4_COMMON_DATA(87)
+};
+
 static const struct meson_gpio_irq_params s6_params = {
 	INIT_MESON_S4_COMMON_DATA(100)
 };
@@ -226,6 +230,7 @@ static const struct of_device_id meson_irq_gpio_matches[] __maybe_unused = {
 	{ .compatible = "amlogic,meson-sm1-gpio-intc", .data = &sm1_params },
 	{ .compatible = "amlogic,meson-a1-gpio-intc", .data = &a1_params },
 	{ .compatible = "amlogic,meson-s4-gpio-intc", .data = &s4_params },
+	{ .compatible = "amlogic,meson-sc2-gpio-intc", .data = &sc2_params },
 	{ .compatible = "amlogic,a4-gpio-ao-intc", .data = &a4_ao_params },
 	{ .compatible = "amlogic,a4-gpio-intc", .data = &a4_params },
 	{ .compatible = "amlogic,a5-gpio-intc", .data = &a5_params },

-- 
2.43.0

