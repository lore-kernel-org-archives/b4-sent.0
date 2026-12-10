From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Thu, 10 Dec 2026 16:31:39 -0500
Subject: [PATCH wireless-next 2/2] wifi: mt76: usb: print one line when
 -EPROTO marks the device removed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-disp-69ab6138-v1-2-a572347f8b6f@proton.me>
References: <20261210-b4-disp-69ab6138-v1-0-a572347f8b6f@proton.me>
In-Reply-To: <20261210-b4-disp-69ab6138-v1-0-a572347f8b6f@proton.me>
To: Ryder Lee <ryder.lee@mediatek.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>, Felix Fietkau <nbd@nbd.name>
Cc: AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-kernel@vger.kernel.org, Matthias Brugger <matthias.bgg@gmail.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, linux-wireless@vger.kernel.org, 
 Sean Wang <sean.wang@mediatek.com>, linux-mediatek@lists.infradead.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796938297; l=3354;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=aUNnL8G+NRNtzBFD/k0YiubWyQb1j7QouZn6w1COr4g=;
 b=MjRqVXjRMzOm2nZiTLFfYH6soL3Xgke6cCzW5PP/Fn+6MkaK2kZ0y+zJ46eIsOHi/wS/ZHkWm
 DUzJpVY/03pDBz1Uq74tlBY2AvsfsMrygdpcuJy3q5IftTqB0Y5Xths
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__mt76u_vendor_request() sets MT76_REMOVED on -ENODEV or -EPROTO and
prints nothing. Later vendor requests then fail early, and
mt792x_reset() no longer queues the reset work. If the device is still
attached, the driver can be left with no register access and no way
to run its chip reset. Nothing in the log says why.

Commit f1b1e133a770 ("wifi: mt76: mt76u_vendor_request: Do not print
error messages when -EPROTO") made -EPROTO mark the device removed, as
-ENODEV does, to end a flood of lines after an unplug. Print a single
line per device, so the flood does not come back: only for -EPROTO, and
only from the request that sets MT76_REMOVED. The line can also show up
once when a device is unplugged during a vendor request, so it uses
dev_info(). -ENODEV stays silent: USB core already reports an unplug.

Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Notes:
    The flood that f1b1e133a770 ended: its commit message reports more than
    2000 lines in about 5 minutes after one unplug.
    Tested with one control request made to fail with -EPROTO on an
    attached device (dummy_hcd module parameter; the request does not reach
    the model).
    On an idle running interface, the log gets this line and nothing else:
    "vendor request req:63 off:d02c: -71, device marked removed". Before,
    the log has no line.
    With and without the patch, the model saw no control request after the
    error, and MCU commands still went out. A chip reset asked for through
    the debugfs chip_reset file did not run. The interface was still
    registered 175 s later.
    With -EPROTO on the bus check (mt792xu_check_bus()) at the start of a
    chip reset, the log has a line in the same format (off:0200). The
    existing "USB transport access failed (-71), queueing device reset"
    follows it. The USB device reset brings the interface back. Before, the
    same happens without the new line.
    The line also showed up in the two tests that unplug the device during
    a probe and during a chip reset (req:01 off:1890 in both). In the
    plain unplug test of a running adapter, no such line showed up.
    The change is in the mt76 USB core, so the other mt76 USB drivers
    print the line too. Those drivers were not run.
---
 drivers/net/wireless/mediatek/mt76/usb.c | 12 +++++++++---
 1 file changed, 9 insertions(+), 3 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/usb.c b/drivers/net/wireless/mediatek/mt76/usb.c
index 26e7f8d7e806..8cfb5f0553a5 100644
--- a/drivers/net/wireless/mediatek/mt76/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/usb.c
@@ -35,9 +35,15 @@ int __mt76u_vendor_request(struct mt76_dev *dev, u8 req, u8 req_type,
 
 		ret = usb_control_msg(udev, pipe, req, req_type, val,
 				      offset, buf, len, MT_VEND_REQ_TOUT_MS);
-		if (ret == -ENODEV || ret == -EPROTO)
-			set_bit(MT76_REMOVED, &dev->phy.state);
-		if (ret >= 0 || ret == -ENODEV || ret == -EPROTO)
+		if (ret == -ENODEV || ret == -EPROTO) {
+			if (!test_and_set_bit(MT76_REMOVED, &dev->phy.state) &&
+			    ret == -EPROTO)
+				dev_info(dev->dev,
+					 "vendor request req:%02x off:%04x: %d, device marked removed\n",
+					 req, offset, ret);
+			return ret;
+		}
+		if (ret >= 0)
 			return ret;
 		usleep_range(5000, 10000);
 	}

-- 
2.56.1

