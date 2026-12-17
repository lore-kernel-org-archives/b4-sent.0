From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH v2 0/8] Add Qualcomm SM8750 (Snapdragon 8 Elite) SoC
 support
Date: Thu, 17 Dec 2026 14:02:35 +0100
Message-Id: <20261217-qcom-sm8750-support-v2-0-c3270d36bfa4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGvdI2sC/32Nyw6CMBBFf4XM2pq2PFpd+R+GBZQCY4TWDhAN4
 d8tuHd5knPPXYFsQEtwTVYIdkFCN0aQpwRMX42dZdhEBsllISQv2Mu4gdGgVc4Zzd67MLFU5cK
 kSmZNrSEufbAtvo/qvfwxzfXDmmlP7UaPNLnwOW4XsXv/HxbBOOMXZbTOZCtMfuuGCp/nqEK5b
 dsXPMSNucgAAAA=
X-Change-ID: 20261206-qcom-sm8750-support-3751c3724db8
To: Sumit Garg <sumit.garg@kernel.org>, u-boot@lists.u-boot-project.org, 
 u-boot-qcom@groups.io
Cc: Tom Rini <trini@konsulko.com>, Lukasz Majewski <lukma@nabladev.com>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Marek Vasut <marek.vasut+usb@mailbox.org>, 
 Sumit Garg <sumit.garg@oss.qualcomm.com>, Linus Walleij <linusw@kernel.org>, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797512562; l=4106;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=DM/Q51jjgsuQLU1NYN7dCnekg0hbv0wwlUFHNANSnYY=;
 b=8vZBViBVbDq6TggiGVj+00dGVbPO1xWayl1vV1i3paHmvjXbB1emrpz1byWV8Jb/XN4JhHab0
 yMkJb3Q5MObCnlSRNzUCXqfMDtvgoKExOgxNCRI9j8N1wb4KJ8bFQLB
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Upstream U-Boot carries the SM8750 devicetrees (sm8750.dtsi,
sm8750-mtp.dts, sm8750-qrd.dts) and the RPMh power-domain stub, but
lacks the SoC drivers needed to bring up clocks, GPIOs, USB, and UFS
under qcom_defconfig.

This series adds SM8750 support ported from mainline Linux:

1. Allow gate clocks at register offset 0 in qcom_gate_clk_en()
2. Skip the halt check for hardware-gated clock branches
3. GCC, TCSRCC, and RPMh clock support (USB, UFS, QUPv3, SDCC2, PCIe)
4. TLMM pinctrl driver (215 GPIOs + 4 special pins)
5. M31 eUSB2 High-Speed PHY driver for DWC3 USB
6. QMP UFS PHY V7 register header and SM8750 init tables
7. RPMh interconnect driver (14 NoCs, 120 nodes)
8. qcom_defconfig enablement

Tested on a OnePlus Pad 3 (SM8750) using a RAM-booted U-Boot image
with a board-specific DT and test configuration. USB fastboot and
CDC-ACM worked, UFS enumerated six logical units, and a read of LBA 1
on LUN 0 returned the GPT signature. The built-in EFI hello
application ran successfully. Also build-tested with arm64
qcom_defconfig.

AI assistance was used during the initial audit and patch prep; all
changes and tests were reviewed and verified manually.

Changes in v2:
- Patch 1 (new): Allow gate clocks at register offset 0, needed for
  TCSR_PCIE_0_CLKREF_EN at offset 0x0000.
- Patch 2 (new): Skip the halt check for hardware-gated branches.
  Polling GCC_UFS_PHY_AHB_CLK caused UFS probe to fail with -EBUSY
  on the OnePlus Pad 3. After the fix, the idle branch read 0x88000003
  with both CLK_OFF and HWCG set.
- Patch 3: Update the clock-sm8750.c SPDX identifier to
  (GPL-2.0-only OR BSD-2-Clause) to match Linux and use
  GATE_CLK_POLLED() for polled GCC branches (Sumit Garg). Propagate
  clock enable errors.
- Patch 4: Update the pinctrl-sm8750.c SPDX identifier to GPL-2.0-only
  to match Linux (Sumit Garg).
- Collect Reviewed-by tags from Sumit Garg (patches 4, 5, 8) and Neil
  Armstrong (patches 6, 7).
- Rebase onto u-boot/next.
- Link to v1: https://patch.msgid.link/20261206-qcom-sm8750-support-v1-0-097c8842f1c5@gmail.com

---
Lorenzo Golluscio (8):
      clk: qcom: allow gate clocks at register offset 0
      clk: qcom: skip halt check for hardware-gated branches
      clk: qcom: add SM8750 GCC, TCSR, and RPMh clock support
      pinctrl: qcom: add SM8750 TLMM driver
      phy: qcom: add SM8750 M31 eUSB2 HS-PHY driver
      phy: qcom: qmp-ufs: add SM8750 QMP UFS PHY support
      interconnect: qcom: add SM8750 RPMh interconnect driver
      configs: qcom_defconfig: enable SM8750 SoC drivers

 configs/qcom_defconfig                             |    3 +
 drivers/clk/qcom/Kconfig                           |    9 +
 drivers/clk/qcom/Makefile                          |    1 +
 drivers/clk/qcom/clock-qcom.c                      |    5 +-
 drivers/clk/qcom/clock-qcom.h                      |   14 +-
 drivers/clk/qcom/clock-rpmh.c                      |    1 +
 drivers/clk/qcom/clock-sm8750.c                    |  366 +++++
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
 20 files changed, 2621 insertions(+), 5 deletions(-)
---
base-commit: b931b651a1f0af844c8045fb6eb35c8e34c04630
change-id: 20261206-qcom-sm8750-support-3751c3724db8

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

