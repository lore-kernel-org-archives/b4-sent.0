From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Subject: [PATCH RFC/RFT 00/11] clk: meson: gxbb: let CCF drive the HDMI PLL
 and the VPU VCLK tree
Date: Fri, 11 Dec 2026 21:41:43 +0100
Message-Id: <20261211-aml_pll_clock-v1-0-2c8087f6b0f1@aliel.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAdgHGsC/y2O0W7CMAxFf6Xy87wlBdGuQmjSpH5AtTeEKtc1E
 GgTSAJCQvz7QuHx2tfn+A5BvJEAVXYHL1cTjLMp6I8MeE92J2j6lCFX+UJrPUMah/Y0DC0Pjo/
 Yl9QVqiSVF1tINycvW3ObeGto6t+vpv6DzWsRLt1BOD5p76qX8yUZ47s/Sgg0GatsOQlzrTBNn
 W0Tlzg631q8zlEhf3Opym5OBfU/6Se3M/zJblw90R0FwRRGE6vMyi3ii6Y0bB6Pf92pGH70AAA
 A
X-Change-ID: 20261113-aml_pll_clock-d8ab708a027f
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>
Cc: linux-amlogic@lists.infradead.org, linux-clk@vger.kernel.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=6252;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=OheR4YQiF6x0IJH91+mh+c8wLTA8n7m7F3X/YFuRqsg=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7ZMgtla/pePD71aZqN9bs0SxtOH1j9pkFRSenui9VK+m
 BWf+X77jlIWBjEuBlkxRZb+uZYn3l0+eubrHvUUmDmsTCBDGLg4BWAiKRsY/icVaoVrXI8N5th3
 y2H6Ws0lx6YvttX2PnJBeEmUAkemWzMjw5p/KqlSR1bzMauacpSxr3mdpZk8a8b3Q/eSlm9dJLk
 shR0A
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
 11: [NOT FOR MERGE] drm/meson: VCLK to CCF, for illustration only.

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

Patch 11 (not for merge)

It converts the VCLK/ENCI/ENCP/HDMI-TX programming to clk_set_rate() /
clk_set_parent() / clk_prepare_enable(). It is here to show how the
clocks are consumed, not to be merged as is.

The clocks are currently fetched from the clock controller node by
compatible and clock ID, which is a LEGACY path: the VPU node has no
clocks property today. The intended end state is a clocks/clock-names
description in the VPU binding, with the compatible lookup kept only as
a fallback until updated DTs reach distributions and U-Boot. Debug
dumps will be cleaned up for a non-RFC.

Tested on GXL Khadas VIM1 HDMI.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
Ronald Claveau (11):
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
      [NOT FOR MERGE] VCLK to CCF

 drivers/clk/meson/clk-pll.c                |  40 +-
 drivers/clk/meson/clk-pll.h                |   5 +
 drivers/clk/meson/g12a.c                   |  57 ++-
 drivers/clk/meson/gxbb.c                   |  95 +++-
 drivers/clk/meson/vid-pll-div.c            |  79 ++++
 drivers/clk/meson/vid-pll-div.h            |   2 +
 drivers/gpu/drm/meson/Makefile             |   1 +
 drivers/gpu/drm/meson/meson_drm_g12a.c     |  34 ++
 drivers/gpu/drm/meson/meson_drm_gx.c       |  34 ++
 drivers/gpu/drm/meson/meson_drv.c          |  58 +++
 drivers/gpu/drm/meson/meson_drv.h          |  43 ++
 drivers/gpu/drm/meson/meson_encoder_cvbs.c |   2 +
 drivers/gpu/drm/meson/meson_encoder_hdmi.c |   2 +
 drivers/gpu/drm/meson/meson_vclk.c         | 675 +++++++++--------------------
 drivers/gpu/drm/meson/meson_vclk.h         |   2 +
 15 files changed, 608 insertions(+), 521 deletions(-)
---
base-commit: 7de7fb8ebb0c9ebc7ad6677974d715ee630496ea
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

Best regards,
--  
Ronald Claveau <linux-kernel-dev@aliel.fr>

