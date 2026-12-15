From: Joshua Horne <hornejd@etsu.edu>
Date: Tue, 15 Dec 2026 04:30:43 -0500
Subject: [PATCH v5 1/5] drm/amd/pm: check the smu8 clock divider lookups
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-smu8-overdrive-v5-1-e67f37990220@etsu.edu>
References: <20261215-smu8-overdrive-v5-0-e67f37990220@etsu.edu>
In-Reply-To: <20261215-smu8-overdrive-v5-0-e67f37990220@etsu.edu>
To: Alex Deucher <alexander.deucher@amd.com>, 
 Kenneth Feng <kenneth.feng@amd.com>
Cc: =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 =?utf-8?q?Timur_Krist=C3=B3f?= <timur.kristof@gmail.com>, 
 Lijo Lazar <lijo.lazar@amd.com>, Melissa Wen <mwen@igalia.com>, 
 amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Joshua Horne <hornejd@etsu.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797327123; l=4693;
 i=hornejd@etsu.edu; s=20261109; h=from:subject:message-id;
 bh=yKtnbw60seqnxW0S0GjIVD3MqFUhY6lVw9Q+dH8+z8Y=;
 b=z9JrHhKddlmm9CgxWMKYzmQqwJRFkG7tqdJJr8nFIXSed5ZtFT086hzZQei2lFbQ0Mc6trob8
 ffo2Oiaczf3ADwQEM43w7Y35x5lZxorM8JLUBEW2D/Y8fIeUXzUvl1X
X-Developer-Key: i=hornejd@etsu.edu; a=ed25519;
 pk=HNOtiwerBbrJhfhzLHLxj3GDsUH9udRXflqnaI8sQmQ=
X-Endpoint-Received: by B4 Relay for hornejd@etsu.edu/20261109 with auth_id=1469
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

smu8_upload_pptable_to_smu() looks up the PLL post divider of every
sclk, aclk, vclk, dclk and eclk level with
atomctrl_get_engine_pll_dividers_kong() and ignores the result. That
function writes the dividers only when the ComputeMemoryEnginePLL table
succeeds, so after a failed lookup the clock table sent to the SMU gets
the divider of the previous lookup, or uninitialized stack data for the
first one. A failing lookup has not been seen, and what the SMU does with
a wrong divider is not known.

Return the error instead, as ci_smumgr.c, fiji_smumgr.c and
tonga_smumgr.c do for their divider lookups. The lookups also cover the
unused entries of each table, at 0 MHz, and run again on every resume,
so a failing lookup now stops both driver load and resume. On an
A10-8700P all of them succeed.

Fixes: 9c0bad907413 ("drm/amd/powerplay: implement smc state upload for CZ")
Signed-off-by: Joshua Horne <hornejd@etsu.edu>
---
 .../gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c    | 35 ++++++++++++----------
 1 file changed, 20 insertions(+), 15 deletions(-)

diff --git a/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c b/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
index 5f0e79b32dfc..4fe4dd4ee007 100644
--- a/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
+++ b/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
@@ -442,9 +442,10 @@ static int smu8_upload_pptable_to_smu(struct pp_hwmgr *hwmgr)
 		clock_table->SclkBreakdownTable.ClkLevel[i].Frequency =
 			(i < vddc_table->count) ? vddc_table->entries[i].clk : 0;
 
-		atomctrl_get_engine_pll_dividers_kong(hwmgr,
-						      clock_table->SclkBreakdownTable.ClkLevel[i].Frequency,
-						      &dividers);
+		ret = atomctrl_get_engine_pll_dividers_kong(hwmgr,
+				clock_table->SclkBreakdownTable.ClkLevel[i].Frequency,
+				&dividers);
+		PP_ASSERT_WITH_CODE(!ret, "Fail to get clock dividers from VBIOS!", return ret;);
 
 		clock_table->SclkBreakdownTable.ClkLevel[i].DfsDid =
 			(uint8_t)dividers.pll_post_divider;
@@ -459,9 +460,10 @@ static int smu8_upload_pptable_to_smu(struct pp_hwmgr *hwmgr)
 		clock_table->AclkBreakdownTable.ClkLevel[i].Frequency =
 			(i < acp_table->count) ? acp_table->entries[i].acpclk : 0;
 
-		atomctrl_get_engine_pll_dividers_kong(hwmgr,
-						      clock_table->AclkBreakdownTable.ClkLevel[i].Frequency,
-						      &dividers);
+		ret = atomctrl_get_engine_pll_dividers_kong(hwmgr,
+				clock_table->AclkBreakdownTable.ClkLevel[i].Frequency,
+				&dividers);
+		PP_ASSERT_WITH_CODE(!ret, "Fail to get clock dividers from VBIOS!", return ret;);
 
 		clock_table->AclkBreakdownTable.ClkLevel[i].DfsDid =
 			(uint8_t)dividers.pll_post_divider;
@@ -473,9 +475,10 @@ static int smu8_upload_pptable_to_smu(struct pp_hwmgr *hwmgr)
 		clock_table->VclkBreakdownTable.ClkLevel[i].Frequency =
 			(i < uvd_table->count) ? uvd_table->entries[i].vclk : 0;
 
-		atomctrl_get_engine_pll_dividers_kong(hwmgr,
-						      clock_table->VclkBreakdownTable.ClkLevel[i].Frequency,
-						      &dividers);
+		ret = atomctrl_get_engine_pll_dividers_kong(hwmgr,
+				clock_table->VclkBreakdownTable.ClkLevel[i].Frequency,
+				&dividers);
+		PP_ASSERT_WITH_CODE(!ret, "Fail to get clock dividers from VBIOS!", return ret;);
 
 		clock_table->VclkBreakdownTable.ClkLevel[i].DfsDid =
 			(uint8_t)dividers.pll_post_divider;
@@ -485,9 +488,10 @@ static int smu8_upload_pptable_to_smu(struct pp_hwmgr *hwmgr)
 		clock_table->DclkBreakdownTable.ClkLevel[i].Frequency =
 			(i < uvd_table->count) ? uvd_table->entries[i].dclk : 0;
 
-		atomctrl_get_engine_pll_dividers_kong(hwmgr,
-						      clock_table->DclkBreakdownTable.ClkLevel[i].Frequency,
-						      &dividers);
+		ret = atomctrl_get_engine_pll_dividers_kong(hwmgr,
+				clock_table->DclkBreakdownTable.ClkLevel[i].Frequency,
+				&dividers);
+		PP_ASSERT_WITH_CODE(!ret, "Fail to get clock dividers from VBIOS!", return ret;);
 
 		clock_table->DclkBreakdownTable.ClkLevel[i].DfsDid =
 			(uint8_t)dividers.pll_post_divider;
@@ -499,9 +503,10 @@ static int smu8_upload_pptable_to_smu(struct pp_hwmgr *hwmgr)
 			(i < vce_table->count) ? vce_table->entries[i].ecclk : 0;
 
 
-		atomctrl_get_engine_pll_dividers_kong(hwmgr,
-						      clock_table->EclkBreakdownTable.ClkLevel[i].Frequency,
-						      &dividers);
+		ret = atomctrl_get_engine_pll_dividers_kong(hwmgr,
+				clock_table->EclkBreakdownTable.ClkLevel[i].Frequency,
+				&dividers);
+		PP_ASSERT_WITH_CODE(!ret, "Fail to get clock dividers from VBIOS!", return ret;);
 
 		clock_table->EclkBreakdownTable.ClkLevel[i].DfsDid =
 			(uint8_t)dividers.pll_post_divider;

-- 
2.56.1

