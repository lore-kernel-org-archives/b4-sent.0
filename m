From: Ruiqi Liu <Pnut@vip.qq.com>
Subject: [PATCH v2 0/5] arm64: dts: rockchip: Hardware enablement for Cool
 Pi CM5 GenBook
Date: Fri, 25 Dec 2026 00:19:37 +0800
Message-Id: <20261225-b4-coolpi-genbook-dts-v2-0-ecb1fac4b5aa@vip.qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMyw6CMBBFf4XM2klkEBV/hbjolCnUR0s61ZgQ/
 l2qy3Nzz1lAJXlRuFQLJHl79TFsQLsK7GTCKOiHjYH2dKyJWuQD2hgfs8dRAsd4xyEr1o5b1zT
 n7kQdbO6cxPnPr9tf/6wvvonNJVYebFSQkwl2KtPTaJYE6/oFK/61UpIAAAA=
X-Change-ID: 20261225-b4-coolpi-genbook-dts-1fb5f3389729
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Andy Yan <andyshrk@163.com>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798129179; l=5014;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=/iYPQUgamGG+PQyXwFH8qPzyJf+Aqi1CE2bow2zwfOg=;
 b=c3tM9sdt3OeH8LrIIkLuGpmy+oXp5NDXcL3nqU6MfykTzBV7s9pac4tCymruJu3nDsX0FWyM0
 wCmapXTnpB/BqiMkjoWjoXoKKS5XJROkCSqSaT68qx30JC1eygZ0vRi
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
   USB data (device and host via DR_Swap).
5. Enable the three RK3588 RKNN NPU cores and IOMMUs on Cool Pi CM5.

Changes in v2:
- Added a cover letter and switched to b4 web submission because QQ
  Mail SMTP rewrote Message-ID headers on v1 and broke series
  threading (per feedback from Heiko Stuebner and Krzysztof Kozlowski
  on the companion RK3588 reboot-mode series).
- Removed Testing and tool-assisted development sections from
  individual commit messages and consolidated them into this cover
  letter (per feedback from Krzysztof Kozlowski).
- Updated USB-C reverse-orientation SuperSpeed caveat below (requires
  dwc3-rockchip PHYSOFTRST coordination rather than a standalone
  phy-rockchip-usbdp re-init).
- Link to v1 (split across separate Message-IDs due to QQ Mail):
  https://patchwork.kernel.org/project/linux-rockchip/patch/tencent_FCD6A53367FED165354B496CE9885D380D05@qq.com/

Testing:
- Static checks: make ARCH=arm64 W=1 CHECK_DTBS=y and dt-validate -m
  pass with 0 new warnings on rk3588-coolpi-cm5-genbook.dtb and
  rk3588-coolpi-cm5-evb.dtb after each patch.
- Physical hardware (Cool Pi CM5 GenBook RK3588, Armbian
  7.3.10-edge-rockchip64 via equivalent DT overlays, 2026-12-23):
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
    5000 mV / 1000 mA on both orientations; GPIO0_PA0 stays pull-down
    low; host/device DR_Swap works on both orientations; direct USB 3.1
    hub enumerates full 5000M SuperSpeed on normal orientation; warm
    reboot U-Boot UMS works on both orientations.
  * Patch 5 (NPU): all 3 Rocket cores (1179210309), IOMMUs,
    /dev/accel/accel0, and vdd_npu_s0 (700 mV) probed cleanly; with the
    companion upstream driver-core SYNC_STATE_ONLY 2-patch series,
    fw_devlink 0x180 errors drop to 0 across 6 controlled HIL boots.
- Known scope boundaries and caveats:
  * Cool Pi CM5 EVB hardware and full rebuilt mainline DTB boot were
    verified statically only (physical tests used DT overlays on
    7.3.10-edge).
  * S3 suspend/resume (lid EV_ACT_DEASSERTED wake in S3), 4-pole TRRS
    headset mic (MIC2), active Rocket NPU inference workloads, and
    dropping regulator-always-on on vdd_npu_s0 remain untested.
  * Hot-flipping a USB 3.1 hub to reverse orientation drops to 480M on
    7.3.10 until dwc3-rockchip PHYSOFTRST coordination lands; a host
    cable already attached at boot requires one replug after tcpm
    PORT_RESET.

Tool-assisted development disclosure (per
Documentation/process/generated-content.rst):
- Hardware investigation (with human physical testing), DTS/DTBO
  authoring, and static validation: Antigravity CLI (Gemini Neon),
  with earlier interim boot logs from Claude Code on patches 2 and 5.
- Independent cross-vendor static, safety, and privacy audits: OpenAI
  Codex (GPT-6 and gpt-6.3-astra, medium; PASS prior to submission).

Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
Ruiqi Liu (5):
      arm64: dts: rockchip: Mark RK806 as system-power-controller on Cool Pi CM5
      arm64: dts: rockchip: Add lid switch to Cool Pi CM5 GenBook
      arm64: dts: rockchip: Add speaker amp and HP detect on Cool Pi CM5 GenBook
      arm64: dts: rockchip: Enable USB-C sink role on Cool Pi CM5 GenBook
      arm64: dts: rockchip: Enable the NPU on Cool Pi CM5

 .../dts/rockchip/rk3588-coolpi-cm5-genbook.dts     | 172 ++++++++++++++++++++-
 .../arm64/boot/dts/rockchip/rk3588-coolpi-cm5.dtsi |  35 +++++
 2 files changed, 204 insertions(+), 3 deletions(-)
---
base-commit: f0457033b41dc8e59db6532666f1f9024c1b4418
change-id: 20261225-b4-coolpi-genbook-dts-1fb5f3389729

Best regards,
--  
Ruiqi Liu <Pnut@vip.qq.com>

