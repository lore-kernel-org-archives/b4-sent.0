From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Subject: [PATCH RFT 0/7] drm/meson: convert video clock handling to CCF
Date: Tue, 22 Dec 2026 23:29:49 +0100
Message-Id: <20261222-aml-drm-to-ccf-v1-0-da0a6effd5ab@aliel.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAN75KmsC/3WOzU7DMBCEXyXyGUf+SRqnQqgnHgBxQ1W0dtbBY
 MfFTiukqu+O21Sc4LYzmv1mziRjcpjJtjqThCeXXZyL4A8VMe8wT0jdWDQRTGy4EIJC8HRMgS6
 RGmNpKzVXjeW6F0DK0yGhdd834Bt5eX4l+9XMR/2BZrmi7rGEX8dSt9yzAXOGW922elzbOKPFj
 fNQmGCWmIaZnhrKqOmNYko30MG4K4Pi5ExtYni6ov8ArbOHg/eD8dF8rhQE2WLXsU4xuQPv0Nc
 2/YPgTAguVCPrMksywSmnAdLi5lr7Y8A5l3PyuynGyWMA53/3aMhIiwhu2VbQ6N52nZBm7Dcam
 eqZQm1lLxRabI0EJVulGrK/XH4AKlmpppwBAAA=
X-Change-ID: 20261222-aml-drm-to-ccf-53b184f1b92a
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: Lucas Tanure <tanure@linux.com>, dri-devel@lists.freedesktop.org, 
 linux-amlogic@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4908;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=Cu+GMkAYG9d9ZgX+Un6YnUO7Xz/e9+/D7lLIBAbR+qY=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bWr4IX7nb/nzSmbX9XPan135Y8k47vj3/we68/Xs35i
 nX5LTWnjlIWBjEuBlkxRZb+uZYn3l0+eubrHvUUmDmsTCBDGLg4BWAic5QY/kekFO49VLHjYJH/
 Yzf57/+/TdizmbX+h9+aRY/YZSZyyu9gZHhjfcpw903+lU6Ts/+tbno/zXeR4ZyWn/capF/LOU2
 f/4MJAA==
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The meson DRM driver currently programs the video clock tree (HDMI PLL,
vid_pll, VCLK/VCLK2 dividers, ENCI/ENCP/VDAC/HDMI-TX muxes and gates)
through raw HHI register accesses, including open-coded per-SoC PLL
setup sequences and lock polling. These clocks belong to the clock
controller, which already exposes them through the common clock
framework (CCF).

This series converts the driver to the CCF. The VPU node now describes
the clocks it uses, and the PLL programming is left to the clock
controller drivers. The VPU interrupt clock is also handled through the
CCF instead of poking HHI_GCLK_MPEG2.

Device trees without "clocks"/"clock-names" (downstream or
bootloader-provided) keep working: the driver then looks the clocks up
in the clock controller node and warns once. This also keeps the series
bisectable, since the DT updates come after the driver conversion.

Patches:

 1: updates the VPU binding.
 2: acquire the clocks.
 3: fallback for old DTs.
 4: converts the driver to the CCF.
 5: describe the clocks for G12A/G12B/SM1
 6: same for GXBB
 7: same for GXL/GXM.

Tested on GXL Khadas VIM1 HDMI.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
Ronald Claveau (7):
      dt-bindings: display: amlogic,meson-vpu: add clocks and clock-names
      drm/meson: add clock enum and name table
      drm/meson: add legacy clkc provider lookup for old DTs
      drm/meson: vclk: convert to CCF
      arm64: dts: amlogic: g12: add VPU clocks
      arm64: dts: amlogic: gxbb: add VPU clocks
      arm64: dts: amlogic: gxl: add VPU clocks

 .../bindings/display/amlogic,meson-vpu.yaml        |  48 ++
 arch/arm64/boot/dts/amlogic/meson-g12-common.dtsi  |  24 +
 arch/arm64/boot/dts/amlogic/meson-gxbb.dtsi        |  22 +
 arch/arm64/boot/dts/amlogic/meson-gxl.dtsi         |  22 +
 drivers/gpu/drm/meson/Makefile                     |   1 +
 drivers/gpu/drm/meson/meson_crtc.c                 |   8 +-
 drivers/gpu/drm/meson/meson_drm_g12a.c             |  30 +
 drivers/gpu/drm/meson/meson_drm_gx.c               |  30 +
 drivers/gpu/drm/meson/meson_drv.c                  | 127 ++++
 drivers/gpu/drm/meson/meson_drv.h                  |  41 ++
 drivers/gpu/drm/meson/meson_encoder_cvbs.c         |   2 +
 drivers/gpu/drm/meson/meson_encoder_hdmi.c         |   2 +
 drivers/gpu/drm/meson/meson_vclk.c                 | 702 ++++-----------------
 drivers/gpu/drm/meson/meson_vclk.h                 |   2 +
 drivers/gpu/drm/meson/meson_venc.c                 |  25 +-
 drivers/gpu/drm/meson/meson_venc.h                 |   2 +-
 16 files changed, 519 insertions(+), 569 deletions(-)
---
base-commit: a4b9f7723cd96be08908ebf3928efe5c3a835884
change-id: 20261222-aml-drm-to-ccf-53b184f1b92a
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
prerequisite-message-id: <20261222-aml_pll_clock-v4-0-ea35e7707803@aliel.fr>
prerequisite-patch-id: 6a50055860927886aae02d59a3b38debd4a15eb9
prerequisite-patch-id: c1798c8d7269c21caec2d80538777179ae1291c2
prerequisite-patch-id: f930eb6c0343971d130e1d7d42760dea7fad0f5c
prerequisite-patch-id: fc82b70773eea5ca58075749e3b96a63d1117961
prerequisite-patch-id: 7da6f023776349a8966f78284277e652c48283c4
prerequisite-patch-id: c386e0cef3ff284be6d89b37822b380c8cf3e039
prerequisite-patch-id: c11e17b606fdaa14f165942b7cdb11a07aacc339
prerequisite-patch-id: adb20cc26790c292a8e05e3d53ec3c7e0c79065d
prerequisite-patch-id: 3145dc3ada1aca8ddae51feca5df4ddfbb7f53fb
prerequisite-patch-id: 55d496638cdede9f3cb2cf9ac87f56d7e277dc2a
prerequisite-patch-id: da21a1211096ab39fa385d265bebb80fdb92c0a5
prerequisite-patch-id: 31f97ec829f8c277cf030a03ff6420c654eff570
prerequisite-patch-id: 2e3f1cec283bdf32ddfc0225e45003d64942e457
prerequisite-message-id: <20261102212843.1213021-1-martin.blumenstingl@googlemail.com>
prerequisite-patch-id: ec580b7e05f7cda2e89a86f9feab1963a57765d1

Best regards,
--  
Ronald Claveau <linux-kernel-dev@aliel.fr>

