From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Mon, 14 Dec 2026 11:57:53 -0500
Subject: [PATCH mt76 2/4] wifi: mt76: usb: destroy the page pool when the
 RX entry allocation fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-disp-5716648d-v1-2-1a1f97cb997e@proton.me>
References: <20261214-b4-disp-5716648d-v1-0-1a1f97cb997e@proton.me>
In-Reply-To: <20261214-b4-disp-5716648d-v1-0-1a1f97cb997e@proton.me>
To: Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>
Cc: linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-kernel@vger.kernel.org, Rosen Penev <rosenp@gmail.com>, 
 linux-mediatek@lists.infradead.org, linux-wireless@vger.kernel.org, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Sean Wang <sean.wang@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267471; l=1983;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=B4ov+Kj0dXwZGHwl0Knibu0Dnm8xVJGpnpxNDm8nIPI=;
 b=XCIP8V/0n+XoVCO2SY4NKedTD/acDV7MApwDoxO6P0hxqN1NqUyVsSqbGcVC3EDKZ0zVHWYoE
 +bgDVgTCVG5CsXLbigHJaGPiQ4QCAPhmlC+Fd35X8cN00bIGR/ateBf
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt76u_alloc_rx_queue() creates the queue's page pool and then allocates
the entry array. When that allocation fails, q->ndesc is still 0.
mt76u_free_rx() walks the queues with mt76_for_each_q_rx(), which skips
a queue with no descriptors, so the page pool is never destroyed.

Destroy it on that error path.

Fixes: 2f5c3c77fc9b ("wifi: mt76: switch to page_pool allocator")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter. For N from 1 to 518, the driver is
bound with /proc/PID/fail-nth set to N on the task that writes "bind",
and with failslab's stack filter set to mt76u_alloc_rx_queue(): every
slab allocation below that function fails once. Two kprobe events
count the page pools created and destroyed.

The entry array is the allocation that fails at N = 3 (the MCU queue)
and at N = 264 (the main queue).

  before:  N = 3: one pool created, none destroyed. N = 264: two
           created, one destroyed
  after:   created = destroyed for every N

A test build that destroys the pool only for the main queue leaks at
N = 3 and not at N = 264.

No stable tag: the leak needs this allocation to fail at probe, and it
is one page pool per probe that fails there.
---
 drivers/net/wireless/mediatek/mt76/usb.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/usb.c b/drivers/net/wireless/mediatek/mt76/usb.c
index a8e4fcdf893c..1ece9613bbad 100644
--- a/drivers/net/wireless/mediatek/mt76/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/usb.c
@@ -816,8 +816,11 @@ mt76u_alloc_rx_queue(struct mt76_dev *dev, enum mt76_rxq_id qid)
 
 	spin_lock_init(&q->lock);
 	q->entry = devm_kzalloc_objs(dev->dev, *q->entry, MT_NUM_RX_ENTRIES);
-	if (!q->entry)
+	if (!q->entry) {
+		page_pool_destroy(q->page_pool);
+		q->page_pool = NULL;
 		return -ENOMEM;
+	}
 
 	q->ndesc = MT_NUM_RX_ENTRIES;
 	q->buf_size = PAGE_SIZE;

-- 
2.56.1

