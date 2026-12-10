From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Thu, 10 Dec 2026 12:04:12 -0600
Subject: [PATCH RFC ath-next 3/3] wifi: ath12k: do not register a band
 without a usable channel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-ath12k-of-freq-limit-v1-3-c20839fbc8f5@gmail.com>
References: <20261210-b4-ath12k-of-freq-limit-v1-0-c20839fbc8f5@gmail.com>
In-Reply-To: <20261210-b4-ath12k-of-freq-limit-v1-0-c20839fbc8f5@gmail.com>
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Johannes Berg <johannes@sipsolutions.net>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 devicetree@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796925849; l=3261;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=PCQVGfCoP64YYUejRYBm7t2u1nn3cD28YPuy1N5M5T0=;
 b=Rkx+Ce64v15VB07aGXbCza7a2/VTuBHWgZ13piMFa9gK0jK0YWeS5Ogb76sFtnZfka9f+rMPB
 G+g5eFn8gXSBREGHmXPJ5CGHVvysymKJx2gRAZHAU8xIfQBQ7nOBoVU
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A band can have every channel disabled when the wiphy is registered:
with the previous patch, when the ieee80211-freq-limit of the device
excludes the band. Channels that are disabled at registration keep
IEEE80211_CHAN_DISABLED in orig_flags, so no regulatory update brings
them back, but the band is still announced, and user space works with
it. On an IPQ5332 access point, OpenWrt's first-boot setup takes the
highest band a radio lists, and it configured the card that the DT
limits to 2.4 GHz for 6 GHz.

Leave such a band out of the wiphy, as mt76 does in
mt76_check_sband(). The channel array stays in ar->mac.sbands, which
is where it is freed from. The readers of wiphy->bands[] in ath12k
either check for NULL (the survey dump, freq_to_idx(), the scan
channel list, the RX status paths) or take the band from the channel
of a vif, which cannot be in a band that is not registered.

This is done before the driver decides on SINGLE_SCAN_ON_ALL_BANDS, so
a single radio whose firmware announces three bands and whose DT
leaves it one no longer sets that flag.

Tested on that access point with the previous patch. The card with
ieee80211-freq-limit = <2400000 2500000> registers the 2.4 GHz band
and no other, also after a change of the country and after a firmware
recovery. The dual-MAC card, without the property, registers its two
bands with the same channels as before. An AP came up on each of the
three radios, and 20 scans on each returned results.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath12k/mac.c | 28 ++++++++++++++++++++++++++++
 1 file changed, 28 insertions(+)

diff --git a/drivers/net/wireless/ath/ath12k/mac.c b/drivers/net/wireless/ath/ath12k/mac.c
index 80f60ff94dc9d..c54d8ec2ed507 100644
--- a/drivers/net/wireless/ath/ath12k/mac.c
+++ b/drivers/net/wireless/ath/ath12k/mac.c
@@ -15148,6 +15148,32 @@ static int ath12k_mac_setup_register(struct ath12k *ar,
 	return 0;
 }
 
+/* A band can be left without a usable channel, as when the device's
+ * ieee80211-freq-limit excludes it. Channels that are disabled at
+ * registration stay disabled, so do not register such a band.
+ */
+static void ath12k_mac_drop_unusable_bands(struct wiphy *wiphy)
+{
+	struct ieee80211_supported_band *sband;
+	enum nl80211_band band;
+	int i;
+
+	for (band = 0; band < NUM_NL80211_BANDS; band++) {
+		sband = wiphy->bands[band];
+		if (!sband)
+			continue;
+
+		for (i = 0; i < sband->n_channels; i++) {
+			if (!(sband->channels[i].flags &
+			      IEEE80211_CHAN_DISABLED))
+				break;
+		}
+
+		if (i == sband->n_channels)
+			wiphy->bands[band] = NULL;
+	}
+}
+
 static int ath12k_mac_hw_register(struct ath12k_hw *ah)
 {
 	struct ieee80211_hw *hw = ah->hw;
@@ -15222,6 +15248,8 @@ static int ath12k_mac_hw_register(struct ath12k_hw *ah)
 		mbssid_max_interfaces += TARGET_NUM_VDEVS(ar->ab);
 	}
 
+	ath12k_mac_drop_unusable_bands(wiphy);
+
 	wiphy->available_antennas_rx = antennas_rx;
 	wiphy->available_antennas_tx = antennas_tx;
 

-- 
2.43.0

