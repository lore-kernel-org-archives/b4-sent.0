From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Subject: [PATCH v2 00/10] drm/msm: create the connectors from common code
Date: Tue, 29 Dec 2026 18:14:25 +0200
Message-Id: <20261229-drm-msm-bridge-connectors-v2-0-24c961ad07cc@oss.qualcomm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGHcM2sC/0WOwQ6CMBBEf8X07BpaCIon/8NwwHara2wLXSAaw
 r9b0Ohlk9mdnTeTYIyELI6bSUQciSn4JNR2I/St8VcEMkkLlalSKlWBiQ4cO7hEMumqg/eo+xA
 ZbF7JoihkbrAS6b+NaOm5Zp/rj+bhck/uJfDriNgNCdr/bTfiFPdaG41y2a7wbK/UD26I20fzA
 vI9RttohFFCBnl50DKzWCprToF51w3NQwfndmmIep7nN8Y7HOvwAAAA
X-Change-ID: 20261229-drm-msm-bridge-connectors-f39144413de9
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=6002;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=mRNJ6YhJSnQIIsV3JaFDLSsyl5nGebzdH/zATAjxPao=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7bxnZQduSK+Qcf/bZSRX2vy24/JkVXdvZ+T0fLC5Yz+S
 XKPAlw6GY1ZGBi5GGTFFFl8ClqmxmxKDvuwY2o9zCBWJpApDFycAjARmyvs/5MdHC8n8JU9n/Jk
 zuxNX2p3TlUJbTi55eTa254MHx7M3LjbXTJpRuzbBX1b11/MqL6yRKJtufbpLcWuVyU4E9jSDQO
 v8s7K1a6/fPDCca0riROjj2uEt5YlZIaze/Dvn/JdpCWpKuICg/JzBb9+nj8mQRUf1Osey7FliP
 LmcV6WEqli7/DxvLo4xnN/G/P9rnWzNBZ/4PyReaDvY0/S34izzM01+7++vGalG522L4JxXtP93
 CPWZ+crJTssXvm/dvk6sVa2xIs7vp+84/5rxocVbm03vzaI67Ts7f3dERklHpp71WmW5GNJSeYu
 ptS5idxGzuqi82+UxU/Z6hBYOfuE/fPeZZzReytMFd3LAA==
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Connector creation in drm/msm is open-coded in each backend (DPU, MDP5,
MDP4) and in each display sub-block (DSI, DP, HDMI). The DP and HDMI
blocks also store the drm_connector they created and look at it later,
coupling each of them to a connector it does not own. This is in the way
of DP MST, where the main DP connector created by drm_bridge_connector
has to go and only the per-stream connectors are kept.

Move the connector creation into common code. The backends only create
the encoders, the sub-blocks only attach their bridge chains, and
msm_kms_init_connectors() creates a bridge connector for each encoder
with a bridge chain. The HDMI and DP blocks stop storing the connector
and take it from the atomic state or from the callback arguments. The
DP subconnector property is attached by drm_bridge_connector_init() to
any DisplayPort bridge connector instead of being open-coded in msm.

These patches were part of v1 of the "drm/msm: introduce the struct
msm_display interface" series [1]. They don't need that interface, so
they are now sent as a separate series, keeping the revision number.

The DP patches follow the stream helpers that the DP MST preparation
added to msm-next. The MST series itself needs a small update on top of
this one, see the notes in "drm/msm/dp: stop storing the connector in
struct msm_dp".

The series is based on msm-next merged with drm-misc-next, so that the
drm_bridge patch also covers the HPD callbacks of the bridges pending in
drm-misc-next.

[1] https://lore.kernel.org/r/20260722-drm-msm-display-interface-v1-0-368c10fe62fd@oss.qualcomm.com

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
Changes in v2:
- Split from the "drm/msm: introduce the struct msm_display interface"
  series and moved before the interface patches
- Rebased onto msm-next, reworked the DP connector patches for the
  stream helpers added by the MST preparation
- Pass the connector to the DP enable and post_disable helpers
- Skip encoders without a bridge chain when creating the bridge
  connectors (Sashiko)
- HDMI: pass the connector to msm_hdmi_audio_update() and the sink type
  to msm_hdmi_set_mode() instead of caching is_hdmi in .hpd_notify,
  which missed forced connectors (Sashiko), renamed the patch
- Pass the connector to the bridge .hpd_enable and .hpd_disable
  callbacks, so that the HDMI HPD code gets the sink type from it
- Moved the drm_bridge patches to the beginning of the series
- Based on msm-next merged with drm-misc-next
- Call drm_edid_connector_add_modes() from the DP .get_modes callback
  instead of msm_dp_display_get_modes()
- Link to v1: https://patch.msgid.link/20260722-drm-msm-display-interface-v1-0-368c10fe62fd@oss.qualcomm.com

---
Dmitry Baryshkov (10):
      drm/bridge: pass the connector to the HPD enable and disable callbacks
      drm/bridge-connector: attach the DP subconnector property
      drm/msm/dp: drop the always-true yuv_supported argument
      drm/msm: create the display connectors from common code
      drm/msm/hdmi: stop storing the connector in struct hdmi
      drm/msm/dp: drop redundant panel->connector
      drm/msm/dp: use drm_display_info in mode_valid callbacks
      drm/msm/dp: guard subconnector setup on the connector type
      drm/msm/dp: stop storing the connector in struct msm_dp
      drm/msm: create the bridge connectors from common code

 drivers/gpu/drm/bridge/analogix/anx7625.c          |   4 +-
 .../gpu/drm/bridge/cadence/cdns-mhdp8546-core.c    |  19 ++-
 drivers/gpu/drm/bridge/chrontel-ch7033.c           |   6 +-
 drivers/gpu/drm/bridge/display-connector.c         |   5 +-
 drivers/gpu/drm/bridge/ite-it66121.c               |   4 +-
 drivers/gpu/drm/bridge/lontium-lt8912b.c           |   5 +-
 drivers/gpu/drm/bridge/lontium-lt9611.c            |   2 +-
 drivers/gpu/drm/bridge/synopsys/dw-hdmi-qp.c       |   6 +-
 drivers/gpu/drm/bridge/tda998x_drv.c               |   4 +-
 drivers/gpu/drm/bridge/ti-sn65dsi86.c              |   4 +-
 drivers/gpu/drm/bridge/ti-tfp410.c                 |   6 +-
 drivers/gpu/drm/bridge/ti-tpd12s015.c              |   4 +-
 drivers/gpu/drm/display/drm_bridge_connector.c     |   8 +-
 drivers/gpu/drm/drm_bridge.c                       |  10 +-
 drivers/gpu/drm/mediatek/mtk_hdmi_v2.c             |   4 +-
 drivers/gpu/drm/msm/disp/dpu1/dpu_kms.c            |  36 +----
 drivers/gpu/drm/msm/disp/mdp4/mdp4_kms.c           |  25 +--
 drivers/gpu/drm/msm/disp/mdp5/mdp5_kms.c           |   9 +-
 drivers/gpu/drm/msm/dp/dp_display.c                | 171 ++++++++++++---------
 drivers/gpu/drm/msm/dp/dp_display.h                |  11 +-
 drivers/gpu/drm/msm/dp/dp_drm.c                    |  30 +---
 drivers/gpu/drm/msm/dp/dp_drm.h                    |  11 +-
 drivers/gpu/drm/msm/dp/dp_panel.c                  |   9 +-
 drivers/gpu/drm/msm/dp/dp_panel.h                  |   6 +-
 drivers/gpu/drm/msm/dsi/dsi.c                      |   6 +-
 drivers/gpu/drm/msm/dsi/dsi.h                      |   4 +-
 drivers/gpu/drm/msm/dsi/dsi_manager.c              |  13 +-
 drivers/gpu/drm/msm/hdmi/hdmi.c                    |  27 +---
 drivers/gpu/drm/msm/hdmi/hdmi.h                    |  11 +-
 drivers/gpu/drm/msm/hdmi/hdmi_audio.c              |   8 +-
 drivers/gpu/drm/msm/hdmi/hdmi_bridge.c             |  15 +-
 drivers/gpu/drm/msm/hdmi/hdmi_hpd.c                |  12 +-
 drivers/gpu/drm/msm/msm_drv.h                      |   5 +-
 drivers/gpu/drm/msm/msm_kms.c                      |  88 +++++++++++
 drivers/gpu/drm/msm/msm_kms.h                      |   3 +
 drivers/platform/arm64/acer-aspire1-ec.c           |   2 +-
 include/drm/drm_bridge.h                           |  13 +-
 37 files changed, 330 insertions(+), 276 deletions(-)
---
base-commit: 4a0685389856f58d1c046ba2b81d60054d1aa567
change-id: 20261229-drm-msm-bridge-connectors-f39144413de9

Best regards,
--  
With best wishes
Dmitry

