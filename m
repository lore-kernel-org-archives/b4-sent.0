From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Thu, 17 Dec 2026 11:47:35 -0600
Subject: [PATCH RFC ath-next v2 2/3] wifi: ath12k: support the DT
 ieee80211-freq-limit property
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-ath12k-of-freq-limit-v2-2-8aedc1cd6c90@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797529653; l=12367;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=n8JKZXE2bfujRGtrxW///pVRWLnwgSIyrxPnu9FKkfY=;
 b=NmjqB71lKIHfb0M5MzFQUHQ3damkk5L9hz4glUDYnMrNICPGAJIhM2aI0xpDl2xbCIK6Uhw96
 /IdrQWOsaDtAH1MfBuq4XDPWd+2Quc/AdWVS1SjKEqut1rV5RdfRUjD
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ath9k, ath10k and ath11k call wiphy_read_of_freq_limits(), so that the
DT node of a device can limit it to the frequencies its front end
serves. ath12k does not, and the property is ignored there.

It is needed on an IPQ5332 access point with two QCN9274 hw2.0 cards.
One of them is the 2.4 GHz radio and runs as a single MAC, and its
board data announces 2.4, 5 and 6 GHz for it. The card has no path for
5 GHz: it never receives a 5 GHz BSS, and a scan that includes 5 GHz
channels makes the firmware (WLAN.WBE.1.6-01243) assert on about every
second run. Scans of 2.4 GHz alone are clean.

wiphy_read_of_freq_limits() does not fit ath12k as it is. It reads the
node of the wiphy's device and limits every band of the wiphy, and an
ath12k wiphy can hold the radios of several devices, each with a node
of its own. So read the property once per device, in
ath12k_core_init(), and apply it where the channels and the frequency
range of a radio are set up:

- ath12k_mac_update_ch_list() disables the channels of the radio's
  band that no range of the property holds, by the rule of cfg80211:
  the 20 MHz channel has to fit in one range. It works on the radio's
  own copy of the band, before that becomes the band of the wiphy or
  is merged into it, so the radio of another device in the same band
  keeps its channels. A channel that is disabled before registration
  stays disabled across regulatory updates.

- ath12k_mac_update_freq_range() narrows the range it is given to the
  channels that the property leaves in it, from the lower edge of the
  lowest to the upper edge of the highest. ar->freq_range is what the
  wiphy reports for the radio and what picks the radio for a channel,
  and it is computed again after each regulatory update. Narrowed so,
  two radios that a board limits to the lower and the upper part of
  5 GHz are told apart, and no channel that the property disables
  falls in the range. A radio has one range, so a property that leaves
  a radio two pieces of one band gives it the span of both.

- ath12k_mac_update_band() lets a radio that has a usable channel in a
  band set up the band of the wiphy when the radio before it has none.
  The band of the wiphy carries the HT, VHT and iftype data of the
  radio that set it up. Without this, a radio that the property keeps
  out of a band would set that band up for a wiphy that also holds a
  radio of another device that serves it.

ar->supports_6ghz and ah->use_6ghz_regd still follow the firmware: the
pdev runs the firmware's 6 GHz regulatory handling, whatever the board
serves. For the same reason a pdev that covers 5 and 6 GHz keeps no
5 GHz part in its frequency range, as without the property, and a
limit that leaves it 5 GHz alone leaves it nothing to start on.

A malformed property is ignored with a warning, as cfg80211 does it.
Without the property nothing changes.

Tested on that access point together with the next patch, with
OpenWrt (Linux 6.18, ath12k from backports 7.2, where the same change
runs). The 2.4 GHz card, limited to <2400000 2500000>, registers band
1 only and keeps it through iw reg set DE, US and DE, and through a
forced firmware crash with an AP up. The other card, limited to
<5170000 5265000>, <5925000 7125000>, has channels 36-48 enabled and
52 and up disabled, and its 5 GHz radio reports 5170-5250 MHz, where
v1 of this patch reported 5170-5265. With that card unlimited, or
limited to <5170000 5330000>, <5925000 7125000>, the channel lists are
those of v1, 20 scans per radio with three APs up are clean, and a
forced firmware crash on each card recovers with the bands unchanged.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath12k/core.c |  48 ++++++++++++++
 drivers/net/wireless/ath/ath12k/core.h |   7 +++
 drivers/net/wireless/ath/ath12k/mac.c  | 112 +++++++++++++++++++++++++++++++--
 3 files changed, 163 insertions(+), 4 deletions(-)

diff --git a/drivers/net/wireless/ath/ath12k/core.c b/drivers/net/wireless/ath/ath12k/core.c
index 65cc8ba2342c5..5db29d3780e6a 100644
--- a/drivers/net/wireless/ath/ath12k/core.c
+++ b/drivers/net/wireless/ath/ath12k/core.c
@@ -2313,11 +2313,58 @@ void ath12k_core_hw_group_set_mlo_capable(struct ath12k_hw_group *ag)
 	}
 }
 
+static int ath12k_core_read_of_freq_limits(struct ath12k_base *ab)
+{
+	const char *prop = "ieee80211-freq-limit";
+	struct device_node *np = ab->dev->of_node;
+	struct ieee80211_freq_range *limits;
+	int n, i;
+
+	if (!of_property_present(np, prop))
+		return 0;
+
+	n = of_property_count_u32_elems(np, prop);
+	if (n <= 0 || n % 2)
+		goto err_format;
+
+	n /= 2;
+	limits = kzalloc_objs(*limits, n);
+	if (!limits)
+		return -ENOMEM;
+
+	for (i = 0; i < n; i++) {
+		of_property_read_u32_index(np, prop, 2 * i,
+					   &limits[i].start_freq_khz);
+		of_property_read_u32_index(np, prop, 2 * i + 1,
+					   &limits[i].end_freq_khz);
+
+		if (!limits[i].start_freq_khz ||
+		    limits[i].start_freq_khz >= limits[i].end_freq_khz) {
+			kfree(limits);
+			goto err_format;
+		}
+	}
+
+	ab->of_freq_limits = limits;
+	ab->n_of_freq_limits = n;
+
+	return 0;
+
+err_format:
+	ath12k_warn(ab, "ignoring the %s property: wrong format\n", prop);
+
+	return 0;
+}
+
 int ath12k_core_init(struct ath12k_base *ab)
 {
 	struct ath12k_hw_group *ag;
 	int ret;
 
+	ret = ath12k_core_read_of_freq_limits(ab);
+	if (ret)
+		return ret;
+
 	mutex_lock(&ath12k_hw_group_mutex);
 
 	ag = ath12k_core_hw_group_assign(ab);
@@ -2365,6 +2412,7 @@ void ath12k_core_free(struct ath12k_base *ab)
 	ath12k_wmi_free();
 	destroy_workqueue(ab->workqueue_aux);
 	destroy_workqueue(ab->workqueue);
+	kfree(ab->of_freq_limits);
 	kfree(ab);
 }
 
diff --git a/drivers/net/wireless/ath/ath12k/core.h b/drivers/net/wireless/ath/ath12k/core.h
index 172a02dd24e1e..3cd284e633807 100644
--- a/drivers/net/wireless/ath/ath12k/core.h
+++ b/drivers/net/wireless/ath/ath12k/core.h
@@ -1178,6 +1178,13 @@ struct ath12k_base {
 	struct ath12k_reg_freq reg_freq_2ghz;
 	struct ath12k_reg_freq reg_freq_5ghz;
 	struct ath12k_reg_freq reg_freq_6ghz;
+
+	/* The ranges of the ieee80211-freq-limit property of the device's
+	 * DT node, if it has one
+	 */
+	struct ieee80211_freq_range *of_freq_limits;
+	int n_of_freq_limits;
+
 	const struct ath12k_mem_profile_based_param *profile_param;
 	enum ath12k_qmi_mem_mode target_mem_mode;
 
diff --git a/drivers/net/wireless/ath/ath12k/mac.c b/drivers/net/wireless/ath/ath12k/mac.c
index 429925b6270d8..0f187d586fae3 100644
--- a/drivers/net/wireless/ath/ath12k/mac.c
+++ b/drivers/net/wireless/ath/ath12k/mac.c
@@ -14357,12 +14357,86 @@ void ath12k_mac_op_set_rekey_data(struct ieee80211_hw *hw,
 }
 EXPORT_SYMBOL(ath12k_mac_op_set_rekey_data);
 
+/* The DT node of a device can limit it to the frequencies its front end
+ * serves, with ieee80211-freq-limit. wiphy_read_of_freq_limits() is not
+ * used for that: it reads the node of the wiphy's device and limits every
+ * band of the wiphy, and a wiphy can hold the radios of several devices.
+ */
+static bool ath12k_mac_of_freq_limit_chan(struct ath12k_base *ab,
+					  u32 center_freq)
+{
+	const struct ieee80211_freq_range *limit;
+	u32 start = MHZ_TO_KHZ(center_freq - ATH12K_HALF_20MHZ_BW);
+	u32 end = MHZ_TO_KHZ(center_freq + ATH12K_HALF_20MHZ_BW);
+	int i;
+
+	if (!ab->n_of_freq_limits)
+		return true;
+
+	/* As in cfg80211: the 20 MHz channel has to fit in one range */
+	for (i = 0; i < ab->n_of_freq_limits; i++) {
+		limit = &ab->of_freq_limits[i];
+
+		if (start >= limit->start_freq_khz &&
+		    end <= limit->end_freq_khz)
+			return true;
+	}
+
+	return false;
+}
+
+/* Narrow freq_low..freq_high (MHz) to the channels in it that the limit
+ * leaves usable, by the rule of ath12k_mac_of_freq_limit_chan(): from the
+ * lower edge of the lowest to the upper edge of the highest. Returns
+ * false if there is no such channel.
+ */
+static bool ath12k_mac_of_freq_limit_range(struct ath12k_base *ab,
+					   u32 *freq_low, u32 *freq_high)
+{
+	static const struct {
+		const struct ieee80211_channel *chans;
+		int n_chans;
+	} tables[] = {
+		{ ath12k_2ghz_channels, ARRAY_SIZE(ath12k_2ghz_channels) },
+		{ ath12k_5ghz_channels, ARRAY_SIZE(ath12k_5ghz_channels) },
+		{ ath12k_6ghz_channels, ARRAY_SIZE(ath12k_6ghz_channels) },
+	};
+	u32 low = U32_MAX, high = 0, freq;
+	int i, j;
+
+	if (!ab->n_of_freq_limits)
+		return true;
+
+	for (i = 0; i < ARRAY_SIZE(tables); i++) {
+		for (j = 0; j < tables[i].n_chans; j++) {
+			freq = tables[i].chans[j].center_freq;
+			if (freq < *freq_low || freq > *freq_high ||
+			    !ath12k_mac_of_freq_limit_chan(ab, freq))
+				continue;
+
+			low = min(low, freq - ATH12K_HALF_20MHZ_BW);
+			high = max(high, freq + ATH12K_HALF_20MHZ_BW);
+		}
+	}
+
+	if (!high)
+		return false;
+
+	*freq_low = low;
+	*freq_high = high;
+
+	return true;
+}
+
 void ath12k_mac_update_freq_range(struct ath12k *ar,
 				  u32 freq_low, u32 freq_high)
 {
 	if (!(freq_low && freq_high))
 		return;
 
+	if (!ath12k_mac_of_freq_limit_range(ar->ab, &freq_low, &freq_high))
+		return;
+
 	if (ar->freq_range.start_freq || ar->freq_range.end_freq) {
 		ar->freq_range.start_freq = min(ar->freq_range.start_freq,
 						MHZ_TO_KHZ(freq_low));
@@ -14385,6 +14459,12 @@ static void ath12k_mac_update_ch_list(struct ath12k *ar,
 {
 	int i;
 
+	for (i = 0; i < band->n_channels; i++) {
+		if (!ath12k_mac_of_freq_limit_chan(ar->ab,
+						   band->channels[i].center_freq))
+			band->channels[i].flags |= IEEE80211_CHAN_DISABLED;
+	}
+
 	if (!(freq_low && freq_high))
 		return;
 
@@ -14411,10 +14491,23 @@ static u32 ath12k_get_phy_id(struct ath12k *ar, u32 band)
 	return 0;
 }
 
+static bool ath12k_mac_band_usable(const struct ieee80211_supported_band *band)
+{
+	int i;
+
+	for (i = 0; i < band->n_channels; i++) {
+		if (!(band->channels[i].flags & IEEE80211_CHAN_DISABLED))
+			return true;
+	}
+
+	return false;
+}
+
 static int ath12k_mac_update_band(struct ath12k *ar,
-				  struct ieee80211_supported_band *orig_band,
+				  struct ieee80211_supported_band **wiphy_band,
 				  struct ieee80211_supported_band *new_band)
 {
+	struct ieee80211_supported_band *orig_band = *wiphy_band;
 	int i;
 
 	if (!orig_band || !new_band)
@@ -14423,6 +14516,17 @@ static int ath12k_mac_update_band(struct ath12k *ar,
 	if (orig_band->band != new_band->band)
 		return -EINVAL;
 
+	/* The band of the wiphy carries the HT, VHT and iftype data of the
+	 * radio that set it up. If the ieee80211-freq-limit of that radio's
+	 * device left it no channel in the band, the radio that has one
+	 * sets up the band instead.
+	 */
+	if (!ath12k_mac_band_usable(orig_band) &&
+	    ath12k_mac_band_usable(new_band)) {
+		*wiphy_band = new_band;
+		return 0;
+	}
+
 	for (i = 0; i < new_band->n_channels; i++) {
 		if (new_band->channels[i].flags & IEEE80211_CHAN_DISABLED)
 			continue;
@@ -14510,7 +14614,7 @@ static int ath12k_mac_setup_channels_rates(struct ath12k *ar,
 			bands[NL80211_BAND_2GHZ] = band;
 		} else {
 			/* Split mac in same band under same wiphy */
-			ret = ath12k_mac_update_band(ar, bands[NL80211_BAND_2GHZ], band);
+			ret = ath12k_mac_update_band(ar, &bands[NL80211_BAND_2GHZ], band);
 			if (ret) {
 				kfree(channels);
 				band->channels = NULL;
@@ -14558,7 +14662,7 @@ static int ath12k_mac_setup_channels_rates(struct ath12k *ar,
 			} else {
 				/* Split mac in same band under same wiphy */
 				ret = ath12k_mac_update_band(ar,
-							     bands[NL80211_BAND_6GHZ],
+							     &bands[NL80211_BAND_6GHZ],
 							     band);
 				if (ret) {
 					kfree(ar->mac.sbands[NL80211_BAND_2GHZ].channels);
@@ -14616,7 +14720,7 @@ static int ath12k_mac_setup_channels_rates(struct ath12k *ar,
 			} else {
 				/* Split mac in same band under same wiphy */
 				ret = ath12k_mac_update_band(ar,
-							     bands[NL80211_BAND_5GHZ],
+							     &bands[NL80211_BAND_5GHZ],
 							     band);
 				if (ret) {
 					kfree(ar->mac.sbands[NL80211_BAND_2GHZ].channels);

-- 
2.43.0

