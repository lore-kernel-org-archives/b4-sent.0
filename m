From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Thu, 17 Dec 2026 11:47:36 -0600
Subject: [PATCH RFC ath-next v2 3/3] wifi: ath12k: do not register a band
 without a usable channel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-ath12k-of-freq-limit-v2-3-8aedc1cd6c90@gmail.com>
References: <20261217-b4-ath12k-of-freq-limit-v2-0-8aedc1cd6c90@gmail.com>
In-Reply-To: <20261217-b4-ath12k-of-freq-limit-v2-0-8aedc1cd6c90@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797529653; l=4278;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=3nPCj8lk6bEdYXBXfU32ObcJLLq3Rxh4iL0ONvY6RG0=;
 b=6i4IF/1AH7d65L/sGYddjuIzVt3LSr9j3vNNPXh1HzhohgBxnGkVl2ZLDU1GivBXKsnCGUW7+
 A1oobdt1JR5BE4556hrhZJ+IyvrJK12jeIDd2NwRodj4fBCJmg2ilRs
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

A wiphy needs a band, though. A device whose firmware has no MLO
registers a wiphy per pdev, and the property can leave one pdev no
channel at all, as a dual-MAC QCN9274 limited to 5 GHz does with its
6 GHz pdev. wiphy_register() refuses a wiphy without a band, and
ath12k_mac_register() then unregisters the other wiphys of the group.
So when no band of a wiphy has a usable channel, keep its bands and
warn. The radio registers and does nothing, as such a radio does on
the drivers that call wiphy_read_of_freq_limits().

This is done before the driver decides on SINGLE_SCAN_ON_ALL_BANDS, so
a single radio whose firmware announces three bands and whose DT
leaves it one no longer sets that flag.

Tested on that access point with the previous patch. Its dual-MAC
card, limited to <5170000 5835000>, registers one wiphy with band 2
only, and its 6 GHz radio reports no frequency range. With MLO turned
off by a module parameter added for the test only, the card registers
two wiphys: the 6 GHz one keeps its band with every channel disabled,
and the driver warns once. With v1 of this patch, wiphy_register()
warned and returned -EINVAL there, and both wiphys of the card were
gone. The card limited to 2.4 GHz lists band 1 only.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath12k/mac.c | 36 +++++++++++++++++++++++++++++++++++
 1 file changed, 36 insertions(+)

diff --git a/drivers/net/wireless/ath/ath12k/mac.c b/drivers/net/wireless/ath/ath12k/mac.c
index 0f187d586fae3..9a7d470bbf3d5 100644
--- a/drivers/net/wireless/ath/ath12k/mac.c
+++ b/drivers/net/wireless/ath/ath12k/mac.c
@@ -15183,6 +15183,40 @@ static int ath12k_mac_setup_register(struct ath12k *ar,
 	return 0;
 }
 
+/* A band can be left without a usable channel, as when the device's
+ * ieee80211-freq-limit excludes it. Channels that are disabled at
+ * registration stay disabled, so do not register such a band. A wiphy
+ * needs a band, though: when the limit leaves no band of the wiphy a
+ * channel, as it can for one pdev of a device that registers a wiphy per
+ * pdev, keep them, so that this wiphy and the others of the group still
+ * register.
+ */
+static void ath12k_mac_drop_unusable_bands(struct ath12k_hw *ah)
+{
+	struct wiphy *wiphy = ah->hw->wiphy;
+	enum nl80211_band band;
+	bool usable = false;
+
+	for (band = 0; band < NUM_NL80211_BANDS; band++) {
+		if (wiphy->bands[band] &&
+		    ath12k_mac_band_usable(wiphy->bands[band]))
+			usable = true;
+	}
+
+	if (!usable) {
+		ath12k_warn(ath12k_ah_to_ar(ah, 0)->ab,
+			    "no band of %s has a usable channel\n",
+			    wiphy_name(wiphy));
+		return;
+	}
+
+	for (band = 0; band < NUM_NL80211_BANDS; band++) {
+		if (wiphy->bands[band] &&
+		    !ath12k_mac_band_usable(wiphy->bands[band]))
+			wiphy->bands[band] = NULL;
+	}
+}
+
 static int ath12k_mac_hw_register(struct ath12k_hw *ah)
 {
 	struct ieee80211_hw *hw = ah->hw;
@@ -15257,6 +15291,8 @@ static int ath12k_mac_hw_register(struct ath12k_hw *ah)
 		mbssid_max_interfaces += TARGET_NUM_VDEVS(ar->ab);
 	}
 
+	ath12k_mac_drop_unusable_bands(ah);
+
 	wiphy->available_antennas_rx = antennas_rx;
 	wiphy->available_antennas_tx = antennas_tx;
 

-- 
2.43.0

