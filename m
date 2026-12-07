From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Mon, 07 Dec 2026 15:36:09 -0600
Subject: [PATCH ath-next] wifi: ath12k: open one WMI endpoint for the
 single-MAC QCN9274 firmware
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-ath12k-single-mac-wmi-ep-v1-1-1b6bc3532aa5@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMgmF2sC/yWM0Q6CMBAEf4Xcs5e0NSHirxgfSlngVCppq5IQ/
 p1T922ymVkpIwkynauVEt6S5RkV7KGiMPo4gKVTJmdcbXXsy2jdnbPE4QGefODPJIyZa5jjqW9
 a6xtDqs8JvSy/9IXU4oil0PX/5Fd7QyjfMm3bDtCjvgGGAAAA
X-Change-ID: 20261111-ath12k-single-mac-wmi-ep-6e038f9b1a90
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Raj Kumar Bhagat <raj.bhagat@oss.qualcomm.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796679369; l=4594;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=DHbPHmcoVQh8J+71jzmC2Czl1FUfRq+IEaLrX5KbF2I=;
 b=XTfXRnB5JKKb2hmuPBcMdagF7qHTGyA3dlo436wYs6C2InS4rxcc0WxqqER3rhsvNaA78eq7G
 W8+cXIz+6FVCF4u1fWXNTRvwACEvVKctj5nmbTB4i1xXAxRCNTmNZIq
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ath12k_htc_init() sizes the WMI endpoints from the preferred hardware
mode, which is not known yet when it runs, so QCN9274 hw2.0 falls back to
hw_params->max_radios, which is two. When ath12k_mhi_register() has
loaded the single-MAC firmware image (the OTP board ID is unset, or has
no dual-MAC bit), that firmware offers no WMI MAC1 service and the core
fails to start:

  HTC Service WMI MAC1 connect request failed: 0x1)
  failed to connect to WMI CONTROL service status: -71
  failed to start core: -110

Seen on the Arista C-460, whose three single-band QCN9224 radios
(17cb:1109) have an unset OTP board ID. The same was reported for the
Wallys DR9574.

Remember which image ath12k_mhi_register() chose, and open a single WMI
endpoint when it is the single-MAC one.

Tested-on: QCN9274 hw2.0 PCI WLAN.WBE.1.4.1-00199-QCAHKSWPL_SILICONZ-1

Fixes: af9bc78d14fb ("wifi: ath12k: Read board id to support split-PHY QCN9274")
Link: https://bugzilla.kernel.org/show_bug.cgi?id=221550
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
The Arista C-460 (IPQ9574) has three single-band QCN9224 radios whose
OTP board ID is unset. ath12k therefore loads the single-MAC firmware
image, then asks that firmware for a second WMI service it does not
have, and the core fails to start. This opens one WMI endpoint in that
case.

Tested on the C-460 with OpenWrt (Linux 6.18, ath12k from backports
7.2, carrying the same change): with WLAN.WBE.1.4.1-00199 all three
radios start, run APs on 2.4, 5 and 6 GHz that other APs hear, scan,
and come through a simulated radar channel switch. On ath-next the
patch is compile-tested (W=1, x86_64).

A separate problem on the same cards, not addressed here: linux-firmware's
WLAN.WBE.1.6-01243 starts only when the kernel can give it its 28 MiB
HOST_DDR block in one piece (the C-460 reserves 512 MiB of CMA for it). When
the block arrives in pieces the firmware asserts in platform_allocram.c and
drops into its crash-dump state (RDDM) right after WMI init, with or without
this patch, as was also reported for the Wallys DR9574. With the block in
one piece all three radios start with this patch on WBE.1.6-01243 as well.
WLAN.WBE.1.4.1-00199 does not need the contiguous block.

The change, the message and the tests were written with Claude, an AI
coding assistant.
---
 drivers/net/wireless/ath/ath12k/core.h | 2 ++
 drivers/net/wireless/ath/ath12k/htc.c  | 9 ++++++++-
 drivers/net/wireless/ath/ath12k/mhi.c  | 2 ++
 3 files changed, 12 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/ath/ath12k/core.h b/drivers/net/wireless/ath/ath12k/core.h
index 56b509841126f..4d10e606812c2 100644
--- a/drivers/net/wireless/ath/ath12k/core.h
+++ b/drivers/net/wireless/ath/ath12k/core.h
@@ -1154,6 +1154,8 @@ struct ath12k_base {
 	struct ath12k_hw_group *ag;
 	struct ath12k_wsi_info wsi_info;
 	enum ath12k_qmi_firmware_mode fw_mode;
+	/* the MHI firmware image chosen is the dual-MAC one */
+	bool dualmac;
 	struct ath12k_ftm_event_obj ftm_event_obj;
 	bool hw_group_ref;
 
diff --git a/drivers/net/wireless/ath/ath12k/htc.c b/drivers/net/wireless/ath/ath12k/htc.c
index a9241d290534a..56dcfccb4ee53 100644
--- a/drivers/net/wireless/ath/ath12k/htc.c
+++ b/drivers/net/wireless/ath/ath12k/htc.c
@@ -774,7 +774,14 @@ int ath12k_htc_init(struct ath12k_base *ab)
 		htc->wmi_ep_count = 3;
 		break;
 	default:
-		htc->wmi_ep_count = ab->hw_params->max_radios;
+		/* The hardware mode is not known yet. A QCN9274 hw2.0 running
+		 * the single-MAC firmware image offers no WMI MAC1 service, so
+		 * asking for max_radios endpoints fails the whole start-up.
+		 */
+		if (ab->hw_rev == ATH12K_HW_QCN9274_HW20 && !ab->dualmac)
+			htc->wmi_ep_count = 1;
+		else
+			htc->wmi_ep_count = ab->hw_params->max_radios;
 		break;
 	}
 
diff --git a/drivers/net/wireless/ath/ath12k/mhi.c b/drivers/net/wireless/ath/ath12k/mhi.c
index 90b7774ae6e8c..1de8d978c02ea 100644
--- a/drivers/net/wireless/ath/ath12k/mhi.c
+++ b/drivers/net/wireless/ath/ath12k/mhi.c
@@ -220,6 +220,8 @@ int ath12k_mhi_register(struct ath12k_pci *ab_pci)
 		}
 	}
 
+	ab->dualmac = dualmac;
+
 	if (!ab->hw_params->fw.unified_fw_image && dualmac) {
 		if (ab->fw.amss_dualmac_data && ab->fw.amss_dualmac_len > 0) {
 			/* use MHI firmware file from firmware-N.bin */

---
base-commit: 5a8133e555325daad4cb4638887a5dc55e9e7ed8
change-id: 20261111-ath12k-single-mac-wmi-ep-6e038f9b1a90

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

