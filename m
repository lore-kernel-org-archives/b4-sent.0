From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 08:37:28 +0000
Subject: [PATCH 6.1.y] wifi: iwlwifi: mvm: validate sta_id in BA window
 status notif
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-iwlwifi-61-v1-1-5b8aac2490fd@certik.com>
X-B4-Tracking: v=1; b=H4sIAEe2G2sC/0WNzQ6CMBCEX4Xs2SJbYg++ivHQn62sIcV0QTSEd
 7fVg8f5MvPNBkKZSeDcbJDpycJTKgEPDfjBphspDiWD7rRBjah4HVeOrAwq7G3oeh1O0Roog0e
 myK+v7AKmxfYN1x+Wxd3Jz1VUi84KKZdt8kNFQinM0zSqyo//A9j3D64rXk6gAAAA
X-Change-ID: 20261211-iwlwifi-61-13ad032d5fa6
To: stable@vger.kernel.org
Cc: Emmanuel Grumbach <emmanuel.grumbach@intel.com>, 
 Miri Korenblit <miriam.rachel.korenblit@intel.com>, 
 linux-wireless@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796978247; l=2260;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=Uu+Y03gpWPBtcjaOoTZRPLguEkq35Xkl3r46bIdzquc=;
 b=JG/FIm+wLebrjGu8iQ8fXzD9Ku9/U/kqKzPDL+dXmhwy/zz8Neag4UD9c2KB+IOjxNQ9F7GVK
 jfZhqBRtyAkAIk9O9P/Jyk7186oG4GlopNwcQ3l3vWajiAivEROxr9K
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Emmanuel Grumbach <emmanuel.grumbach@intel.com>

commit 6aa77efaea9efea92e3090c35ad348fd759a3cf3 upstream.
BA_WINDOW_STATUS_NOTIFICATION_ID extracts a 5-bit sta_id from the
firmware notification and uses it to index fw_id_to_mac_id[] without
bounds checking. Validate sta_id before array access to prevent
out-of-bounds indexing.

Assisted-by: GitHubCopilot:gpt-5.3-codex
Signed-off-by: Emmanuel Grumbach <emmanuel.grumbach@intel.com>
Link: https://patch.msgid.link/20260714141909.2e97f337f3cb.Ic3f0f404082ccdea13809a3c0b70e0f5417e1037@changeid
Signed-off-by: Miri Korenblit <miriam.rachel.korenblit@intel.com>
[ adapted to 6.1.y: use IWL_ERR_LIMIT without IWL_FW_CHECK ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.1.y has no IWL_FW_CHECK(), so the bound check logs with
IWL_ERR_LIMIT() and skips the entry, the same effect upstream has
without the firmware-error hook.

Tested on v6.1.194: x86_64 allmodconfig W=1 build, base vs patched,
no new warnings; the patched kernel boots under QEMU/KVM and loads
iwlwifi. There is no Intel Wi-Fi hardware in the guest, so the BA
window status path was not exercised.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/net/wireless/intel/iwlwifi/mvm/rx.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/net/wireless/intel/iwlwifi/mvm/rx.c b/drivers/net/wireless/intel/iwlwifi/mvm/rx.c
index eee98cebbb46..cccbb6396218 100644
--- a/drivers/net/wireless/intel/iwlwifi/mvm/rx.c
+++ b/drivers/net/wireless/intel/iwlwifi/mvm/rx.c
@@ -1057,6 +1057,12 @@ void iwl_mvm_window_status_notif(struct iwl_mvm *mvm,
 		/* get the station */
 		sta_id = (ratid & BA_WINDOW_STATUS_STA_ID_MSK)
 			 >> BA_WINDOW_STATUS_STA_ID_POS;
+		if (unlikely(sta_id >= mvm->fw->ucode_capa.num_stations)) {
+			IWL_ERR_LIMIT(mvm,
+				      "Invalid sta id (%d) in BA window status notification\n",
+				      sta_id);
+			continue;
+		}
 		sta = rcu_dereference(mvm->fw_id_to_mac_id[sta_id]);
 		if (IS_ERR_OR_NULL(sta))
 			continue;

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261211-iwlwifi-61-13ad032d5fa6

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

