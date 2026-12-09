From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Tue, 08 Dec 2026 19:15:24 -0600
Subject: [PATCH ath-next] wifi: ath11k: set the country again after a
 firmware recovery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-b4-ath11k-recovery-country-v1-1-3b7971706f24@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKurGGsC/yWMQQqDMBBFryKz7kCSWpFepXSRxLGOhaRMoljEu
 xt19Xl83lshkTAleFYrCM2cOIYC+laBH2z4EHJXGIwyjTaqRVejzYPWXxTycSb5o49TyMeapq+
 de1h1V1ACP6GelzP+giJhoCXD+3rS5Eby+WjDtu0lpbZFiAAAAA==
X-Change-ID: 20261208-b4-ath11k-recovery-country-c26f4bb5a030
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 Julius Bairaktaris <julius@bairaktaris.de>, linux-wireless@vger.kernel.org, 
 ath11k@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796778924; l=6698;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=hRR5sw59+pOwo3PYrquKa/8SReb2Ji+CIxsEnmfrpj4=;
 b=12qyx8gDwY5IELsn7sbWG7A6hltCWL54HnAAxPKcgLQx25Z3ADKqdWGs/ouREVGNiFb1sxeol
 t4zwwehnF5DAvfnS3gYfTaBYD9/J7npftJ3aUeoJwxhb9fFxNp8YPNM
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a firmware crash the firmware starts in its default country. For
devices with current_cc_support the country that was set before the
crash is kept in ar->alpha2, and ath11k_mac_op_reconfig_complete() sets
it again, since commit b2beae327e03 ("ath11k: store and send country
code to firmware after recovery"). The other devices, the IPQ8074,
IPQ6018, IPQ5018 and QCN9074 access point chips, set a country with
WMI_INIT_COUNTRY_CMDID and keep nothing, so after a recovery their
firmware runs with the default country.

User space does not see it. Since commit 69a0fcf8a9f2 ("ath11k: Avoid
reg rules update during firmware recovery") the regulatory events of a
recovery are dropped, so the wiphy keeps the regd of the country that
was set, and a second request for that country ends at "Country is
already set" in ath11k_reg_notifier() and sends nothing.

Keep the country for both commands, and send it again in
ath11k_mac_op_reconfig_complete() with the command that set it.

Seen on an AP with an IPQ8074 whose firmware starts in US and was set
to DE, with a debug print of the country in each regulatory event.
After a forced firmware crash the firmware reports US and the FCC DFS
region for both of its pdevs and nothing follows, while "iw reg get"
shows DE for both phys. With the change the firmware reports US and
then, when mac80211 has restarted the radio, DE and the ETSI DFS
region for each pdev, and "iw event" shows each phy set to DE by a
driver request.

The current_cc_support path is not changed.

The change and this message were written with Claude, an AI coding
assistant.

Tested-on: IPQ8074 hw2.0 AHB WLAN.HK.2.9.0.1-02146-QCAHKSWPL_SILICONZ-1

Fixes: d5c65159f289 ("ath11k: driver for Qualcomm IEEE 802.11ax devices")
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
Found by reading the code after the same gap showed up in ath12k, then
checked on an access point with an IPQ8074 (2.4 GHz and 5 GHz) running
OpenWrt with Linux 6.18 and ath11k from backports 7.2, where the same
change runs. On ath-next it is compile-tested only (x86_64, W=1).

Tests there, APs up on both bands, the firmware crashed with
"echo assert > simulate_fw_crash", and one ath11k_info() line added to
ath11k_reg_handle_chan_list() that prints the pdev, the country, the
DFS region and the recovery flag of each regulatory event:

- unchanged driver, country CA and, in a second run, DE: after the
  crash one event per pdev with US, DFS region 1, flagged as recovery
  and dropped. No further event. "iw reg get" still shows the country
  that was set for both phys, and both APs are back.
- with the patch, country DE, two crashes in a row: the same two US
  events, then 0.4 s to 0.6 s later one event per pdev with DE, DFS
  region 2, not flagged. "iw event" shows "set to DE by a driver
  request" once for each phy. Both APs are back and a station joins
  again.

The Tested-on line is the IPQ8074. QCN9074, IPQ6018 and IPQ5018 take
the same path in the driver.

One thing about the test setup. On this AP a forced crash did not
always recover while the daemons on it poll the radios (survey and
station statistics requests are refused all through the restart). Of
5 such runs 3 ended in a kernel oops: two after the restarted firmware
had crashed a second time and the recovery had failed on the WMI ready
timeout (one trace: ath11k_core_restart() -> ath11k_dp_pdev_free() ->
ath11k_dp_rx_pdev_free()), one 90 ms after the firmware was up again.
That last one was the unchanged driver, and in the first two the
recovery never reached reconfig_complete, so it is not this patch. It
looks like what Julius Bairaktaris's series "wifi: ath11k: firmware
crash recovery fixes" [1] takes care of. The runs with the patch
listed above were done with the polling processes stopped for the
time of the recovery. I plan to test that series on this board.

Not touched:

- A crash while no interface is up. mac80211 does not call
  reconfig_complete then, and the firmware stays in its default country
  until the country is set again.
- Between the restart of the interfaces and the regulatory event of the
  country sent again, the firmware runs with its default country.
  Sending the country before mac80211 restarts the interfaces would
  close that window; this patch keeps the place that b2beae327e03
  chose.
- The current_cc_support path: no such device here.

ath12k has the same gap in its init-country path; a patch for it goes
out separately.

[1] https://lore.kernel.org/r/20261121230731.1206043-1-julius@bairaktaris.de
---
 drivers/net/wireless/ath/ath11k/mac.c | 14 +++++++++++---
 drivers/net/wireless/ath/ath11k/reg.c |  4 +++-
 2 files changed, 14 insertions(+), 4 deletions(-)

diff --git a/drivers/net/wireless/ath/ath11k/mac.c b/drivers/net/wireless/ath/ath11k/mac.c
index 04acd526a3ab9..3275e132fa6ec 100644
--- a/drivers/net/wireless/ath/ath11k/mac.c
+++ b/drivers/net/wireless/ath/ath11k/mac.c
@@ -9276,9 +9276,17 @@ ath11k_mac_op_reconfig_complete(struct ieee80211_hw *hw,
 		ar->state = ATH11K_STATE_ON;
 		ieee80211_wake_queues(ar->hw);
 
-		if (ar->ab->hw_params.current_cc_support &&
-		    ar->alpha2[0] != 0 && ar->alpha2[1] != 0)
-			ath11k_reg_set_cc(ar);
+		if (ar->alpha2[0] != 0 && ar->alpha2[1] != 0) {
+			if (ar->ab->hw_params.current_cc_support) {
+				ath11k_reg_set_cc(ar);
+			} else {
+				struct wmi_init_country_params param = {};
+
+				param.flags = ALPHA_IS_SET;
+				memcpy(&param.cc_info.alpha2, ar->alpha2, 2);
+				ath11k_wmi_send_init_country_cmd(ar, param);
+			}
+		}
 
 		if (ab->is_reset) {
 			recovery_count = atomic_inc_return(&ab->recovery_count);
diff --git a/drivers/net/wireless/ath/ath11k/reg.c b/drivers/net/wireless/ath/ath11k/reg.c
index 1030e119fd903..125b5cbcf74a3 100644
--- a/drivers/net/wireless/ath/ath11k/reg.c
+++ b/drivers/net/wireless/ath/ath11k/reg.c
@@ -92,12 +92,14 @@ ath11k_reg_notifier(struct wiphy *wiphy, struct regulatory_request *request)
 		return;
 	}
 
+	/* Kept to send it again after a firmware recovery */
+	memcpy(&ar->alpha2, request->alpha2, 2);
+
 	/* Set the country code to the firmware and will receive
 	 * the WMI_REG_CHAN_LIST_CC EVENT for updating the
 	 * reg info
 	 */
 	if (ar->ab->hw_params.current_cc_support) {
-		memcpy(&ar->alpha2, request->alpha2, 2);
 		ret = ath11k_reg_set_cc(ar);
 		if (ret)
 			ath11k_warn(ar->ab,

---
base-commit: 3a63af4482e09a10b0084e6b0d974f3767247e61
change-id: 20261208-b4-ath11k-recovery-country-c26f4bb5a030

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

