From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Thu, 10 Dec 2026 12:04:11 -0600
Subject: [PATCH RFC ath-next 2/3] wifi: ath12k: support the DT
 ieee80211-freq-limit property
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-ath12k-of-freq-limit-v1-2-c20839fbc8f5@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796925849; l=8400;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=xNQOZ1ZWlaEwdvC+64AGFZhQMUEE2lXemGP2RwS4Yn4=;
 b=cppF1TGn4C+SVnSoqE7mn8sYWvZmQrp09YKBmhYTNwlmDbpvgd+P9WJf4+hurPfLUuGj8A2Hr
 LL6qAMXgfOwCg8b7AX5dVCT/bgoC06dQpNCpzh7XOZbQD9c8ozRPAL5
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

- ath12k_mac_update_freq_range() clips the range it is given to the
  property. ar->freq_range is what the wiphy reports for the radio and
  what picks the radio for a channel, and it is computed again after
  each regulatory update. With it clipped, two radios that a board
  limits to the lower and the upper part of 5 GHz are told apart.

A malformed property is ignored with a warning, as cfg80211 does it.
Without the property nothing changes.

Tested on that access point together with the next patch, with
OpenWrt (Linux 6.18, ath12k from backports 7.2, where the same change
runs). With ieee80211-freq-limit = <2400000 2500000> on the 2.4 GHz
card, 20 scans on each of the three radios ran without a firmware
assert, and the other card, which has no property, lists the channels
it listed before. A change of the country and back and a firmware
recovery left the limit in place. With <5170000 5330000>, <5925000
7125000> on the dual-MAC card, its 5 GHz channels 100 to 177 are
disabled, 36 to 64 and the 6 GHz band are as before, and the wiphy
reports 5170 to 5330 MHz as the frequency range of the 5 GHz radio
(5170 to 5835 MHz without the property).

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/wireless/ath/ath12k/core.c | 48 +++++++++++++++++++++++
 drivers/net/wireless/ath/ath12k/core.h |  7 ++++
 drivers/net/wireless/ath/ath12k/mac.c  | 70 ++++++++++++++++++++++++++++++++++
 3 files changed, 125 insertions(+)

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
index fc0e30c5162aa..80f60ff94dc9d 100644
--- a/drivers/net/wireless/ath/ath12k/mac.c
+++ b/drivers/net/wireless/ath/ath12k/mac.c
@@ -14356,12 +14356,76 @@ void ath12k_mac_op_set_rekey_data(struct ieee80211_hw *hw,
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
+	u32 start = MHZ_TO_KHZ(center_freq - 10);
+	u32 end = MHZ_TO_KHZ(center_freq + 10);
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
+/* Clip freq_low..freq_high (MHz) to what the limit leaves of it. Returns
+ * false if that is nothing.
+ */
+static bool ath12k_mac_of_freq_limit_range(struct ath12k_base *ab,
+					   u32 *freq_low, u32 *freq_high)
+{
+	const struct ieee80211_freq_range *limit;
+	u32 low = U32_MAX, high = 0, start, end;
+	int i;
+
+	if (!ab->n_of_freq_limits)
+		return true;
+
+	for (i = 0; i < ab->n_of_freq_limits; i++) {
+		limit = &ab->of_freq_limits[i];
+		start = max(*freq_low, KHZ_TO_MHZ(limit->start_freq_khz));
+		end = min(*freq_high, KHZ_TO_MHZ(limit->end_freq_khz));
+		if (start >= end)
+			continue;
+
+		low = min(low, start);
+		high = max(high, end);
+	}
+
+	if (low >= high)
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
@@ -14384,6 +14448,12 @@ static void ath12k_mac_update_ch_list(struct ath12k *ar,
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
 

-- 
2.43.0

