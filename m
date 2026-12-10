From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Thu, 10 Dec 2026 11:59:20 -0600
Subject: [PATCH ath-next] wifi: ath12k: set the country again after a
 firmware recovery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-ath12k-recovery-country-v1-1-ffca166da234@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHfoGmsC/yWM0QqDMAxFf0XyvIANMt1+ZezBxjizQTvSKg7x3
 1e3p8vhcs4GSUwlwbXawGTRpDEUcKcKeOrDQ1CHwkA1nR3VHfoG+zw5eqEJx0XsgxznkI/1F/J
 tOzJ3A5TA22TU9Re/QZEwyJrh/n/S7J/C+WjDvn8BdL3cG4gAAAA=
X-Change-ID: 20261208-b4-ath12k-recovery-country-cb92b77fcc8d
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 P Praneesh <praneesh.p@oss.qualcomm.com>, 
 Sriram R <sriram.ramachandran@oss.qualcomm.com>, 
 Karthikeyan Periyasamy <karthikeyan.periyasamy@oss.qualcomm.com>, 
 Kalle Valo <kvalo@kernel.org>, linux-wireless@vger.kernel.org, 
 ath12k@lists.infradead.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796925559; l=7542;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=UqjUVPCEK0A38rIvCNbi5b7vjWbIaLNJHfzLmJCD7bI=;
 b=TgtDpS9L1hsEp/LY2A8LYS2nh0+nE6MEzneCnhqft7Q5l41fe1bh1h+GvqI8L2JigzKhQqEz0
 0Ab9vcHMApAA++jxo5JJwXa8gv8/wAafM/acsAyGgFQ2GZ7rf0OcVM5
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a firmware crash the firmware starts again in its default
country. ath12k_mac_op_reconfig_complete() sends the country the user
had set, but only on devices with current_cc_support, which set it
with WMI_SET_CURRENT_COUNTRY_CMDID: only they store it in ar->alpha2.
The other devices, QCN9274 among them, set it with
WMI_SET_INIT_COUNTRY_CMDID and keep nothing, so after a recovery the
firmware stays in its default country.

Its regulatory event is not dropped either, because a regd from a user
request exists (ath12k_reg_validate_reg_info()), and can replace that
regd on the wiphy. Seen on an AP with two QCN9274 cards that start in
US and were set to DE: after a forced firmware crash "iw reg get"
shows the global domain DE and the recovered phy as "country US:
DFS-FCC", with the US channel list and power limits, while hostapd
goes on as it was configured for DE.

Store the requested country for both commands in the regulatory
notifier, and send it again after a restart with the command that set
it. The firmware answers with a regulatory event for that country.
ath12k_regd_update() skips it while ah->regd_updated is set, which it
can be at that point: from before the crash, or from the update that
the interface re-add queues with the default regd, when that one runs
after the state is ON again. So clear the flag before sending, as the
notifier does. The current_cc_support path is not changed.

Commit dcfebfd4c8dc ("wifi: ath12k: store and send country code to
firmware after recovery") did this for the current_cc_support path.

With the change each phy keeps its country through a forced crash of
its card, with DE set and with US set: its "iw phy" output is the same
as before, and "iw event" shows one regulatory change per recovery, to
the country that was set. An AP on channel 13, which the firmware does
not have in US, comes back on that channel with and without the
change. Without it the phy then lists the channel as disabled, the
transmit power reads 20 dBm where 16 dBm is configured, and hostapd
logs "Failed to set beacon parameters" for its beacon updates.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.6-01243-QCAHKSWPL_SILICONZ-1

Fixes: d889913205cf ("wifi: ath12k: driver for Qualcomm Wi-Fi 7 devices")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
Found on an IPQ5332 access point with two QCN9274 hw2.0 cards, one
for 2.4 GHz and one for 5 GHz and 6 GHz, running OpenWrt with Linux
6.18 and ath12k from backports 7.2, where the same change runs. On
ath-next it is compile-tested only (x86_64, W=1).

Tests there, APs up on all three bands, one card at a time crashed
with "echo assert > simulate_fw_crash":

- unchanged driver, country DE: after its crash the phy of the card is
  "country US: DFS-FCC" and its channel lines in "iw phy" are those of
  "iw reg set US". The other card keeps DE until its own crash.
- with the patch, country DE, one crash per card: the phy stays DE and
  its "iw phy" output is identical to the one before the crash. "iw
  event" shows one regulatory change in the recovery, "set to DE by a
  driver request", when the radio is up again.
- with the patch, country US, which is the default of this firmware,
  one crash per card: the same, with one change "set to US".
- country DE, the 2.4 GHz AP on channel 13, which the firmware does
  not have in US. Unchanged driver: the AP comes back on channel 13
  and the firmware reports 97 beacons sent in 10 s (98 before the
  crash). The phy is US and lists channel 13 as disabled, "iw dev"
  shows 20 dBm where 16 dBm is configured, and hostapd logs "Failed to
  set beacon parameters": of the 5652 beacon updates asked of hostapd
  in a loop through that round, 5023 failed. With the patch: channel
  13, 97 beacons, the phy DE, 16 dBm, and none of 3628 beacon updates
  failed.

The US and channel 13 runs used a form of the patch that cleared
ah->regd_updated before the test of current_cc_support, not in the
else branch. For these cards that is the same code. The DE run was
done with both forms.

Not touched:

- A crash while no interface is up. mac80211 does not call
  reconfig_complete then, and the phy shows the default country, which
  is what the firmware has, until the country is set again.
- Between the restart of the interfaces and the regulatory event of
  the country sent again, the firmware runs with its default country.
  In the channel 13 test it did not refuse the vdev start in that
  state. Sending the country before mac80211 restarts the interfaces
  would close that window; this patch keeps the place that
  dcfebfd4c8dc chose.
- The current_cc_support path: no such device here.
- ath11k has the same two paths (ath11k_reg_notifier() stores the
  country for current_cc_support only, and
  ath11k_mac_op_reconfig_complete() sends it for those only). Not
  tested, not changed.
---
 drivers/net/wireless/ath/ath12k/mac.c | 26 ++++++++++++++++++++------
 drivers/net/wireless/ath/ath12k/reg.c |  4 +++-
 2 files changed, 23 insertions(+), 7 deletions(-)

diff --git a/drivers/net/wireless/ath/ath12k/mac.c b/drivers/net/wireless/ath/ath12k/mac.c
index fc0e30c5162aa..44a336e953012 100644
--- a/drivers/net/wireless/ath/ath12k/mac.c
+++ b/drivers/net/wireless/ath/ath12k/mac.c
@@ -13796,13 +13796,27 @@ ath12k_mac_op_reconfig_complete(struct ieee80211_hw *hw,
 		ath12k_warn(ar->ab, "pdev %d successfully recovered\n",
 			    ar->pdev->pdev_id);
 
-		if (ar->ab->hw_params->current_cc_support &&
-		    ar->alpha2[0] != 0 && ar->alpha2[1] != 0) {
-			struct wmi_set_current_country_arg arg = {};
-
-			memcpy(&arg.alpha2, ar->alpha2, 2);
+		if (ar->alpha2[0] != 0 && ar->alpha2[1] != 0) {
 			reinit_completion(&ar->regd_update_completed);
-			ath12k_wmi_send_set_current_country_cmd(ar, &arg);
+
+			if (ar->ab->hw_params->current_cc_support) {
+				struct wmi_set_current_country_arg arg = {};
+
+				memcpy(&arg.alpha2, ar->alpha2, 2);
+				ath12k_wmi_send_set_current_country_cmd(ar, &arg);
+			} else {
+				struct ath12k_wmi_init_country_arg arg = {};
+
+				/* Let the regd of this country replace the
+				 * one of the default country.
+				 */
+				ah->regd_updated = false;
+
+				arg.flags = ALPHA_IS_SET;
+				memcpy(&arg.cc_info.alpha2, ar->alpha2, 2);
+				arg.cc_info.alpha2[2] = 0;
+				ath12k_wmi_send_init_country_cmd(ar, &arg);
+			}
 		}
 
 		if (ab->is_reset) {
diff --git a/drivers/net/wireless/ath/ath12k/reg.c b/drivers/net/wireless/ath/ath12k/reg.c
index ac60515492680..4a1b123e0ed09 100644
--- a/drivers/net/wireless/ath/ath12k/reg.c
+++ b/drivers/net/wireless/ath/ath12k/reg.c
@@ -106,9 +106,11 @@ ath12k_reg_notifier(struct wiphy *wiphy, struct regulatory_request *request)
 	for_each_ar(ah, ar, i) {
 		reinit_completion(&ar->regd_update_completed);
 
+		/* Sent again after a firmware recovery */
+		memcpy(&ar->alpha2, request->alpha2, 2);
+
 		if (ar->ab->hw_params->current_cc_support) {
 			memcpy(&current_arg.alpha2, request->alpha2, 2);
-			memcpy(&ar->alpha2, &current_arg.alpha2, 2);
 			ret = ath12k_wmi_send_set_current_country_cmd(ar, &current_arg);
 			if (ret)
 				ath12k_warn(ar->ab,

---
base-commit: 3a63af4482e09a10b0084e6b0d974f3767247e61
change-id: 20261208-b4-ath12k-recovery-country-cb92b77fcc8d

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

