From: Joshua Horne <hornejd@etsu.edu>
Date: Tue, 15 Dec 2026 04:30:44 -0500
Subject: [PATCH v5 2/5] drm/amd/pm: keep smu8 sclk level lookups within the
 enabled levels
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-smu8-overdrive-v5-2-e67f37990220@etsu.edu>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797327124; l=2910;
 i=hornejd@etsu.edu; s=20261109; h=from:subject:message-id;
 bh=L+T/LiuSw+6NIpt2sQLzfRa4fsN3FUAX/QLvPh4qTVE=;
 b=69KEwCVTTvDWjXELSxV7o8Ya7edIt6qg96W9oZ1J5nDlmshF8YZDxMOHHHlg1KtmRLJLrsJXB
 OeEvhlLi9y0B/hjja4b3JvBFhC2uNLWfN8jeu2KqebKvxeWDP+w7yIk
X-Developer-Key: i=hornejd@etsu.edu; a=ed25519;
 pk=HNOtiwerBbrJhfhzLHLxj3GDsUH9udRXflqnaI8sQmQ=
X-Endpoint-Received: by B4 Relay for hornejd@etsu.edu/20261109 with auth_id=1469
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

smu8_get_sclk_level() turns a clock into the index of an sclk level for
the SMU. It searches the whole VBIOS dependency table, which can list
more levels than the SMU enables (PPSMC_MSG_GetMaxSclkLevel), so a clock
above the highest enabled level selects a level the SMU does not enable.

The clocks looked up stay within the enabled levels as long as those
keep their VBIOS clocks: DC rounds the display's minimum engine clock up
to one of the levels it gets from smu8_get_clock_by_type(), which
reports only the enabled ones. Overdrive support for smu8, which follows
in this series, can lower the enabled levels, and DCE 11.0 reads the
levels only once, when its resources are constructed. Search only the
enabled levels, so that the hidden levels never take part in a lookup.

This needs "drm/amd/pm: keep smu8 sclk level lookups within the table".

Signed-off-by: Joshua Horne <hornejd@etsu.edu>
---
 drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c | 19 ++++++++++++++++---
 1 file changed, 16 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c b/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
index 4fe4dd4ee007..0451988231fe 100644
--- a/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
+++ b/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
@@ -96,17 +96,30 @@ static uint32_t smu8_get_eclk_level(struct pp_hwmgr *hwmgr,
 	return i;
 }
 
+static uint32_t smu8_get_max_sclk_level(struct pp_hwmgr *hwmgr);
+
 static uint32_t smu8_get_sclk_level(struct pp_hwmgr *hwmgr,
 				uint32_t clock, uint32_t msg)
 {
 	int i = 0;
 	struct phm_clock_voltage_dependency_table *table =
 				hwmgr->dyn_state.vddc_dependency_on_sclk;
+	uint32_t count;
+
+	/*
+	 * Select only levels that the SMU enables, as the VBIOS table can list
+	 * more. If smu8_get_max_sclk_level() returns 0, which only an SMU reply
+	 * of 0xffffffff causes, use the whole table, as smu8_init_sclk_limit()
+	 * does.
+	 */
+	count = min(table->count, smu8_get_max_sclk_level(hwmgr));
+	if (!count)
+		count = table->count;
 
 	switch (msg) {
 	case PPSMC_MSG_SetSclkSoftMin:
 	case PPSMC_MSG_SetSclkHardMin:
-		for (i = 0; i < (int)table->count; i++) {
+		for (i = 0; i < (int)count; i++) {
 			if (clock <= table->entries[i].clk)
 				break;
 		}
@@ -114,7 +127,7 @@ static uint32_t smu8_get_sclk_level(struct pp_hwmgr *hwmgr,
 
 	case PPSMC_MSG_SetSclkSoftMax:
 	case PPSMC_MSG_SetSclkHardMax:
-		for (i = table->count - 1; i >= 0; i--) {
+		for (i = count - 1; i >= 0; i--) {
 			if (clock >= table->entries[i].clk)
 				break;
 		}
@@ -123,7 +136,7 @@ static uint32_t smu8_get_sclk_level(struct pp_hwmgr *hwmgr,
 	default:
 		break;
 	}
-	return clamp_t(int, i, 0, table->count - 1);
+	return clamp_t(int, i, 0, count - 1);
 }
 
 static uint32_t smu8_get_uvd_level(struct pp_hwmgr *hwmgr,

-- 
2.56.1

