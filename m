From: Ruiqi Liu <Pnut@vip.qq.com>
Subject: [PATCH v3 0/5] arm64: dts: rockchip: Hardware enablement for Cool
 Pi CM5 GenBook
Date: Sat, 26 Dec 2026 12:55:27 +0800
Message-Id: <20261226-b4-coolpi-genbook-dts-v3-0-b3988bb49215@vip.qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/4WOQRKCMAxFr8J0bRgooOLKezgsmpJCVSi0taPDc
 HcpHsDl+0nez8IcWU2OXZKFWQraaTNuUBwSJnsxdgS63ZjxjB9zzivAEqQxz0lDRyMa84DWO8g
 VVqoozvWJ12y7nSwp/d69t+bH7oV3kj7K4gYKR4BWjLKP0SCcJxsHvXbe2M/+UeBR8K88cMiAJ
 OZKyBIrIa5BT+k8p9IMrFnX9Qv49iMj5gAAAA==
X-Change-ID: 20261225-b4-coolpi-genbook-dts-1fb5f3389729
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Andy Yan <andyshrk@163.com>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798260929; l=6142;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=XDIU/BXaxcR8D6ctn8k+VycbkaBphHtVn38O3/DPGnI=;
 b=CFdvuhQZB43+kzyw6O0NQCTBkj+AfBmBuL5c8MI7dmF5eDWSyWCHpiUa0hd72sFYgIG6BXQXY
 1kUBKcQpywqCPf2T3bFohY1sigCl2jLNuSX86EV0pgTnKGtHF1C9uAf
X-Developer-Key: i=Pnut@vip.qq.com; a=ed25519;
 pk=CdIoF9l3A1vHgPJXQ58zcWntxB44bGqWSczMOfSm8Xk=
X-Endpoint-Received: by B4 Relay for Pnut@vip.qq.com/20261224 with auth_id=1990
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable five missing hardware features on the Cool Pi CM5 SoM and
Cool Pi CM5 GenBook laptop carrier board:

1. Mark RK806 PMIC as system-power-controller on Cool Pi CM5 so
   software poweroff shuts down cleanly instead of rebooting via PSCI.
2. Add the Hall-effect lid switch (GPIO0_PB0, SW_LID,
   EV_ACT_DEASSERTED wake).
3. Add the GPIO-controlled stereo speaker amplifier (GPIO1_PA6) and
   3.5 mm headphone jack detection (GPIO1_PB5) via a dedicated
   simple-audio-card ("coolpi-genbook").
4. Enable the HUSB311 (RT1711H-compatible) USB Type-C controller on
   i2c4@4e in a safe sink-only 5 V / 1 A power role with dual-role
   USB data (device and host via DR_Swap), actively hogging GPIO0_PA0
   output-low to keep VBUS sourcing disabled.
5. Enable the three RK3588 RKNN NPU cores and IOMMUs on Cool Pi CM5 and
   drop regulator-always-on from vdd_npu_s0 to allow pd_npu power gating.

Changes in v3:
- Patch 1/5: Added Fixes: 791c154c3982 ("arm64: dts: rockchip: Add
  support for rk3588 based board Cool Pi CM5 EVB") (sashiko-bot).
- Patch 3/5: Renamed the new audio node from es8316-sound to generic
  "sound" (placed alphabetically before speaker-amplifier) while
  retaining /delete-node/ analog-sound; (sashiko-bot).
- Patch 4/5: Replaced the unreferenced usb_otg_pwren pinctrl pull-down
  with an active &gpio0 usb-otg-pwren-hog driving GPIO0_PA0 output-low,
  and dropped the unused usb_otg_pwren pinctrl node (sashiko-bot).
- Patch 5/5: Dropped regulator-always-on from vdd_npu_s0 on Cool Pi CM5
  after full rebuilt-DTB silicon verification across reboots, all 9
  Rocket OPP points, and concurrent VPU workloads (sashiko-bot).
- Link to v2: https://patch.msgid.link/20261225-b4-coolpi-genbook-dts-v2-0-ecb1fac4b5aa@vip.qq.com

Changes in v2:
- Added a cover letter and switched to b4 web submission because QQ
  Mail SMTP rewrote Message-ID headers on v1 and broke series
  threading (Heiko Stuebner, Krzysztof Kozlowski).
- Moved Testing and tool-assisted development sections from individual
  commit messages into the cover letter (Krzysztof Kozlowski).
- Updated USB-C reverse-orientation SuperSpeed caveat.
- Link to v1 (split across separate Message-IDs due to QQ Mail):
  https://patchwork.kernel.org/project/linux-rockchip/patch/tencent_FCD6A53367FED165354B496CE9885D380D05@qq.com/

Testing:
- Static checks: make ARCH=arm64 W=1 CHECK_DTBS=y (dt-validate) passes
  with 0 new warnings on rk3588-coolpi-cm5-genbook.dtb and
  rk3588-coolpi-cm5-evb.dtb; scripts/checkpatch.pl --strict passes with
  0 errors and 0 style warnings.
- Physical hardware (Cool Pi CM5 GenBook RK3588, Armbian
  7.3.10-edge-rockchip64):
  * Patch 1 (PMIC): RED -> GREEN verified; poweroff cleanly shuts down
    and stays off (even with 5 V USB-C attached) instead of rebooting.
  * Patch 2 (Lid): 4 consecutive physical close -> open cycles
    verified (evtest 0->1->0 x4, gpio-8 ACTIVE LOW, IRQ 94 +8 with
    zero bounce, logind/UPower tracking, eDP wake from blank).
  * Patch 3 (Audio): tested with companion ALSA UCM2 PR (alsa-ucm-conf
    #971) and PipeWire 1.6.2; in-phase pop-free stereo speakers, amp
    gpio-6 DAPM 5 s powerdown, 3.5 mm jack GPIO_ACTIVE_HIGH plug/unplug
    auto-switching with 100% silent speakers on headphones, and clear
    internal mic (MIC1 / lin1-rin1) capture.
  * Patch 4 (USB-C): 65 W PD 3.0+PPS charger strictly capped at
    5000 mV / 1000 mA on both orientations; host/device DR_Swap works on
    both orientations; direct USB 3.1 hub enumerates full 5000M
    SuperSpeed on normal orientation; warm reboot U-Boot UMS works on
    both orientations.
  * Patch 5 (NPU): full rebuilt DTB dropping regulator-always-on from
    vdd_npu_s0 verified across 2 clean boots, all 3 Rocket cores
    (1179210309), /dev/accel/accel0, all 9 OPP points (200-1000 MHz,
    700-850 mV), DRM BO + Mesa Teflon tests, 700 mV idle floor under
    Armbian rocket_devfreq and full state=disabled rail shutoff when
    rocket is unloaded, and 6-codec 1080p VPU decode (H.264/H.265/VP9/
    AV1/VP8/MPEG2,
    62-243 FPS) with zero hangs or regressions.
- Known scope boundaries and caveats:
  * Cool Pi CM5 EVB hardware was verified statically only.
  * The v3 follow-up DT refinements in patch 3/5 (node rename
    es8316-sound -> sound) and patch 4/5 (&gpio0 usb-otg-pwren-hog
    output-low) were verified statically via W=1 CHECK_DTBS=y on top of
    the v2 hardware-tested DT configuration and have not been separately
    live-booted on hardware.
  * S3 suspend/resume (lid EV_ACT_DEASSERTED wake in S3) and 4-pole
    TRRS headset mic (MIC2) remain separate from this series.
  * Hot-flipping a USB 3.1 hub to reverse orientation drops to 480M on
    7.3.10 until dwc3-rockchip PHYSOFTRST coordination lands; a host
    cable already attached at boot requires one replug after tcpm
    PORT_RESET.

Tool-assisted development disclosure (per
Documentation/process/generated-content.rst):
- Hardware investigation (with human physical testing), DTS/DTBO
  authoring, and static validation: Antigravity CLI (Gemini Neon),
  with earlier interim boot logs from Claude Code on patches 2 and 5.
- Independent blind pre-submission audits: OpenAI Codex (GPT-6 and
  gpt-6.3-astra, v1/v2) and Antigravity CLI (Gemini Carbon, v3).

Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
Ruiqi Liu (5):
      arm64: dts: rockchip: Mark RK806 as system-power-controller on Cool Pi CM5
      arm64: dts: rockchip: Add lid switch to Cool Pi CM5 GenBook
      arm64: dts: rockchip: Add speaker amp and HP detect on Cool Pi CM5 GenBook
      arm64: dts: rockchip: Enable USB-C sink role on Cool Pi CM5 GenBook
      arm64: dts: rockchip: Enable the NPU on Cool Pi CM5

 .../dts/rockchip/rk3588-coolpi-cm5-genbook.dts     | 183 ++++++++++++++++++++-
 .../arm64/boot/dts/rockchip/rk3588-coolpi-cm5.dtsi |  36 +++-
 2 files changed, 212 insertions(+), 7 deletions(-)
---
base-commit: f0457033b41dc8e59db6532666f1f9024c1b4418
change-id: 20261225-b4-coolpi-genbook-dts-1fb5f3389729

Best regards,
--  
Ruiqi Liu <Pnut@vip.qq.com>

