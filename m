From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Fri, 25 Dec 2026 06:21:48 +0200
Subject: [PATCH v3 11/16] drm/bridge: tc358767: let the bridges set up the
 connector
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-drm-panel-orientation-v3-11-48775405e7c5@oss.qualcomm.com>
References: <20261225-drm-panel-orientation-v3-0-48775405e7c5@oss.qualcomm.com>
In-Reply-To: <20261225-drm-panel-orientation-v3-0-48775405e7c5@oss.qualcomm.com>
To: Andrzej Hajda <andrzej.hajda@intel.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Robert Foss <rfoss@kernel.org>, 
 Laurent Pinchart <Laurent.pinchart@ideasonboard.com>, 
 Jonas Karlman <jonas@kwiboo.se>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Luca Ceresoli <luca.ceresoli@bootlin.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Inki Dae <inki.dae@samsung.com>, Seung-Woo Kim <sw0312.kim@samsung.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Krzysztof Kozlowski <krzk@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>, Stefan Agner <stefan@agner.ch>, 
 Alison Wang <alison.wang@nxp.com>, Paul Kocialkowski <paulk@sys-base.io>, 
 Yannick Fertre <yannick.fertre@foss.st.com>, 
 Raphael Gallais-Pou <raphael.gallais-pou@foss.st.com>, 
 Philippe Cornu <philippe.cornu@foss.st.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Chen-Yu Tsai <wens@kernel.org>, Samuel Holland <samuel@sholland.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Mikko Perttunen <mperttunen@nvidia.com>, 
 Jonathan Hunter <jonathanh@nvidia.com>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Douglas Anderson <dianders@chromium.org>, Ondrej Jirman <megi@xff.cz>, 
 Javier Martinez Canillas <javierm@redhat.com>, 
 Igor Reznichenko <igor@reznichenko.net>, Michael Walle <mwalle@kernel.org>, 
 Dario Binacchi <dario.binacchi@amarulasolutions.com>, 
 Jagan Teki <jagan@edgeble.ai>, Jianhua Lu <lujianhua000@gmail.com>, 
 =?utf-8?q?Guido_G=C3=BCnther?= <agx@sigxcpu.org>, 
 Purism Kernel Team <kernel@puri.sm>, 
 Jagan Teki <jagan@amarulasolutions.com>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-stm32@st-md-mailman.stormreply.com, linux-sunxi@lists.linux.dev, 
 linux-tegra@vger.kernel.org, Romain TISSERAND <romain.tisserand@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1296;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=iT/OfkIGSoVoOEmowVuTZOyh3CrIVGkYYxplpoWqqKk=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrLe9kUkuiYz2T3e1cYL32U5sItVe/CM8gImaUe
 L3TPGiNv4eJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay3vZAAKCRCLPIo+Aiko
 1Rp2B/9fO2Sa8yrykEdklMT+zjFEAyRruamBpmb5nSakFQ1caHUfR6qxy48HZNXkgszIhywgIgY
 sYnp3qF4t2PRyw+meU6LRs6Tzxf45CRbjGS21hb0OeAhK9Ktx97jy/GEZ5zfe9Nl/n4lxyit2Im
 kDahvK3Jkn0ctRralJ6Y3kK8snyS8IRWh/1Ck+hyDzwweDO9NS2gnEjWVUqpoRPuAfVUrZw9Ixj
 b6kXjurfnO7FRVw/VnRwNXNbWwRA6eoeCJ1KYoOtmqcNSCLlzJoVQqMmLkaL9vaD71k9UApxa02
 pVMWr/TvG1IehDZuswZQHseS0QuyGemH4iHp1bSr71zjGd7R
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Without DRM_BRIDGE_ATTACH_NO_CONNECTOR the eDP bridge creates its own
connector. It is a connector for the bridge chain like any other, but
the next bridge is attached with the flag set, so the bridges behind
tc358767 never get to set it up. Call drm_bridge_chain_connector_init()
for it too.

The panel orientation needs this: the only thing setting it on this
connector is the workaround in the get_modes() of panel-edp and
panel-simple, which is going away.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/gpu/drm/bridge/tc358767.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/gpu/drm/bridge/tc358767.c b/drivers/gpu/drm/bridge/tc358767.c
index 3735e8db9e82..1e552ea6b5da 100644
--- a/drivers/gpu/drm/bridge/tc358767.c
+++ b/drivers/gpu/drm/bridge/tc358767.c
@@ -1860,6 +1860,13 @@ static int tc_edp_bridge_attach(struct drm_bridge *bridge,
 		DRM_BUS_FLAG_DE_HIGH |
 		DRM_BUS_FLAG_PIXDATA_DRIVE_NEGEDGE |
 		DRM_BUS_FLAG_SYNC_DRIVE_NEGEDGE;
+
+	ret = drm_bridge_chain_connector_init(tc->bridge.encoder, &tc->connector);
+	if (ret) {
+		drm_connector_cleanup(&tc->connector);
+		goto aux_unregister;
+	}
+
 	drm_connector_attach_encoder(&tc->connector, tc->bridge.encoder);
 
 	return 0;

-- 
2.47.3

