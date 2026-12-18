From: Hyeonsik Kim <gustlr3308@naver.com>
Date: Fri, 18 Dec 2026 14:37:17 +0900
Subject: [PATCH] media: ipu-bridge: Clear secondary fwnode before freeing
 sensor swnodes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-ipu-bridge-secondary-v1-1-63184d09880d@naver.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MQQqAIBQFrxJ/naAGkl0lWlS+6m8svhRFePek5
 TDMvJQgjERd9ZLg4sR7LGDqiuZtjCsUh8JktXXGmlbxcapJOBSTMO8xjPIoh8Z7owM8PJX0ECx
 8/9t+yPkDyq/UimYAAAA=
X-Change-ID: 20261218-ipu-bridge-secondary-6e39910de9e9
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Dan Scally <dan.scally@ideasonboard.com>
Cc: Hans de Goede <hansg@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, linux-media@vger.kernel.org, 
 stable@vger.kernel.org, Hyeonsik Kim <gustlr3308@naver.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797572238; l=3484;
 i=gustlr3308@naver.com; s=20261218; h=from:subject:message-id;
 bh=CCohjo+wvEydSVCUNw0SOX+6CoyHCt0qScs/8HDPtWM=;
 b=qQDzDzRb9WMo+b9JoOYU9xP9ia06CnNkv9nISvOUxW0t9NXS/rs68MEMzMl2cmb0ql5YM9K+x
 ju5jkHzdSyWC/MbPjQTv6a5+281El9/1DoRGhDp+fGcKSt1etfGRRor
X-Developer-Key: i=gustlr3308@naver.com; a=ed25519;
 pk=2+Jd9//hslqNqwEwkdL8sPQS6mMrYwWkDbRnfNCtAxo=
X-Endpoint-Received: by B4 Relay for gustlr3308@naver.com/20261218 with auth_id=1921
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ipu_bridge_connect_sensor() sets the sensor ACPI fwnode's ->secondary
to the sensor software node. If a later step fails, the error paths
(ipu_bridge_unregister_sensors() and the ipu_bridge_instantiate_ivsc()
failure path) unregister and free the software nodes but leave
->secondary pointing at the freed node.

When the sensor's I2C client is registered afterwards, once the INT3472
_DEP is cleared, software_node_notify() and fw_devlink follow the stale
->secondary pointer:

  refcount_t: addition on 0; use-after-free.
  WARNING: lib/refcount.c:25 at refcount_warn_saturate+0x7e/0xb0
  Workqueue: async async_run_entry_fn
  Call Trace:
   kobject_get+0x94/0xb0
   software_node_notify+0x67/0xb0
   device_add+0xf6/0x700
   i2c_new_client_device+0x1f0/0x310
   i2c_acpi_notify+0x15c/0x180
   ...
   acpi_scan_clear_dep_fn+0x2f/0x60

and, when the freed memory has already been reused, an oops:

  BUG: unable to handle page fault for address: 00000000000293ba
  #PF: supervisor instruction fetch in kernel mode
  RIP: 0010:0x293ba
  Call Trace:
   fwnode_get_next_available_child_node+0x2b/0x80
   fw_devlink_parse_fwtree+0x50/0x90
   device_add+0x619/0x700
   i2c_new_client_device+0x1f0/0x310

This was hit on a Lenovo 21Q6 (IPU7, Sony IMX471) running a
distribution kernel that had a duplicate "SONY471A" entry in
ipu_supported_sensors[], which made ipu_bridge_init() fail with -EEXIST
on every boot. The refcount warning appeared on 12 of 14 boots, and one
boot hung on the oops above. With the duplicate entry re-added for
testing, the warning reproduces without this patch and is gone with it.

Clear ->secondary before the software nodes are unregistered.

Fixes: 803abec64ef9 ("media: ipu3-cio2: Add cio2-bridge to ipu3-cio2 driver")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Hyeonsik Kim <gustlr3308@naver.com>
---
checkpatch reports the Assisted-by: tag as non-standard; it follows the
format used in commit 3d42d1c82717 ("media: ipu-bridge: Fix use-after-free
in IVSC error path").

Based on media-committers next at fe39b5f05004 ("media: rcar-fcp: Request
the shared reset control"). The base-commit below refers to a local
snapshot of that tree's ipu-bridge.c.
---
 drivers/media/pci/intel/ipu-bridge.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/media/pci/intel/ipu-bridge.c b/drivers/media/pci/intel/ipu-bridge.c
index 2a38c4b..c1c85a8 100644
--- a/drivers/media/pci/intel/ipu-bridge.c
+++ b/drivers/media/pci/intel/ipu-bridge.c
@@ -933,6 +933,7 @@ static void ipu_bridge_unregister_sensors(struct ipu_bridge *bridge)
 
 	for (i = 0; i < bridge->n_sensors; i++) {
 		sensor = &bridge->sensors[i];
+		acpi_fwnode_handle(sensor->adev)->secondary = NULL;
 		software_node_unregister_node_group(sensor->group);
 		acpi_dev_put(sensor->adev);
 		put_device(sensor->csi_dev);
@@ -991,8 +992,10 @@ static int ipu_bridge_connect_sensor(const struct ipu_sensor_config *cfg,
 		primary->secondary = fwnode;
 
 		ret = ipu_bridge_instantiate_ivsc(sensor);
-		if (ret)
+		if (ret) {
+			primary->secondary = NULL;
 			goto err_free_swnodes;
+		}
 
 		dev_info(bridge->dev, "Found supported sensor %s (%pfw)\n",
 			 acpi_dev_name(adev), primary);

---
base-commit: 5412971f19b3062824843b241197ceb04a07499a
change-id: 20261218-ipu-bridge-secondary-6e39910de9e9

Best regards,
-- 
Hyeonsik Kim <gustlr3308@naver.com>

