From: Devon Openheim <devopenm@proton.me>
Date: Wed, 09 Dec 2026 06:12:27 +0100
Subject: [PATCH] wifi: wcn36xx: handle lost link parameters indication
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-wcn36xx-lost-link-ind-v1-1-d53dfccc6cf1@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CQAxA4auQrm0ChRDxKsTFMFStkkKm/ExCu
 DujLr/FezsYB2GDW7ZD4FVMRk0oLhn4l9Mno/TJQDnVBeUNbl7LOkYcRptxEP2gaI+VI2qYHbk
 rQWqnwA+Jv297/9uW7s1+/s7gOE5ZteVaeQAAAA==
X-Change-ID: 20261209-wcn36xx-lost-link-ind-4a229eea2a82
To: Loic Poulain <loic.poulain@oss.qualcomm.com>
Cc: wcn36xx@lists.infradead.org, linux-wireless@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796793146; l=3602;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=MZ8sX4E2hKOZzjmL02+IDPM2sMiKphe2his3ncuMLJk=;
 b=4CVx27NVSu5VLRYPbhRm4zWwubrggrBs+NekDC+njyGpOF8I3vFa0uuxDvUkY1VL2KjAUwqOS
 5Ddcz84LADeAcOpWn043o4cQjcWt9lBgHkkkrmepUexYmt6h29Ak9VJ
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some firmware versions send WCN36XX_HAL_LOST_LINK_PARAMETERS_IND
(312) when a link degrades or drops. The driver currently reports
this as "SMD_EVENT (312) not supported".

Add the message type and its payload definition, queue the
indication with the other HAL indications, and log the reported
BSS index, RSSI, MAC address, link failure counters and last data
rate at debug level. The indication is purely diagnostic and does
not change driver state.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/net/wireless/ath/wcn36xx/hal.h | 16 ++++++++++++++++
 drivers/net/wireless/ath/wcn36xx/smd.c | 25 +++++++++++++++++++++++++
 2 files changed, 41 insertions(+)

diff --git a/drivers/net/wireless/ath/wcn36xx/hal.h b/drivers/net/wireless/ath/wcn36xx/hal.h
index ef9ea4ff8..43fa56681 100644
--- a/drivers/net/wireless/ath/wcn36xx/hal.h
+++ b/drivers/net/wireless/ath/wcn36xx/hal.h
@@ -367,6 +367,8 @@ enum wcn36xx_hal_host_msg_type {
 
 	WCN36XX_HAL_PRINT_REG_INFO_IND = 259,
 
+	WCN36XX_HAL_LOST_LINK_PARAMETERS_IND = 312,
+
 	WCN36XX_HAL_MSG_MAX = WCN36XX_HAL_MSG_TYPE_MAX_ENUM_SIZE
 };
 
@@ -4970,4 +4972,18 @@ struct wcn36xx_hal_print_reg_info_ind {
 	} regs[];
 } __packed;
 
+/* WCN36XX_HAL_LOST_LINK_PARAMETERS_IND */
+struct wcn36xx_hal_lost_link_parameters_ind_msg {
+	struct wcn36xx_hal_msg_header header;
+
+	u8 bss_index;
+	u8 rssi;
+	u8 self_mac_addr[ETH_ALEN];
+	u32 link_fl_cnt;
+	u32 link_fl_tx;
+	u32 last_data_rate;
+	u32 rsvd1;
+	u32 rsvd2;
+} __packed;
+
 #endif /* _HAL_H_ */
diff --git a/drivers/net/wireless/ath/wcn36xx/smd.c b/drivers/net/wireless/ath/wcn36xx/smd.c
index c0b477345..7229ad4f4 100644
--- a/drivers/net/wireless/ath/wcn36xx/smd.c
+++ b/drivers/net/wireless/ath/wcn36xx/smd.c
@@ -2826,6 +2826,25 @@ static int wcn36xx_smd_print_reg_info_ind(struct wcn36xx *wcn,
 	return 0;
 }
 
+static int wcn36xx_smd_lost_link_parameters_ind(struct wcn36xx *wcn,
+						void *buf,
+						size_t len)
+{
+	struct wcn36xx_hal_lost_link_parameters_ind_msg *rsp = buf;
+
+	if (len < sizeof(*rsp)) {
+		wcn36xx_warn("Corrupted lost link parameters indication\n");
+		return -EIO;
+	}
+
+	wcn36xx_dbg(WCN36XX_DBG_HAL,
+		    "lost link params: bss %u rssi %u mac %pM fl_cnt %u fl_tx %u rate %u\n",
+		    rsp->bss_index, rsp->rssi, rsp->self_mac_addr,
+		    rsp->link_fl_cnt, rsp->link_fl_tx, rsp->last_data_rate);
+
+	return 0;
+}
+
 int wcn36xx_smd_update_cfg(struct wcn36xx *wcn, u32 cfg_id, u32 value)
 {
 	struct wcn36xx_hal_update_cfg_req_msg msg_body, *body;
@@ -3319,6 +3338,7 @@ int wcn36xx_smd_rsp_process(struct rpmsg_device *rpdev,
 	case WCN36XX_HAL_DELETE_STA_CONTEXT_IND:
 	case WCN36XX_HAL_PRINT_REG_INFO_IND:
 	case WCN36XX_HAL_SCAN_OFFLOAD_IND:
+	case WCN36XX_HAL_LOST_LINK_PARAMETERS_IND:
 		msg_ind = kmalloc_flex(*msg_ind, msg, len, GFP_ATOMIC);
 		if (!msg_ind) {
 			wcn36xx_err("Run out of memory while handling SMD_EVENT (%d)\n",
@@ -3397,6 +3417,11 @@ static void wcn36xx_ind_smd_work(struct work_struct *work)
 			wcn36xx_smd_hw_scan_ind(wcn, hal_ind_msg->msg,
 						hal_ind_msg->msg_len);
 			break;
+		case WCN36XX_HAL_LOST_LINK_PARAMETERS_IND:
+			wcn36xx_smd_lost_link_parameters_ind(wcn,
+							     hal_ind_msg->msg,
+							     hal_ind_msg->msg_len);
+			break;
 		default:
 			wcn36xx_err("SMD_EVENT (%d) not supported\n",
 				    msg_header->msg_type);

---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261209-wcn36xx-lost-link-ind-4a229eea2a82

Best regards,
--  
Devon Openheim <devopenm@proton.me>

