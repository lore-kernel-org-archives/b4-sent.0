From: Bin Luo <luob87709@gmail.com>
To: Hans Verkuil <hverkuil@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] media: vivid: stop CEC bus kthread before unregistering
 CEC adapters
Date: Wed, 16 Dec 2026 10:33:16 +0800
Message-ID: <20261216023316.511-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797388396; l=3278;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=didJTiJ1dQFYYDzeXjLg4Uiorev1AdE6vTzq8ePGLpw=;
 b=2KiNvFBmvl15Zf+JmJDdTaPG49wGeEhXC97KugTYOiUTZ0uB1MtNKPb58nX9KOTmB5GJo3Ojj
 9gc018Ds+PgAySNDXLuS5ERFYotswwhdHnbQ+wRxSXl7/PvLvrlGjlJ
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

In vivid_remove() and the vivid_create_instance() error path,
cec_unregister_adapter() is called for dev->cec_rx_adap and
dev->cec_tx_adap[j] before kthread_stop(dev->kthread_cec).

When no userspace file descriptors are open on the CEC devices,
cec_unregister_adapter() drops the last reference to the adapter device
and immediately frees struct cec_adapter via cec_delete_adapter(). If
vivid_cec_bus_thread() is currently simulating a transfer on the bus, it
wakes up from usleep_range() and calls cec_transmit_attempt_done() and
cec_received_msg() on the already-freed struct cec_adapter:

  BUG: KASAN: slab-use-after-free in cec_transmit_done_ts+0xdbf/0x1330
  Read of size 1 at addr ffff88800cefc739 by task vivid_cec-vivid/77
  Call Trace:
   cec_transmit_done_ts+0xdbf/0x1330
   cec_transmit_attempt_done_ts+0x8f/0xd0
   vivid_cec_bus_thread+0x7e6/0x12c0
  Freed by task 174:
   kfree+0x303/0x530
   device_release+0xc8/0x240
   kobject_put+0x14d/0x280
   vivid_remove+0x546/0x8b0

Furthermore, when multiple vivid instances are present (n_devs > 1), one
instance's vivid_cec_bus_thread() can deliver messages to another
instance's cec_tx_adap via vivid_ctrl_hdmi_to_output_instance[].

Stop dev->kthread_cec across all vivid instances in vivid_remove() before
unregistering any CEC adapters, and likewise stop dev->kthread_cec before
cec_unregister_adapter() in vivid_create_instance()'s error path.

Fixes: c6c709ee55ec ("media: vivid: add signal-free time for cec message xfer")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/media/test-drivers/vivid/vivid-core.c | 18 ++++++++++++++----
 1 file changed, 14 insertions(+), 4 deletions(-)

diff --git a/drivers/media/test-drivers/vivid/vivid-core.c b/drivers/media/test-drivers/vivid/vivid-core.c
index c042d92..bc35071 100644
--- a/drivers/media/test-drivers/vivid/vivid-core.c
+++ b/drivers/media/test-drivers/vivid/vivid-core.c
@@ -2062,11 +2062,13 @@ unreg_dev:
 	vb2_video_unregister_device(&dev->vbi_cap_dev);
 	vb2_video_unregister_device(&dev->vid_out_dev);
 	vb2_video_unregister_device(&dev->vid_cap_dev);
+	if (dev->kthread_cec) {
+		kthread_stop(dev->kthread_cec);
+		dev->kthread_cec = NULL;
+	}
 	cec_unregister_adapter(dev->cec_rx_adap);
 	for (i = 0; i < MAX_HDMI_OUTPUTS; i++)
 		cec_unregister_adapter(dev->cec_tx_adap[i]);
-	if (dev->kthread_cec)
-		kthread_stop(dev->kthread_cec);
 free_dev:
 	v4l2_device_put(&dev->v4l2_dev);
 	return ret;
@@ -2154,6 +2156,16 @@ static void vivid_remove(struct platform_device *pdev)
 	struct vivid_dev *dev;
 	unsigned int i, j;
 
+	for (i = 0; i < n_devs; i++) {
+		dev = vivid_devs[i];
+		if (!dev)
+			continue;
+		if (dev->kthread_cec) {
+			kthread_stop(dev->kthread_cec);
+			dev->kthread_cec = NULL;
+		}
+	}
+
 	for (i = 0; i < n_devs; i++) {
 		dev = vivid_devs[i];
 		if (!dev)
@@ -2220,8 +2232,6 @@ static void vivid_remove(struct platform_device *pdev)
 		cec_unregister_adapter(dev->cec_rx_adap);
 		for (j = 0; j < MAX_HDMI_OUTPUTS; j++)
 			cec_unregister_adapter(dev->cec_tx_adap[j]);
-		if (dev->kthread_cec)
-			kthread_stop(dev->kthread_cec);
 		v4l2_device_put(&dev->v4l2_dev);
 		vivid_devs[i] = NULL;
 	}
-- 
2.43.0


