From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 15 Dec 2026 13:10:17 +0800
Subject: [PATCH mt76 1/2] wifi: mt76: mt7921: check each TX free entry
 against the event length
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-mt7921-event-len-v1-1-6e0a5dcb5277@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797311417; l=1624;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=+LHHaIfAQGzkdmHzaDX6TkVOb3LfzVmNP8z9K1MXOa4=;
 b=wMY/p7y0B92mQyXQbc6xJZN0uKIHpB99aISTqLVy+lXM9mBFfaKavSoxSMAT9qaFKaJuSlQOd
 mGF7AkPStRsDU0GLZAK7CovWf/7Ehw0GADFnBy+OgifYHxEPcwOQgdM
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7921_mac_tx_free() checks that the MSDU count of a TX free event fits
in the event. Each wcid pair entry then raises the count, so the loop
reads past the end of an event too short for its pair entries. It can
then release TX tokens that the stale words there name.

Check each entry against the end of the event, as commit 2b685ba7d424
("wifi: mt76: mt7915: fix bounds checking for tx-free-done command") did
for mt7915. Use break so that the frames already released are still
freed.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 163f4d22c118 ("mt76: mt7921: add MAC support")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/mediatek/mt76/mt7921/mac.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7921/mac.c b/drivers/net/wireless/mediatek/mt76/mt7921/mac.c
index 1eb33d75c35d..003fc5d7bf97 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7921/mac.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7921/mac.c
@@ -504,9 +504,14 @@ static void mt7921_mac_tx_free(struct mt792x_dev *dev, void *data, int len)
 		return;
 
 	for (i = 0; i < count; i++) {
-		u32 msdu, info = le32_to_cpu(tx_info[i]);
+		u32 msdu, info;
 		u8 stat;
 
+		if (WARN_ON_ONCE((void *)&tx_info[i + 1] > end))
+			break;
+
+		info = le32_to_cpu(tx_info[i]);
+
 		/* 1'b1: new wcid pair.
 		 * 1'b0: msdu_id with the same 'wcid pair' as above.
 		 */

-- 
2.34.1

