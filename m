From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:14:30 +0200
Subject: [PATCH v2 05/10] drm/msm/hdmi: stop storing the connector in
 struct hdmi
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-drm-msm-bridge-connectors-v2-5-24c961ad07cc@oss.qualcomm.com>
References: <20261229-drm-msm-bridge-connectors-v2-0-24c961ad07cc@oss.qualcomm.com>
In-Reply-To: <20261229-drm-msm-bridge-connectors-v2-0-24c961ad07cc@oss.qualcomm.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Andrzej Hajda <andrzej.hajda@intel.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Robert Foss <rfoss@kernel.org>, 
 Laurent Pinchart <Laurent.pinchart@ideasonboard.com>, 
 Jonas Karlman <jonas@kwiboo.se>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Luca Ceresoli <luca.ceresoli@bootlin.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>
Cc: Phong LE <ple@baylibre.com>, Francesco Dolcini <francesco@dolcini.it>, 
 Russell King <linux@armlinux.org.uk>, 
 Douglas Anderson <dianders@chromium.org>, 
 Chun-Kuang Hu <chunkuang.hu@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Sandy Huang <hjc@rock-chips.com>, 
 =?utf-8?q?Heiko_St=C3=BCbner?= <heiko@sntech.de>, 
 Andy Yan <andyshrk@163.com>, linux-arm-msm@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, freedreno@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, platform-driver-x86@vger.kernel.org, 
 linux-rockchip@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=8450;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=vuRRi6Q5p1CAHnkA70eXv2JQxivz7s6KOgGRJl18MD8=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7bxneKovTnKDRffXPX23vP7WkXS1bs8bn0dqVMZZIRjn
 K5tOnupk9GYhYGRi0FWTJHFp6Blasym5LAPO6bWwwxiZQKZwsDFKQATudfD/t+h78Me0RDzKzaO
 nobTrXNO2YtlFwS8tT/mc8Rlbb76ohdqe0+EWhf8UZsVWVTGX924MPcl4yrRKbNfsohmdwWX3l7
 SoZDqf1O8acK8pc2yfeXffk3+ufTR4/DZ8fWzZXast/o98cuKWHamlBenz756LZb4mDuT15Tp29
 Fm9hnuyvZZXu92aatEx59qNJH7EWwR36MS+3fNO6EJ7cWaXRc4PAPqQ7+m+4hk8592ORBYEJ8RF
 /dXspvzruvmN90vqh/n2FUuKYy127rNT7j4K1eGwP393bfmfOKwPs4mn3xIalFCpKOEgH1Lu8C9
 orsLZzy9zvOp2Fm2NEB+V/Qq3X2fxG+9PubrIPL7hNZHAA==
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The HDMI driver stores the drm_connector in struct hdmi so that a few
call sites can check connector->display_info.is_hdmi, and so that the
hotplug work can pass a connector to drm_bridge_detect(). This couples
the HDMI block to a connector it does not own.

Pass the connector to msm_hdmi_audio_update() and the sink type to
msm_hdmi_set_mode(). The atomic bridge callbacks take the connector from
the atomic state, the audio and the HPD callbacks get it as an argument.

The hotplug work now calls msm_hdmi_bridge_detect() directly, which
ignores its connector argument anyway, and the connector becomes local
to msm_hdmi_modeset_init().

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/gpu/drm/msm/hdmi/hdmi.c        | 19 +++++++++----------
 drivers/gpu/drm/msm/hdmi/hdmi.h        |  5 ++---
 drivers/gpu/drm/msm/hdmi/hdmi_audio.c  |  8 ++++----
 drivers/gpu/drm/msm/hdmi/hdmi_bridge.c | 15 +++++++++------
 drivers/gpu/drm/msm/hdmi/hdmi_hpd.c    |  6 +++---
 5 files changed, 27 insertions(+), 26 deletions(-)

diff --git a/drivers/gpu/drm/msm/hdmi/hdmi.c b/drivers/gpu/drm/msm/hdmi/hdmi.c
index 6c41d064b440..03cff57efe1c 100644
--- a/drivers/gpu/drm/msm/hdmi/hdmi.c
+++ b/drivers/gpu/drm/msm/hdmi/hdmi.c
@@ -18,7 +18,7 @@
 #include "msm_kms.h"
 #include "hdmi.h"
 
-void msm_hdmi_set_mode(struct hdmi *hdmi, bool power_on)
+void msm_hdmi_set_mode(struct hdmi *hdmi, bool power_on, bool is_hdmi)
 {
 	u32 ctrl = 0;
 	unsigned long flags;
@@ -26,7 +26,7 @@ void msm_hdmi_set_mode(struct hdmi *hdmi, bool power_on)
 	spin_lock_irqsave(&hdmi->reg_lock, flags);
 	if (power_on) {
 		ctrl |= HDMI_CTRL_ENABLE;
-		if (!hdmi->connector->display_info.is_hdmi) {
+		if (!is_hdmi) {
 			ctrl |= HDMI_CTRL_HDMI;
 			hdmi_write(hdmi, REG_HDMI_CTRL, ctrl);
 			ctrl &= ~HDMI_CTRL_HDMI;
@@ -162,6 +162,7 @@ static int msm_hdmi_init(struct hdmi *hdmi)
 int msm_hdmi_modeset_init(struct hdmi *hdmi,
 		struct drm_device *dev, struct drm_encoder *encoder)
 {
+	struct drm_connector *connector = NULL;
 	int ret;
 
 	hdmi->dev = dev;
@@ -182,11 +183,11 @@ int msm_hdmi_modeset_init(struct hdmi *hdmi,
 		}
 	}
 
-	hdmi->connector = drm_bridge_connector_init(hdmi->dev, encoder);
-	if (IS_ERR(hdmi->connector)) {
-		ret = PTR_ERR(hdmi->connector);
+	connector = drm_bridge_connector_init(hdmi->dev, encoder);
+	if (IS_ERR(connector)) {
+		ret = PTR_ERR(connector);
 		DRM_DEV_ERROR(dev->dev, "failed to create HDMI connector: %d\n", ret);
-		hdmi->connector = NULL;
+		connector = NULL;
 		goto fail;
 	}
 
@@ -202,10 +203,8 @@ int msm_hdmi_modeset_init(struct hdmi *hdmi,
 	return 0;
 
 fail:
-	if (hdmi->connector) {
-		hdmi->connector->funcs->destroy(hdmi->connector);
-		hdmi->connector = NULL;
-	}
+	if (connector)
+		connector->funcs->destroy(connector);
 
 	return ret;
 }
diff --git a/drivers/gpu/drm/msm/hdmi/hdmi.h b/drivers/gpu/drm/msm/hdmi/hdmi.h
index 13eabd6dbec1..e0a93b36518d 100644
--- a/drivers/gpu/drm/msm/hdmi/hdmi.h
+++ b/drivers/gpu/drm/msm/hdmi/hdmi.h
@@ -59,7 +59,6 @@ struct hdmi {
 	struct device *phy_dev;
 
 	struct i2c_adapter *i2c;
-	struct drm_connector *connector;
 	struct drm_bridge *bridge;
 
 	struct drm_bridge *next_bridge;
@@ -100,7 +99,7 @@ struct hdmi_bridge {
 };
 #define to_hdmi_bridge(x) container_of(x, struct hdmi_bridge, base)
 
-void msm_hdmi_set_mode(struct hdmi *hdmi, bool power_on);
+void msm_hdmi_set_mode(struct hdmi *hdmi, bool power_on, bool is_hdmi);
 
 static inline void hdmi_write(struct hdmi *hdmi, u32 reg, u32 data)
 {
@@ -218,7 +217,7 @@ static inline int msm_hdmi_pll_8998_init(struct platform_device *pdev)
 struct hdmi_codec_daifmt;
 struct hdmi_codec_params;
 
-int msm_hdmi_audio_update(struct hdmi *hdmi);
+int msm_hdmi_audio_update(struct hdmi *hdmi, struct drm_connector *connector);
 int msm_hdmi_bridge_audio_prepare(struct drm_bridge *bridge,
 				  struct drm_connector *connector,
 				  struct hdmi_codec_daifmt *daifmt,
diff --git a/drivers/gpu/drm/msm/hdmi/hdmi_audio.c b/drivers/gpu/drm/msm/hdmi/hdmi_audio.c
index 249c167ab04d..973b91c2ac4d 100644
--- a/drivers/gpu/drm/msm/hdmi/hdmi_audio.c
+++ b/drivers/gpu/drm/msm/hdmi/hdmi_audio.c
@@ -13,13 +13,13 @@
 
 #include "hdmi.h"
 
-int msm_hdmi_audio_update(struct hdmi *hdmi)
+int msm_hdmi_audio_update(struct hdmi *hdmi, struct drm_connector *connector)
 {
 	struct hdmi_audio *audio = &hdmi->audio;
 	bool enabled = audio->enabled;
 	u32 acr_pkt_ctrl, vbi_pkt_ctrl, aud_pkt_ctrl, audio_config;
 
-	if (!hdmi->connector->display_info.is_hdmi)
+	if (!connector->display_info.is_hdmi)
 		return -EINVAL;
 
 	DBG("audio: enabled=%d, channels=%d, rate=%d",
@@ -159,7 +159,7 @@ int msm_hdmi_bridge_audio_prepare(struct drm_bridge *bridge,
 	hdmi->audio.channels = params->cea.channels;
 	hdmi->audio.enabled = true;
 
-	return msm_hdmi_audio_update(hdmi);
+	return msm_hdmi_audio_update(hdmi, connector);
 }
 
 void msm_hdmi_bridge_audio_shutdown(struct drm_bridge *bridge,
@@ -174,5 +174,5 @@ void msm_hdmi_bridge_audio_shutdown(struct drm_bridge *bridge,
 	hdmi->audio.channels = 2;
 	hdmi->audio.enabled = false;
 
-	msm_hdmi_audio_update(hdmi);
+	msm_hdmi_audio_update(hdmi, connector);
 }
diff --git a/drivers/gpu/drm/msm/hdmi/hdmi_bridge.c b/drivers/gpu/drm/msm/hdmi/hdmi_bridge.c
index 49587927e8a5..25367bf8702c 100644
--- a/drivers/gpu/drm/msm/hdmi/hdmi_bridge.c
+++ b/drivers/gpu/drm/msm/hdmi/hdmi_bridge.c
@@ -308,13 +308,13 @@ static void msm_hdmi_bridge_atomic_pre_enable(struct drm_bridge *bridge,
 	}
 
 	if (connector->display_info.is_hdmi)
-		msm_hdmi_audio_update(hdmi);
+		msm_hdmi_audio_update(hdmi, connector);
 
 	drm_atomic_helper_connector_hdmi_update_infoframes(connector, state);
 
 	msm_hdmi_phy_powerup(phy, hdmi->pixclock);
 
-	msm_hdmi_set_mode(hdmi, true);
+	msm_hdmi_set_mode(hdmi, true, connector->display_info.is_hdmi);
 
 	if (hdmi->hdcp_ctrl)
 		msm_hdmi_hdcp_on(hdmi->hdcp_ctrl);
@@ -326,6 +326,9 @@ static void msm_hdmi_bridge_atomic_post_disable(struct drm_bridge *bridge,
 	struct hdmi_bridge *hdmi_bridge = to_hdmi_bridge(bridge);
 	struct hdmi *hdmi = hdmi_bridge->hdmi;
 	struct hdmi_phy *phy = hdmi->phy;
+	struct drm_connector *connector;
+
+	connector = drm_atomic_get_old_connector_for_encoder(state, bridge->encoder);
 
 	if (hdmi->hdcp_ctrl)
 		msm_hdmi_hdcp_off(hdmi->hdcp_ctrl);
@@ -334,14 +337,14 @@ static void msm_hdmi_bridge_atomic_post_disable(struct drm_bridge *bridge,
 
 	/* Keep the HDMI enabled if the HPD is enabled */
 	mutex_lock(&hdmi->state_mutex);
-	msm_hdmi_set_mode(hdmi, hdmi->hpd_enabled);
+	msm_hdmi_set_mode(hdmi, hdmi->hpd_enabled, connector->display_info.is_hdmi);
 
 	msm_hdmi_phy_powerdown(phy);
 
 	if (hdmi->power_on) {
 		hdmi->power_on = false;
-		if (hdmi->connector->display_info.is_hdmi)
-			msm_hdmi_audio_update(hdmi);
+		if (connector->display_info.is_hdmi)
+			msm_hdmi_audio_update(hdmi, connector);
 		power_off(bridge);
 		msm_hdmi_phy_resource_disable(phy);
 	}
@@ -478,7 +481,7 @@ msm_hdmi_hotplug_work(struct work_struct *work)
 		container_of(work, struct hdmi_bridge, hpd_work);
 	struct drm_bridge *bridge = &hdmi_bridge->base;
 
-	drm_bridge_hpd_notify(bridge, drm_bridge_detect(bridge, hdmi_bridge->hdmi->connector));
+	drm_bridge_hpd_notify(bridge, msm_hdmi_bridge_detect(bridge, NULL));
 }
 
 /* initialize bridge */
diff --git a/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c b/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c
index c68a36f0b197..ddbb51af2805 100644
--- a/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c
+++ b/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c
@@ -78,9 +78,9 @@ void msm_hdmi_hpd_enable(struct drm_bridge *bridge,
 		return;
 
 	mutex_lock(&hdmi->state_mutex);
-	msm_hdmi_set_mode(hdmi, false);
+	msm_hdmi_set_mode(hdmi, false, connector->display_info.is_hdmi);
 	msm_hdmi_phy_reset(hdmi);
-	msm_hdmi_set_mode(hdmi, true);
+	msm_hdmi_set_mode(hdmi, true, connector->display_info.is_hdmi);
 
 	hdmi->hpd_enabled = true;
 	mutex_unlock(&hdmi->state_mutex);
@@ -117,7 +117,7 @@ void msm_hdmi_hpd_disable(struct drm_bridge *bridge,
 
 	mutex_lock(&hdmi->state_mutex);
 	hdmi->hpd_enabled = false;
-	msm_hdmi_set_mode(hdmi, hdmi->power_on);
+	msm_hdmi_set_mode(hdmi, hdmi->power_on, connector->display_info.is_hdmi);
 	mutex_unlock(&hdmi->state_mutex);
 
 	pm_runtime_put(dev);

-- 
2.47.3

