From: Christoph Krapp <achterin@gmail.com>
Date: Wed, 30 Dec 2026 23:02:14 +0100
Subject: [PATCH mt76] wifi: mt76: mt7915: free the firmware log buffer on
 unload
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-mt7915-fwlog-leak-v1-1-6bd2a1e50ed4@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMyw6CMBBFf4XM2ol0jGD9FeNiWqZQxWJafCSEf
 7fF5Tk59y6QJHpJcK4WiPL2yU8hg9pVYAcOvaDvMgPV1Cg61PiYW62O6D7j1OMofEfXmpNmcqR
 JQ949ozj/3T4vkPMGrn+bXuYmdi53pTOcBE3kYIeigun2W72uP+4RDG+WAAAA
X-Change-ID: 20261230-mt7915-fwlog-leak-f7b89a2f2929
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798668134; l=4453;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=SGKAyyxOn3+gtrgVJEa/TdQeDkmw7m8fRN3TEMDQJdA=;
 b=961MsreQUbR2JjJA5G5qVXrLi60p1nUlElyZ71yX7iM45ANYlnwHeH8wf2h5/AcEupjYRU0Tk
 yETVHQEHcXGCxAJuopAaUDI85IStB/3sYbHR2AVpxmxt85EPYFY50+f
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writing to fw_debug_bin in debugfs opens a relay channel for the firmware
log, but nothing closes it. If the log was used, every unload of the driver
leaks its buffer of about 750 KiB.

Close the channel after the hw is unregistered and rx is stopped. Before
that, another write to fw_debug_bin could open a new channel, and the
firmware could still send log messages.

At this point, fwlog_data is already removed together with the debugfs
directory of the hw. Do not remove it again in remove_buf_file_cb(). The
callback itself has to stay, because relay_open() fails without it.

Fixes: 988845c9361a ("mt76: mt7915: add support for passing chip/firmware debug data to user space")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the leak, write the fix and run the test
below on my router. I reviewed the patch and the results.

Tested on a D-Link DIR-X1550 A1 (MT7621, MT7915DAN), using the mt76
driver from this tree (238127baf887) on OpenWrt's 6.18 kernel and
mac80211, with small changes to make it build there.

I loaded and unloaded the driver three times and then counted the relay
buffers that were left in /proc/vmallocinfo:

                          without the fix    with the fix
  log not used            0                  0
  log used                3                  0

With the fix, I also unloaded the driver three times while the firmware
was sending log messages and fwlog_data was being read. The buffer was
freed when the reader closed the file, without kernel warnings.

mt7996 has the same code. I left it unchanged because I have not tested it.
---
 drivers/net/wireless/mediatek/mt76/mt7915/debugfs.c | 12 ++++++++++--
 drivers/net/wireless/mediatek/mt76/mt7915/init.c    |  1 +
 drivers/net/wireless/mediatek/mt76/mt7915/mt7915.h  |  1 +
 3 files changed, 12 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7915/debugfs.c b/drivers/net/wireless/mediatek/mt76/mt7915/debugfs.c
index 05207f63f94c..5b8b74efecd2 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7915/debugfs.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7915/debugfs.c
@@ -567,8 +567,9 @@ create_buf_file_cb(const char *filename, struct dentry *parent, umode_t mode,
 static int
 remove_buf_file_cb(struct dentry *f)
 {
-	debugfs_remove(f);
-
+	/* relay requires this callback, but the file is already removed
+	 * together with the debugfs directory of the hw
+	 */
 	return 0;
 }
 
@@ -1310,6 +1311,13 @@ mt7915_debugfs_write_fwlog(struct mt7915_dev *dev, const void *hdr, int hdrlen,
 	spin_unlock_irqrestore(&lock, flags);
 }
 
+/* call after the hw is unregistered and rx is stopped */
+void mt7915_debugfs_close_fwlog(struct mt7915_dev *dev)
+{
+	relay_close(dev->relay_fwlog);
+	dev->relay_fwlog = NULL;
+}
+
 void mt7915_debugfs_rx_fw_monitor(struct mt7915_dev *dev, const void *data, int len)
 {
 	struct {
diff --git a/drivers/net/wireless/mediatek/mt76/mt7915/init.c b/drivers/net/wireless/mediatek/mt76/mt7915/init.c
index 4b3bf2648d3d..19e8c8515848 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7915/init.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7915/init.c
@@ -1375,6 +1375,7 @@ void mt7915_unregister_device(struct mt7915_dev *dev)
 	mt7915_unregister_thermal(&dev->phy);
 	mt76_unregister_device(&dev->mt76);
 	mt7915_stop_hardware(dev);
+	mt7915_debugfs_close_fwlog(dev);
 
 	mt76_free_device(&dev->mt76);
 }
diff --git a/drivers/net/wireless/mediatek/mt76/mt7915/mt7915.h b/drivers/net/wireless/mediatek/mt76/mt7915/mt7915.h
index e8d4c8ba4692..15750846ad9a 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7915/mt7915.h
+++ b/drivers/net/wireless/mediatek/mt76/mt7915/mt7915.h
@@ -640,6 +640,7 @@ int mt7915_mcu_muru_debug_set(struct mt7915_dev *dev, bool enable);
 int mt7915_mcu_muru_debug_get(struct mt7915_phy *phy);
 int mt7915_mcu_wed_enable_rx_stats(struct mt7915_dev *dev);
 int mt7915_init_debugfs(struct mt7915_phy *phy);
+void mt7915_debugfs_close_fwlog(struct mt7915_dev *dev);
 void mt7915_debugfs_rx_fw_monitor(struct mt7915_dev *dev, const void *data, int len);
 bool mt7915_debugfs_rx_log(struct mt7915_dev *dev, const void *data, int len);
 #ifdef CONFIG_MAC80211_DEBUGFS

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261230-mt7915-fwlog-leak-f7b89a2f2929

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

