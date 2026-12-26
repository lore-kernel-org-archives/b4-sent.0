From: Ruiqi Liu <Pnut@vip.qq.com>
Subject: [PATCH v3 0/2] arm64: dts: rockchip: Add PMU0 GRF and reboot-mode
 for RK3588
Date: Sat, 26 Dec 2026 12:56:22 +0800
Message-Id: <20261226-b4-rk3588-reboot-mode-v3-0-30ad3125cc6f@vip.qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/4WOyw6CMBBFf4V0bUkd3q78D8Oij0GqgUJbGw3h3
 23xA1yemXvPzEYcWo2OXLKNWAzaaTNHKE4ZkSOf70i1ikyAQX0GqKgoqX0WVdtSi8IYTyejkAo
 YOgRZK4Ydid3F4qDfh/fW/9i9xAOlT7KUENzFmuWzHNNo4s6jTYtRO2/s5/goQBL8Ox6AMsrOR
 SWaugFWqmvQS76uuTQT6fd9/wJz+be05gAAAA==
X-Change-ID: 20261225-b4-rk3588-reboot-mode-b2f9e2c6d0e9
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798260983; l=3140;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=ak/wrQXWJbODvhFpy5dtSQfrqEYQznbjc72s2DMKcpg=;
 b=1nPgkC30reaiV+BxLbSbdIknSnHb6+FSk7m3jtVXMQWeSTyDCre1eBWhp6G7HWQMCkrmEyhfJ
 8b+FgGJHsA6Dbbdu8bQ0WvXM86h4jIh0gVQy3ZpjlukxS2uVyq3GZi2
X-Developer-Key: i=Pnut@vip.qq.com; a=ed25519;
 pk=CdIoF9l3A1vHgPJXQ58zcWntxB44bGqWSczMOfSm8Xk=
X-Endpoint-Received: by B4 Relay for Pnut@vip.qq.com/20261224 with auth_id=1990
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the RK3588 PMU0 GRF syscon (0xfd588000, size 0x2000) and its
SoC-level syscon-reboot-mode child at offset 0x80 (PMU0_GRF_OS_REG0) in
rk3588-base.dtsi.

This enables warm-reboot boot-mode selection using the existing standard
Rockchip reboot modes (bootloader, fastboot, loader, normal, recovery)
across RK3588 boards sharing upstream U-Boot's
CONFIG_ROCKCHIP_BOOT_MODE_REG=0xfd588080.

Changes in v3:
- Dropped v2 patch 2/3 (BOOT_UMS / mode-ums) and removed mode-ums from
  rk3588-base.dtsi per feedback from Krzysztof Kozlowski and Heiko
  Stuebner.
- Link to v2: https://patch.msgid.link/20261225-b4-rk3588-reboot-mode-v2-0-0135b767204d@vip.qq.com

Changes in v2:
- Split v1 patch 1/2 into separate patches for adding the
  "rockchip,rk3588-pmu0-grf" compatible and adding BOOT_UMS / mode-ums
  (Heiko Stuebner).
- Removed Testing and tool-assisted development sections from
  individual commit messages and moved them to this cover letter
  (Krzysztof Kozlowski).
- Added a cover letter and switched to b4 web submission to preserve
  Message-ID series threading (Heiko Stuebner, Krzysztof Kozlowski).
- Link to v1:
  https://patchwork.kernel.org/project/linux-rockchip/patch/tencent_E35C5AB2C2C4E68E1A852560293A9DE6B509@qq.com/
  https://patchwork.kernel.org/project/linux-rockchip/patch/tencent_BE3BE1E6255C34B25CC4068FEC855B60F709@qq.com/

Testing:
- Static checks: dt_binding_check on soc/rockchip/grf.yaml after
  patch 1/2, plus W=1 CHECK_DTBS=y (dt-validate) on
  rk3588-coolpi-cm5-genbook.dtb and rk3588-coolpi-cm5-evb.dtb after
  patch 2/2 (0 errors, 0 new warnings), and scripts/checkpatch.pl
  --strict (0 errors, 0 warnings).
- Hardware verification (Cool Pi CM5 GenBook RK3588, Armbian
  7.3.10-edge-rockchip64 + SPI NOR mainline U-Boot v2025.04):
  syscon-reboot-mode bound cleanly on pmu0_grf (0xfd588000, offset
  0x80) via DT overlay and rebuilt 7.3.10 DTB; warm-reboot persistence
  and U-Boot handoff at 0xfd588080 were verified across normal warm
  reboots (BOOT_NORMAL) and the earlier v1/v2 UMS test, while
  bootloader, fastboot, loader, and recovery modes were not
  individually triggered on the live laptop.
- Scope note: Cool Pi CM5 EVB and vanilla mainline kernel/DTB boot
  were validated statically only.

Tool-assisted development disclosure (per
Documentation/process/generated-content.rst):
- Research, binding/DTS authoring, and static validation: Antigravity
  CLI (Gemini Neon).
- Independent blind pre-submission audits: OpenAI Codex (gpt-6.3-astra,
  v2) and Antigravity CLI (Gemini Carbon, v3).

Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
Ruiqi Liu (2):
      dt-bindings: soc: rockchip: grf: Add RK3588 PMU0 GRF
      arm64: dts: rockchip: Add PMU0 GRF and reboot-mode for RK3588

 Documentation/devicetree/bindings/soc/rockchip/grf.yaml |  2 ++
 arch/arm64/boot/dts/rockchip/rk3588-base.dtsi           | 16 ++++++++++++++++
 2 files changed, 18 insertions(+)
---
base-commit: f0457033b41dc8e59db6532666f1f9024c1b4418
change-id: 20261225-b4-rk3588-reboot-mode-b2f9e2c6d0e9

Best regards,
--  
Ruiqi Liu <Pnut@vip.qq.com>

