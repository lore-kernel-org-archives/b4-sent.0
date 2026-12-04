From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Subject: [PATCH 0/2] arm64: dts: qcom: sm8550: Add Xiaomi 13 Ultra
Date: Fri, 04 Dec 2026 11:27:58 +0100
Message-Id: <20261204-upstream-ishtar-dts-v1-0-b11242304cd1@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQrCMBBFr1JmbTANWqJXEReTdDQjNJaZVAqld
 zfR5fv89zZQEiaFa7eB0IeV37lCf+ggJsxPMjxWBmfd0Dt7MsusRQgnw5oKihmLmsF538fzxfl
 ooZqz0IPXX/V2/7Mu4UWxtFR7BFQyQTDH1KZMazlOqIUE9v0LoI3otpUAAAA=
X-Change-ID: 20261204-upstream-ishtar-dts-62881c5928c0
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796380080; l=2444;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=QHrGhSLYTZGDewsIAuMo/8JncSBrpz/wbsytmoigl4c=;
 b=RUjj9myJ5M258sJ545jUt08RKmvfrZmbRHTOBvaz0qEqI9xFJOu4yWV5d07m4WQUZYBqXygmn
 0FsI6cq0dW6C5i0Lhx/6CGTFVyfDj4qNy8ijwCQZZu5BazH2nniampl
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds a device tree for the Xiaomi 13 Ultra (codename
ishtar), a phone based on the Snapdragon 8 Gen 2 (SM8550).

It describes the hardware that works with drivers already upstream:
UFS, USB-C through pmic_glink, the keys, the ADSP, the GPU, Wi-Fi and
Bluetooth (WCN7850), and the bootloader framebuffer. The display panel,
touchscreen and audio need drivers or bindings that are not upstream
yet and will follow separately.

Wi-Fi also needs a one-line ath12k change: the WCN7850 hardware rfkill
input reads as "radio off" on this phone, as on the Surface machines
already handled in ath12k_core_broken_rfkill_table. I will send it to
linux-wireless after this series, with a link to it.

Testing: next-20261203 with only these two patches, default kernel
command line, booted from RAM with the stock bootloader (fastboot boot
of an Android boot image that carries a small chainloader, which starts
the kernel with this DTB plus the memory node and command line a
bootloader would add). The tested functions are listed in patch 2.

Notes:
- The USB link re-enumerates once, about 11 s after boot, when the
  ADSP's UCSI service comes up; it works normally afterwards.
- The bootloader does not provision a Bluetooth address, so user space
  has to set one (e.g. btmgmt public-addr).
- The framebuffer console shows a tear line while it scrolls; the
  bootloader keeps refreshing the command-mode panel.

Tool use (Documentation/process/generated-content.rst): I prepared these
patches with an AI coding assistant, Claude (claude-opus-5-5), credited
in the Assisted-by: tags. It wrote the device tree from the device tree
of the phone's own firmware and the existing SM8550 board files, ran
the checks (dtbs_check W=1, dt_binding_check, checkpatch,
dt-check-style) and ran the tests on the phone. I reviewed the patches
and take responsibility for them.

---
Zhongyuan Zhang (2):
      dt-bindings: arm: qcom: Add Xiaomi 13 Ultra
      arm64: dts: qcom: Add Xiaomi 13 Ultra

 Documentation/devicetree/bindings/arm/qcom.yaml   |   1 +
 arch/arm64/boot/dts/qcom/Makefile                 |   1 +
 arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts | 816 ++++++++++++++++++++++
 3 files changed, 818 insertions(+)
---
base-commit: 0b5bb03d26a268f2606e3f574b277a1105136328
change-id: 20261204-upstream-ishtar-dts-62881c5928c0

Best regards,
--  
Zhongyuan Zhang <zhongyuan026@gmail.com>

