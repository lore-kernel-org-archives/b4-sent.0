From: Joshua Horne <hornejd@etsu.edu>
Date: Sat, 05 Dec 2026 23:43:34 -0500
Subject: [PATCH] drm/amd/pm: keep smu8 sclk level lookups within the table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-smu8-sclk-lookup-fix-v1-1-e16f35ce434c@etsu.edu>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrB2IqVr1KqWLGid2qjWSaYog3
 t2oy+/B+1cQ8kwCTbKCpz8LuykiSxMw79fUE3IXDVrpMtOqQPmGCsWMA47ODWFGywvaW2GVrvO
 6uhPE6+wpzmf28bwsof2Q+R0t2LYdj90VIngAAAA=
X-Change-ID: 20261205-smu8-sclk-lookup-fix-f35f0294987e
To: Alex Deucher <alexander.deucher@amd.com>, 
 Kenneth Feng <kenneth.feng@amd.com>
Cc: =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 =?utf-8?q?Timur_Krist=C3=B3f?= <timur.kristof@gmail.com>, 
 Lijo Lazar <lijo.lazar@amd.com>, amd-gfx@lists.freedesktop.org, 
 dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Joshua Horne <hornejd@etsu.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796532217; l=2319;
 i=hornejd@etsu.edu; s=20261109; h=from:subject:message-id;
 bh=fpcp3WleczJVBc0UAu6XIa2ZYqEbG0W1wIlkFxrQe+w=;
 b=JpVAd93fO99e8iDzeyJZshHFomm6KGvzcxFzUI6U7sAceh3YLdo+FiyosnQOVtm/OfFl5whrb
 m+6xFvQzoGgCg1IWv/jfvDYLuyDZ+nuDdTYUGBGHZSWd3O63KWbTYww
X-Developer-Key: i=hornejd@etsu.edu; a=ed25519;
 pk=HNOtiwerBbrJhfhzLHLxj3GDsUH9udRXflqnaI8sQmQ=
X-Endpoint-Received: by B4 Relay for hornejd@etsu.edu/20261109 with auth_id=1469
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

smu8_get_sclk_level() returns the table size for a minimum clock above
the highest level and -1 for a maximum clock below the lowest level,
and the callers send that to the SMU as the level index.

This happens each time DPM is started, so at every driver load:
smu8_program_bootup_state() looks up the boot engine clock from the
IntegratedSystemInfo table, which is below the lowest graphics level on
at least some Carrizo VBIOS images (200 MHz vs. 300 MHz on an
A10-8700P), so PPSMC_MSG_SetSclkSoftMax is sent with 0xffffffff. A valid
limit is sent shortly after when the performance level is applied, so it
went unnoticed. The display's minimum engine clock is not taken from the
table either.

Select the nearest level instead.

Fixes: bdecc20a986b ("drm/amd/powerplay: add Carrizo dpm support")
Signed-off-by: Joshua Horne <hornejd@etsu.edu>
---
This was patch 1/5 of the smu8 overdrive series [1]. It fixes existing
code and does not depend on the rest, so I am sending it on its own,
unchanged.

It was tested as part of that series on an A10-8700P (ASUS X555DA),
not on its own.

I used an AI coding assistant (Claude Code) while working on this. It
found the bug, wrote the change and a draft of the changelog, and wrote
and ran the build checks and test scripts. I reviewed the change and the
changelog, ran the tests on my hardware, and I am responsible for the
patch.

[1] https://lore.kernel.org/amd-gfx/20261113-smu8-overdrive-v1-0-763f07bdfca9@etsu.edu/
---
 drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c b/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
index 5a3f697a37a2..8e64f2af019e 100644
--- a/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
+++ b/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
@@ -123,7 +123,9 @@ static uint32_t smu8_get_sclk_level(struct pp_hwmgr *hwmgr,
 	default:
 		break;
 	}
-	return i;
+
+	/* a clock outside of the table selects the nearest level */
+	return clamp(i, 0, (int)table->count - 1);
 }
 
 static uint32_t smu8_get_uvd_level(struct pp_hwmgr *hwmgr,

---
base-commit: 910fd45c4364d29810d0d10e848f8f7ef4e7b3ef
change-id: 20261205-smu8-sclk-lookup-fix-f35f0294987e

