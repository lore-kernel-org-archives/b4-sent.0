From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Mon, 14 Dec 2026 11:57:55 -0500
Subject: [PATCH mt76 4/4] wifi: mt76: do not send MCU commands on a hung
 USB bus
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-disp-5716648d-v1-4-1a1f97cb997e@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267471; l=3407;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=CDEt5+iKCudRP7OEpLo4WATgW7iFCoyUO+c183zD1BU=;
 b=wO8oYq6wyMWvUAtB71LfSCs2TNPb7tJFsxskI+M6ZyndU7WsAcU/7lyjPAX939XsiJXsjtIG4
 qy0k0pz08uoDE8rXMHUhVRdGl5IBwIbh5zca4+91YL80+lLSsalrVzm
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a control request keeps failing, mt792x USB marks the bus hung,
turns register access into no-ops and queues a USB device reset.
mt76_mcu_skb_send_and_get_msg() fails a command at once on a hung bus
for mmio, and for SDIO during a reset, but not for USB. On USB, each
command is still sent and can wait 3 s for its answer, and the init
work goes through all its tries. The reset starts by unbinding the
driver, so it waits for all of that.

Fail the command with -EIO on a hung USB bus too.

Fixes: e137e5fd245c ("wifi: mt76: mt792x: stop USB register access after bus hang")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter. "Before" is mt76 0519add28b3a with
3/4, "after" has this patch too. Times are from "queueing device
reset" to the port reset.

  at probe: the first register read fails all 10 tries, and the model
  answers after that:
      before:  19 s. The init work makes its 10 tries: in each the
               model reads 9 MCU commands and answers them, and the
               try ends with "Timeout for initializing firmware"
      after:   0.5 s, and the model reads no command
  with the interface up: the model stops answering vendor requests and
  MCU commands until a bus reset:
      before:  6.2 s, with two "Message ... timeout" lines
      after:   0.2 s, with none

In both cases, the port is then reset and the driver probes again,
before and after. A test build where the new check also needs
MT76_REMOVED gives the "before" result (20.4 and 6.2 s). Without 3/4,
the numbers are close to these (19.3 and 6.3 s before, 0.5 and 0.2 s
after).

On a hung bus, a command now fails before it can time out, so it no
longer queues the chip reset. Nothing is lost (by reading, not run):
that reset does no I/O on a hung bus; it returns at its first check of
bus_hung.

Why this goes after 3/4: in 3/4's system sleep cases, with this patch
and without 3/4:

  the resume callback no longer waits 3 s for the HIF resume command,
  so the reset work gets the device lock and unbinds the driver while
  the system is still resuming (10 of 10 runs). In 6 of the 10, the
  unbind came first, and the PM core then waited for it and found the
  wiphy device gone; in 4, the PM core's thread came first. None of
  the 10 deadlocked, but this is the race that 3/4 closes

  after a failed suspend callback, an MCU command fails at once with
  -EIO, and no port reset comes in the 67 s after the resume, the same
  as without this patch

With 3/4, both cases end with the port reset after the sleep and a new
interface.
---
 drivers/net/wireless/mediatek/mt76/mcu.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mcu.c b/drivers/net/wireless/mediatek/mt76/mcu.c
index 4dc287e4e56a..51d6593c308c 100644
--- a/drivers/net/wireless/mediatek/mt76/mcu.c
+++ b/drivers/net/wireless/mediatek/mt76/mcu.c
@@ -88,7 +88,8 @@ int mt76_mcu_skb_send_and_get_msg(struct mt76_dev *dev, struct sk_buff *skb,
 
 	mutex_lock(&dev->mcu.mutex);
 
-	if ((mt76_is_mmio(dev) && atomic_read(&dev->bus_hung)) ||
+	if (((mt76_is_mmio(dev) || mt76_is_usb(dev)) &&
+	     atomic_read(&dev->bus_hung)) ||
 	    (mt76_is_sdio(dev) && test_bit(MT76_RESET, &dev->phy.state) &&
 	    atomic_read(&dev->bus_hung))) {
 		orig_skb = skb;

-- 
2.56.1

