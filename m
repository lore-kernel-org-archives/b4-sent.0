From: Wenjie Qiao <wenjie.qiao@amlogic.com>
Subject: [PATCH 0/3] drm: meson: Add IVCS HDMI TX bridge support
Date: Wed, 23 Dec 2026 07:52:23 +0000
Message-Id: <20261223-ivcs-bridge-v1-0-fafd18e39de8@amlogic.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALd9K2sC/yXMyw5AMBCF4VeRWWtSI66vIhZag7FAOjQS8e6K5
 ZeT818g5JgE6ugCR56F1yUgiSOwU7eMpLgPBtSYJ4ipYm9FGcd9mCosCySrM6MzCI/N0cDnV2v
 a33KYmez+JuC+H1VSBzZvAAAA
X-Change-ID: 20261223-ivcs-bridge-92872ec05b05
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-amlogic@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, Wenjie Qiao <wenjie.qiao@amlogic.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798012348; l=2958;
 i=wenjie.qiao@amlogic.com; s=20261223; h=from:subject:message-id;
 bh=2kUqx1SgBFZmo9myKSK5K6KRwU99s1s+Dmaoa4PcjH8=;
 b=kh+jEVEYbTl64aYpOjkRwN02yEMOIavOFlUdCVRVoAPaE2aDOB4yr5GybSZxmqT4fJTc1zPUy
 1AY9OeNqM2dDZSZsbQUzw5pVrHR3oMa+rerCRCE7LiiR2cSOja6uuui
X-Developer-Key: i=wenjie.qiao@amlogic.com; a=ed25519;
 pk=cuwaEIAXbeUkQh9w+f/oJ9ZCei1JcBeA854qs492Ab0=
X-Endpoint-Received: by B4 Relay for wenjie.qiao@amlogic.com/20261223 with auth_id=1974
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the Amlogic IVCS HDMI 2.x transmitter found
on the T7C, S7D and A9 SoCs.

The IVCS HDMI TX block is split into two register regions:

 - TOP: interrupt handling and HPD signal management
 - CORE: DDC master, HDCP and infoframe engines

Pixel data is fed from the VENC block in 4:4:4 format, and the TMDS
output is driven by an external HDMI PHY. The HPD and DDC pins are
muxed through a pinctrl state named "default".

The driver is implemented as a DRM bridge and hooks into the DRM HDMI
bridge API. It provides:

 - HPD detection and EDID read through the hardware DDC master
 - TMDS character rate validation up to 600MHz, with SCDC scrambling
   enabled above 3.4GHz
 - AVI, SPD, Audio, Vendor and DRM infoframe generation
 - HDMI audio through the bridge audio API, supporting I2S up to
   8 channels and S/PDIF

Design notes:

 - The driver uses the DRM HDMI bridge API rather than a standalone
   HDMI helper, so it can be chained with the VENC and PHY bridges on
   the Amlogic display pipeline.
 - SCDC scrambling is enabled based on the TMDS character rate, with
   the threshold set at 3.4GHz as required by the HDMI 2.0 spec.
 - Infoframe handling is delegated to the DRM HDMI infoframe helpers;
   the driver only programs the hardware registers.
 - Audio is handled through the bridge audio API, keeping the ASoC
   integration out of the display driver.

Scope and follow-up work:

This series covers only the HDMI TX bridge core. PHY, clock integration
are not yet implemented and will be added incrementally once this base
lands, each step kept compilable and testable.

Follow-up:
- PHY: configure the external IVCS PHY via the generic PHY API or regmap;
  pass TMDS character rate and bpc through phy_configure(), handle reset
  and initial state restore in phy_power_on()/phy_power_off().
- CLK: enable TMDS, pixel and CTS clocks in order in atomic_enable() with
  rollback on failure, disable symmetrically in atomic_disable(), and make
  any cts_encp-style clock ready before vblank is enabled.

Signed-off-by: Wenjie Qiao <wenjie.qiao@amlogic.com>
---
Wenjie Qiao (3):
      drm/meson: add IVCS HDMI TX bridge support [1/3]
      arm64: dts: amlogic: add IVCS HDMI TX nodes on A9 [2/3]
      dt-bindings: display: add Amlogic IVCS HDMI TX [3/3]

 .../bindings/display/amlogic,ivcs-hdmi-tx.yaml     |   98 +
 arch/arm64/boot/dts/amlogic/amlogic-a9.dtsi        |   28 +
 drivers/gpu/drm/meson/Kconfig                      |   19 +
 drivers/gpu/drm/meson/Makefile                     |    1 +
 drivers/gpu/drm/meson/meson_ivcs_hdmi.c            | 2114 ++++++++++++++++++++
 drivers/gpu/drm/meson/meson_ivcs_hdmi.h            |  977 +++++++++
 6 files changed, 3237 insertions(+)
---
base-commit: 204d9a62039b78714199e4e77b03d07618af1f3e
change-id: 20261223-ivcs-bridge-92872ec05b05

Best regards,
--  
Wenjie Qiao <wenjie.qiao@amlogic.com>

