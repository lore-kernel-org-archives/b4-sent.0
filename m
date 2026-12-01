From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Subject: [PATCH v6 00/13] phy/drm: amlogic: Extract Meson HDMI TX PHY into
 a dedicated driver
Date: Tue, 01 Dec 2026 21:12:48 +0100
Message-Id: <20261201-meson-drm-create-hdmitx-phy-v6-0-5ccdf57a6cf5@aliel.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEAqD2sC/4XQy2rDMBCF4VcJWldFd0tZ9T1KF7qMapXYDpJrE
 oLfvXJKQXjhLg8M3w/zQAVygoLOpwfKsKSSprEO9XJCvrfjJ+AU6kaMMEUplXiAMo045AH7DHY
 G3IchzTd87e9YWC+IVVIEYlAVrhliuj3194/fXb7dF/h5I7eLPpV5yvdnfqHb3V+pOywtFBNsg
 FhvOOWa+jd7SXB5jRltoYU1FCPHFNsoHhRjwThHuh3FW4oeU7xSUUfR0U5r0qkdJVqKH1OiUjw
 6I6KUXHi7o2RL/fMrWSmtveDgjBRKN9S6rj8bs0wvAwIAAA==
X-Change-ID: 20261115-meson-drm-create-hdmitx-phy-4ac40a654d09
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Vinod Koul <vkoul@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-phy@lists.infradead.org, dri-devel@lists.freedesktop.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>, linux-pm@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=7961;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=MBSeT41XEYOdsfcRgY8Mn4NgXpUP5B2na/GikIP6az8=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQza/VoSY1adYgbV9a17Le000+P1dTExlT6rfb9nl6asuv
 Wnju17UUcrCIMbFICumyNI/1/LEu8tHz3zdo54CM4eVCWQIAxenANzkFEaGLeGpf6pbls3j4Zjf
 6qSx42XjK529tVrFsS6iT/9bRRypYvgfYrRu1/4JDSWThZTCGLg2hRls2ZpRv+TgH9vIfW1ebhM
 YAA==
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series moves the Amlogic Meson HDMI TX PHY handling (covering GXBB,
GXL, GXM, and G12A SoCs) out of the meson_dw_hdmi DRM driver and into a
dedicated generic PHY driver.

Until now, meson_dw_hdmi directly manipulated the HHI system controller
registers (HHI_HDMI_PHY_CNTL0..5) to configure analog parameters, toggle
resets, and manage power states, as well as manually ungating HDMI
clocks and power domains already described in the DT.

By extracting this logic into a standalone PHY driver under
drivers/phy/amlogic/:
- Hardware representation in the DT is cleaner, modeling the HDMI TX PHY
  as a child node of the HHI syscon referenced via standard "phys"
  properties.
- The DRM bridge driver relies on the standard generic PHY API
  (phy_init, phy_configure, phy_power_on/off, phy_exit) rather than
  touching syscon registers directly.
- Legacy DTs lacking the "phys" property remain supported via a
  temporary fallback helper (meson_hdmi_phy_create_legacy) to preserve
  backward compatibility to be removed on next phase of component
  removal.

Overview of the series:
- Patches 1-2: Fix compatible matching in meson-gx-hhi-sysctrl bindings,
  add SoC-specific compatibles in the DT schema, and allow the "#phy-cells"
  property under the HHI syscon.
- Patch 3: Add a driver matching SoC-specific HHI system controller,
  make it the phy provider, and creating auxiliary device for the phy
  driver to register.
- Patch 4: Rename the Meson8 HDMI TX PHY driver to be more SoC generic.
- Patch 5: Add GXBB, GXL, GXM and G12A SoCs to the Meson HDMI TX PHY
  driver, implementing the HDMI PHY configuration ops, along with the
  temporary legacy creation helper.
- Patch 6: Document the optional "phys" and properties in the
  amlogic,meson-dw-hdmi binding.
- Patch 7: Make meson-ee-pwrc power up the domain memories when the
  domain is already on at probe time, as this is a prerequisite for
  dropping the explicit write from meson_dw_hdmi.
- Patches 8-9: Clean up manual HHI clock/power-domain writes in
  meson_dw_hdmi (relying on runtime PM instead) and convert the driver
  to use the generic PHY framework.
- Patches 10-13: Add the "#phy-cells" property to the sysctrl node and
  wire up the "phys" phandle for G12, GXBB, and GXL Device Trees.

Tested on:
- Khadas VIM1 (GXL)
- dtbs_check and dt_binding_check run cleanly with no new warnings.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
Changes in v6:
After Rob's feedback:
- Remove Patch 2: Meson gx phy now exposed from hhi sysctrl.
- Patch 2: Add phy-cells to the DT binding.
- Add Patch 3: Add a driver for the hhi sysctrl as phy provider.
- Patch 5: Add a path to register the driver as auxiliary device.
- Patch 10-13: Add phy-cells as SoC-specific hhi sysctrl.
- Link to v5: https://patch.msgid.link/20261127-meson-drm-create-hdmitx-phy-v5-0-88c43eb95468@aliel.fr

Changes in v5:
- Add Patch 4: Rename Meson8 HDMI TX driver to prepare other SoCs
               integration. Martin's review.
- Patch 5: Adapt the GXBB, GXL, GXM and G12A SoCs code to Patch 4.
- Link to v4: https://patch.msgid.link/20261123-meson-drm-create-hdmitx-phy-v4-0-3fb94f5534ca@aliel.fr

Changes in v4:
- Patch 2: Change commit title. Sashiko and Neil review.
- Patch 4: Change the phy min_rate to 15.9 MHz mathematical limit.
           Thanks to Sashiko's review.
- Patch 8: Drop introduced double free with phy_destroy.
           Add missing device_link_remove()
           Change the device_link order and use prepare/complete in the
           VPU drv for drm_mode_config_helper. Sashiko's review.
- Link to v3: https://patch.msgid.link/20261121-meson-drm-create-hdmitx-phy-v3-0-f8f471788076@aliel.fr

Changes in v3:
- Patch 6: reuse meson_ee_pwrc_mem_power_up() in meson_ee_pwrc_on()
  function.
- Patch 8: revert the code to v1 and add a device link to solve
  suspend/resume order in dpm_list.
- Link to v2: https://patch.msgid.link/20261120-meson-drm-create-hdmitx-phy-v2-0-93d622d9bb07@aliel.fr

Changes in v2:
- Patches 5,9-11: Remove unecessary "phy-names" for uniq phy.
                  Thanks to Neil's feedback.
- Add Patch 6: Power up the memories when the domain is already on.
               From Sashiko's feedback.
- Patch 4: Add a 600MHz max_rate and a 25Mhz min_rate check and
           exclude PHY_HDMI_MODE_FRL for phy_validate. Thx Sashiko.
- Patch 8: Move phy_init in dw_hdmi_phy_init and phy_exit
           in dw_hdmi_phy_disable. From Sashiko review.
- Link to v1: https://patch.msgid.link/20261117-meson-drm-create-hdmitx-phy-v1-0-9e0ac931381c@aliel.fr

To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Neil Armstrong <neil.armstrong@linaro.org>
To: Kevin Hilman <khilman@baylibre.com>
To: Jerome Brunet <jbrunet@baylibre.com>
To: Martin Blumenstingl <martin.blumenstingl@googlemail.com>
To: Vinod Koul <vkoul@kernel.org>
To: Manivannan Sadhasivam <mani@kernel.org>
To: Ronald Claveau <linux-kernel-dev@aliel.fr>
To: David Airlie <airlied@gmail.com>
To: Simona Vetter <simona@ffwll.ch>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>
To: Maxime Ripard <mripard@kernel.org>
To: Thomas Zimmermann <tzimmermann@suse.de>
To: Ulf Hansson <ulfh@kernel.org>
Cc: devicetree@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-amlogic@lists.infradead.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-phy@lists.infradead.org
Cc: dri-devel@lists.freedesktop.org
Cc: linux-pm@vger.kernel.org

---
Ronald Claveau (13):
      dt-bindings: soc: amlogic: meson-gx-hhi-sysctrl: Fix compatible matching in conditionals
      dt-bindings: soc: amlogic: meson-gx-hhi-sysctrl: Add #phy-cells
      soc: amlogic: Add Meson GX HHI system controller driver
      phy: amlogic: rename Meson8 HDMI TX PHY driver to be SoC-generic
      phy: amlogic: meson-hdmi-tx: Add GXBB, GXL, GXM and G12A support
      dt-bindings: display: amlogic,meson-dw-hdmi: Add phys
      pmdomain: amlogic: meson-ee-pwrc: power up memories for boot-enabled domains
      drm/meson: dw-hdmi: Drop manual HHI clock and memory PD setup
      drm/meson: dw-hdmi: Use the generic PHY framework for the HDMI TX PHY
      arm64: dts: amlogic: g12: Use the HHI system controller as HDMI PHY provider
      arm64: dts: amlogic: meson-gx: Add #phy-cells to the HHI system controller
      arm64: dts: amlogic: Add HDMI TX PHY node for GXBB
      arm64: dts: amlogic: Add HDMI TX PHY node for GXL

 .../bindings/display/amlogic,meson-dw-hdmi.yaml    |   4 +
 .../soc/amlogic/amlogic,meson-gx-hhi-sysctrl.yaml  |  49 ++-
 arch/arm64/boot/dts/amlogic/meson-g12-common.dtsi  |   4 +-
 arch/arm64/boot/dts/amlogic/meson-gx.dtsi          |   1 +
 arch/arm64/boot/dts/amlogic/meson-gxbb.dtsi        |   3 +
 arch/arm64/boot/dts/amlogic/meson-gxl.dtsi         |   3 +
 drivers/gpu/drm/meson/Kconfig                      |   2 +
 drivers/gpu/drm/meson/meson_drv.c                  |  16 +-
 drivers/gpu/drm/meson/meson_dw_hdmi.c              | 223 +++++-----
 drivers/phy/amlogic/Kconfig                        |  13 +-
 drivers/phy/amlogic/Makefile                       |   2 +-
 drivers/phy/amlogic/phy-meson-hdmi-tx.c            | 454 +++++++++++++++++++++
 drivers/phy/amlogic/phy-meson8-hdmi-tx.c           | 160 --------
 drivers/pmdomain/amlogic/meson-ee-pwrc.c           |  19 +-
 drivers/soc/amlogic/Kconfig                        |  13 +
 drivers/soc/amlogic/Makefile                       |   1 +
 drivers/soc/amlogic/meson-gx-hhi-sysctrl.c         |  58 +++
 include/linux/phy/phy-meson-hdmi-tx.h              |  19 +
 18 files changed, 730 insertions(+), 314 deletions(-)
---
base-commit: 6d582d78fad9d828e575ca0cdcff8ea47a77220b
change-id: 20261115-meson-drm-create-hdmitx-phy-4ac40a654d09

Best regards,
--  
Ronald Claveau <linux-kernel-dev@aliel.fr>

