From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:13 +0200
Subject: [PATCH RFC 09/48] nvmem: core: Add a way to get the device and the
 offset of a cell
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-9-b3488aad9392@oss.qualcomm.com>
References: <20261227-b4-spmi-pmic-flat-v1-0-b3488aad9392@oss.qualcomm.com>
In-Reply-To: <20261227-b4-spmi-pmic-flat-v1-0-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2933;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=Q3Ab94sm7JudQnU12n3cTOGV5GdxEx3bsPt83zM/PrU=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIwkUI3wpF2jH2Zqnuxw1owWzRSqtgF8U47z9
 XaYyUL29XOJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMJAAKCRCLPIo+Aiko
 1RqZB/9WcHS/I3A3WPmzvRckSr7JkU7b47a4DtEHGFGxIqdGBODAA2msyGNJt6vWTyfpAfa6Ex9
 evAp2fp9NV7C+82innYb6O+l2adaRCpsZTQLH0XQsYiFpUi2flzrq8W61F9fzRqhJqZ6GCra1vF
 ImhwEalwPSYXUWKAcH+VHkHu319qVnlbNGlMrsEPxNrDYn1KLszLnAWLoO4PGlw7UWE1r7Wx5mI
 W1yIfy7JZdv8GmdZUy1pOb8mV+v9JW222i9rIfGuHKLePtNepQ1u7rpeu0XgItP5iUypEj++wcp
 ou3+MO55OHAS4CMlLlBIxnZQBOIROhFUIY0ShuelO9lY7sMT
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A cell can only be written as a whole. This doesn't work for the cells
which are shared with the hardware or the firmware: updating a single byte
requires rewriting all other bytes, overwriting the changes made by the
other side in the meantime. For example, the Qualcomm LPG driver uses a
block of the PMIC memory, which also contains the counters updated by the
PMIC.

The functions reading and writing a part of the NVMEM device already exist,
but the consumer of a cell has no way to use them, since it knows neither
the device nor the location of the cell.

Add a function returning both of them.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/nvmem/core.c           | 19 +++++++++++++++++++
 include/linux/nvmem-consumer.h |  7 +++++++
 2 files changed, 26 insertions(+)

diff --git a/drivers/nvmem/core.c b/drivers/nvmem/core.c
index 0da4c509ad40..acd7dcf0e5c3 100644
--- a/drivers/nvmem/core.c
+++ b/drivers/nvmem/core.c
@@ -2283,6 +2283,25 @@ size_t nvmem_dev_size(struct nvmem_device *nvmem)
 }
 EXPORT_SYMBOL_GPL(nvmem_dev_size);
 
+/**
+ * nvmem_cell_device() - Get the nvmem device and the location of a given cell.
+ *
+ * @cell: nvmem cell.
+ * @offset: returned offset of the cell in the nvmem device.
+ *
+ * The device can be used with nvmem_device_read() and nvmem_device_write() to
+ * access a part of the cell. It is valid until the cell is put.
+ *
+ * Return: nvmem device containing the cell.
+ */
+struct nvmem_device *nvmem_cell_device(struct nvmem_cell *cell, unsigned int *offset)
+{
+	*offset = cell->entry->offset;
+
+	return cell->entry->nvmem;
+}
+EXPORT_SYMBOL_GPL(nvmem_cell_device);
+
 static int __init nvmem_init(void)
 {
 	int ret;
diff --git a/include/linux/nvmem-consumer.h b/include/linux/nvmem-consumer.h
index 5315bd862f5f..c4d3d737823d 100644
--- a/include/linux/nvmem-consumer.h
+++ b/include/linux/nvmem-consumer.h
@@ -57,6 +57,7 @@ void nvmem_cell_put(struct nvmem_cell *cell);
 void devm_nvmem_cell_put(struct device *dev, struct nvmem_cell *cell);
 void *nvmem_cell_read(struct nvmem_cell *cell, size_t *len);
 int nvmem_cell_write(struct nvmem_cell *cell, void *buf, size_t len);
+struct nvmem_device *nvmem_cell_device(struct nvmem_cell *cell, unsigned int *offset);
 int nvmem_cell_read_u8(struct device *dev, const char *cell_id, u8 *val);
 int nvmem_cell_read_u16(struct device *dev, const char *cell_id, u16 *val);
 int nvmem_cell_read_u32(struct device *dev, const char *cell_id, u32 *val);
@@ -129,6 +130,12 @@ static inline int nvmem_cell_write(struct nvmem_cell *cell,
 	return -EOPNOTSUPP;
 }
 
+static inline struct nvmem_device *nvmem_cell_device(struct nvmem_cell *cell,
+						     unsigned int *offset)
+{
+	return ERR_PTR(-EOPNOTSUPP);
+}
+
 static inline int nvmem_cell_read_u8(struct device *dev,
 				     const char *cell_id, u8 *val)
 {

-- 
2.47.3

