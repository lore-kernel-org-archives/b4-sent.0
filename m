From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH 0/6] Add Qualcomm SM8750 (Snapdragon 8 Elite) SoC support
Date: Sun, 06 Dec 2026 20:18:06 +0100
Message-Id: <20261206-qcom-sm8750-support-v1-0-097c8842f1c5@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAO60FWsC/yXMQQqDMBBA0avIrDuQxGrEqxQXGqd1BE3MqBTEu
 zfV5Vv8f4BQZBKoswMi7Szs5wT9yMAN7fwh5D4ZjDKlNqrExfkJZapsoVC2EHxcMbeFdrk1z76
 rIJUh0pu/1/XV3JatG8mt/xWc5w+83HMtdwAAAA==
X-Change-ID: 20261206-qcom-sm8750-support-3751c3724db8
To: Sumit Garg <sumit.garg@kernel.org>, u-boot@lists.u-boot-project.org, 
 u-boot-qcom@groups.io
Cc: Tom Rini <trini@konsulko.com>, Lukasz Majewski <lukma@nabladev.com>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Marek Vasut <marek.vasut+usb@mailbox.org>, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585337; l=2637;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=FMRmgtoo8uUF2WYes+YgfXESmgNcH0NISbx1hikTiV4=;
 b=Cc45kIOZhEut1e8p6FtJ3V67cA1bTk8cNIT+K5+JG3Kwr3+QCv9tRsrYGWCZvpvfNQfQLZvyf
 bSYeSJgyOVoDW9c4+yiMI2unBTNUpfbaIU/vWLxaeftunuQzUaY12VP
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Upstream U-Boot already carries the SM8750 devicetrees (sm8750.dtsi,
sm8750-mtp.dts, sm8750-qrd.dts) and the RPMh power-domain stub, but
lacks the SoC drivers needed to bring up clocks, GPIOs, USB, and UFS
under the generic qcom_defconfig target.

This series adds SM8750 support ported from mainline Linux drivers:

1. GCC, TCSRCC, and RPMh clock support (USB, UFS, QUPv3, SDCC2, PCIe)
2. TLMM pinctrl driver (215 GPIOs + 4 special pins)
3. M31 eUSB2 High-Speed PHY driver for DWC3 USB
4. QMP UFS PHY V7 register header and SM8750 init tables
5. RPMh interconnect driver (14 NoCs, 120 nodes)
6. qcom_defconfig enablement

Hardware-tested on Qualcomm SM8750 (OnePlus Pad 3) with USB Fastboot /
CDC-ACM, UFS storage reads, and UEFI boot handoff.

Tooling note: patch formatting, upstream U-Boot verification, and
changelog drafting were assisted by Antigravity (Gemini 4 Neon).

---
Lorenzo Golluscio (6):
      clk: qcom: add SM8750 GCC, TCSR, and RPMh clock support
      pinctrl: qcom: add SM8750 TLMM driver
      phy: qcom: add SM8750 M31 eUSB2 HS-PHY driver
      phy: qcom: qmp-ufs: add SM8750 QMP UFS PHY support
      interconnect: qcom: add SM8750 RPMh interconnect driver
      configs: qcom_defconfig: enable SM8750 SoC drivers

 configs/qcom_defconfig                             |    3 +
 drivers/clk/qcom/Kconfig                           |    9 +
 drivers/clk/qcom/Makefile                          |    1 +
 drivers/clk/qcom/clock-rpmh.c                      |    1 +
 drivers/clk/qcom/clock-sm8750.c                    |  361 +++++
 drivers/interconnect/qcom/Kconfig                  |    7 +
 drivers/interconnect/qcom/Makefile                 |    1 +
 drivers/interconnect/qcom/sm8750.c                 | 1517 ++++++++++++++++++++
 drivers/interconnect/qcom/sm8750.h                 |  132 ++
 drivers/phy/qcom/Kconfig                           |    7 +
 drivers/phy/qcom/Makefile                          |    1 +
 drivers/phy/qcom/phy-qcom-m31-eusb2.c              |  229 +++
 drivers/phy/qcom/phy-qcom-qmp-qserdes-com-v6.h     |    7 +
 .../phy/qcom/phy-qcom-qmp-qserdes-txrx-ufs-v7.h    |   67 +
 drivers/phy/qcom/phy-qcom-qmp-ufs.c                |  149 ++
 drivers/pinctrl/qcom/Kconfig                       |    8 +
 drivers/pinctrl/qcom/Makefile                      |    1 +
 drivers/pinctrl/qcom/pinctrl-sm8750.c              |  101 ++
 18 files changed, 2602 insertions(+)
---
base-commit: e82ab63cb18f9abefde245ac9757e112749dcabf
change-id: 20261206-qcom-sm8750-support-3751c3724db8

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

