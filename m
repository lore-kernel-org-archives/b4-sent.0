From: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
Date: Thu, 10 Dec 2026 03:46:33 +0000
Subject: [PATCH] platform/x86/amd/pmf: Fix OOB STT read in SLIDER_OP_GET
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-amd-pmf-fix-stt-oob-v1-1-ab60a6838b26@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0Q5EMBCF4VeRuTaJNovlVcSF6mA2odIp2US8u
 +Lyy8n5DxDyTAJ1coCnnYXdEqHSBPqpW0ZCttGgM10orTLsZovrPODAf5QQ0DmDOdmPMVaV5be
 C+Fw9xfmpNu1r2cyP+nCn4Dwv20rgWncAAAA=
X-Change-ID: 20261210-amd-pmf-fix-stt-oob-5ed4bbd17789
To: Shyam Sundar S K <Shyam-sundar.S-k@amd.com>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, 
 Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796874401; l=3636;
 i=hejtmanek.jaroslav@gmail.com; s=20261210; h=from:subject:message-id;
 bh=4oBUG6O7rzx6K7+iq2f96MNGBokOHWwKaauEUTIowjc=;
 b=pJ/A9T5U8ywBAI/rlSM86KXlxxEIJL/A/h7Qq1fpxsW3sKcuFm+5/c5Rx9J0knb6IyRT2nk49
 Ynf6IBoU2rTBUbJsrHl3No+AdCxRSXac4QygqbN+BSi2z97PVwMV+W5
X-Developer-Key: i=hejtmanek.jaroslav@gmail.com; a=ed25519;
 pk=p5rgPvgeYNAAuw2frvX16o5zGFzK0FTdr5b0dpzabxs=
X-Endpoint-Received: by B4 Relay for hejtmanek.jaroslav@gmail.com/20261210 with auth_id=1819
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

amd_pmf_update_slider() passes (u32 *)&table->prop[src][idx]
.stt_skin_temp[] to amd_pmf_send_cmd() for GET_STT_LIMIT_APU
and GET_STT_LIMIT_HS2. But stt_skin_temp is u8[STT_TEMP_COUNT]
in the __packed struct apmf_sps_prop_granular, followed by
fan_id. The 4-byte write therefore spills into the neighbouring
HS2 entry and into fan_id, is misaligned, and stores the raw
Q8.8 firmware value where callers (debugfs current_power_limits)
expect degrees C. The SET side already converts the other way
with fixp_q88_fromint().

Fix by reading into a u32 temporary and converting back with a
new fixp_q88_toint() helper, the inverse of fixp_q88_fromint().
Only assign to the u8 fields on success, matching
amd_pmf_send_cmd(), which writes *data only on AMD_PMF_RESULT_OK
and returns a negative error otherwise.

Fixes: 4c71ae414474 ("platform/x86/amd/pmf: Add support SPS PMF feature")
Signed-off-by: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
---
 drivers/platform/x86/amd/pmf/pmf.h | 14 ++++++++++++++
 drivers/platform/x86/amd/pmf/sps.c | 14 ++++++++++----
 2 files changed, 24 insertions(+), 4 deletions(-)

diff --git a/drivers/platform/x86/amd/pmf/pmf.h b/drivers/platform/x86/amd/pmf/pmf.h
index 9f64ab833..31a24f138 100644
--- a/drivers/platform/x86/amd/pmf/pmf.h
+++ b/drivers/platform/x86/amd/pmf/pmf.h
@@ -1119,6 +1119,20 @@ static inline u32 fixp_q88_fromint(u32 val)
 	return val << 8;
 }
 
+/**
+ * fixp_q88_toint: Convert Q8.8 to integer
+ * @val: input value
+ *
+ * Converts a binary fixed point value where 8 bits are used for the
+ * integer part and 8 bits are used for the decimal back to an integer.
+ *
+ * Return: unsigned integer converted from Q8.8 format
+ */
+static inline u32 fixp_q88_toint(u32 val)
+{
+	return val >> 8;
+}
+
 /* Metrics layer */
 int amd_pmf_get_tbl_dram_addr(struct amd_pmf_dev *dev);
 
diff --git a/drivers/platform/x86/amd/pmf/sps.c b/drivers/platform/x86/amd/pmf/sps.c
index b0031afae..e11d23817 100644
--- a/drivers/platform/x86/amd/pmf/sps.c
+++ b/drivers/platform/x86/amd/pmf/sps.c
@@ -225,6 +225,8 @@ void amd_pmf_update_slider(struct amd_pmf_dev *dev, bool op, int idx,
 				 fixp_q88_fromint(config_store.prop[src][idx].stt_skin_temp[STT_TEMP_HS2]),
 				 NULL);
 	} else if (op == SLIDER_OP_GET) {
+		u32 val;
+
 		amd_pmf_send_cmd(dev, GET_SPL, GET_CMD, ARG_NONE, &table->prop[src][idx].spl);
 		amd_pmf_send_cmd(dev, GET_FPPT, GET_CMD, ARG_NONE, &table->prop[src][idx].fppt);
 		amd_pmf_send_cmd(dev, GET_SPPT, GET_CMD, ARG_NONE, &table->prop[src][idx].sppt);
@@ -232,10 +234,14 @@ void amd_pmf_update_slider(struct amd_pmf_dev *dev, bool op, int idx,
 				 &table->prop[src][idx].sppt_apu_only);
 		amd_pmf_send_cmd(dev, GET_STT_MIN_LIMIT, GET_CMD, ARG_NONE,
 				 &table->prop[src][idx].stt_min);
-		amd_pmf_send_cmd(dev, GET_STT_LIMIT_APU, GET_CMD, ARG_NONE,
-				 (u32 *)&table->prop[src][idx].stt_skin_temp[STT_TEMP_APU]);
-		amd_pmf_send_cmd(dev, GET_STT_LIMIT_HS2, GET_CMD, ARG_NONE,
-				 (u32 *)&table->prop[src][idx].stt_skin_temp[STT_TEMP_HS2]);
+		if (!amd_pmf_send_cmd(dev, GET_STT_LIMIT_APU, GET_CMD,
+				      ARG_NONE, &val))
+			table->prop[src][idx].stt_skin_temp[STT_TEMP_APU] =
+					fixp_q88_toint(val);
+		if (!amd_pmf_send_cmd(dev, GET_STT_LIMIT_HS2, GET_CMD,
+				      ARG_NONE, &val))
+			table->prop[src][idx].stt_skin_temp[STT_TEMP_HS2] =
+					fixp_q88_toint(val);
 	}
 }
 

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261210-amd-pmf-fix-stt-oob-5ed4bbd17789

Best regards,
--  
Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>

