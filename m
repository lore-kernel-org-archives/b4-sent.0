From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH 0/2] arm: snapdragon: Fix PIE text_offset underflow and
 PMIC button bind labels
Date: Sun, 06 Dec 2026 20:12:45 +0100
Message-Id: <20261206-qcom-pie-button-fixes-v1-0-b03b055d3792@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAK2zFWsC/yXMQQqDMBCF4avIrDuQSTUFryJdaBx1hCY2E0tBv
 HvTdvnx+N8ByklYoa0OSPwSlRgK6FKBX/owM8pYDNZYR9Y4fPr4wE0Yhz3nGHCSNyuSqa9089S
 4pofSbol/Q0m7+9+6Dyv7/D2D8/wAfKJsyXkAAAA=
X-Change-ID: 20261206-qcom-pie-button-fixes-104317c1565a
To: Sumit Garg <sumit.garg@kernel.org>, u-boot-qcom@groups.io, 
 u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796584459; l=1064;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=90j1BKXiFYsyqbACu8/IsV6j+EOIzfEZ29Y1MwC9sEc=;
 b=7xAgDaeHYXQc/FWD4J7pfGuTAL0o3D4c/6wZHutyIVo8UAuS6Hs7RfsYNBG7kakSHfmfx3Oig
 aZDKL2MENBVD495QNzEtKSQf6wajFb1a+trhdThTDgTcFbq1O9HhQn4
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two small fixes for Qualcomm Snapdragon boards using qcom_defconfig,
tested on Qualcomm SM8750 (OnePlus Pad 3):

1. Default LNX_KRNL_IMG_TEXT_OFFSET_BASE to TEXT_BASE when
   POSITION_INDEPENDENT is enabled so the ARM64 Image header emits
   text_offset=0x0 instead of underflowing to 0xffffffff80000000.
2. Resolve linux,code to "Volume Up" / "Volume Down" in
   button_qcom_pmic_bind() so button_get_by_label() matches before probe.

Tooling note: patch formatting, upstream U-Boot verification, and
changelog drafting were assisted by Antigravity (Gemini 4 Neon).

---
Lorenzo Golluscio (2):
      arm: snapdragon: fix PIE LNX_KRNL_IMG_TEXT_OFFSET_BASE default
      button: qcom-pmic: resolve linux,code labels during bind

 arch/arm/mach-snapdragon/Kconfig  |  1 +
 drivers/button/button-qcom-pmic.c | 11 +++++++++++
 2 files changed, 12 insertions(+)
---
base-commit: e82ab63cb18f9abefde245ac9757e112749dcabf
change-id: 20261206-qcom-pie-button-fixes-104317c1565a

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

