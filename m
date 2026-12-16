From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH v2 0/2] mach-snapdragon: Fix PIE text_offset underflow and
 PMIC button bind labels
Date: Wed, 16 Dec 2026 16:52:58 +0100
Message-Id: <20261216-qcom-pie-button-fixes-v2-0-3bbe9669c42e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANqzImsC/4WNQQ6CMBBFr0Jm7Zi2WIiuvIdhQcsIY4RiW4iGc
 HcLHsDly3///wUCeaYAl2wBTzMHdkMCdcjAdvXQEnKTGJRQhVSiwJd1PY5MaKYY3YB3flNAKU6
 5LK3Uha4hdUdPe5Cqt+rHYTIPsnEb24yOQ3T+sx/PcvP+fcwSBRqRG6F1k5dndW37mp/HJEO1r
 usXGhSXu8wAAAA=
X-Change-ID: 20261206-qcom-pie-button-fixes-104317c1565a
To: Sumit Garg <sumit.garg@kernel.org>, u-boot-qcom@groups.io, 
 u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797436379; l=1424;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=H3VIRT+dXlTC6MWKRqxs+fwmj8ffUiMYgGD1lvfn+o8=;
 b=xKxsBl3LlMcGoKsB3oKE1OvemVd+GqjouN3E17p2IrIFg/HweyFz7gPRokySYhyHdF7XjRL++
 TFtQCbprrmUBQ9nce3/cPJfgT3Er1rHfacL6a2vNS3j0AYUhXFd6hK4
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix two small issues for Qualcomm Snapdragon boards using qcom_defconfig,
tested on Qualcomm SM8750 (OnePlus Pad 3): default
LNX_KRNL_IMG_TEXT_OFFSET_BASE to TEXT_BASE when POSITION_INDEPENDENT is
enabled so the ARM64 Image header emits text_offset=0x0 instead of
underflowing to 0xffffffff80000000, and move linux,code label resolution
into button_qcom_pmic_bind() so button_get_by_label() matches before
probe.

AI assistance was used during the initial audit and patch prep; all
changes and tests were reviewed and verified manually.

Changes in v2:
- Patch 1: use the "mach-snapdragon:" subject prefix (Sumit Garg).
- Patch 2: drop the redundant uc_plat->label updates from
  qcom_pwrkey_probe() (Sumit Garg).
- Rebased onto u-boot/next.
- Link to v1: https://patch.msgid.link/20261206-qcom-pie-button-fixes-v1-0-b03b055d3792@gmail.com

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Lorenzo Golluscio (2):
      mach-snapdragon: fix PIE LNX_KRNL_IMG_TEXT_OFFSET_BASE default
      button: qcom-pmic: resolve linux,code labels during bind

 arch/arm/mach-snapdragon/Kconfig  |  1 +
 drivers/button/button-qcom-pmic.c | 13 +++++++++++--
 2 files changed, 12 insertions(+), 2 deletions(-)
---
base-commit: 6851b31c76c8ba6ff148f59bf53ce1642ef95987
change-id: 20261206-qcom-pie-button-fixes-104317c1565a

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

