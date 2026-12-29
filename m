From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:34 +0200
Subject: [PATCH RFC v2 38/55] mfd: qcom-spmi-pmic: Support PMICs described
 by a single device node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-38-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=15745;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=FZbeE99GXnFWBkq3GXmweSI3KNM3khxKDNOtt3nl7kI=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91XIR+Y2GIcnEKFlzJwMxyflvxUS+Etdhzwl
 re73n/w7iSJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdVwAKCRCLPIo+Aiko
 1XGWB/9DWLkmLohLxMlqKvp+TgHlMpblw4RMTV9DbmRZUgzcf8NH08uWZBCA7GH4ZXg4mNKnxky
 0unvKJq0rD2ReneX9xsKVo1k+OS7n+fsFQdNlFxCzmZA4kFgS0iYPJMEnV1PuTk3zJfghS5hUIB
 LuO5qhqoKxjetHkOfJqYp1DrDsPr9kOLW0gtqGClvcdpClMMd8sLQEz0lvjDJcYeu6twfGyvDLd
 yfy0Li9GGktW0pmdnPNy9w+HYnCc798KNR70UH0Tu4SRdzPw+tSQYfWCDANSQGjkTd7FhVcACrH
 /0v80jobOxGSNnatg00ZkLyaPZMDFsa0mn9BoO5H37HM891w
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver relies on the device tree to describe all functions of the
PMIC, including register offsets and interrupts. These do not depend on
the board, so all users have to repeat the same data, adjusting the
SPMI user ID in each of the interrupts specifiers if the PMIC is
assigned a different one.

Let the driver supply this data for PM8150. If the PMIC node uses the
new bindings, register an SPMI device for each additional user ID listed
in the reg property and create platform devices for the PMIC functions,
passing the resources to them. The parent of each function is the SPMI
device it is accessed through, so function drivers can continue looking
up the regmap in the same way. qcom_pmic_get() works only for the
functions of the first user ID, none of the functions using it is located
elsewhere.

The thermal monitoring function is configured by the ADC node, where
the monitored channels are marked with qcom,adc-tm. It is registered only
if there are such channels, like the other functions which are
registered only if they are configured. The device reuses the node, so
that its interrupts and pin states are not looked up there.

A function whose interrupts can't be mapped, as they are routed to
another processor, is registered without interrupts. Its driver may be
able to work without them, like the RTC with the qcom,no-alarm property.

PMICs described by the old device trees are handled as before. The new
description is recognised by the lack of #address-cells and by the reg
property listing all user IDs. The former is not enough on its own: the
second nodes of PM6125, PMC8180C, PMP8074 and PMS405 omit it.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/mfd/Kconfig          |   1 +
 drivers/mfd/qcom-spmi-pmic.c | 395 ++++++++++++++++++++++++++++++++++++++++++-
 2 files changed, 393 insertions(+), 3 deletions(-)

diff --git a/drivers/mfd/Kconfig b/drivers/mfd/Kconfig
index 86da51203dc1..90ac9bdf76b6 100644
--- a/drivers/mfd/Kconfig
+++ b/drivers/mfd/Kconfig
@@ -1350,6 +1350,7 @@ config MFD_SPMI_PMIC
 	depends on ARCH_QCOM || COMPILE_TEST
 	depends on OF
 	depends on SPMI
+	select IRQ_DOMAIN
 	select REGMAP_SPMI
 	help
 	  This enables support for the Qualcomm SPMI PMICs.
diff --git a/drivers/mfd/qcom-spmi-pmic.c b/drivers/mfd/qcom-spmi-pmic.c
index 5ac75acc3c77..f4dd400311a9 100644
--- a/drivers/mfd/qcom-spmi-pmic.c
+++ b/drivers/mfd/qcom-spmi-pmic.c
@@ -3,17 +3,26 @@
  * Copyright (c) 2014, The Linux Foundation. All rights reserved.
  */
 
+#include <linux/cleanup.h>
 #include <linux/device.h>
 #include <linux/errno.h>
 #include <linux/gfp.h>
+#include <linux/ioport.h>
+#include <linux/irqdomain.h>
 #include <linux/kernel.h>
 #include <linux/module.h>
 #include <linux/of.h>
 #include <linux/of_device.h>
+#include <linux/of_irq.h>
 #include <linux/of_platform.h>
+#include <linux/platform_device.h>
+#include <linux/slab.h>
 #include <linux/spmi.h>
+#include <linux/string.h>
 #include <linux/types.h>
 #include <linux/regmap.h>
+#include <dt-bindings/interrupt-controller/irq.h>
+#include <dt-bindings/spmi/spmi.h>
 #include <soc/qcom/qcom-spmi-pmic.h>
 
 #define PMIC_REV2		0x101
@@ -27,14 +36,165 @@
 
 #define PMIC_REV4_V2		0x02
 
+#define PMIC_MAX_USIDS		2
+#define PMIC_PERIPH_SIZE	0x100
+
 struct qcom_spmi_dev {
 	int num_usids;
 	struct qcom_spmi_pmic pmic;
 };
 
+/**
+ * struct pmic_spmi_irq - interrupt of a PMIC function
+ * @name:	interrupt name, if the function driver looks it up by name
+ * @periph:	peripheral ID
+ * @irq:	interrupt number within the peripheral
+ * @type:	trigger type
+ */
+struct pmic_spmi_irq {
+	const char *name;
+	u8 periph;
+	u8 irq;
+	u8 type;
+};
+
+/**
+ * struct pmic_spmi_cell - PMIC function which has no device node of its own
+ * @name:	platform device name, an ID known to the function driver
+ * @prop:	prefix of a PMIC property which must be present for the function to
+ *		be used
+ * @node:	name of the PMIC subnode with the configuration of the function,
+ *		NULL if the function shares the device node of the PMIC
+ * @child_prop:	property of a child of @node which must be present for the
+ *		function to be used
+ * @shared:	@node also configures another function, which is registered first
+ * @optional:	register the function even if @node is absent
+ * @usid:	index of the USID which hosts the function
+ * @reg:	base addresses, zero-terminated unless full
+ * @irqs:	interrupts used by the function
+ * @num_irqs:	number of entries in @irqs
+ */
+struct pmic_spmi_cell {
+	const char *name;
+	const char *prop;
+	const char *node;
+	const char *child_prop;
+	bool shared;
+	bool optional;
+	u8 usid;
+	u16 reg[2];
+	const struct pmic_spmi_irq *irqs;
+	unsigned int num_irqs;
+};
+
+struct pmic_spmi_data {
+	int num_usids;
+	const struct pmic_spmi_cell *cells;
+	unsigned int num_cells;
+};
+
 static DEFINE_MUTEX(pmic_spmi_revid_lock);
 
-#define N_USIDS(n)		((void *)n)
+#define PMIC_IRQS(...)							\
+	.irqs = (const struct pmic_spmi_irq[]) { __VA_ARGS__ },		\
+	.num_irqs = ARRAY_SIZE(((const struct pmic_spmi_irq[]) { __VA_ARGS__ }))
+
+#define PMIC_IRQ(_periph, _irq, _type)					\
+	{ .periph = (_periph), .irq = (_irq), .type = (_type) }
+
+#define PMIC_CELL_GPIO(_name)						\
+	{								\
+		.name = (_name),					\
+		.prop = "gpio-controller",				\
+		.reg = { 0xc000 },					\
+	}
+
+#define PMIC_CELL_TEMP_ALARM						\
+	{								\
+		.name = "spmi-temp-alarm",				\
+		.prop = "#thermal-sensor-cells",			\
+		.reg = { 0x2400 },					\
+		PMIC_IRQS(PMIC_IRQ(0x24, 0, IRQ_TYPE_EDGE_BOTH)),	\
+	}
+
+#define PMIC_CELL_ADC5							\
+	{								\
+		.name = "qcom-spmi-adc5",				\
+		.node = "adc",						\
+		.reg = { 0x3100 },					\
+		PMIC_IRQS(PMIC_IRQ(0x31, 0, IRQ_TYPE_EDGE_RISING)),	\
+	}
+
+#define PMIC_CELL_ADC_TM5						\
+	{								\
+		.name = "qcom-spmi-adc-tm5",				\
+		.node = "adc",						\
+		.child_prop = "qcom,adc-tm",				\
+		.shared = true,						\
+		.reg = { 0x3500 },					\
+		PMIC_IRQS(PMIC_IRQ(0x35, 0, IRQ_TYPE_EDGE_RISING)),	\
+	}
+
+#define PMIC_CELL_PON(_name)						\
+	{								\
+		.name = (_name),					\
+		.prop = "mode-",					\
+		.reg = { 0x800 },					\
+	}
+
+#define PMIC_CELL_PWRKEY						\
+	{								\
+		.name = "pm8941-pwrkey",				\
+		.node = "pwrkey",					\
+		.reg = { 0x800 },					\
+		PMIC_IRQS(PMIC_IRQ(0x8, 0, IRQ_TYPE_EDGE_BOTH)),	\
+	}
+
+#define PMIC_CELL_RESIN							\
+	{								\
+		.name = "pm8941-resin",					\
+		.node = "resin",					\
+		.reg = { 0x800 },					\
+		PMIC_IRQS(PMIC_IRQ(0x8, 1, IRQ_TYPE_EDGE_BOTH)),	\
+	}
+
+#define PMIC_CELL_RTC(_type)						\
+	{								\
+		.name = "pm8941-rtc",					\
+		.node = "rtc",						\
+		.optional = true,					\
+		.reg = { 0x6000, 0x6100 },				\
+		PMIC_IRQS(PMIC_IRQ(0x61, 1, (_type))),			\
+	}
+
+#define PMIC_CELL_SDAM(_name, _base)					\
+	{								\
+		.name = (_name),					\
+		.node = "nvram",					\
+		.reg = { (_base) },					\
+	}
+
+static const struct pmic_spmi_cell pm8150_cells[] = {
+	PMIC_CELL_GPIO("pm8150-gpio"),
+	PMIC_CELL_ADC5,
+	PMIC_CELL_TEMP_ALARM,
+	PMIC_CELL_ADC_TM5,
+	PMIC_CELL_SDAM("pm8150-sdam", 0xb000),
+	PMIC_CELL_PON("pm8998-pon"),
+	PMIC_CELL_PWRKEY,
+	PMIC_CELL_RESIN,
+	PMIC_CELL_RTC(IRQ_TYPE_NONE),
+};
+
+#define N_USIDS(n)							\
+	(&(const struct pmic_spmi_data) { .num_usids = (n) })
+
+#define PMIC_CELLS(n, _cells)						\
+	(&(const struct pmic_spmi_data) {				\
+		.num_usids = (n),					\
+		.cells = (_cells),					\
+		.num_cells = ARRAY_SIZE(_cells),			\
+	})
 
 static const struct of_device_id pmic_spmi_id_table[] = {
 	{ .compatible = "qcom,pm660", .data = N_USIDS(2) },
@@ -44,7 +204,7 @@ static const struct of_device_id pmic_spmi_id_table[] = {
 	{ .compatible = "qcom,pm8019", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8028", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8110", .data = N_USIDS(2) },
-	{ .compatible = "qcom,pm8150", .data = N_USIDS(2) },
+	{ .compatible = "qcom,pm8150", .data = PMIC_CELLS(2, pm8150_cells) },
 	{ .compatible = "qcom,pm8150b", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8150c", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8150l", .data = N_USIDS(2) },
@@ -250,8 +410,234 @@ static const struct regmap_config spmi_regmap_config = {
 	.fast_io	= true,
 };
 
+static void pmic_spmi_usid_remove(void *data)
+{
+	spmi_device_remove(data);
+}
+
+static struct spmi_device *pmic_spmi_add_usid(struct spmi_device *base, u8 usid)
+{
+	struct spmi_device *sdev;
+	struct regmap *regmap;
+	int ret;
+
+	sdev = spmi_device_alloc(base->ctrl);
+	if (!sdev)
+		return ERR_PTR(-ENOMEM);
+
+	sdev->usid = usid;
+
+	ret = spmi_device_add(sdev);
+	if (ret) {
+		spmi_device_put(sdev);
+		return ERR_PTR(ret);
+	}
+
+	ret = devm_add_action_or_reset(&base->dev, pmic_spmi_usid_remove, sdev);
+	if (ret)
+		return ERR_PTR(ret);
+
+	regmap = devm_regmap_init_spmi_ext(sdev, &spmi_regmap_config);
+	if (IS_ERR(regmap))
+		return ERR_CAST(regmap);
+
+	return sdev;
+}
+
+static void pmic_spmi_irq_dispose(void *data)
+{
+	irq_dispose_mapping((unsigned long)data);
+}
+
+static int pmic_spmi_map_irq(struct spmi_device *base, struct spmi_device *parent,
+			     struct device_node *irq_np, const struct pmic_spmi_irq *irq)
+{
+	struct irq_fwspec fwspec = {
+		.fwnode = of_fwnode_handle(irq_np),
+		.param_count = 4,
+		.param = { parent->usid, irq->periph, irq->irq, irq->type },
+	};
+	unsigned int virq;
+	int ret;
+
+	virq = irq_create_fwspec_mapping(&fwspec);
+	if (!virq)
+		return -ENXIO;
+
+	ret = devm_add_action_or_reset(&base->dev, pmic_spmi_irq_dispose,
+				       (void *)(unsigned long)virq);
+	if (ret)
+		return ret;
+
+	return virq;
+}
+
+static void pmic_spmi_cell_unregister(void *data)
+{
+	platform_device_unregister(data);
+}
+
+static bool pmic_spmi_has_prop(const struct device_node *np, const char *prefix)
+{
+	const struct property *prop;
+
+	for_each_property_of_node(np, prop)
+		if (strstarts(prop->name, prefix))
+			return true;
+
+	return false;
+}
+
+static bool pmic_spmi_child_has_prop(const struct device_node *np, const char *name)
+{
+	for_each_available_child_of_node_scoped(np, child)
+		if (of_property_present(child, name))
+			return true;
+
+	return false;
+}
+
+/* Returns the node of a function, NULL if it has none, or an error if it is unused */
+static struct fwnode_handle *pmic_spmi_cell_fwnode(struct device *dev,
+						   const struct pmic_spmi_cell *cell)
+{
+	struct device_node *np;
+
+	if (cell->prop && !pmic_spmi_has_prop(dev->of_node, cell->prop))
+		return ERR_PTR(-ENODEV);
+
+	if (!cell->node)
+		return fwnode_handle_get(dev_fwnode(dev));
+
+	np = of_get_child_by_name(dev->of_node, cell->node);
+	if (!np)
+		return cell->optional ? NULL : ERR_PTR(-ENODEV);
+
+	if (!of_device_is_available(np) ||
+	    (cell->child_prop && !pmic_spmi_child_has_prop(np, cell->child_prop))) {
+		of_node_put(np);
+		return ERR_PTR(-ENODEV);
+	}
+
+	return of_fwnode_handle(np);
+}
+
+static void pmic_spmi_unmap_irqs(struct device *dev, const struct resource *res,
+				 unsigned int num_res)
+{
+	unsigned int i;
+
+	for (i = 0; i < num_res; i++)
+		if (resource_type(&res[i]) == IORESOURCE_IRQ)
+			devm_release_action(dev, pmic_spmi_irq_dispose,
+					    (void *)(unsigned long)res[i].start);
+}
+
+static int pmic_spmi_add_cell(struct spmi_device *base, struct spmi_device *parent,
+			      struct device_node *irq_np, const struct pmic_spmi_cell *cell)
+{
+	struct device *dev = &base->dev;
+	struct platform_device_info info = {
+		.parent = &parent->dev,
+		.name = cell->name,
+		.id = PLATFORM_DEVID_AUTO,
+		.of_node_reused = !cell->node || cell->shared,
+	};
+	struct platform_device *pdev;
+	unsigned int i, num_regs = 0, num_res;
+	int virq;
+
+	struct fwnode_handle *fwnode __free(fwnode_handle) = pmic_spmi_cell_fwnode(dev, cell);
+	if (IS_ERR(fwnode))
+		return 0;
+
+	struct resource *res __free(kfree) =
+		kzalloc_objs(*res, ARRAY_SIZE(cell->reg) + cell->num_irqs);
+	if (!res)
+		return -ENOMEM;
+
+	for (i = 0; i < ARRAY_SIZE(cell->reg) && cell->reg[i]; i++)
+		res[num_regs++] = DEFINE_RES_REG(cell->reg[i], PMIC_PERIPH_SIZE);
+
+	num_res = num_regs;
+	for (i = 0; i < cell->num_irqs; i++) {
+		virq = pmic_spmi_map_irq(base, parent, irq_np, &cell->irqs[i]);
+		if (virq == -ENXIO) {
+			/* The interrupts of the peripheral are routed to another processor */
+			dev_warn(dev, "%s: failed to map IRQ %#x.%u, adding without IRQs\n",
+				 cell->name, cell->irqs[i].periph, cell->irqs[i].irq);
+			pmic_spmi_unmap_irqs(dev, res, num_res);
+			num_res = num_regs;
+			break;
+		}
+		if (virq < 0)
+			return virq;
+
+		res[num_res++] = DEFINE_RES_IRQ_NAMED(virq, cell->irqs[i].name);
+	}
+
+	info.fwnode = fwnode;
+	info.res = res;
+	info.num_res = num_res;
+
+	pdev = platform_device_register_full(&info);
+	if (IS_ERR(pdev))
+		return PTR_ERR(pdev);
+
+	return devm_add_action_or_reset(dev, pmic_spmi_cell_unregister, pdev);
+}
+
+static int pmic_spmi_add_cells(struct spmi_device *sdev, const struct pmic_spmi_data *data)
+{
+	struct spmi_device *usids[PMIC_MAX_USIDS] = { sdev };
+	struct device *dev = &sdev->dev;
+	unsigned int i;
+	int ret;
+
+	struct device_node *irq_np __free(device_node) = of_irq_find_parent(dev->of_node);
+	if (!irq_np)
+		return -ENXIO;
+
+	for (i = 1; i < data->num_usids; i++) {
+		u32 reg[2 * PMIC_MAX_USIDS];
+
+		ret = of_property_read_u32_array(dev->of_node, "reg", reg, 2 * (i + 1));
+		if (ret)
+			return dev_err_probe(dev, ret, "missing USID %u\n", i);
+
+		if (reg[2 * i] >= SPMI_MAX_SLAVE_ID || reg[2 * i + 1] != SPMI_USID)
+			return dev_err_probe(dev, -EINVAL, "invalid USID %u\n", i);
+
+		usids[i] = pmic_spmi_add_usid(sdev, reg[2 * i]);
+		if (IS_ERR(usids[i]))
+			return dev_err_probe(dev, PTR_ERR(usids[i]),
+					     "failed to add USID %u\n", i);
+	}
+
+	for (i = 0; i < data->num_cells; i++) {
+		const struct pmic_spmi_cell *cell = &data->cells[i];
+
+		ret = pmic_spmi_add_cell(sdev, usids[cell->usid], irq_np, cell);
+		if (ret)
+			return dev_err_probe(dev, ret, "failed to add %s\n", cell->name);
+	}
+
+	return 0;
+}
+
+/*
+ * Nodes with a subnode per function have addressable children. Some of them
+ * have no #address-cells, but those describe only one of the USIDs.
+ */
+static bool pmic_spmi_is_single_node(struct device_node *np, const struct pmic_spmi_data *data)
+{
+	return !of_property_present(np, "#address-cells") &&
+	       of_property_count_u32_elems(np, "reg") == 2 * data->num_usids;
+}
+
 static int pmic_spmi_probe(struct spmi_device *sdev)
 {
+	const struct pmic_spmi_data *data = device_get_match_data(&sdev->dev);
 	struct regmap *regmap;
 	struct qcom_spmi_dev *ctx;
 	int ret;
@@ -264,7 +650,7 @@ static int pmic_spmi_probe(struct spmi_device *sdev)
 	if (!ctx)
 		return -ENOMEM;
 
-	ctx->num_usids = (uintptr_t)device_get_match_data(&sdev->dev);
+	ctx->num_usids = data->num_usids;
 
 	/* Only the first slave id for a PMIC contains this information */
 	if (sdev->usid % ctx->num_usids == 0) {
@@ -281,6 +667,9 @@ static int pmic_spmi_probe(struct spmi_device *sdev)
 	spmi_device_set_drvdata(sdev, ctx);
 	mutex_unlock(&pmic_spmi_revid_lock);
 
+	if (data->cells && pmic_spmi_is_single_node(sdev->dev.of_node, data))
+		return pmic_spmi_add_cells(sdev, data);
+
 	return devm_of_platform_populate(&sdev->dev);
 }
 

-- 
2.47.3

