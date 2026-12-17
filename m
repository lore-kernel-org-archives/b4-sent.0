From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Thu, 17 Dec 2026 18:07:21 -0500
Subject: [PATCH mt76] wifi: mt76: mt7925: fail the hardware init when it
 stops on a hung bus
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-disp-38642e5c-v1-1-b15c52eff956@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QqDMAwAf0XyvICNtS3+ytjDjHHLYCqNGwPx3
 9fNxzu428Akqxh01QZZ3mo6TwXcqQK+X6eboA6FgWoKjlzE3uOgtmCTgidpGUOkuuE0+sQeSrZ
 kGfXzX57hucYAl8Paq38Ir78b7PsXgwuvO3oAAAA=
X-Change-ID: 20261217-b4-disp-38642e5c-67203c8f48c4
To: Felix Fietkau <nbd@nbd.name>, Ryder Lee <ryder.lee@mediatek.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 linux-arm-kernel@lists.infradead.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797548840; l=3826;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=d7SSKH0Lx31rUawnCPn1PldLobL13lvgstmqbHQzBSw=;
 b=NX4geiTrblRAMxZnieiqkd4CVFRb6zpnvpo9e/n+HbQ1aBg0BjvWtFArYl6MqX/L2+65Dljje
 JVjreXxiG+qAFIIXPtCiuz6B1gTtc+mCZ/24LVnTkCJ8EuUAWMm4Kv8
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 7e87dc3b2157 ("wifi: mt76: mt7925: stop init retries on
hung bus"), mt7925_init_hardware() leaves its retry loop as soon as the
bus is marked hung. The error is in ret, but the loop counter is below
the retry count, so the function returns 0. mt7925_init_work() goes on
with a device that it cannot reach. If the NIC capabilities have not
been read yet, no band is set up and ieee80211_register_hw() fails with
a WARNING from wiphy_register().

Return the error whenever the loop ends with one. Only the USB code
marks the bus hung for mt7925, so mt7925e behaves as before.

Fixes: 7e87dc3b2157 ("wifi: mt76: mt7925: stop init retries on hung bus")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Found by reading, then run on a software model of the MT7925U
(raw_gadget on dummy_hcd) with KASAN and lockdep. The mt76 modules
were built from the mt76 tree at 5b05cc15b1f4, with and without the
patch, for a 7.4-rc5 kernel (wireless-next at cf8d283d5db6). The model
stops answering register requests at a chosen point in the init, and
answers again after a USB reset:

  before:  "marking bus hung", no "hardware init failed". The init
           work goes on: "registering led", the WARNING in
           wiphy_register() (net/wireless/core.c:1158; no band was
           set up) and "register device failed". The queued USB reset
           then runs, and the probe after it registers the device
  after:   "marking bus hung", "hardware init failed", and nothing
           more from the init work. The USB reset runs once, and the
           probe after it registers the device. No WARNING, KASAN or
           lockdep report

Same result at both hang points: the first register read after the
firmware start, and the NIC capability query. At the second one the
model does not answer the query, and a register read in
mt792x_init_reset() marks the bus hung. With no hang, the device comes
up and scans with and without the patch.

In this tree the bus is marked hung when a vendor request fails all
its tries. A timeout is the case I ran.

Not covered: a hang that starts inside mt7925_mac_init(), the last
step on MT7925. It only reads and writes registers, and a hung bus
turns those into no-ops. It returns 0, so mt7925_init_hardware()
returns 0 too, and the device is registered until the USB reset
unbinds it. I ran that on the mt76 tree at b46b0a6506b6, without the
patch: the reset came 0.25 s after the hang, with no WARNING. By
reading, MT7927 has the same gap one step later: the error from
mt7925_mcu_set_dbdc() is ignored. A bus_hung check after the loop
would make that gap smaller but not close it: the bus can hang
right after the check.

mt7921_init_hardware() has no such exit from its loop and does not
have this fault.

Not tested: real MT7925 hardware. For mt7925e the patch changes
nothing. No code sets bus_hung there. Without bus_hung the loop ends
with an error only when the retries run out, which is the old check.
---
 drivers/net/wireless/mediatek/mt76/mt7925/init.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/init.c b/drivers/net/wireless/mediatek/mt76/mt7925/init.c
index d4edee36a727..88d3eecd89a1 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/init.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/init.c
@@ -154,7 +154,7 @@ static int mt7925_init_hardware(struct mt792x_dev *dev)
 		mt792x_init_reset(dev);
 	}
 
-	if (i == MT792x_MCU_INIT_RETRY_COUNT) {
+	if (ret) {
 		dev_err(dev->mt76.dev, "hardware init failed\n");
 		return ret;
 	}

---
base-commit: 5b05cc15b1f4ca4dd7f0da47e94cc44f897455a5
change-id: 20261217-b4-disp-38642e5c-67203c8f48c4

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

