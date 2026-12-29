From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:57:39 +0200
Subject: [PATCH] wifi: iwlwifi: mld: check the IE sizes before building the
 sched scan probe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-19-v1-1-34a1a1aad155@akamai.com>
X-B4-Tracking: v=1; b=H4sIAEKuM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdQ0tds+Sk1OTEZBMzc4MUJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAEHtcJxoAAAA
X-Change-ID: 20261228-p-19-6cbecac4670d
To: Miri Korenblit <miriam.rachel.korenblit@intel.com>, 
 Yedidya Benshimol <yedidya.ben.shimol@intel.com>, 
 Anjaneyulu <pagadala.yesu.anjaneyulu@intel.com>, 
 Avraham Stern <avraham.stern@intel.com>, 
 Daniel Gabay <daniel.gabay@intel.com>
Cc: Emmanuel Grumbach <emmanuel.grumbach@intel.com>, 
 linux-wireless@vger.kernel.org, Arad Cohen <arcohen@akamai.com>, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549058; l=2311;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=f4jRbe4MGX6O1oELIUniQmmd5dPf5L6cWu2gEELu1Y0=;
 b=as0PQIQP+IuZCYxPg1eAJcsIr1N5MWtMYAPJbua04a+Oa2CARWFmQkqWxxE8I954/xTN1aNIj
 FFz4adKaLIeBVe1PRJbaUri3YuQfr+QP7D96hi099xW+yJTXt7EXrHX
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iwl_mld_sched_scan_start() builds the probe request template with
iwl_mld_scan_build_probe_req(), which copies the scan IEs into the
fixed size params.preq.buf on the stack, and only afterwards checks
with iwl_mld_scan_fits() that they fit. The IEs passed in by mac80211
include its own elements on top of the user supplied ones, which are
only limited to max_sched_scan_ie_len, so they can be larger than the
template and the copy then overflows preq.buf before -ENOBUFS is
returned.

Commit 4f155d262b31 ("wifi: iwlwifi: mvm: fix sched scan IE sizing")
fixed the same ordering in the mvm op-mode, but not in mld, which
has had it since it was added. The regular scan path in mld already
does the check first.

Build the probe request only after iwl_mld_scan_fits() has passed.
This also covers the net-detect configuration, which uses the same
function.

Found with an AI-assisted code review (Claude Code).
Compile-tested only (x86_64); not tested on hardware driven by iwlmld.

Fixes: d1e879ec600f ("wifi: iwlwifi: add iwlmld sub-driver")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
 drivers/net/wireless/intel/iwlwifi/mld/scan.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/intel/iwlwifi/mld/scan.c b/drivers/net/wireless/intel/iwlwifi/mld/scan.c
index 929a0bacfb8a..d0dd0621529d 100644
--- a/drivers/net/wireless/intel/iwlwifi/mld/scan.c
+++ b/drivers/net/wireless/intel/iwlwifi/mld/scan.c
@@ -1763,8 +1763,6 @@ int iwl_mld_sched_scan_start(struct iwl_mld *mld,
 	if (ret)
 		return ret;
 
-	iwl_mld_scan_build_probe_req(mld, vif, ies, &params);
-
 	ret = iwl_mld_sched_scan_handle_non_psc_channels(&params,
 							 &non_psc_included);
 	if (ret)
@@ -1775,6 +1773,8 @@ int iwl_mld_sched_scan_start(struct iwl_mld *mld,
 		goto out;
 	}
 
+	iwl_mld_scan_build_probe_req(mld, vif, ies, &params);
+
 	uid = iwl_mld_scan_build_cmd(mld, vif, &params, type,
 				     scan_iter_data.global_low_latency);
 	if (uid < 0) {

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-19-6cbecac4670d

Best regards,
--  
Shahak Morag <smorag@akamai.com>

