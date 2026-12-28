From: Christoph Krapp <achterin@gmail.com>
Date: Mon, 28 Dec 2026 18:03:59 +0100
Subject: [PATCH mt76] wifi: mt76: mt7996: do not count the time a band is
 stopped in the survey
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-mt7996-survey-v1-1-5e8710223f68@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMyw6CMBBFf4XM2kY6CbX4K8ZFH4PUxGpmgEgI/
 26Ly3Ny7t1AiBMJXJsNmJYk6Z0L6FMDYXT5QSrFwoAtGo1o1Wu69L1RMvNCq7IuauosDq4lKJs
 P05C+x98NSmrg/rcy+yeFqV7Vzjsh5dnlMFaVfTwf9b7/AKix/BWSAAAA
X-Change-ID: 20261228-mt7996-survey-8ad1e582fa0e
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798477455; l=3273;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=SaBKmgScTxaVCUEuZyOzr9Ddg+lrk+jR+6B742hq2bI=;
 b=6E37CB+yF6fRn8meLiOEeMESFDm20ElyK2TKXADT+cqRNNRkHnu2Ltn22QO9L8oP7mRxsNb+u
 0Av7sXpX7EcBJ1Pe9DWTnawO6oodMuNcVaXyE1Gr0E3TcQonLfkmytK
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt76_update_survey() adds the time since its last call to the active time
of the current channel, also while the band is stopped. Every survey dump
then adds more time. When the band starts again, the next update adds the
rest of the time it was stopped, because mt7996_run() normally sets
survey_time only on the first start.

The busy time does not grow while the band is stopped, so the channel looks
less busy than it is. hostapd uses the ratio of busy to active time to
select a channel.

Do not update the survey of a stopped band, and set survey_time on every
start.

Fixes: 98686cd21624 ("wifi: mt76: mt7996: add driver for MediaTek Wi-Fi 7 (802.11be) devices")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the bug and write the fix, reviewed it and
tested it as described below.

Tested on an ASUS RT-BE59 (MT7991AV, PCI ID 14c3:7992), using the mt76
driver from this tree (238127baf887) on OpenWrt's 6.18 kernel and mac80211,
with small changes to make it build and load there. 2.4 GHz stayed on, and
5 GHz was stopped for at least 120 seconds and running for at most 18
seconds between two survey dumps:

                              without the fix    with the fix
  active time grew by         138 s              11 s

With 5 GHz stopped, five survey dumps two seconds apart:

                              without the fix    with the fix
  active time per dump        about +2 s         no change

mt76_update_survey() is shared by all mt76 drivers. They all set
MT76_STATE_RUNNING on start, but I only tested mt7996.

mt7915_run() normally sets survey_time only on the first start or if no
other band is running, so mt7915 looks affected as well. I left it
unchanged because I have not tested it.
---
 drivers/net/wireless/mediatek/mt76/mac80211.c    | 4 ++++
 drivers/net/wireless/mediatek/mt76/mt7996/main.c | 2 ++
 2 files changed, 6 insertions(+)

diff --git a/drivers/net/wireless/mediatek/mt76/mac80211.c b/drivers/net/wireless/mediatek/mt76/mac80211.c
index 3fe055cae..eb1cb2056 100644
--- a/drivers/net/wireless/mediatek/mt76/mac80211.c
+++ b/drivers/net/wireless/mediatek/mt76/mac80211.c
@@ -1116,6 +1116,10 @@ void mt76_update_survey(struct mt76_phy *phy)
 	struct mt76_dev *dev = phy->dev;
 	ktime_t cur_time;
 
+	/* a stopped band does not listen to its channel */
+	if (!test_bit(MT76_STATE_RUNNING, &phy->state))
+		return;
+
 	if (dev->drv->update_survey)
 		dev->drv->update_survey(phy);
 
diff --git a/drivers/net/wireless/mediatek/mt76/mt7996/main.c b/drivers/net/wireless/mediatek/mt76/mt7996/main.c
index 27d9c3cea..c1add3913 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7996/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7996/main.c
@@ -52,6 +52,8 @@ int mt7996_run(struct mt7996_phy *phy)
 	if (ret)
 		goto disable_radio;
 
+	/* leave out the time the band was stopped */
+	phy->mt76->survey_time = ktime_get_boottime();
 	set_bit(MT76_STATE_RUNNING, &phy->mt76->state);
 
 	ieee80211_queue_delayed_work(dev->mphy.hw, &phy->mt76->mac_work,

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261228-mt7996-survey-8ad1e582fa0e

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

