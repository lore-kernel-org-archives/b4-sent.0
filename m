From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Mon, 21 Dec 2026 09:32:29 +0700
Subject: [PATCH v2] drm/tegra: Initialize the polling helper after the
 outputs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-tegra-drm-hpd-poll-order-v2-1-dae8f10d075f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/42NSwqDMBBArxJm7ZROFqKueo/iIp+JpqiRiUqLe
 PeivUCXDx7v7ZBZImdo1A7CW8wxTdAoXShwvZk6xuihUaDvuiRNNS7ciUEvI/azxzkNAybxLGh
 tWVlLrvKBoVAwC4f4vtLP9sd5tS92y9k7jT7mJcnnem90en9sNkJCbYOl2lTBhfrRjSYON5dGa
 I/j+AIplitk0gAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797820349; l=2869;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=oMoac8dz5jREQXq3Ic5Ven9IoRUiylfmDaOQMIi00Z4=;
 b=mC6i8k3vGxPit0KKhFCzSTAyLMeiIBAgD64rkkd2bFE31j5tssF4CWti5Byov7am6I3ZCwziD
 djyxXsDz2epCwcqiUQVfLB0J31cIIhfzM7TM2sM6DAetIrQF3/pumXK
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_kms_helper_poll_init() enables hotplug detection on the connectors
it finds, but the outputs only register theirs in host1x_device_init(),
which runs after it. Since commit 8e9c475060bf ("drm/bridge:
display-connector: don't autoenable HPD IRQ") the HPD interrupt is
requested disabled, so it is never enabled and a cable is never
detected.

The order dates from commit e2215321ff18 ("drm/tegra: Implement
race-free hotplug detection"). Initialize the polling helper once the
outputs are there and the initial state exists, and stop it first on
the error path.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Tested on the NVIDIA SHIELD Portable (Tegra114) on top of v7.4-rc7: the
HPD interrupt fires on plug and unplug, the EDID is read on plug and the
HDMI connector status follows without a forced detect. On linux-next it
is build tested only.

I wrote v1. For v2 the Claude AI assistant made the reorder asked for in
review, and ran the builds and the tests on the device.
---
Changes in v2:
- Initialize the polling helper after the initial state is created, not
  right after the outputs (Sashiko).
- Stop it at the hub label, before the hub cleanup.
- Reference the commit the order really dates from.
- Link to v1: https://patch.msgid.link/20261219-tegra-drm-hpd-poll-order-v1-1-2bfb19a8fcf9@gmail.com
---
 drivers/gpu/drm/tegra/drm.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/tegra/drm.c b/drivers/gpu/drm/tegra/drm.c
index 9fdb9e70eb0a..547a072c26e3 100644
--- a/drivers/gpu/drm/tegra/drm.c
+++ b/drivers/gpu/drm/tegra/drm.c
@@ -1184,8 +1184,6 @@ static int host1x_drm_probe(struct host1x_device *dev)
 	drm->mode_config.funcs = &tegra_drm_mode_config_funcs;
 	drm->mode_config.helper_private = &tegra_drm_mode_config_helpers;
 
-	drm_kms_helper_poll_init(drm);
-
 	err = host1x_device_init(dev);
 	if (err < 0)
 		goto poll;
@@ -1249,6 +1247,8 @@ static int host1x_drm_probe(struct host1x_device *dev)
 	if (err)
 		goto hub;
 
+	drm_kms_helper_poll_init(drm);
+
 	/*
 	 * Only take over from a potential firmware framebuffer if any CRTCs
 	 * have been registered. This must not be a fatal error because there
@@ -1279,6 +1279,8 @@ static int host1x_drm_probe(struct host1x_device *dev)
 	return 0;
 
 hub:
+	drm_kms_helper_poll_fini(drm);
+
 	if (tegra->hub)
 		tegra_display_hub_cleanup(tegra->hub);
 device:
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

