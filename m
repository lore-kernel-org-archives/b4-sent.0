From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Wed, 16 Dec 2026 11:13:07 +0300
Subject: [PATCH] drm/amd/display: Don't destroy a NULL delayed_hpd_wq in
 amdgpu_dm_fini()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261216-dm-fini-hpd-wq-v1-1-f81714843530@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqAIBAF0KsMf91AGrTwKtHCcqxZZKVQQXj3o
 HeA96JIVilw9CLLpUX3BEemIcyrT4uwBjiCbW1vrOk5bBw1Ka9H4PtkMdF3k7dtJxEN4cgS9fn
 DYaz1A9rKR8xgAAAA
X-Change-ID: 20261216-dm-fini-hpd-wq-e1fa3ba203ef
To: Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Rodrigo Siqueira <siqueira@igalia.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: =?utf-8?q?Timur_Krist=C3=B3f?= <timur.kristof@gmail.com>, 
 amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797408788; l=2443;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=pDDGCLKvCt+HxUuqjum9X1SVEMu6/u/X+XDAchd2dNs=;
 b=9ZY3Sc/9+foqllaKLAO+MP/Zo4wcgCScAm4m3OfUSo9VOIAncifUkN19ndQSHzQCkhrEwtCFh
 e7bWubz+OjlD3CSLDUKRVpfdaZrqeUUic9o81z+TJfsQuJWIwSOUck1
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On ASICs with DMUB outbox support, amdgpu_dm_init() allocates
adev->dm.dmub_notify and creates adev->dm.delayed_hpd_wq late in init.
If a step after dc_create() fails before the workqueue exists (e.g.
dm_dmub_hw_init(), or creating the hpd_rx workqueue or delayed_hpd_wq
itself), the error path calls amdgpu_dm_fini() with delayed_hpd_wq
still NULL.

amdgpu_dm_fini() guards the teardown with dc_enable_dmub_notifications(),
the same capability check as in init, not a check that the workqueue
exists, so it calls destroy_workqueue(NULL) and oopses.

Check the pointer instead, as amdgpu_dm_fini() already does for
vblank_control_workqueue and hdmi_frl_status_polling_wq. kfree()
accepts NULL, so dmub_notify needs no check.

Fixes: e27c41d5b068 ("drm/amd/display: Support for DMUB HPD interrupt handling")
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
Not runtime-tested: it needs a probe failure (e.g. with failslab), which
I could not inject on my only machine. Build-tested with W=1; the
amdgpu_dm KUnit suite still passes, but no test reaches amdgpu_dm_fini().

Timur, with "drm/amd/display: Always create delayed HPD work queue"
(dropped for now) the old check would also leak the queue on ASICs
without outbox support; the pointer check covers that too.

An AI coding assistant helped analyse the code, test and draft this
patch.
---
 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
index 83eb5a7a15c6..9de21cabac23 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
@@ -1031,9 +1031,9 @@ static void amdgpu_dm_fini(struct amdgpu_device *adev)
 	if (adev->dm.dc) {
 		dc_deinit_callbacks(adev->dm.dc);
 		dc_dmub_srv_destroy(&adev->dm.dc->ctx->dmub_srv);
-		if (dc_enable_dmub_notifications(adev->dm.dc)) {
-			kfree(adev->dm.dmub_notify);
-			adev->dm.dmub_notify = NULL;
+		kfree(adev->dm.dmub_notify);
+		adev->dm.dmub_notify = NULL;
+		if (adev->dm.delayed_hpd_wq) {
 			destroy_workqueue(adev->dm.delayed_hpd_wq);
 			adev->dm.delayed_hpd_wq = NULL;
 		}

---
base-commit: e7b61e848adbfe70a19a9505852d853cd9c8ffde
change-id: 20261216-dm-fini-hpd-wq-e1fa3ba203ef

Best regards,
-- 
Eren Özen <erenozen@protonmail.com>

