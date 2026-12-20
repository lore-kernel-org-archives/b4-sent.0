From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org
Cc: Ekansh Gupta <ekansh.gupta@oss.qualcomm.com>, 
 Arnd Bergmann <arnd@arndb.de>, Jianping Li <jianping.li@oss.qualcomm.com>, 
 Markus Elfring <Markus.Elfring@web.de>, 
 Jialin Yang <zeshimengxin71453@gmail.com>, stable@vger.kernel.org
Subject: [PATCH v3 2/2] misc: fastrpc: release unused remote heap on reboot
Date: Mon, 21 Dec 2026 01:55:03 +0800
Message-Id: <20261220-fastrpc-reusable-cma-v3-2-7eae4da1d12b@gmail.com>
In-Reply-To: <20261220-fastrpc-reusable-cma-v3-0-7eae4da1d12b@gmail.com>
References: <20261220-fastrpc-reusable-cma-v3-0-7eae4da1d12b@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797789301; l=7119;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=HvzOi4BmuaRBwMr1BV3oGxnalQgorkBXTV4Z5H11XUM=;
 b=nl1E8ReyZyTGm9ioOvpp9NAp8i9kmGnYTRY6H3Ev2xgcPc46cRiUaA9Qo+5RAAHd+TQuKv4aG
 RuNQ1Od6IWgAqDp3UNu09cFsUAkAZL+kj2neYuJwZ6bLVFHOTLwppyd
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fastrpc_init_reserved_mem() assigns the Audio PD reserved-memory region
to the DSP during rpmsg probe, but driver remove does not run on reboot.
If the Audio PD never received the heap address, a warm reset leaves the
XPU assignment in place, so the next boot can hang when the HLOS
accesses pages still owned by the DSP.

Register a reboot notifier for ADSP_DOMAIN_ID channels with a cached
remote heap that returns the region to the HLOS and frees the coherent
CMA allocation when the Audio PD never received the heap.  Track this
with a monotonic remote_heap_sent latch placed in the existing padding
after audio_init_mem (no struct size growth), set under cctx->lock when
fastrpc_init_create_static_process() first prepares to pass the heap and
never cleared on invoke failure: if fastrpc_internal_invoke() fails
after delivering the address (e.g. -ETIMEDOUT), reboot must not revoke
XPU permissions from a potentially active Audio PD, while userspace can
still retry via audio_init_mem.

Because both fastrpc_release_reserved_mem() and
fastrpc_init_create_static_process() check and update the heap state
under scoped_guard(spinlock_irqsave, &cctx->lock), a concurrent reboot
either detaches the heap before static init sends it (causing static
init to fail with -ENOMEM) or leaves it assigned.  Unregister the
blocking reboot notifier at the start of fastrpc_rpmsg_remove() so any
in-flight callback finishes before teardown clears cctx->rpdev.

Fixes: 9e47ad9c562e ("misc: fastrpc: Allocate entire reserved memory for Audio PD in probe")
Cc: stable@vger.kernel.org
Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>
---
Changes in v3:
- Restricted reboot notifier registration strictly to ADSP_DOMAIN_ID
  channels with a cached remote heap so SDSP pools are never revoked on
  reboot.
- Added a monotonic remote_heap_sent latch in the existing padding after
  audio_init_mem (0 extra bytes) so an invoke timeout/error that resets
  audio_init_mem cannot trick reboot into revoking a live Audio PD heap,
  and cleared reboot_nb.notifier_call if register_reboot_notifier() fails.
- Adopted scoped_guard(spinlock_irqsave, &cctx->lock) in
  fastrpc_reboot_notify() and fastrpc_release_reserved_mem() as suggested
  by Markus Elfring.
- v2: https://lore.kernel.org/r/20261218-fastrpc-reusable-cma-v2-0-e7a1a8d46eef@gmail.com/

Changes in v2:
- Appended reboot_nb at the end of struct fastrpc_channel_ctx; no #ifdefs
  and single-line Fixes tag.
- v1: https://lore.kernel.org/r/CAJ5MVFLC4jO_y3jLg2GEfLiUfBrrajr1hdxc_zKnzdx+v8UNPA@mail.gmail.com/

 drivers/misc/fastrpc.c | 51 ++++++++++++++++++++++++++++++++++++++----
 1 file changed, 47 insertions(+), 4 deletions(-)

diff --git a/drivers/misc/fastrpc.c b/drivers/misc/fastrpc.c
index a91c311..5d04bc0 100644
--- a/drivers/misc/fastrpc.c
+++ b/drivers/misc/fastrpc.c
@@ -17,6 +17,7 @@
 #include <linux/platform_device.h>
 #include <linux/sort.h>
 #include <linux/of_platform.h>
+#include <linux/reboot.h>
 #include <linux/rpmsg.h>
 #include <linux/scatterlist.h>
 #include <linux/slab.h>
@@ -322,6 +323,8 @@ struct fastrpc_channel_ctx {
 	bool valid_attributes;
 	/* Flag if audio PD init mem was allocated */
 	bool audio_init_mem;
+	/* Flag if the remote heap was ever passed to an Audio PD invoke */
+	bool remote_heap_sent;
 	/* Audio PD reserved remote heap region */
 	phys_addr_t remote_heap_addr;
 	u64 remote_heap_size;
@@ -336,6 +339,7 @@ struct fastrpc_channel_ctx {
 	atomic_t ctx_seq;
 	u64 dma_mask;
 	const struct fastrpc_soc_data *soc_data;
+	struct notifier_block reboot_nb;
 };
 
 struct fastrpc_device {
@@ -1632,6 +1636,7 @@ static int fastrpc_init_create_static_process(struct fastrpc_user *fl,
 			pages[0].addr = cctx->remote_heap_addr;
 			pages[0].size = cctx->remote_heap_size;
 			cctx->audio_init_mem = true;
+			cctx->remote_heap_sent = true;
 			inbuf.pageslen = 1;
 			sent_heap = true;
 		} else {
@@ -2631,13 +2636,16 @@ static const struct of_device_id fastrpc_poll_supported_machines[] __maybe_unuse
 };
 
 static void fastrpc_release_reserved_mem(struct fastrpc_channel_ctx *cctx,
-					 struct device *rdev)
+					 struct device *rdev,
+					 bool skip_if_used)
 {
 	void *virt;
 	phys_addr_t addr;
 	u64 size;
 
 	scoped_guard(spinlock_irqsave, &cctx->lock) {
+		if (skip_if_used && cctx->remote_heap_sent)
+			return;
 		addr = cctx->remote_heap_addr;
 		size = cctx->remote_heap_size;
 		virt = cctx->remote_heap_virt;
@@ -2678,6 +2686,27 @@ static void fastrpc_release_reserved_mem(struct fastrpc_channel_ctx *cctx,
 		dma_free_coherent(rdev, size, virt, addr);
 }
 
+static int fastrpc_reboot_notify(struct notifier_block *nb,
+				 unsigned long action, void *data)
+{
+	struct fastrpc_channel_ctx *cctx = container_of(nb,
+			struct fastrpc_channel_ctx, reboot_nb);
+	struct device *rdev;
+
+	scoped_guard(spinlock_irqsave, &cctx->lock)
+		rdev = cctx->rpdev ? &cctx->rpdev->dev : NULL;
+
+	/*
+	 * Driver remove does not run on reboot. When the Audio PD never
+	 * received the remote heap address, return the region to the HLOS
+	 * so a warm reset does not leave XPU-protected pages behind.
+	 */
+	if (rdev)
+		fastrpc_release_reserved_mem(cctx, rdev, true);
+
+	return NOTIFY_DONE;
+}
+
 static int fastrpc_init_reserved_mem(struct fastrpc_channel_ctx *cctx,
 				     struct device *rdev, u32 domain_id,
 				     int rmem_init_err)
@@ -2894,6 +2923,17 @@ static int fastrpc_rpmsg_probe(struct rpmsg_device *rpdev)
 		goto err_depopulate;
 	}
 
+	if (domain_id == ADSP_DOMAIN_ID && data->remote_heap_size) {
+		data->reboot_nb.notifier_call = fastrpc_reboot_notify;
+		err = register_reboot_notifier(&data->reboot_nb);
+		if (err) {
+			data->reboot_nb.notifier_call = NULL;
+			dev_err(rdev,
+				"failed to register reboot notifier: %d\n", err);
+			goto err_deregister_fdev;
+		}
+	}
+
 	return 0;
 
 err_deregister_fdev:
@@ -2915,13 +2955,13 @@ err_depopulate:
 	spin_unlock_irqrestore(&data->lock, flags);
 
 	of_platform_depopulate(rdev);
-	fastrpc_release_reserved_mem(data, rdev);
+	fastrpc_release_reserved_mem(data, rdev, false);
 	rdev->dma_mask = NULL;
 	fastrpc_channel_ctx_put(data);
 	return err;
 
 err_free_data:
-	fastrpc_release_reserved_mem(data, rdev);
+	fastrpc_release_reserved_mem(data, rdev, false);
 	rdev->dma_mask = NULL;
 	dev_set_drvdata(&rpdev->dev, NULL);
 	kfree(data);
@@ -2934,6 +2974,9 @@ static void fastrpc_rpmsg_remove(struct rpmsg_device *rpdev)
 	struct fastrpc_user *user;
 	unsigned long flags;
 
+	if (cctx->reboot_nb.notifier_call)
+		unregister_reboot_notifier(&cctx->reboot_nb);
+
 	if (cctx->fdevice)
 		misc_deregister(&cctx->fdevice->miscdev);
 
@@ -2947,7 +2990,7 @@ static void fastrpc_rpmsg_remove(struct rpmsg_device *rpdev)
 		fastrpc_notify_users(user);
 	spin_unlock_irqrestore(&cctx->lock, flags);
 
-	fastrpc_release_reserved_mem(cctx, &rpdev->dev);
+	fastrpc_release_reserved_mem(cctx, &rpdev->dev, false);
 
 	of_platform_depopulate(&rpdev->dev);
 
-- 
2.56.1


