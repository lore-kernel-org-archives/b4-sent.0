From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Subject: [PATCH RFC/RFT v2 00/18] clk: meson: gxbb: let CCF drive the HDMI
 PLL and the VPU VCLK tree
Date: Sat, 12 Dec 2026 21:44:57 +0100
Message-Id: <20261212-aml_pll_clock-v2-0-e23b60e8a3d8@aliel.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEmyHWsC/2WQTU7DMBCFrxJ5jYN/0sapEKqE1ANU7BCKxs44N
 ThxsdMIVPXuuKFiAbt54/H35s2ZJIwOE9kUZxJxdsmFMQtxVxBzgLFH6rqsiWBizTmXFAbfHr1
 vjQ/mnXYKdM0UMFFbkv8cI1r3ufBeyH73dL/fPZPXn4d00m9opivtNhrx45Qdp9v8gCnB4rgpH
 hZDwRnN3TC2mQtmCrEd6VxRRk1jFFO6ghq6bd4p9M6UJgyPV/R/EGdCcKEqWWamZIJTTgeIkxt
 L7U8DjimXvd/2IfQeB3D+F6YhIc1icNOmgEo3tq6FNF2z1shUwxRqKxuh0OLKSFBypVS1ZD64l
 Df+Wm478yXiLRX/c8aZ50jimqi2a80s34J36EsbyevlcvkGzgY8/qYBAAA=
X-Change-ID: 20261113-aml_pll_clock-d8ab708a027f
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-amlogic@lists.infradead.org, linux-clk@vger.kernel.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=8390;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=4oDUbgAdcksVX6cvPXDSxKRWavbzly2EeachKOP8riM=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bspsRvPrbXzZOrzLZGt637viPWza8xfemVk2f+TN1Qf
 8brTKB6RykLgxgXg6yYIkv/XMsT7y4fPfN1j3oKzBxWJpAhDFycAjCRJ/8ZGU77zT/5rTW5OHfq
 w2lrl15JNgt4tGka297oKbWyC5pUv61j+M2yOeWdDddhzoSjWQyd+qfSpMsi/t7pnNe4r/nt0v0
 egWwA
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

The meson DRM driver currently programs the HDMI PLL, the vid_pll
divider and most of the VCLK muxes/dividers/gates through direct HHI
regmap writes, with per-SoC (GXBB/GXL/GXM/G12A) m/frac/od tables and
PLL "magic" register sequences. The clock controller drivers already
describe most of these clocks, but the HDMI PLL chain and vid_pll_div
are registered read-only, so the CCF view of the tree is incomplete
and the DRM driver bypass it.

This RFC makes those clocks writable in the GX clock controller, so the
VPU driver can ask CCF for rates instead of open-coding register
sequences. The goal is to simplify meson_vclk.c and to make it cheaper
to add new SoCs to the VCLK code: describing the clocks is enough, no
new register sequence is needed.

Patches:

 01: g12a: fix hdmi_pll_dco fractional width (17 bits, not 16).
 02: pll: optional "fractional mode enable" bit, needed by the GXBB HDMI
     PLL.
 03: vid-pll-div: add set_rate()/determine_rate(), reusing the existing
     divider table, with the preset sequence of the DRM driver.
 04: gxbb: make the GXBB HDMI PLL rate-settable (mult range, init regs,
     frac_mode, RW ops for DCO and OD dividers).
 05: gxbb: same for the GXL/GXM HDMI PLL.
 06: gxbb: make vid_pll_div rate-settable.
 07: pll: avoid infinite recursion when rolling back to the old rate
     after a lock failure. Setting the rate is now reachable from the
     display driver, so a lock failure is a realistic path.
 08: gxbb: only expose vid_pll input 4 for vclk2. vclk2_sel can only
     select input 4 for vid_pll.
 09: pll: add a prepare_lock() callback invoked in set_rate.
 10: g12a: make the G12A rate-settable like GXs, and add a
     prepare_lock() callback to adjust magic numbers according to mult
     and frac values.
 11: binding: add clocks and clock-names used by the driver.
 12-14: drm/meson: VCLK to CCF with legacy path for old DT.
 15-17: dt: reference the clocks for DT consumers.
 18: [NOT FOR MERGE] drm/meson: Some register dumps to remove soon.

The OD dividers drop CLK_SET_RATE_PARENT: the OD1/OD2/OD3 split is
chosen by the VPU driver (as the legacy code does), so each stage is
set explicitly instead of propagating rates up to the DCO.

Dependencies: the GXL HDMI PLL only locks reliably with n = 1. I rely
on https://lore.kernel.org/r/20261210-meson_refactor_n-v4-0-c9c808b4a7ad@amlogic.com for that.

Question for reviewers:

PLL init registers shared by CVBS and HDMI

The legacy CVBS and HDMI paths use different tuning values for the same
PLL. Comparing them: on GXBB only the fields owned by CCF (m, n, frac,
frac_mode, od) differ; on GXL/GXM HHI_HDMI_PLL_CNTL3/4 differ beyond
the od fields; on G12A the values also depend on the DCO rate. Since
init_regs are applied once at clock init, they cannot be per-use.
This series uses one set (the HDMI one) for init and CVBS. Do you know a
clean way to manage this situation ?

Patch 11-18

It converts the VCLK/ENCI/ENCP/HDMI-TX programming to clk_set_rate() /
clk_set_parent() / clk_prepare_enable().

The clocks are currently also fetched from the clock controller node by
compatible and clock ID, which is a LEGACY path: the VPU node has also
clocks property. The intended end state is a clocks/clock-names
description in the VPU binding, with the compatible lookup kept only as
a fallback until updated DTs reach distributions and U-Boot. Debug
dumps will be cleaned up for a non-RFC.

Tested on GXL Khadas VIM1 HDMI.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
Changes in v2:
- This series has been rebased on clk-amlogic branch.
- Patch 11-18: Cut the meson DRM code into small logical pieces and add
  the clocks in the DT. Neil's feedback.
- Link to v1: https://patch.msgid.link/20261211-aml_pll_clock-v1-0-2c8087f6b0f1@aliel.fr

To: Neil Armstrong <neil.armstrong@linaro.org>
To: Jerome Brunet <jbrunet@baylibre.com>
To: Stephen Boyd <sboyd@kernel.org>
To: Brian Masney <bmasney+clk@redhat.com>
To: Kevin Hilman <khilman@baylibre.com>
To: Martin Blumenstingl <martin.blumenstingl@googlemail.com>
To: Jian Hu <jian.hu@amlogic.com>
To: David Airlie <airlied@gmail.com>
To: Simona Vetter <simona@ffwll.ch>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>
To: Maxime Ripard <mripard@kernel.org>
To: Thomas Zimmermann <tzimmermann@suse.de>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
Cc: linux-amlogic@lists.infradead.org
Cc: linux-clk@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-kernel@vger.kernel.org
Cc: dri-devel@lists.freedesktop.org
Cc: devicetree@vger.kernel.org

---
Ronald Claveau (18):
      clk: meson: g12a: fix hdmi_pll_dco fractional width
      clk: meson: pll: add support for fractional mode enable bit
      clk: meson: vid-pll-div: add set_rate and determine_rate support
      clk: meson: gxbb: enable rate setting for HDMI PLL
      clk: meson: gxbb: enable rate setting for GXL HDMI PLL
      clk: meson: gxbb: enable rate setting for vid_pll_div
      clk: meson: pll: avoid infinite recursion when rolling back rate
      clk: meson: gxbb: only expose vid_pll input 4 for vclk2_sel
      clk: meson: pll: add optional prepare_lock callback
      clk: meson: g12a: enable rate setting for HDMI PLL
      dt-bindings: display: amlogic,meson-vpu: add clocks and clock-names
      drm/meson: add clock enum and name table
      drm/meson: vclk: convert to CCF
      drm/meson: add legacy clkc provider lookup for old DTs
      arm64: dts: amlogic: g12: add VPU clocks
      arm64: dts: amlogic: gxbb: add VPU clocks
      arm64: dts: amlogic: gxl: add VPU clocks
      [NOT FOR MERGE] drm/meson: vclk: debug register dumps

 .../bindings/display/amlogic,meson-vpu.yaml        |  49 ++
 arch/arm64/boot/dts/amlogic/meson-g12-common.dtsi  |  20 +
 arch/arm64/boot/dts/amlogic/meson-gxbb.dtsi        |  14 +
 arch/arm64/boot/dts/amlogic/meson-gxl.dtsi         |  14 +
 drivers/clk/meson/clk-pll.c                        |  40 +-
 drivers/clk/meson/clk-pll.h                        |   5 +
 drivers/clk/meson/g12a.c                           |  57 +-
 drivers/clk/meson/gxbb.c                           |  95 ++-
 drivers/clk/meson/vid-pll-div.c                    |  79 +++
 drivers/clk/meson/vid-pll-div.h                    |   2 +
 drivers/gpu/drm/meson/Makefile                     |   1 +
 drivers/gpu/drm/meson/meson_drm_g12a.c             |  34 +
 drivers/gpu/drm/meson/meson_drm_gx.c               |  34 +
 drivers/gpu/drm/meson/meson_drv.c                  | 103 +++
 drivers/gpu/drm/meson/meson_drv.h                  |  41 ++
 drivers/gpu/drm/meson/meson_encoder_cvbs.c         |   2 +
 drivers/gpu/drm/meson/meson_encoder_hdmi.c         |   2 +
 drivers/gpu/drm/meson/meson_vclk.c                 | 739 ++++++---------------
 drivers/gpu/drm/meson/meson_vclk.h                 |   2 +
 19 files changed, 747 insertions(+), 586 deletions(-)
---
base-commit: a4b9f7723cd96be08908ebf3928efe5c3a835884
change-id: 20261113-aml_pll_clock-d8ab708a027f
prerequisite-message-id: <20261210-meson_refactor_n-v4-0-c9c808b4a7ad@amlogic.com>
prerequisite-patch-id: e57efd47f102c875c1352d2ab7f4bd41abaf5dc9
prerequisite-patch-id: 4c7b6eda67e0586be7749f290843130a569470ce
prerequisite-patch-id: 10457a93fc1d0697698a612e70c9b07e8e41abb8
prerequisite-patch-id: ae0b6b910f2a9b4adbabbd557f1e4c5fb8cedcae
prerequisite-patch-id: 0b9b30d61296fd0a1047374e5b66ce6ba96138e6
prerequisite-patch-id: 124aa654c0709a75b6fc50a1f9eb90a7c1354b73
prerequisite-patch-id: 7f372817cbf0f5d102cd9a82403bb05dbd8e5c6e
prerequisite-patch-id: ea484ab10644ba2dd2f16399e844450b0719117a
prerequisite-patch-id: feae7bf27ca4812891f3a182989a9f8213aa77d5
prerequisite-patch-id: 056fa6c49de3d5c912458601951cb358ce3a02f4
prerequisite-patch-id: e5d0dae078c94167be3811886c67293376fc7a1b
prerequisite-patch-id: 0f7331fe5205cdb163dc20cdaccff4a027648139
prerequisite-patch-id: 338a6cfcd47632de0c7e41fdf2df90527be36ad5
prerequisite-patch-id: 1c25b6602fce7aa5e8ccaa4ca57510551ca775c6
prerequisite-message-id: <20261102212843.1213021-1-martin.blumenstingl@googlemail.com>
prerequisite-patch-id: ec580b7e05f7cda2e89a86f9feab1963a57765d1

Best regards,
--  
Ronald Claveau <linux-kernel-dev@aliel.fr>

