From: Mayank Raut <msingh2127@gmail.com>
Date: Tue, 22 Dec 2026 09:07:39 +0000
Subject: [PATCH v2 2/2] irqchip/meson-gpio: Add support for Amlogic SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-sc2-irqchip-v2-2-7e272c4024ac@gmail.com>
References: <20261222-sc2-irqchip-v2-0-7e272c4024ac@gmail.com>
In-Reply-To: <20261222-sc2-irqchip-v2-0-7e272c4024ac@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930459; l=1306;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=Rmhx9xkKHLLdNt9yOjxPaYp+R0jkUiniWlEx8/m6pJE=;
 b=kUm2hYl9iuO+MEBWpx2Xh36pPDCVkPAQSbjLqaRo1dp7FwU2QioFWoiDOLrb1ZiaiEE/wEPaa
 0Bhy1MBAaknA9ODgYAQGxJa+TD8MmonptG3K9c2uupHOzoKmricsTeM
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
index e0329ef5e4a2..0c48e58a1dda 100644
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
@@ -234,6 +238,7 @@ static const struct of_device_id meson_irq_gpio_matches[] __maybe_unused = {
 	{ .compatible = "amlogic,s6-gpio-intc", .data = &s6_params },
 	{ .compatible = "amlogic,s7-gpio-intc", .data = &s7_params },
 	{ .compatible = "amlogic,s7d-gpio-intc", .data = &s7_params },
+	{ .compatible = "amlogic,sc2-gpio-intc", .data = &sc2_params },
 	{ .compatible = "amlogic,c3-gpio-intc", .data = &c3_params },
 	{ .compatible = "amlogic,t7-gpio-intc", .data = &t7_params },
 	{ }

-- 
2.43.0

