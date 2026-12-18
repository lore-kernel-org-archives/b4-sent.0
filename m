From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 04:37:15 -0500
Subject: [PATCH mt76 3/3] wifi: mt76: mt792x: reset the USB device when an
 MCU command gets -EPROTO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-1d164c1d-v1-3-3e4a4e9c9e3a@proton.me>
References: <20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me>
In-Reply-To: <20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me>
To: Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: linux-kernel@vger.kernel.org, Sean Wang <sean.wang@mediatek.com>, 
 WangYuli <wangyuli@uniontech.com>, linux-usb@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-mediatek@lists.infradead.org, Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, linux-wireless@vger.kernel.org, 
 Xu Rao <raoxu@uniontech.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797586632; l=8682;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=+YKPml1XydqcKFxH1wRXoyMTiZta2n8r6AUFbb1CWx0=;
 b=cLUFwYBY9J5mRRamie2ZpXItQkdWi1K5CxM5PEIDOVbDPD2jCphydF/wwvpmXoPDI+mmh/ept
 a/vNhKx/8JPA9zTRdwn9yP3kUVoG84/lY+VcNk/Me4weynQxNcAWRoi
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the bulk transfer of an MCU command fails, the command returns
the error without waiting for an answer. So if the endpoint keeps
failing with -EPROTO, no command times out and no chip reset is
queued: every command fails at once for as long as the driver stays
bound. A chip reset would send its own commands over the same
endpoint.

Handle -EPROTO on the bulk transfer of a command as a hung bus and
queue a USB reset. One error is enough: the command is not tried
again. The firmware download goes through the same function, on
another endpoint, and is handled the same way.

Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter. "Before" is the mt76 tree at
5b05cc15b1f4; "after" is that tree with the series and the two fixes
it needs. The modified dummy_hcd fails every transfer on the command
OUT endpoint with -EPROTO until the port is reset; the MT7921U model
stays attached. One MCU command every 5 s (the hwmon temperature
read):

  before:  6 of 6 commands return -71 in about 10 ms each, with no
           "Message ... timeout" line. No USB reset. A chip reset
           through debugfs fails its 10 tries ("chip reset failed")
           (-)
  after:   the first failed command gives "USB transport access failed
           (-71), queueing device reset", and the port is reset 0.2 s
           later. A new interface is there 0.7 s after the error, and
           the commands that follow work

A test build of "after" without the new call in
mt7921u_mcu_send_message() gives the "before" result (-).

The same on the MT7925U model: before, 7 of 7 commands return -71 and
nothing resets (-); after, the port is reset 0.2 s after the first
failed command, a new interface is there 0.9 s after it, and the
commands work again.

The firmware download goes through the same function, on its own
endpoint. With that endpoint failing since before the probe, on
mt7921u:

  before:  the init work fails its 10 tries with -71 ("hardware init
           failed"). The device stays bound with no interface (-)
  after:   the first try queues the reset, and the init work still
           ends with "hardware init failed". The reset comes 10.4 s
           after the bind (1/3's wait), the next probe loads the
           firmware, and the interface is there 11.4 s after the plug

On mt7925u, with the init fix named in the cover letter: the same
("hardware init failed", the reset 10.4 s after the bind, the
interface 11.7 s after the plug). Without that fix the init work
continues after the error and reaches the WARNING in wiphy_register()
and "register device failed".

If the error comes back after every probe, 1/3 stops the resets after
three; its notes have those runs.

Why only -EPROTO: it is what xHCI, EHCI and dwc2 report when a
transfer fails on the bus after their own retries. It is also the only
error these runs inject. Other errors from this transfer, such as
-ETIMEDOUT after the 1 s limit, -EPIPE or -EILSEQ, are returned as
before, with no reset.

One -EPROTO is enough: the command is not sent again. The USB reset
also resets the Bluetooth function of the device. By inspection, not
run: a command in flight at an unplug can take this path too, if the
host controller ends it with -EPROTO. The disconnect then cancels the
reset, or the reset fails because the device is gone. Whether a real
adapter can get one -EPROTO on this endpoint and then work again was
not tested.

On real hardware this error has been seen twice, each time when a
test provoked it. This patch was not in the driver either time. The
second time, the driver had an earlier version of 2/3. That version
handles -EPROTO only on vendor requests.

On an MT7921AU, a test module reset the host side of the command
endpoint (usb_reset_endpoint()). All 143 transfers on that endpoint
then completed with -71. For 127 s the driver was left alone: 44
commands failed, with no kernel line and no reset. Then a chip reset
through debugfs failed its 10 tries ("chip reset failed"). A USB
reset removed the -71, and the link came back.

On another MT7921AU, through QEMU USB passthrough, I sent a
clear-halt of the command endpoint from the guest. Then I started a
chip reset through debugfs. The chip reset sent 10 commands on that
endpoint, and all of them completed with -71. The part of the usbmon
trace that I kept has times for six of them: the first took 64 ms, the
next five took about 7 ms each. The chip reset ended in "chip reset
failed". Then an injected -EPROTO on a vendor request made the earlier
version of 2/3 queue a USB reset. After that reset the commands timed
out; none failed with -71. I cannot tell whether the -71 came from the
device, from the host controller or from QEMU's handling of the
clear-halt. The chip's firmware was already failing to start before
the clear-halt, and it still did not start after the USB reset. So the
-71 is not the reason the firmware did not start.

No kernel report in the runs on the models except the WARNING
in wiphy_register() named above; no lockdep report in those not
marked (-).
---
 drivers/net/wireless/mediatek/mt76/mt7921/usb.c |  8 ++++++++
 drivers/net/wireless/mediatek/mt76/mt7925/usb.c |  8 ++++++++
 drivers/net/wireless/mediatek/mt76/mt792x.h     |  1 +
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 10 +++++++---
 4 files changed, 24 insertions(+), 3 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7921/usb.c b/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
index eb1038925ee5..d507b86ac048 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
@@ -59,6 +59,14 @@ mt7921u_mcu_send_message(struct mt76_dev *mdev, struct sk_buff *skb,
 			     1000, ep);
 	dev_kfree_skb(skb);
 
+	/* No command times out on this error, so no chip reset starts, and
+	 * a chip reset would send its commands over this endpoint too. Ask for
+	 * a USB reset, but not again from a command that was in flight when
+	 * the bus was marked hung.
+	 */
+	if (ret == -EPROTO && !atomic_read(&dev->mt76.bus_hung))
+		mt792xu_bus_error(dev, ret);
+
 	return ret;
 }
 
diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/usb.c b/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
index f1dffb5dddac..7ae8668e3b37 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
@@ -50,6 +50,14 @@ mt7925u_mcu_send_message(struct mt76_dev *mdev, struct sk_buff *skb,
 			     1000, ep);
 	dev_kfree_skb(skb);
 
+	/* No command times out on this error, so no chip reset starts, and
+	 * a chip reset would send its commands over this endpoint too. Ask for
+	 * a USB reset, but not again from a command that was in flight when
+	 * the bus was marked hung.
+	 */
+	if (ret == -EPROTO && !atomic_read(&dev->mt76.bus_hung))
+		mt792xu_bus_error(dev, ret);
+
 	return ret;
 }
 
diff --git a/drivers/net/wireless/mediatek/mt76/mt792x.h b/drivers/net/wireless/mediatek/mt76/mt792x.h
index ba1489431119..5291f66ee77f 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x.h
+++ b/drivers/net/wireless/mediatek/mt76/mt792x.h
@@ -883,6 +883,7 @@ int mt792xu_wfsys_reset(struct mt792x_dev *dev);
 int mt792xu_init_reset(struct mt792x_dev *dev);
 void mt792xu_reset_work_init(struct mt792x_dev *dev);
 void mt792xu_reset_work_cleanup(struct mt792x_dev *dev);
+void mt792xu_bus_error(struct mt792x_dev *dev, int err);
 int mt792xu_check_bus(struct mt792x_dev *dev);
 int mt792xu_reset_on_bus_error(struct mt792x_dev *dev);
 u32 mt792xu_rr(struct mt76_dev *dev, u32 addr);
diff --git a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
index 7997cd4655ee..8361448e48f2 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
@@ -272,13 +272,17 @@ static void mt792xu_set_bus_hung(struct mt792x_dev *dev)
 	WRITE_ONCE(dev->mt76.bus, &mt792xu_bus_hung_ops);
 }
 
-static void mt792xu_ctrl_timeout(struct mt76_dev *mdev, int err)
+void mt792xu_bus_error(struct mt792x_dev *dev, int err)
 {
-	struct mt792x_dev *dev = container_of(mdev, struct mt792x_dev, mt76);
-
 	mt792xu_set_bus_hung(dev);
 	mt792xu_queue_usb_reset(dev, err);
 }
+EXPORT_SYMBOL_GPL(mt792xu_bus_error);
+
+static void mt792xu_ctrl_timeout(struct mt76_dev *mdev, int err)
+{
+	mt792xu_bus_error(container_of(mdev, struct mt792x_dev, mt76), err);
+}
 
 void mt792xu_reset_work_init(struct mt792x_dev *dev)
 {

-- 
2.56.1

