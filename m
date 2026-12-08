From: Lunfan Zhang <Lunfan.Zhang@citrix.com>
Date: Tue, 08 Dec 2026 07:58:43 +0000
Subject: [PATCH] xen/xenbus: make XEN_BUS_ID_SIZE large enough for 5-digit
 domids
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-xenbus-bus-id-size-v1-1-3569ee6e0f02@citrix.com>
X-B4-Tracking: v=1; b=H4sIALK4F2sC/yXMMQ6DMAyF4asgz7UUAoKkV6kYCDFghoBiQKiIu
 zeU4Q3f8P4ThCKTwDs7IdLOwnNIyF8ZdGMbBkL2yaCVrnKtajwouE3wHnsU/hJao2xpjWl94SA
 dl0g9H//op3ksm5uoW+8SXNcPcH37OHYAAAA=
X-Change-ID: 20261207-xenbus-bus-id-size-98094988ad3b
To: Juergen Gross <jgross@suse.com>, 
 Stefano Stabellini <sstabellini@kernel.org>, 
 Oleksandr Tyshchenko <oleksandr_tyshchenko@epam.com>
Cc: xen-devel@lists.xenproject.org, stable@vger.kernel.org, 
 Lunfan Zhang <Lunfan.Zhang@citrix.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796716724; l=2110;
 i=Lunfan.Zhang@citrix.com; s=20261208; h=from:subject:message-id;
 bh=tHRu0Cif0m4c6xO3gT9RWO1o1GTT6rghHY9SPmq2szo=;
 b=wx9yh6LQu2C/Zg++743frTS2h3VkE4SfbGAyybDEHA53T7gY25P7URR0Wc8S5BkOHP3wQTXqa
 V3FvUtK0zNfDhNIL6r9hILiGxJnLikbY219VHTlorz4plzXtVnNgkhy
X-Developer-Key: i=Lunfan.Zhang@citrix.com; a=ed25519;
 pk=FNtVwfTJHn/YMLhNWr+YEtYIVoYWZCxdRst5IRmYXYs=
X-Endpoint-Received: by B4 Relay for Lunfan.Zhang@citrix.com/20261208 with auth_id=1793
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A backend device is named <type>-<frontend domid>-<devid>, and
backend_bus_id() returns -ENOSPC when the name does not fit in
XEN_BUS_ID_SIZE (20 bytes including the NUL). The device is then not
created, without any message, so no uevent is sent, the hotplug scripts
never run and the toolstack times out waiting for the device.

Extended block device numbers (xvdq and above, e.g. 268439552) take
9 digits, and domids go up to 32751. With a 4-character backend type
such as "vbd3", used by toolstacks that run blktap3 in user space, the
name "vbd3-10000-268439552" needs 21 bytes. So once the domid reaches
10000, every disk from the 17th on fails to attach. Domids are handed
out incrementally, so a long-running host gets there.

Raise the size to 32, which fits a type of up to 14 characters with any
domid and a 10-digit devid. The macro is private to xenbus and only
sizes on-stack buffers.

Fixes: df660251eb53 ("xen: add backend driver support")
Cc: stable@vger.kernel.org
Signed-off-by: Lunfan Zhang <Lunfan.Zhang@citrix.com>
---
Tested with the same change on a 6.6-based dom0 with XenServer "vbd3"
backends. At domid 10035, 40 disks were hot-plugged into a running
guest, 25 of them with extended devids, and data I/O was checked on
each one. After a reboot to domid 10036, the guest started with all 41
disks attached. Without the change, a guest at domid 10030 with 17
disks fails to start because the 17th backend device is never created.
---
 drivers/xen/xenbus/xenbus.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/xen/xenbus/xenbus.h b/drivers/xen/xenbus/xenbus.h
index daba7f5e05c4..0e016447b24c 100644
--- a/drivers/xen/xenbus/xenbus.h
+++ b/drivers/xen/xenbus/xenbus.h
@@ -36,7 +36,7 @@
 #include <linux/uio.h>
 #include <xen/xenbus.h>
 
-#define XEN_BUS_ID_SIZE			20
+#define XEN_BUS_ID_SIZE			32
 
 struct xen_bus_type {
 	char *root;

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261207-xenbus-bus-id-size-98094988ad3b

Best regards,
--  
Lunfan Zhang <Lunfan.Zhang@citrix.com>

