From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 16:05:13 -0500
Subject: [PATCH mt76 v2 3/3] wifi: mt76: mt792x: reset on MCU command
 -EPROTO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-a80ea67b-v2-3-1153167fdeba@proton.me>
References: <20261218-b4-disp-a80ea67b-v2-0-1153167fdeba@proton.me>
In-Reply-To: <20261218-b4-disp-a80ea67b-v2-0-1153167fdeba@proton.me>
To: Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>
Cc: linux-usb@vger.kernel.org, WangYuli <wangyuli@uniontech.com>, 
 Rong Yan <rong.yan@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, Deren Wu <deren.wu@mediatek.com>, 
 linux-wireless@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Xu Rao <raoxu@uniontech.com>, Hao Zhang <hao.zhang@mediatek.com>, 
 Nelson Yu <nelson.yu@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797627910; l=9022;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=AnYUlZ/U9kqwXb8Uf5KO2J7k+d+vKdASS3SPUN8JvAE=;
 b=DqLha5fFTBfZHCsIUaNCVcnHQcuzsOa1FjNM+xTZIZz4WGzSJ/2rmzIIrkbgJQocilkecdSN9
 l9l0374I2v1BgGQ89c5aTf4EKoJVexnXSSrfvhr2/8qcp1gTECpUT6P
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the bulk transfer of an MCU command fails, the command returns
the error without waiting for an answer. So if the endpoint keeps
failing with -EPROTO, no command times out and no chip reset is
queued: every command fails at once for as long as the driver stays
bound. A chip reset would not help either: it sends its own commands
over the same endpoint.

Handle -EPROTO on the bulk transfer of a command as a hung bus and
queue a USB reset, as for a vendor request that gets -EPROTO. One
error is enough: the command is not tried again. The firmware download
goes through the same function, on another endpoint, and is handled
the same way. Add mt792xu_bus_error() for this, and use it in
mt792xu_reset_on_bus_error() too.

Fixes: 0d2afe09fad5 ("mt76: mt7921: add mt7921u driver")
Fixes: c948b5da6bbe ("wifi: mt76: mt7925: add Mediatek Wi-Fi7 driver for mt7925 chips")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter, "before", "after" and (v1) as in
1/3's notes. The modified dummy_hcd fails every transfer on the
command OUT endpoint with -EPROTO until the port is reset; the
MT7921U model stays attached. One MCU command every 5 s (the hwmon
temperature read):

  before (v1):  6 of 6 commands return -71 in about 10 ms each, with
                no "Message ... timeout" line. No USB reset. A chip
                reset through debugfs fails its 10 tries ("chip reset
                failed")
  after:        the first failed command gives "USB transport access
                failed (-71), queueing device reset" 1.00 s later,
                once. A new interface 1.7 s after the error; the next
                five commands work, and so does a chip reset through
                debugfs, with no other USB reset

The same on the MT7925U model. Before (v1): 7 of 7 commands return -71
and nothing resets. After: the reset 1.062 s after the failed
command, and a new interface.

The firmware download goes through the same function, on another
endpoint, failing here from before the probe until the port is reset.
Before (v1), on mt7921u: the init work fails its 10 tries with -71
("hardware init failed"), and the device stays bound with no
interface. After: "hardware init failed", the reset 10.0 s after the
bind (1/3's wait), the next probe loads the firmware, and the
interface is there 11.1 s after the plug. The same on the MT7925U
model, with the init fix named in the cover letter. If the error
comes back after every probe, 1/3 stops after three resets.

Why one -EPROTO is enough. A command that fails this way is not sent
again, nor is a vendor request that gets -EPROTO. On real adapters
this error has been seen twice, both after a test changed the state
of the command endpoint from the host side, both without this patch
(v1's notes). On one MT7921AU, after a test module reset the host
side of the endpoint (usb_reset_endpoint()), all 143 transfers on it
completed with -71: 44 commands failed in 127 s with no kernel line
and no reset, then a chip reset failed its 10 tries; a USB reset
removed the -71, and the link came back. On another, through QEMU USB
passthrough, after a clear-halt of the endpoint from the guest, the
10 commands of a chip reset all completed with -71; after a USB reset
none did (the commands then timed out). I cannot tell whether that -71
came from the device, the host controller or QEMU, and that adapter's
firmware did not start before or after. Whether a real adapter can get
one -EPROTO on this endpoint and then work again was not tested. By
reading, one error costs a USB reset, which also resets the Bluetooth
function and counts toward 1/3's limit: an adapter with a passing
error every few minutes would lose its Wi-Fi function at the fourth
such error, each less than 10 minutes after the one before, until a
replug.

Why only -EPROTO: it is what xHCI, EHCI and dwc2 report when a
transfer fails on the bus after their own retries, and the only error
these runs inject. Other errors from this transfer (-ETIMEDOUT after
the 1 s limit, -EPIPE, -EILSEQ) are returned as before, with no
reset.

The check on bus_hung before the call only saves a second call: every
place that marks the bus hung also asks for the reset. A command that
passed the check just before another thread marked the bus hung still
makes one, and it returns at once: usb_reset_pending stays set for
the binding, with the fix this series is on top of [1].

By reading, not run: a command in flight at an unplug can take this
path too, if the host controller ends it with -EPROTO; the reset then
waits at least 1 s, and the disconnect cancels it. An -EPROTO on an
MCU command inside a chip reset asks for one reset, and the chip
reset stops on the hung bus.

Kernel reports: as in 1/3's notes.

Changes in v2: mt792xu_reset_on_bus_error() calls mt792xu_bus_error()
[1]; the comment above the new call no longer says that a command in
flight cannot ask for a second reset [1]; Fixes tags added; commit
message extended; subject shortened.
v1: https://lore.kernel.org/all/20261218-b4-disp-1d164c1d-v1-3-3e4a4e9c9e3a@proton.me/

[1] https://sashiko.dev/#/patchset/20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me?part=3
---
 drivers/net/wireless/mediatek/mt76/mt7921/usb.c |  8 ++++++++
 drivers/net/wireless/mediatek/mt76/mt7925/usb.c |  8 ++++++++
 drivers/net/wireless/mediatek/mt76/mt792x.h     |  1 +
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 13 ++++++++-----
 4 files changed, 25 insertions(+), 5 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7921/usb.c b/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
index 1e74c63c9910..fdcc40b77e24 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
@@ -59,6 +59,14 @@ mt7921u_mcu_send_message(struct mt76_dev *mdev, struct sk_buff *skb,
 			     1000, ep);
 	dev_kfree_skb(skb);
 
+	/* No command times out on this error, so no chip reset starts, and
+	 * a chip reset would send its commands over this endpoint too. Ask for
+	 * a USB reset. Once the bus is marked hung, the reset is already asked
+	 * for.
+	 */
+	if (ret == -EPROTO && !atomic_read(&dev->mt76.bus_hung))
+		mt792xu_bus_error(dev, ret);
+
 	return ret;
 }
 
diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/usb.c b/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
index 8c17f2f6331c..86ff336c8523 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
@@ -50,6 +50,14 @@ mt7925u_mcu_send_message(struct mt76_dev *mdev, struct sk_buff *skb,
 			     1000, ep);
 	dev_kfree_skb(skb);
 
+	/* No command times out on this error, so no chip reset starts, and
+	 * a chip reset would send its commands over this endpoint too. Ask for
+	 * a USB reset. Once the bus is marked hung, the reset is already asked
+	 * for.
+	 */
+	if (ret == -EPROTO && !atomic_read(&dev->mt76.bus_hung))
+		mt792xu_bus_error(dev, ret);
+
 	return ret;
 }
 
diff --git a/drivers/net/wireless/mediatek/mt76/mt792x.h b/drivers/net/wireless/mediatek/mt76/mt792x.h
index 97a77c88095b..76b08143a82c 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x.h
+++ b/drivers/net/wireless/mediatek/mt76/mt792x.h
@@ -884,6 +884,7 @@ int mt792xu_wfsys_reset(struct mt792x_dev *dev);
 int mt792xu_init_reset(struct mt792x_dev *dev);
 void mt792xu_reset_work_init(struct mt792x_dev *dev);
 void mt792xu_reset_work_cleanup(struct mt792x_dev *dev);
+void mt792xu_bus_error(struct mt792x_dev *dev, int err);
 int mt792xu_check_bus(struct mt792x_dev *dev);
 int mt792xu_reset_on_bus_error(struct mt792x_dev *dev);
 u32 mt792xu_rr(struct mt76_dev *dev, u32 addr);
diff --git a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
index d354876a19ec..3aba0cc0cf8e 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
@@ -298,13 +298,17 @@ static void mt792xu_set_bus_hung(struct mt792x_dev *dev)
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
@@ -371,8 +375,7 @@ int mt792xu_reset_on_bus_error(struct mt792x_dev *dev)
 
 	err = mt792xu_check_bus(dev);
 	if (err) {
-		mt792xu_set_bus_hung(dev);
-		mt792xu_queue_usb_reset(dev, err);
+		mt792xu_bus_error(dev, err);
 
 		return err;
 	}

-- 
2.56.1

