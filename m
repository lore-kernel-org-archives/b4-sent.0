From: Liangchuan Mi <dev@miliangchuan.cn>
Date: Fri, 01 Jan 2027 20:40:18 +0800
Subject: [PATCH net] net: ethernet: mtk_eth_soc: fix multi-frag XDP frame
 leak on full ring
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-xdp-leak-v1-1-d9cfe4068cc8@miliangchuan.cn>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMQQqDMBQFryJv3UASKKm9inShybP+tqSSaBHEu
 xvtcoZhVmQmYca9WpH4kyzfWMBcKvihjU8qCYVhtXXaaKOWMKoP27e69d01OFrja4eSj4m9LOe
 qQeSEx1/muXvRT8cE27YDNLqAS3EAAAA=
X-Change-ID: 20270101-xdp-leak-8fb5d7e21c97
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Jesper Dangaard Brouer <hawk@kernel.org>, 
 John Fastabend <john.fastabend@gmail.com>, 
 Stanislav Fomichev <sdf@fomichev.me>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 bpf@vger.kernel.org, Liangchuan Mi <dev@miliangchuan.cn>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798807279; l=3187;
 i=dev@miliangchuan.cn; s=20270101; h=from:subject:message-id;
 bh=H/s+pJz+FexI2cmXDpq6gXFrTO619+Chx/Qt/OfhPfk=;
 b=dFr4u6nTqXDLKJdg+n3J+iXPUMnKsPbY9nYQbUyx8HEuo6JhN0CvA9QAWwhjIyDaO67ylmZIq
 fFPKWHi/EHBA+3PNCBTWhTElZ63IVmmavUKbUzo5Zwt9/a3N/N8Srgb
X-Developer-Key: i=dev@miliangchuan.cn; a=ed25519;
 pk=+9Yjm0wuDRgNIPif15kZBhzWU2hx206ikhmnzqqKqYI=
X-Endpoint-Received: by B4 Relay for dev@miliangchuan.cn/20270101 with auth_id=2073
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Unlike the regular transmit path, mtk_xdp_submit_frame() checks for free
TX descriptors before it takes page_lock. Suppose CPU A and CPU B both
pass the check when there is only room for one complete frame. CPU A
takes the lock first and uses up most of the free descriptors. CPU B is
waiting for the lock and does not check again once it gets it, so it
starts filling descriptors although its frame no longer fits.

While mapping the fragments, CPU B reaches last_free and jumps to the
unmap label. err is still 0 at that point, because the earlier parts of
the frame were mapped successfully and nothing sets err to an error when
the descriptors run out.

As a result, the frame is unmapped but reported as sent. The caller does
not free it because the return value is 0, and the driver has no record
of it because it was never fully queued, so its pages are leaked.

Return -ENOMEM instead, as the check for the first descriptor already
does.

I was trying to use XDP to make traffic between USB and the Ethernet
controller more efficient. This bug was found during that work. While
searching for related information, I saw that the netdev review bot had
also reported it, see the link below.

The bug was reproduced in an arm64 QEMU guest with an emulated MT7988
Ethernet controller. A loadable kernel module called ndo_xdp_xmit() from
two and three CPUs, with two or three fragments per frame. It also slowed
down the reclaim of completed frames to simulate high load and keep the
ring nearly full. The driver itself was not modified to reproduce it.

Before the fix, 433 of the 1.67 million frames reported as sent were
leaked. With the fix, no leak was seen in 1.61 million frames. This was
not tested on real hardware, and the kernel selftests were not run.

An AI coding assistant found the bug and drafted the fix and the tests.
I reviewed the fix line by line. I wrote this commit message in Chinese.
An AI assistant translated it into English, and I checked every line of
the translation.

Fixes: 155738a4f319 ("net: ethernet: mtk_eth_soc: introduce xdp multi-frag support")
Link: https://lore.kernel.org/179825201933.179043.249855429178679129@kernel.org
Signed-off-by: Liangchuan Mi <dev@miliangchuan.cn>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 2acadebb0..38746c184 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -2057,8 +2057,10 @@ static int mtk_xdp_submit_frame(struct mtk_eth *eth, struct xdp_frame *xdpf,
 
 		if (MTK_HAS_CAPS(soc->caps, MTK_QDMA) || (index & 0x1)) {
 			txd = mtk_qdma_phys_to_virt(ring, txd->txd2);
-			if (txd == ring->last_free)
+			if (txd == ring->last_free) {
+				err = -ENOMEM;
 				goto unmap;
+			}
 
 			tx_buf = mtk_desc_to_tx_buf(ring, txd,
 						    soc->tx.desc_size);

---
base-commit: a3aa9c4fb37098bc972a552399045aedb911300c
change-id: 20270101-xdp-leak-8fb5d7e21c97

Best regards,
--  
Liangchuan Mi <dev@miliangchuan.cn>

