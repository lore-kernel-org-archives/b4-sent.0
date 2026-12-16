From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Wed, 16 Dec 2026 15:39:49 +0700
Subject: [PATCH wireless] wifi: mwifiex: Fix skb leak for intra-BSS A-MSDU
 subframes in AP mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-kbug-l3409-v1-1-eb268a11c2a8@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFROImsC/yWMwQ6CMBAFf4W8s03ahTTBXzEeWrrAIkHTFTUh/
 DtVj5PJzAblLKw4Vxsyv0TlvhRwpwrdGJaBjaTCIEvekfPmFtfBzHVjW0Otr0OTbAoUUYJH5l4
 +v9kFb8k8syquf6NrnLh7fl/Y9wOYhxUweAAAAA==
X-Change-ID: 20261216-kbug-l3409-2963a4d0da2b
To: Brian Norris <briannorris@chromium.org>
Cc: Francesco Dolcini <francesco@dolcini.it>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Amitkumar Karwar <akarwar@marvell.com>, Cathy Luo <cluo@marvell.com>, 
 Kalle Valo <kvalo@kernel.org>, Xinming Hu <huxm@marvell.com>, 
 linux-wireless@vger.kernel.org, stable@vger.kernel.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797410389; l=2606;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=8cFhgLjouL5aZyCLVOFf5yLFenc000TDMJw8iVPnstU=;
 b=R0HCDMxvYyV1vTd+IKJwAGmgpoenQWdFZhLXrWLzEUQoNIePENd6/7yRdH/eiI3R1TTiCAhDP
 PRGohGCh/k0DC6dpi533qs8RMacUROG4AK/WZK+gmUfbSSbAGV0mSEv
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=qep3A1lIz9kbrRbJzMKJBUqwrN9O7QoQUSno6aVko3g=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261210 with auth_id=1820
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an A-MSDU subframe is addressed to another associated station,
mwifiex_uap_recv_packet() queues a copy of it for transmission and
returns without freeing the original skb. The caller does not free it
either, so every such subframe is leaked.

Free the skb before returning.

Not tested on Marvell hardware. Tested in a KVM guest with a test-only
bus backend that answers the firmware commands and injects station
association events and received A-MSDU frames, with hostapd running an
11n AP on the uap interface. On the unpatched kernel, 8000 subframes
sent from one station to the other leave 8000 skbs allocated, kmemleak
reports them, and a guest with 1 GB of memory runs out of it after
about 95000 A-MSDU frames of two subframes each. On the patched kernel
no skb is left after 600000 subframes, the copies still go out to the
destination station, and KASAN reports nothing, also when skb
allocations are made to fail.

Found by a static analysis tool.

Fixes: bf00dc22bc7a ("mwifiex: AMSDU Rx frame handling in AP mode")
Cc: stable@vger.kernel.org
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Pending series "wifi: mwifiex: fix UAF and ext scan TLV bounds checks"
(https://lore.kernel.org/all/20261125210038.1277960-1-elkin@google.com/)
touches the same file but only mwifiex_uap_queue_bridged_pkt(). The two
do not depend on each other and the hunks do not overlap.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/wireless/marvell/mwifiex/uap_txrx.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/wireless/marvell/mwifiex/uap_txrx.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/marvell/mwifiex/uap_txrx.c b/drivers/net/wireless/marvell/mwifiex/uap_txrx.c
index 318bd4ed8399..c0ec3679f5f8 100644
--- a/drivers/net/wireless/marvell/mwifiex/uap_txrx.c
+++ b/drivers/net/wireless/marvell/mwifiex/uap_txrx.c
@@ -325,8 +325,10 @@ int mwifiex_uap_recv_packet(struct mwifiex_private *priv,
 
 		mwifiex_queue_main_work(adapter);
 		/* Don't forward Intra-BSS unicast packet to upper layer*/
-		if (mwifiex_get_sta_entry(priv, p_ethhdr->h_dest))
+		if (mwifiex_get_sta_entry(priv, p_ethhdr->h_dest)) {
+			dev_kfree_skb_any(skb);
 			return 0;
+		}
 	}
 
 	skb->dev = priv->netdev;

---
base-commit: 08d0d57c8b4e3bb880f959d2ef94c67d4cce8a40
change-id: 20261216-kbug-l3409-2963a4d0da2b

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

