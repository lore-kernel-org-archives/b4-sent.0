From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Sat, 19 Dec 2026 16:19:24 +0700
Subject: [PATCH] drm/tegra: Initialize the polling helper after the outputs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-tegra-drm-hpd-poll-order-v1-1-2bfb19a8fcf9@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMwQqDMAwA0F8pORtYexDtr4wdTBM14mxJdQzEf
 x/bju/yTqhiKhWiO8HkpVXzBtH5xkGah20SVIboINxC64PvcZfJBmR74lwYS15XzMZiSNR2RD5
 1PAo0DorJqO9ffX/8XQ9aJO3fD67rA+waoPR8AAAA
X-Change-ID: 20261219-tegra-drm-hpd-poll-order-bb68bb1c8dfe
To: Thierry Reding <thierry.reding@kernel.org>, 
 Mikko Perttunen <mperttunen@nvidia.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 dri-devel@lists.freedesktop.org, linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797671964; l=2499;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=XLcib+vzv1a/McD4wLa7BGOu0i45KgnoP4T2Csa4AbY=;
 b=bOS9LWnBAZ82LN5NBozlmZeIxI00s7p7YowNqba0m2himtcY3QHwwwvFBEeGcIh/dr00ZHSsm
 UiCAnSSsKDoCDw+Xc2d6Bh0nOB1dxT605ti5yVVtuSTeLzhIVm89ai7
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_kms_helper_poll_init() enables hotplug detection on the connectors
it finds, but the outputs only register theirs in host1x_device_init(),
which runs after it. Since commit 8e9c475060bf ("drm/bridge:
display-connector: don't autoenable HPD IRQ") the HPD interrupt is
requested disabled, so it is never enabled and a cable is never
detected.

The order dates from commit a7303f773571 ("drm/tegra: Do not use
->load() and ->unload() callbacks"). Initialize the polling helper once
the outputs are there, and stop it before they go away on the error
path.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Tested on the NVIDIA SHIELD Portable (Tegra114) on top of v7.4-rc7: the
HPD interrupt now fires on plug and unplug and the HDMI connector status
follows without a forced detect. On linux-next it is build tested only.

I wrote the change. The Claude AI assistant tracked the cause down to the
init order, drafted this commit message and ran the builds and the tests
on the device.
---
 drivers/gpu/drm/tegra/drm.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/tegra/drm.c b/drivers/gpu/drm/tegra/drm.c
index 9fdb9e70eb0a..edb4197804e9 100644
--- a/drivers/gpu/drm/tegra/drm.c
+++ b/drivers/gpu/drm/tegra/drm.c
@@ -1184,12 +1184,12 @@ static int host1x_drm_probe(struct host1x_device *dev)
 	drm->mode_config.funcs = &tegra_drm_mode_config_funcs;
 	drm->mode_config.helper_private = &tegra_drm_mode_config_helpers;
 
-	drm_kms_helper_poll_init(drm);
-
 	err = host1x_device_init(dev);
 	if (err < 0)
 		goto poll;
 
+	drm_kms_helper_poll_init(drm);
+
 	/*
 	 * Now that all display controller have been initialized, the maximum
 	 * supported resolution is known and the bitmask for horizontal and
@@ -1282,6 +1282,8 @@ static int host1x_drm_probe(struct host1x_device *dev)
 	if (tegra->hub)
 		tegra_display_hub_cleanup(tegra->hub);
 device:
+	drm_kms_helper_poll_fini(drm);
+
 	if (tegra->domain) {
 		mutex_destroy(&tegra->mm_lock);
 		drm_mm_takedown(&tegra->mm);
@@ -1291,7 +1293,6 @@ static int host1x_drm_probe(struct host1x_device *dev)
 
 	host1x_device_exit(dev);
 poll:
-	drm_kms_helper_poll_fini(drm);
 	drm_mode_config_cleanup(drm);
 domain:
 	if (tegra->domain)

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261219-tegra-drm-hpd-poll-order-bb68bb1c8dfe

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

