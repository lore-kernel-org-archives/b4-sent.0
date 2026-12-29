From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:11 +0200
Subject: [PATCH RFC v2 15/55] nvmem: qcom-spmi-sdam: Support devices
 created by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-15-93df25316059@oss.qualcomm.com>
References: <20261229-b4-spmi-pmic-flat-v2-0-93df25316059@oss.qualcomm.com>
In-Reply-To: <20261229-b4-spmi-pmic-flat-v2-0-93df25316059@oss.qualcomm.com>
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Pavel Machek <pavel@kernel.org>, Griffin Kroah-Hartman <griffin@kroah.com>, 
 Bjorn Andersson <andersson@kernel.org>, Dmitry Baryshkov <lumag@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, Saravana Kannan <saravanak@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Srinivas Kandagatla <srini@kernel.org>, Amit Kucheria <amitk@kernel.org>, 
 Thara Gopinath <thara.gopinath@gmail.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Bartosz Golaszewski <brgl@kernel.org>, 
 Linus Walleij <linusw@kernel.org>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Sebastian Reichel <sre@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Nam Tran <trannamatk@gmail.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-leds@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 mfd@lists.linux.dev, driver-core@lists.linux.dev, linux-pm@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-iio@vger.kernel.org, 
 linux-rtc@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-watchdog@vger.kernel.org, linux-usb@vger.kernel.org, 
 linux-sound@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=6517;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=C0HN/EGAOPnnJw2dN5wQS3wZRU+7ZwMMWomB0H/q9Tc=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM90zigODF0eRJwsNL0Rl6huDSgXhx5JuTc4hK
 soA8JqMSpiJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdMwAKCRCLPIo+Aiko
 1WJZB/wNvIWHkugBij6lgMKML6lQXPR9C4/6L9Nju8grh+z6VRGmhhcVnzyj8+R2Ku2clWkzWre
 /3mE8Gis0O/AFF0rnONfpcqzv7nS8UtpjWRo5LoR0Ktu4o2Qe+tGYN0ggTXnw+6kINEvN4sWl70
 vbzsDez+nY45yXkQvQ7ZdjwoLgljd7DYw1vktT1cDA9x8kFfFX9cfqoX/rqSa01JyQdxnPCt5WY
 xUPv/QHTmntusUjZFtXnkYtAlEME+Eve9GFWrwcMHfMmUdFxDWJC6+nPyLZpnFTnFq+ZtZNFj9h
 6bUFD3KYc+RVVu9P747scVwIMh7zjcefl9o1M8slXW4AHYUr
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SDAM driver requires a device node with the register offset of the SDAM
module. This makes it impossible to use it if the PMIC is described by a
single node without the register offsets.

A PMIC can have several SDAM modules. They are identical and use
consecutive register blocks, but only 128 bytes in each of the blocks are
the memory. The existing bindings use a device per module and the register
offsets, starting from 0x40, to describe the cells.

Provide a single NVMEM device for all SDAM modules of the PMIC, combining
their memories into a contiguous space of 128-byte pages. The registers
outside of the memory are not accessible through this device. The number of
modules depends on the PMIC, so get it from the platform device ID.

The devices using the existing bindings are not changed.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/nvmem/qcom-spmi-sdam.c | 100 +++++++++++++++++++++++++++++++++++++++--
 1 file changed, 96 insertions(+), 4 deletions(-)

diff --git a/drivers/nvmem/qcom-spmi-sdam.c b/drivers/nvmem/qcom-spmi-sdam.c
index 1b89e944ca86..43ae17a7ce97 100644
--- a/drivers/nvmem/qcom-spmi-sdam.c
+++ b/drivers/nvmem/qcom-spmi-sdam.c
@@ -4,19 +4,33 @@
  */
 
 #include <linux/device.h>
+#include <linux/minmax.h>
 #include <linux/module.h>
 #include <linux/of.h>
+#include <linux/nvmem-consumer.h>
 #include <linux/nvmem-provider.h>
 #include <linux/platform_device.h>
 #include <linux/regmap.h>
 #include <linux/spmi.h>
 
+#include <soc/qcom/qcom-spmi-pmic.h>
+
 #define SDAM_MEM_START			0x40
 #define REGISTER_MAP_ID			0x40
 #define REGISTER_MAP_VERSION		0x41
 #define SDAM_SIZE			0x44
 #define SDAM_PBS_TRIG_SET		0xE5
 #define SDAM_PBS_TRIG_CLR		0xE6
+#define SDAM_PERIPH_SIZE		0x100
+#define SDAM_PAGE_SIZE			0x80
+
+/**
+ * struct sdam_data - SDAM modules of a PMIC
+ * @num_pages:	number of the modules, each of them is a single page
+ */
+struct sdam_data {
+	unsigned int num_pages;
+};
 
 struct sdam_chip {
 	struct regmap			*regmap;
@@ -108,12 +122,50 @@ static int sdam_write(void *priv, unsigned int offset, void *val,
 	return rc;
 }
 
+static unsigned int sdam_page_to_reg(unsigned int offset)
+{
+	return offset / SDAM_PAGE_SIZE * SDAM_PERIPH_SIZE + SDAM_MEM_START +
+	       offset % SDAM_PAGE_SIZE;
+}
+
+static int sdam_paged_read(void *priv, unsigned int offset, void *val, size_t bytes)
+{
+	struct sdam_chip *sdam = priv;
+	size_t len;
+	int rc;
+
+	for (; bytes; bytes -= len, offset += len, val += len) {
+		len = min_t(size_t, bytes, SDAM_PAGE_SIZE - offset % SDAM_PAGE_SIZE);
+
+		rc = regmap_bulk_read(sdam->regmap, sdam_page_to_reg(offset), val, len);
+		if (rc)
+			return rc;
+	}
+
+	return 0;
+}
+
+static int sdam_paged_write(void *priv, unsigned int offset, void *val, size_t bytes)
+{
+	unsigned int page_offset = offset % SDAM_PAGE_SIZE;
+	struct sdam_chip *sdam = priv;
+
+	/* Each page starts with the read-only registers */
+	if (page_offset + bytes > SDAM_PAGE_SIZE ||
+	    sdam_is_ro(SDAM_MEM_START + page_offset, bytes))
+		return -EINVAL;
+
+	return regmap_bulk_write(sdam->regmap, sdam_page_to_reg(offset), val, bytes);
+}
+
 static int sdam_probe(struct platform_device *pdev)
 {
+	const struct sdam_data *data = platform_get_match_data(pdev);
+	unsigned int num_pages = data ? data->num_pages : 1;
 	struct regmap_config sdam_regmap_config = {
 		.reg_bits = 16,
 		.val_bits = 8,
-		.max_register = 0xff,
+		.max_register = num_pages * SDAM_PERIPH_SIZE - 1,
 		.fast_io = true,
 	};
 	struct sdam_chip *sdam;
@@ -136,7 +188,7 @@ static int sdam_probe(struct platform_device *pdev)
 	if (IS_ERR(sub_sdev))
 		return PTR_ERR(sub_sdev);
 
-	rc = device_property_read_u32(dev, "reg", &sdam_regmap_config.reg_base);
+	rc = qcom_pmic_get_base(pdev, 0, &sdam_regmap_config.reg_base);
 	if (rc < 0) {
 		dev_err(dev, "Failed to get SDAM base, rc=%d\n", rc);
 		return -EINVAL;
@@ -153,6 +205,8 @@ static int sdam_probe(struct platform_device *pdev)
 		return -EINVAL;
 	}
 	sdam->size = val * 32;
+	if (data && sdam->size != SDAM_PAGE_SIZE)
+		return dev_err_probe(dev, -EINVAL, "Unexpected SDAM size %u\n", sdam->size);
 
 	sdam->sdam_config.dev = &pdev->dev;
 	sdam->sdam_config.name = "spmi_sdam";
@@ -166,6 +220,13 @@ static int sdam_probe(struct platform_device *pdev)
 	sdam->sdam_config.reg_write = sdam_write;
 	sdam->sdam_config.priv = sdam;
 
+	if (data) {
+		sdam->sdam_config.add_legacy_fixed_of_cells = false;
+		sdam->sdam_config.size = num_pages * SDAM_PAGE_SIZE;
+		sdam->sdam_config.reg_read = sdam_paged_read;
+		sdam->sdam_config.reg_write = sdam_paged_write;
+	}
+
 	nvmem = devm_nvmem_register(&pdev->dev, &sdam->sdam_config);
 	if (IS_ERR(nvmem)) {
 		dev_err(&pdev->dev,
@@ -174,8 +235,8 @@ static int sdam_probe(struct platform_device *pdev)
 		return -ENXIO;
 	}
 	dev_dbg(&pdev->dev,
-		"SDAM base=%#x size=%u registered successfully\n",
-		sdam_regmap_config.reg_base, sdam->size);
+		"SDAM base=%#x size=%zu registered successfully\n",
+		sdam_regmap_config.reg_base, nvmem_dev_size(nvmem));
 
 	return 0;
 }
@@ -186,12 +247,43 @@ static const struct of_device_id sdam_match_table[] = {
 };
 MODULE_DEVICE_TABLE(of, sdam_match_table);
 
+static const struct sdam_data pm6125_sdam_data = {
+	.num_pages = 5,
+};
+
+static const struct sdam_data pm8150_sdam_data = {
+	.num_pages = 8,
+};
+
+static const struct sdam_data pm8150b_sdam_data = {
+	.num_pages = 1,
+};
+
+static const struct sdam_data pmi632_sdam_data = {
+	.num_pages = 8,
+};
+
+static const struct sdam_data pmk8350_sdam_data = {
+	.num_pages = 48,
+};
+
+static const struct platform_device_id sdam_id_table[] = {
+	{ .name = "pm6125-sdam", .driver_data = (kernel_ulong_t)&pm6125_sdam_data },
+	{ .name = "pm8150-sdam", .driver_data = (kernel_ulong_t)&pm8150_sdam_data },
+	{ .name = "pm8150b-sdam", .driver_data = (kernel_ulong_t)&pm8150b_sdam_data },
+	{ .name = "pmi632-sdam", .driver_data = (kernel_ulong_t)&pmi632_sdam_data },
+	{ .name = "pmk8350-sdam", .driver_data = (kernel_ulong_t)&pmk8350_sdam_data },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, sdam_id_table);
+
 static struct platform_driver sdam_driver = {
 	.driver = {
 		.name = "qcom,spmi-sdam",
 		.of_match_table = sdam_match_table,
 	},
 	.probe		= sdam_probe,
+	.id_table	= sdam_id_table,
 };
 module_platform_driver(sdam_driver);
 

-- 
2.47.3

