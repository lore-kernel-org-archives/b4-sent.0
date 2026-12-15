From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Mon, 14 Dec 2026 20:11:12 -0500
Subject: [PATCH mt76 1/2] wifi: mt76: release the NPU state only for MMIO
 devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-disp-a0e973f2-v1-1-066a18287ea7@proton.me>
References: <20261214-b4-disp-a0e973f2-v1-0-066a18287ea7@proton.me>
In-Reply-To: <20261214-b4-disp-a0e973f2-v1-0-066a18287ea7@proton.me>
To: Lorenzo Bianconi <lorenzo@kernel.org>, Felix Fietkau <nbd@nbd.name>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: linux-mediatek@lists.infradead.org, 
 Peter Chiu <chui-hao.chiu@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Sujuan Chen <sujuan.chen@mediatek.com>, linux-wireless@vger.kernel.org, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797297071; l=6219;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=OBt3/OltbcaQLAerDRijcM8MQqzh+C9fCvHQnPYE7Kg=;
 b=vFK++Qi1WsZmfyZQqNkNBcwfaOOElMhiOJFjU2DEDXq7+e87vOqy42KMJV8PQuT+W09malX/h
 8/2a5vNJaDWA3D9mNzqjbMQMzuFcYfCegRmqlxBbxYGQOPRX5gBF9EE
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

struct mt76_dev keeps the MMIO, USB and SDIO state in one union.
mt76_free_device() calls mt76_npu_deinit() for every bus, and
mt76_npu_deinit() takes dev->mmio.npu and dev->mmio.ppe_dev without
checking the bus. With CONFIG_MT76_NPU and without
CONFIG_NET_MEDIATEK_SOC_WED, those two are fields of struct mt76_usb or
struct mt76_sdio on a USB or SDIO device. A field that is not zero is
passed to airoha_npu_put() or airoha_ppe_put_dev() as a pointer, so
removing the device can end in an oops there.

Return early unless the device is MMIO, as commit 7981aca2bd28 ("wifi:
mt76: restrict NPU/PPE active checks to MMIO devices") did for the NPU
and PPE checks. dev->bus is still NULL when a probe fails before the bus
init, so check it first.

Fixes: 7fb554b1b623 ("wifi: mt76: Introduce the NPU generic layer")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
The bug needs CONFIG_MT76_NPU (CONFIG_MT7996_NPU selects it) in a kernel
without CONFIG_NET_MEDIATEK_SOC_WED. With CONFIG_NET_MEDIATEK_SOC_WED,
the WED fields make struct mt76_mmio much larger than struct mt76_usb
and struct mt76_sdio. The two pointers are then past the end of both,
where the union is zero. Without the WED fields, ppe_dev and npu are at
offsets 80 and 88 of the union. On USB, the field that each pointer
overlaps, from three builds (x86_64, no lock debugging):

                   mmio.ppe_dev          mmio.npu
  v7.4-rc5         usb.rx_worker.state   usb.stat_work.data
  mt76 tree        usb.rx_worker.state   usb.rx_retry.entry.next
  v7.0             usb.rx_worker.fn      usb.rx_worker.state

Tested on a software model of the MT7921U (raw_gadget on dummy_hcd)
under KASAN, in two kernels: v7.4-rc5, and v7.0 plus 7981aca2bd28. Both
are whole kernels built with NET_AIROHA, NET_AIROHA_NPU and MT7996E as
modules and MT7996_NPU set (with COMPILE_TEST, on x86_64), so
airoha_npu_put() and airoha_ppe_put_dev() are the real functions, not
the empty stubs. For the mt76 tree rows, the mt76 directory at
b46b0a6506b6 is built as modules on the v7.4-rc5 kernel. In each row the
model probes, an interface is brought up, 200 frames arrive, and the
device is unplugged. Test-only code prints the layout at probe and the
two fields at the top of mt76_npu_deinit().

                        the field that is not zero     before  after
  v7.4-rc5              npu = 0xfffffffe00000          oops    clean
  v7.4-rc5, after one   npu = 0x4000000                oops    clean
    sent frame
  mt76 tree             none                           clean   clean
  mt76 tree, after one  npu = 0xdead000000000122       oops    clean
    refused RX submit
  v7.0 + 7981aca2bd28   ppe_dev = mt76u_rx_worker()'s  oops    clean
                        address

For v7.4-rc5 and v7.0, "after" is this patch backported. The patch
does not change what the fields hold: every "after" run printed its
row's value. In the second row the interface is a monitor interface,
and one frame is injected on it before the unplug. In the fourth row
a test-only parameter makes one RX submit fail with -ENOMEM; the
retry timer fires, then 200 more frames arrive.

On v7.4-rc5, npu starts as the value INIT_WORK() leaves in
stat_work.data. A sent frame queues stat_work. Once the work has run,
stat_work.data holds the ID of its worker pool, shifted left by 21 in
this build: 0x4000000, a user-space address. In the mt76 tree, commit
9812070fea25 ("wifi: mt76: usb: retry a refused RX submit from a timer")
put rx_retry at that place: its entry.next is NULL until the timer is
queued once, and LIST_POISON2 after it fires. On v7.0 (6.18.y has the
same struct mutex), airoha_ppe_put_dev() reads the code of
mt76u_rx_worker() as a pointer. The oops in the first row:

  Oops: general protection fault, probably for non-canonical address 0xe001fbfffffc0000: 0000 [#1] SMP KASAN NOPTI
  KASAN: maybe wild-memory-access in range [0x000fffffffe00000-0x000fffffffe00007]
  Workqueue: usb_hub_wq hub_event
  RIP: 0010:airoha_npu_put+0x25/0x40 [airoha_npu]
  Call Trace:
   mt76_npu_deinit+0x14f/0x1b7 [mt76]
   mt76_free_device+0xbb/0x120 [mt76]
   usb_unbind_interface+0x190/0x820

The oops happens in the USB hub's kworker, inside the driver's
disconnect callback.

A probe that fails before the bus init calls mt76_free_device() with
dev->bus still NULL, so the patch checks dev->bus first. A test-only
parameter makes the usb->data allocation in __mt76u_init() fail. After
the patch, mt7921u's probe returns -ENOMEM and nothing is reported, on
the three trees. Before the patch, that probe is clean on the mt76 tree
and on v7.0. On v7.4-rc5 it gives an oops in airoha_npu_put(), because
npu is stat_work.data there and INIT_WORK() has already set it. With
only the mt76_is_mmio() check, the same probe ends in a NULL dereference
in mt76_npu_deinit() on all three.

By reading, on SDIO, ppe_dev is sdio.stat_worker.fn and npu is
sdio.stat_worker.state, in the three trees. mt76s_init() sets fn, so the
removal of an SDIO device would also pass a wrong pointer to one of the
two functions.

OpenWrt's mt76 package builds with CONFIG_MT76_NPU=y for the an7581
target, whose config-6.18 sets NET_AIROHA_NPU=y and has no
NET_MEDIATEK_SOC line. I did not run anything on OpenWrt.

Not tested: SDIO (no model); mt7921e, whose probe can also fail before
the bus init in v7.2 and later; arm64; an Airoha board; a kernel
without KASAN; a real adapter.
---
 drivers/net/wireless/mediatek/mt76/npu.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/net/wireless/mediatek/mt76/npu.c b/drivers/net/wireless/mediatek/mt76/npu.c
index e1e2b48292a8..65b15757ff44 100644
--- a/drivers/net/wireless/mediatek/mt76/npu.c
+++ b/drivers/net/wireless/mediatek/mt76/npu.c
@@ -546,6 +546,10 @@ void mt76_npu_deinit(struct mt76_dev *dev)
 	struct airoha_ppe_dev *ppe_dev = NULL;
 	struct airoha_npu *npu = NULL;
 
+	/* dev->bus is not set if the probe failed before the bus init */
+	if (!dev->bus || !mt76_is_mmio(dev))
+		return;
+
 	mutex_lock(&dev->mutex);
 
 	npu = rcu_replace_pointer(dev->mmio.npu, npu,

-- 
2.56.1

