From: Suyuan Wang <shyckless@gmail.com>
Date: Sat, 12 Dec 2026 10:58:02 +0000
Subject: [PATCH] drm/tegra: output: Enable HPD interrupt only after CEC
 setup succeeded
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-tegra-output-v1-1-9d460925d7b1@gmail.com>
X-B4-Tracking: v=1; b=H4sIALkoHWsC/yXMOw6AIBAA0auYrSUBVAqvYiwUFl0LNHyMieHuo
 pavmLkhoCcM0Fc3eDwp0O4KRF2BXie3ICNTDJJLJaSQLOLiJ7aneKTIbKu7RhvOrVFQksOjpev
 bDePvkOYNdXwfkPMDF+2dpnAAAAA=
X-Change-ID: 20261212-tegra-output-f4c53cd00fd6
To: airlied@gmail.com, tzimmermann@suse.de, mripard@kernel.org, 
 maarten.lankhorst@linux.intel.com, thierry.reding@kernel.org, 
 jonathanh@nvidia.com, mperttunen@nvidia.com, simona@ffwll.ch
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 linux-tegra@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797073082; l=2163;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=Vx3ls4UmUpVgHYO9dmlT+v7NTGX+Dzb2owAqbBDiAQU=;
 b=BMLR1mtNdXfv7cP7DspC9LXqUJ2T1D2Wl3zyHllkV3y9Y/Uo+FzKhccV/x55LiZMK6B6w8qQZ
 FbXXWMsnq8VBe51hkLU61qss4sm8RUoEZ80RbGvyUguEuOgY9OEz94+
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

tegra_output_init() enables the hotplug interrupt first and then
registers the CEC notifier for HDMI outputs:

	if (output->hpd_gpio)
		enable_irq(output->hpd_irq);
	...
		output->cec = cec_notifier_conn_register(output->dev, NULL,
							 &conn_info);
		if (!output->cec)
			return -ENOMEM;

If the CEC notifier can't be registered, the function fails but leaves
the interrupt enabled. The callers (hdmi, sor) just return the error and
don't call tegra_output_exit(), so the enable_irq() is never balanced.
The hotplug handler can then run although the init failed, and the next
bind does a second enable_irq() on an already enabled interrupt.

Enable the interrupt only after the CEC notifier has been registered.

Found with a static analysis tool and checked by hand.

Fixes: 004e822a6faa ("drm/tegra: Use cec_notifier_conn_(un)register()")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on arm64 (W=1). I don't have the hardware.
---
 drivers/gpu/drm/tegra/output.c | 14 +++++++-------
 1 file changed, 7 insertions(+), 7 deletions(-)

diff --git a/drivers/gpu/drm/tegra/output.c b/drivers/gpu/drm/tegra/output.c
index eebf0ec0eea0..450a222a63e6 100644
--- a/drivers/gpu/drm/tegra/output.c
+++ b/drivers/gpu/drm/tegra/output.c
@@ -225,13 +225,6 @@ int tegra_output_init(struct drm_device *drm, struct tegra_output *output)
 {
 	int connector_type;
 
-	/*
-	 * The connector is now registered and ready to receive hotplug events
-	 * so the hotplug interrupt can be enabled.
-	 */
-	if (output->hpd_gpio)
-		enable_irq(output->hpd_irq);
-
 	connector_type = output->connector.connector_type;
 	/*
 	 * Create a CEC notifier for HDMI connector.
@@ -247,6 +240,13 @@ int tegra_output_init(struct drm_device *drm, struct tegra_output *output)
 			return -ENOMEM;
 	}
 
+	/*
+	 * The connector is now registered and ready to receive hotplug events
+	 * so the hotplug interrupt can be enabled.
+	 */
+	if (output->hpd_gpio)
+		enable_irq(output->hpd_irq);
+
 	return 0;
 }
 



