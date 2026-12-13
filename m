From: Oscar Smith <oscar.smith@juliahub.com>
Date: Sun, 13 Dec 2026 14:22:24 -0700
Subject: [PATCH] platform/x86: int3472: Fix probe failure after unbind or
 module reload
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-os-int3472-reprobe-v1-1-324646831521@juliahub.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MMQqAMAxA0atIZgNtahW8ijhUjZqllVREEO9uc
 XzD/w9kVuEMffWA8iVZUiywdQXzHuLGKEsxkKHWknWYMko8XdMRKh+aJkZPwXlDa7A8QQkP5VX
 ufzqM7/sBk1Uj2GQAAAA=
X-Change-ID: 20261213-os-int3472-reprobe-52a3502fa1eb
To: Daniel Scally <dan.scally@ideasonboard.com>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: linux-media@vger.kernel.org, platform-driver-x86@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Oscar Smith <oscar.smith@juliahub.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797196945; l=3631;
 i=oscar.smith@juliahub.com; s=20261213; h=from:subject:message-id;
 bh=EgwwgAlg+xdac0GzUmeu2k07APSiczjITMJkqKBm8z8=;
 b=gteSYU10DJ2/GWwijSOk2KwrXiirWWcTI2PVfYfgmWRK863aC+zKpGRxG8H5CoGpJSM3zIoEu
 KF2iUOti+T2Cnz32r1uPFmbWE/cn8a0OB/DlPuZ/X9phA2BbASTYmwX
X-Developer-Key: i=oscar.smith@juliahub.com; a=ed25519;
 pk=JogIqI8quZIakpCx2B3xaXB9p2IA9is1mnENqZxpegk=
X-Endpoint-Received: by B4 Relay for oscar.smith@juliahub.com/20261213 with auth_id=1864
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

skl_int3472_get_sensor_adev_and_name() finds the sensor with
acpi_dev_get_next_consumer_dev(), which only searches acpi_dep_list.
int3472-discrete's first probe calls acpi_dev_clear_dependencies(),
which frees the sensor's acpi_dep_list entry. Every later probe of the
same INT3472 device therefore fails with "INT3472 seems to have no
dependents." until the next reboot.

Besides unbind/bind and module reload, this breaks the camera on the
Dell XPS 14 DA14260 (Panther Lake). The sensor's power GPIO is on a USB
bridge (usbio) that sometimes re-enumerates, and INT3472 then has to be
probed again to pick up the new GPIO chip.

Instead, find the sensor by walking the namespace for the first device
whose _DEP lists the INT3472, which is the same device the first probe
used to get from acpi_dep_list.

Tested on that laptop with this change applied to 7.2.15. Reloading the
unpatched int3472-discrete module leaves INT3472:00 and INT3472:01
unbound with "seems to have no dependents." With this change both bind,
and the ov08x40 sensor binds and powers up again. Recovering the camera
after a usbio re-enumeration also needs ipu-bridge's software nodes to
be restored, which is a separate issue.

The patch was written with the help of an AI coding assistant (Claude,
claude-opus-5-5) and reviewed and tested by me.

Signed-off-by: Oscar Smith <oscar.smith@juliahub.com>
---
skl_int3472_fill_clk_pdata() in tps68470.c also uses
for_each_acpi_consumer_dev() and has the same problem when probing
again. I have no TPS68470 hardware to test a fix on, so this patch
leaves it alone.
---
 drivers/platform/x86/intel/int3472/common.c | 26 +++++++++++++++++++++++++-
 1 file changed, 25 insertions(+), 1 deletion(-)

diff --git a/drivers/platform/x86/intel/int3472/common.c b/drivers/platform/x86/intel/int3472/common.c
index 6dc38d5cbd0b..aa664938a1c4 100644
--- a/drivers/platform/x86/intel/int3472/common.c
+++ b/drivers/platform/x86/intel/int3472/common.c
@@ -54,16 +54,40 @@ int skl_int3472_fill_cldb(struct acpi_device *adev, struct int3472_cldb *cldb)
 }
 EXPORT_SYMBOL_NS_GPL(skl_int3472_fill_cldb, "INTEL_INT3472");
 
+struct skl_int3472_dep_ctx {
+	acpi_handle supplier;
+	struct acpi_device *consumer;
+};
+
+static acpi_status skl_int3472_find_consumer(acpi_handle handle, u32 level,
+					     void *data, void **ret)
+{
+	struct skl_int3472_dep_ctx *ctx = data;
+
+	if (!acpi_device_dep(handle, ctx->supplier))
+		return AE_OK;
+
+	ctx->consumer = acpi_get_acpi_dev(handle);
+	return ctx->consumer ? AE_CTRL_TERMINATE : AE_OK;
+}
+
 /* sensor_adev_ret may be NULL, name_ret must not be NULL */
 int skl_int3472_get_sensor_adev_and_name(struct device *dev,
 					 struct acpi_device **sensor_adev_ret,
 					 const char **name_ret)
 {
 	struct acpi_device *adev = ACPI_COMPANION(dev);
+	struct skl_int3472_dep_ctx ctx = { .supplier = adev->handle };
 	struct acpi_device *sensor;
 	int ret = 0;
 
-	sensor = acpi_dev_get_next_consumer_dev(adev, NULL);
+	/*
+	 * acpi_dev_get_next_consumer_dev() would find nothing when probing again,
+	 * because our first probe meets the dependency and the entry is freed.
+	 */
+	acpi_walk_namespace(ACPI_TYPE_DEVICE, ACPI_ROOT_OBJECT, ACPI_UINT32_MAX,
+			    skl_int3472_find_consumer, NULL, &ctx, NULL);
+	sensor = ctx.consumer;
 	if (!sensor) {
 		dev_err(dev, "INT3472 seems to have no dependents.\n");
 		return -ENODEV;

---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261213-os-int3472-reprobe-52a3502fa1eb

Best regards,
-- 
Oscar Smith <oscar.smith@juliahub.com>

