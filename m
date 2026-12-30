From: Miao Tianzhong <3514767322@qq.com>
Date: Wed, 30 Dec 2026 10:38:36 +0800
Subject: [PATCH v5 3/3] hwmon: (pcf8591) deprecate the driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-iio-pcf8591-v1-v5-3-e28a37bc427b@qq.com>
References: <20261230-iio-pcf8591-v1-v5-0-e28a37bc427b@qq.com>
In-Reply-To: <20261230-iio-pcf8591-v1-v5-0-e28a37bc427b@qq.com>
To: Jonathan Cameron <jic23@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor.dooley@microchip.com>, 
 Guenter Roeck <linux@roeck-us.net>, Aurelien Jarno <aurelien@aurel32.net>, 
 Maxwell Doose <maxwell@maxwelld.cc>, Joshua Crofts <crofts@kernel.org>, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798598317; l=2233;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=emp20XxgH4RZ2ziyJOzWxpaSG9nghxiqMNrdZqFY248=;
 b=pcAh+L2Nb4NrN9yUJClMQn/5gnraJWi1j3JwIhedb6o6Lx1FezxG/xD2B3dRaLecsV7TlOxVR
 nVXZp8VuswKA/wO8gC5igaQ26TDVGJabsU3ajLxkG6asgk/oioGw21L
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PCF8591 is an A/D converter with a single D/A output, so its support
belongs in IIO. An IIO driver for the chip is being added, and the chip
is also usable as a hardware monitoring device, but the hwmon driver
should not stay around forever.

Mark the driver as deprecated, make it depend on PCF8591_ADC = n so that
both drivers cannot be built for the same device, and document the
deprecation in the hwmon documentation. The driver can be removed once
users have moved to the IIO driver.

Acked-by: Guenter Roeck <linux@roeck-us.net>
Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 Documentation/hwmon/pcf8591.rst | 6 ++++++
 drivers/hwmon/Kconfig           | 8 ++++++--
 2 files changed, 12 insertions(+), 2 deletions(-)

diff --git a/Documentation/hwmon/pcf8591.rst b/Documentation/hwmon/pcf8591.rst
index 5c4e85f53177..3d7a5993852f 100644
--- a/Documentation/hwmon/pcf8591.rst
+++ b/Documentation/hwmon/pcf8591.rst
@@ -1,6 +1,12 @@
 Kernel driver pcf8591
 =====================
 
+.. note::
+
+   This driver is deprecated. The PCF8591 is an A/D converter and its
+   support has moved to the IIO subsystem (CONFIG_PCF8591_ADC). This
+   driver will be removed in the future.
+
 Supported chips:
 
   * Philips/NXP PCF8591
diff --git a/drivers/hwmon/Kconfig b/drivers/hwmon/Kconfig
index 37d8611932f1..3621e83bc7d4 100644
--- a/drivers/hwmon/Kconfig
+++ b/drivers/hwmon/Kconfig
@@ -1962,8 +1962,8 @@ config SENSORS_NZXT_SMART2
 source "drivers/hwmon/occ/Kconfig"
 
 config SENSORS_PCF8591
-	tristate "Philips PCF8591 ADC/DAC"
-	depends on I2C
+	tristate "Philips PCF8591 ADC/DAC (deprecated)"
+	depends on I2C && PCF8591_ADC = n
 	help
 	  If you say yes here you get support for Philips PCF8591 4-channel
 	  ADC, 1-channel DAC chips.
@@ -1974,6 +1974,10 @@ config SENSORS_PCF8591
 	  These devices are hard to detect and rarely found on mainstream
 	  hardware. If unsure, say N.
 
+	  This driver is deprecated. The PCF8591 is an A/D converter and is
+	  supported by the IIO driver (CONFIG_PCF8591_ADC) instead; this
+	  driver will be removed in the future.
+
 source "drivers/hwmon/peci/Kconfig"
 
 source "drivers/hwmon/pmbus/Kconfig"

-- 
2.98.0

