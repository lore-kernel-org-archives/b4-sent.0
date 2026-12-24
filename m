From: Ruiqi Liu <Pnut@vip.qq.com>
Subject: [PATCH v2 0/3] arm64: dts: rockchip: Add PMU0 GRF and reboot-mode
 for RK3588
Date: Fri, 25 Dec 2026 00:19:16 +0800
Message-Id: <20261225-b4-rk3588-reboot-mode-v2-0-0135b767204d@vip.qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMSw7CMAwFr1J5jaViaNVyFdRFPi4NqAmyA0Kqe
 ncSWM7Tm9lAWQIrXJoNhN9BQ4oF6NCAW0y8MQZfGKil/kjUoT2jPE7dMKCwTSnjmjyjpXlkcr1
 veYTiPoXn8Pl1r9Of9WXv7HKN1Yc1WjQx0S11Wo1mFtj3L5TpaUWSAAAA
X-Change-ID: 20261225-b4-rk3588-reboot-mode-b2f9e2c6d0e9
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798129158; l=3157;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=0Q5E4DvzhTj1Avg6ZqHfq3y0C1EmFlbgXtMaFya+t84=;
 b=MlD+V72aLGiKlGi9LNeUCL0Wa7vvTtGV1z0VxEAq2Kqp6bpgKsYgR13Q8ldr/voYCfo+L7paT
 hkkSRz5ZlVtCJi/i8kGy5gfHDufxtkAAQ9VhdGJydRDCWUYZWVi2Hhz
X-Developer-Key: i=Pnut@vip.qq.com; a=ed25519;
 pk=CdIoF9l3A1vHgPJXQ58zcWntxB44bGqWSczMOfSm8Xk=
X-Endpoint-Received: by B4 Relay for Pnut@vip.qq.com/20261224 with auth_id=1990
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the RK3588 PMU0 GRF syscon (0xfd588000, size 0x2000), the
Rockchip BOOT_UMS reboot-mode constant (REBOOT_FLAG + 12, 0x5242c30c),
and the SoC-level syscon-reboot-mode child at offset 0x80
(PMU0_GRF_OS_REG0) in rk3588-base.dtsi.

This enables warm-reboot boot-mode selection (including "reboot ums")
across RK3588 boards using upstream U-Boot's
CONFIG_ROCKCHIP_BOOT_MODE_REG=0xfd588080.

Changes in v2:
- Split v1 patch 1/2 into separate patches for adding the
  "rockchip,rk3588-pmu0-grf" compatible (patch 1/3) and adding
  BOOT_UMS / mode-ums (patch 2/3) (Heiko Stuebner).
- Clarified in patch 2/3 why BOOT_UMS uses REBOOT_FLAG + 12 instead of
  + 10, matching the existing upstream U-Boot Rockchip boot_mode.h ABI
  (+10 unused, +11 BOOT_CHARGING, +12 BOOT_UMS) (Krzysztof Kozlowski).
- Removed Testing and tool-assisted development sections from
  individual commit messages and moved them to this cover letter
  (Krzysztof Kozlowski).
- Added a cover letter and switched to b4 web submission to avoid
  QQ Mail rewriting Message-ID headers and breaking series threading
  (Heiko Stuebner, Krzysztof Kozlowski).
- Link to v1:
  https://patchwork.kernel.org/project/linux-rockchip/patch/tencent_E35C5AB2C2C4E68E1A852560293A9DE6B509@qq.com/
  https://patchwork.kernel.org/project/linux-rockchip/patch/tencent_BE3BE1E6255C34B25CC4068FEC855B60F709@qq.com/

Testing:
- Static checks: dt_binding_check on soc/rockchip/grf.yaml after
  patch 1/3 and patch 2/3, plus W=1 CHECK_DTBS=y and dt-validate -m on
  rk3588-coolpi-cm5-genbook.dtb and rk3588-coolpi-cm5-evb.dtb after
  patch 3/3 (0 errors, 0 new warnings).
- Hardware verification (Cool Pi CM5 GenBook RK3588, Armbian
  7.3.10-edge-rockchip64 via equivalent DT overlay + SPI NOR mainline
  U-Boot v2025.04): syscon-reboot-mode bound cleanly; "reboot ums"
  wrote 0x5242c30c to 0xfd588080 and entered U-Boot ums mmc 0 on both
  USB-C orientations (exposing eMMC to host and cleanly returning to
  Linux upon eject; companion U-Boot CONFIG_USE_PREBOOT=y patch sent
  separately).
- Scope note: Cool Pi CM5 EVB and full rebuilt mainline DTB boot were
  validated statically only.

Tool-assisted development disclosure (per
Documentation/process/generated-content.rst):
- Research, binding/DTS drafting, and static validation: Antigravity
  CLI (Gemini Neon).
- Independent cross-vendor static and privacy audit: OpenAI Codex
  (gpt-6.3-astra, medium).

Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
Ruiqi Liu (3):
      dt-bindings: soc: rockchip: grf: Add RK3588 PMU0 GRF
      dt-bindings: soc: rockchip: grf: Add USB mass storage reboot mode
      arm64: dts: rockchip: Add PMU0 GRF and reboot-mode for RK3588

 Documentation/devicetree/bindings/soc/rockchip/grf.yaml |  4 +++-
 arch/arm64/boot/dts/rockchip/rk3588-base.dtsi           | 17 +++++++++++++++++
 include/dt-bindings/soc/rockchip,boot-mode.h            |  2 ++
 3 files changed, 22 insertions(+), 1 deletion(-)
---
base-commit: f0457033b41dc8e59db6532666f1f9024c1b4418
change-id: 20261225-b4-rk3588-reboot-mode-b2f9e2c6d0e9

Best regards,
--  
Ruiqi Liu <Pnut@vip.qq.com>

