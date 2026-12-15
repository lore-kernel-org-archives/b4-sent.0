From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 15 Dec 2026 13:10:18 +0800
Subject: [PATCH mt76 2/2] wifi: mt76: mt7921: validate scan done event
 length
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-mt7921-event-len-v1-2-6e0a5dcb5277@gmail.com>
References: <20261215-mt7921-event-len-v1-0-6e0a5dcb5277@gmail.com>
In-Reply-To: <20261215-mt7921-event-len-v1-0-6e0a5dcb5277@gmail.com>
To: Felix Fietkau <nbd@nbd.name>, Ryder Lee <ryder.lee@mediatek.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: Sean Wang <sean.wang@mediatek.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797311417; l=1609;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=ENROcFFZthcqbFYfV2vXfdYG63SIky1l5ZOFjNTdTIk=;
 b=uajxkPdNPPKVE/bYHjCPRiHmzIu3loKbpXWvC4r+vZQOgt0whUf+8Wau9/OSoG2O0QKSAdWQO
 5gXIifSIrzXD7CNiEyDpOuPtuIiDyvN/jAIZYevUpZbH7EEHdan7Pi2
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7921_scan_work() passes event->alpha2 of a scan done event to
mt7921_regd_change() without checking the event length. The driver then
reads the country code past the end of a truncated event. Two leftover
letters there can switch the regulatory domain.

Skip the country code of an event that is too short to hold it, as
mt7925_scan_work() does.

Noticed during an LLM-assisted review. Reproduced in a userspace
harness under AddressSanitizer. Not tested on hardware.

Fixes: ae05055d30f6 ("wifi: mt76: mt7921: add auto regdomain switch support")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/mediatek/mt76/mt7921/main.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7921/main.c b/drivers/net/wireless/mediatek/mt76/mt7921/main.c
index 4fabbf89d084..87ec657f0916 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7921/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7921/main.c
@@ -1048,9 +1048,10 @@ void mt7921_scan_work(struct work_struct *work)
 		} else if (rxd->eid == MCU_EVENT_SCAN_DONE) {
 			struct mt76_connac_hw_scan_done *event = NULL;
 
-			skb_pull(skb, sizeof(*rxd));
-			event = (struct mt76_connac_hw_scan_done *)skb->data;
-			mt7921_regd_change(phy, event->alpha2);
+			event = skb_pull(skb, sizeof(*rxd));
+			if (event &&
+			    skb->len >= offsetofend(typeof(*event), alpha2))
+				mt7921_regd_change(phy, event->alpha2);
 		}
 
 		if (test_and_clear_bit(MT76_HW_SCANNING,

-- 
2.34.1

