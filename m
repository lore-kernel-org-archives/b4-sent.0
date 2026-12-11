From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Fri, 11 Dec 2026 17:18:07 +0000
Subject: [PATCH v2 2/2] watchdog: gpio: Support enable GPIOs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-gpio-wdt-enable-gpios-v2-2-1062e1611115@wizle.tech>
References: <20261211-gpio-wdt-enable-gpios-v2-0-1062e1611115@wizle.tech>
In-Reply-To: <20261211-gpio-wdt-enable-gpios-v2-0-1062e1611115@wizle.tech>
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Robert Marko <robert.marko@sartura.hr>
Cc: Bartosz Golaszewski <brgl@bgdev.pl>, linux-gpio@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-watchdog@vger.kernel.org, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797009487; l=2919;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=Owvu2fZhvXboItV8969NQqMQdMG+uNdWNLmYqSqoGps=;
 b=jMzZfDfYxC/HRsfvzC3oeoGIxw4iNbfRV995TQ0/4PL4dM6gGJJnEb8BE7Zf0RpzlpJ2IAO3Y
 9UruBPuku2nCU02X/siPNbcZoMn18/XWu0gvrh3yXESgme2EqkiJs+L
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Assert the optional enable-gpios with the first ping, and deassert them
before the watchdog is stopped or when its registration fails. A
watchdog taken over from the bootloader is thus enabled once the core
has pinged it.

On the TP-Link SG2218 switch (RTL8382M), the GPIO controller registers
seconds before gpio_wdt probes, after the switch and its PHYs. A
gpio-hog would arm the TPV706 there long before its first ping.

Tested on the SG2218 with always-running: it boots normally, and both
stopping the pings and a kernel panic with panic reboot disabled reset
the board within 2 s.

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 drivers/watchdog/gpio_wdt.c | 29 ++++++++++++++++++++++++++++-
 1 file changed, 28 insertions(+), 1 deletion(-)

diff --git a/drivers/watchdog/gpio_wdt.c b/drivers/watchdog/gpio_wdt.c
index 4f4f9e9a7031..cde4c3b754ad 100644
--- a/drivers/watchdog/gpio_wdt.c
+++ b/drivers/watchdog/gpio_wdt.c
@@ -30,6 +30,8 @@ enum {
 
 struct gpio_wdt_priv {
 	struct gpio_desc	*gpiod;
+	struct gpio_descs	*enable;
+	bool			enabled;
 	struct gpio_desc	*reset_from_wdt;
 	bool			state;
 	bool			always_running;
@@ -37,8 +39,20 @@ struct gpio_wdt_priv {
 	struct watchdog_device	wdd;
 };
 
+static void gpio_wdt_set_enable(struct gpio_wdt_priv *priv, bool enable)
+{
+	if (!priv->enable || priv->enabled == enable)
+		return;
+
+	for (unsigned int i = 0; i < priv->enable->ndescs; i++)
+		gpiod_set_value_cansleep(priv->enable->desc[i], enable);
+	priv->enabled = enable;
+}
+
 static void gpio_wdt_disable(struct gpio_wdt_priv *priv)
 {
+	gpio_wdt_set_enable(priv, false);
+
 	/* Eternal ping */
 	gpiod_set_value_cansleep(priv->gpiod, 1);
 
@@ -64,6 +78,10 @@ static int gpio_wdt_ping(struct watchdog_device *wdd)
 		gpiod_set_value_cansleep(priv->gpiod, 0);
 		break;
 	}
+
+	/* Enable the watchdog only once it is fed */
+	gpio_wdt_set_enable(priv, true);
+
 	return 0;
 }
 
@@ -157,6 +175,11 @@ static int gpio_wdt_probe(struct platform_device *pdev)
 	if (IS_ERR(priv->gpiod))
 		return PTR_ERR(priv->gpiod);
 
+	priv->enable = devm_gpiod_get_array_optional(dev, "enable", GPIOD_OUT_LOW);
+	if (IS_ERR(priv->enable))
+		return dev_err_probe(dev, PTR_ERR(priv->enable),
+				     "failed to get enable-gpios\n");
+
 	priv->reset_from_wdt = devm_gpiod_get_optional(dev, "reset-from-wdt", GPIOD_IN);
 	if (IS_ERR(priv->reset_from_wdt))
 		return dev_err_probe(dev, PTR_ERR(priv->reset_from_wdt),
@@ -210,7 +233,11 @@ static int gpio_wdt_probe(struct platform_device *pdev)
 		gpio_wdt_start(&priv->wdd);
 	}
 
-	return devm_watchdog_register_device(dev, &priv->wdd);
+	ret = devm_watchdog_register_device(dev, &priv->wdd);
+	if (ret)
+		gpio_wdt_set_enable(priv, false);
+
+	return ret;
 }
 
 static const struct of_device_id gpio_wdt_dt_ids[] = {

-- 
2.39.5

