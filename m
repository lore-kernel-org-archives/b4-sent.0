From: Bin Luo <luob87709@gmail.com>
To: "Martin K. Petersen" <mkp@kernel.org>
Cc: target-devel@vger.kernel.org, linux-scsi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH] scsi: target: tcm_loop: Suppress sysfs bind/unbind and
 clear tl_hba->sh
Date: Wed, 16 Dec 2026 15:56:10 +0800
Message-ID: <20261216075610.631-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797407770; l=2528;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=Vhr4basa59183/hUamKyn5/6PYUY3LL7NHEP+hm7IMw=;
 b=xYucsJm/qdt3Ov1YNKVQpOF0mAwP08JFhGx5qGVRg3b684nV0et6MLrd/tbJUcr9OHTN/U0nD
 9brJYG7GofiDgCMpFri0aSTbX1DQ4yLRZUUo5Yir9Lnpbjr9djMA+es
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

tcm_loop virtual adapter devices (tcm_loop_adapter_*) are created and
owned by configfs (tcm_loop_make_scsi_hba() / tcm_loop_drop_scsi_hba()),
and configfs callbacks (tcm_loop_tpg_address_show(), tcm_loop_port_link(),
tcm_loop_port_unlink(), and tcm_loop_drop_scsi_hba()) expect tl_hba->sh
to remain valid until the HBA is dropped via configfs.

Because tcm_loop_driverfs does not set .suppress_bind_attrs = true,
writing an adapter name to /sys/bus/tcm_loop_bus/drivers/tcm_loop/unbind
invokes tcm_loop_driver_remove(), which removes and frees tl_hba->sh via
scsi_remove_host() and scsi_host_put() without clearing tl_hba->sh while
the configfs HBA, TPGs, and linked LUNs remain active.  Subsequent
configfs operations immediately dereference the freed Scsi_Host:

  BUG: KASAN: use-after-free in tcm_loop_tpg_address_show+0x105/0x130
  Read of size 4 at addr ffff88800dfb03dc by task busybox/102
   tcm_loop_tpg_address_show+0x105/0x130
   configfs_read_iter+0x309/0x5b0
   vfs_read+0x6c8/0xb70
  The buggy address belongs to the physical page:
   page: refcount:0 mapcount:0 mapping:0000000000000000 index:0x0
   page_type: f0(buddy)

Unlinking a previously linked LUN after sysfs unbind also dereferences the
freed tl_hba->sh in scsi_device_lookup() and leaks tl_tpg_port_count,
preventing subsequent nexus teardown.

Set .suppress_bind_attrs = true on tcm_loop_driverfs so userspace cannot
unbind the virtual SCSI host behind configfs's back, and clear tl_hba->sh
in tcm_loop_driver_remove() so it is never left dangling after the host
is released.

Fixes: 3703b2c5d041 ("[SCSI] tcm_loop: Add multi-fabric Linux/SCSI LLD fabric module")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/target/loopback/tcm_loop.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/target/loopback/tcm_loop.c b/drivers/target/loopback/tcm_loop.c
index d29830b..983b4c0 100644
--- a/drivers/target/loopback/tcm_loop.c
+++ b/drivers/target/loopback/tcm_loop.c
@@ -93,6 +93,7 @@ static const struct bus_type tcm_loop_lld_bus = {
 static struct device_driver tcm_loop_driverfs = {
 	.name			= "tcm_loop",
 	.bus			= &tcm_loop_lld_bus,
+	.suppress_bind_attrs	= true,
 };
 /*
  * Used with root_device_register() in tcm_loop_alloc_core_bus() below
@@ -344,6 +345,7 @@ static void tcm_loop_driver_remove(struct device *dev)
 	sh = tl_hba->sh;
 
 	if (sh) {
+		tl_hba->sh = NULL;
 		scsi_remove_host(sh);
 		scsi_host_put(sh);
 	}
-- 
2.43.0


