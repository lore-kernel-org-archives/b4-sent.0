From: Joshua Horne <hornejd@etsu.edu>
Date: Thu, 10 Dec 2026 05:02:47 -0500
Subject: [PATCH v2] drm/amd/pm: keep smu8 sclk level lookups within the
 table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-smu8-sclk-lookup-fix-v2-1-4e80d50c1116@etsu.edu>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNTQ6CMBCFr0Jm7Zi2/AiuvIdhoWUqFaSkQ4mGc
 HcLHsDl9/Le+xZg8pYYzskCnmbL1g0R1CEB3d6GB6FtIoMSqpBK5MivUCLrvsPeuS6MaOwbTZo
 boaqsKk8EcTp6ivF+e61/zOH+JD1tX1ujtTw5/9m9s9x6fxSzRIkki6jSlKWZvtDE4UhNgHpd1
 y+H8I9kyQAAAA==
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
In-Reply-To: <21994ba70a617f860fb373d348e559ab7b3a0dfd.camel@gmail.com>
References: <21994ba70a617f860fb373d348e559ab7b3a0dfd.camel@gmail.com>
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796896967; l=2590;
 i=hornejd@etsu.edu; s=20261109; h=from:subject:message-id;
 bh=OfqXx2vAjBapF8+1aP1skUfaUMXzDhH5ZG6E+CFbmN0=;
 b=8611WZjRtFnDBZJTwd6UwzjxFhYNHG/e9Sb/r8DgBFCXwNgRoC7hXdrOxoIhOqRcHR40H1Dr3
 UIgBAJzaHI2DJGymArQQGzW6nXxZkqs6N8fe3A70XdfGv4BpJQ5Zmfl
X-Developer-Key: i=hornejd@etsu.edu; a=ed25519;
 pk=HNOtiwerBbrJhfhzLHLxj3GDsUH9udRXflqnaI8sQmQ=
X-Endpoint-Received: by B4 Relay for hornejd@etsu.edu/20261109 with auth_id=1469
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

smu8_get_sclk_level() returns the table size for a minimum clock above
the highest level and -1 for a maximum clock below the lowest level,
and the callers send that to the SMU as the level index.

This happens each time DPM is started, at every driver load and resume:
smu8_program_bootup_state() looks up the boot engine clock from the
IntegratedSystemInfo table, which can be below the lowest graphics
level (200 MHz vs. 300 MHz on an A10-8700P), so
PPSMC_MSG_SetSclkSoftMax is sent with 0xffffffff. Applying the
performance level sends a valid limit right after, which hides it.

Select the nearest level instead.

Fixes: bdecc20a986b ("drm/amd/powerplay: add Carrizo dpm support")
Signed-off-by: Joshua Horne <hornejd@etsu.edu>
---
v1 was patch 1/5 of the smu8 overdrive series [1] and was then sent on
its own.

v1 was tested as part of that series on an A10-8700P (ASUS X555DA),
and v2 with v4 of the series. On that machine, after a resume, 6.18
sends SetSclkSoftMax with level 0xffffffff for the 200 MHz bootup
clock; with v2 it sends level 0.

I used an AI coding assistant (Claude Code) while working on this. It
found the bug, wrote the change and a draft of the changelog, and wrote
and ran the test scripts. I reviewed the change and the changelog, ran
the tests on my hardware, and I am responsible for the patch.

Changes in v2:
- Use clamp_t() instead of casting the table size for clamp() (Timur)
- Drop the comment that restated the clamp
- Drop the sentence on the display's minimum engine clock: DC already
  rounds it up to a table level (Timur)
- Say that the bootup lookup also runs at resume
- Link to v1: https://patch.msgid.link/20261205-smu8-sclk-lookup-fix-v1-1-e16f35ce434c@etsu.edu

[1] https://lore.kernel.org/amd-gfx/20261113-smu8-overdrive-v1-0-763f07bdfca9@etsu.edu/
---
 drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c b/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
index 5a3f697a37a2..5f0e79b32dfc 100644
--- a/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
+++ b/drivers/gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c
@@ -123,7 +123,7 @@ static uint32_t smu8_get_sclk_level(struct pp_hwmgr *hwmgr,
 	default:
 		break;
 	}
-	return i;
+	return clamp_t(int, i, 0, table->count - 1);
 }
 
 static uint32_t smu8_get_uvd_level(struct pp_hwmgr *hwmgr,

---
base-commit: 64181d5f84b51a3f80b7667ae468891de18a5eb9
change-id: 20261205-smu8-sclk-lookup-fix-f35f0294987e


