From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Fri, 11 Dec 2026 16:23:52 +0300
Subject: [PATCH RFC v2 2/5] drm/mipi-dbi: Log command failures without an
 SPI dependency
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-almondplus-drm-gpio-rfc-v2-2-b018f31ac0bf@gmail.com>
References: <20261211-b4-almondplus-drm-gpio-rfc-v2-0-b018f31ac0bf@gmail.com>
In-Reply-To: <20261211-b4-almondplus-drm-gpio-rfc-v2-0-b018f31ac0bf@gmail.com>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 =?utf-8?q?Noralf_Tr=C3=B8nnes?= <noralf@tronnes.org>, 
 Thierry Reding <treding@nvidia.com>, Linus Walleij <linusw@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jessica Zhang <jesszhan0024@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796995430; l=3605;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=Lk8JCLk8DOWEfnH3Ebm/7Js6Bg1CUU9O16V7raW+mnw=;
 b=3b2yhn3OAdHgP5Mao5p68mIEwkqJIxd7zmethpsrNC+fu5upIe/LdbvvVUiPHs6LiSOtDV0d3
 XxLp3xFtwgcAy0K86A3swi4CKv+dE+ADBZKe2gHGNM9nM2zXCRIS9f2
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The mipi_dbi_command() macro dereferences a struct spi_device, which
requires its callers to include the SPI header even for parallel DBI.
Move rate-limited command diagnostics into mipi_dbi_command_stackbuf()
and use the device supplied by the transport. This also evaluates
command arguments only once and keeps reporting allocation failures.

Fixes: 3f5aa5ac0b0f ("drm/dbi: Print errors for mipi_dbi_command()")
Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 drivers/gpu/drm/drm_mipi_dbi.c | 21 ++++++++++++---------
 include/drm/drm_mipi_dbi.h     | 13 +++++++------
 2 files changed, 19 insertions(+), 15 deletions(-)

diff --git a/drivers/gpu/drm/drm_mipi_dbi.c b/drivers/gpu/drm/drm_mipi_dbi.c
index f6b081582b1e..7dca74a8770f 100644
--- a/drivers/gpu/drm/drm_mipi_dbi.c
+++ b/drivers/gpu/drm/drm_mipi_dbi.c
@@ -8,6 +8,7 @@
 #include <linux/backlight.h>
 #include <linux/debugfs.h>
 #include <linux/delay.h>
+#include <linux/device.h>
 #include <linux/export.h>
 #include <linux/gpio/consumer.h>
 #include <linux/module.h>
@@ -62,8 +63,8 @@
  *    2. Same as above except it's sent as 16 bits
  *    3. 8-bit with the Data/Command signal as a separate D/CX pin
  *
- * Currently mipi_dbi only supports Type C options 1 and 3 with
- * mipi_dbi_spi_init().
+ * The SPI helpers support Type C options 1 and 3. Other buses supply
+ * their own command callback.
  */
 
 #define MIPI_DBI_DEBUG_COMMAND(cmd, data, len) \
@@ -170,20 +171,21 @@ int mipi_dbi_command_buf(struct mipi_dbi *dbi, u8 cmd, u8 *data, size_t len)
 }
 EXPORT_SYMBOL(mipi_dbi_command_buf);
 
-/* This should only be used by mipi_dbi_command() */
+/* The parameter buffer may be on the stack or in read-only memory. */
 int mipi_dbi_command_stackbuf(struct mipi_dbi *dbi, u8 cmd, const u8 *data,
 			      size_t len)
 {
+	int ret = -ENOMEM;
 	u8 *buf;
-	int ret;
 
 	buf = kmemdup(data, len, GFP_KERNEL);
-	if (!buf)
-		return -ENOMEM;
-
-	ret = mipi_dbi_command_buf(dbi, cmd, buf, len);
+	if (buf) {
+		ret = mipi_dbi_command_buf(dbi, cmd, buf, len);
+		kfree(buf);
+	}
 
-	kfree(buf);
+	if (ret && dbi->dev)
+		dev_err_ratelimited(dbi->dev, "error %d when sending command %#02x\n", ret, cmd);
 
 	return ret;
 }
@@ -1166,6 +1168,7 @@ int mipi_dbi_spi_init(struct spi_device *spi, struct mipi_dbi *dbi,
 		}
 	}
 
+	dbi->dev = dev;
 	dbi->spi = spi;
 	dbi->read_commands = mipi_dbi_dcs_read_commands;
 	dbi->write_memory_bpw = 16;
diff --git a/include/drm/drm_mipi_dbi.h b/include/drm/drm_mipi_dbi.h
index d93e25fdc2e1..5053730b9124 100644
--- a/include/drm/drm_mipi_dbi.h
+++ b/include/drm/drm_mipi_dbi.h
@@ -16,6 +16,7 @@
 #include <drm/drm_gem_framebuffer_helper.h>
 #include <drm/drm_probe_helper.h>
 
+struct device;
 struct drm_format_conv_state;
 struct drm_rect;
 struct gpio_desc;
@@ -27,6 +28,11 @@ struct spi_device;
  * struct mipi_dbi - MIPI DBI interface
  */
 struct mipi_dbi {
+	/**
+	 * @dev: Device used for command error messages.
+	 */
+	struct device *dev;
+
 	/**
 	 * @cmdlock: Command lock
 	 */
@@ -194,12 +200,7 @@ int mipi_dbi_buf_copy(void *dst, struct iosys_map *src, struct drm_framebuffer *
 #define mipi_dbi_command(dbi, cmd, seq...) \
 ({ \
 	const u8 d[] = { seq }; \
-	struct device *dev = &(dbi)->spi->dev;	\
-	int ret; \
-	ret = mipi_dbi_command_stackbuf(dbi, cmd, d, ARRAY_SIZE(d)); \
-	if (ret) \
-		dev_err_ratelimited(dev, "error %d when sending command %#02x\n", ret, cmd); \
-	ret; \
+	mipi_dbi_command_stackbuf(dbi, cmd, d, ARRAY_SIZE(d)); \
 })
 
 /*

-- 
2.53.0

