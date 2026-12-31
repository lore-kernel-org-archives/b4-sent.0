From: Long Zhao <longzhao@ambarella.com>
Subject: [PATCH 0/3] pinctrl: ambarella: CV75 SDIO IOMUX support
Date: Thu, 31 Dec 2026 16:48:27 +0800
Message-Id: <20261231-b4-cv75-mmc-pinctrl-v1-0-0584847679f4@ambarella.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANwWNmsC/yXMQQqDMBBA0avIrDtgok1Jr1JcxHHUKZpKoiKId
 zfa5Vv8v0PkIBzhne0QeJUoP5+gHhlQ73zHKE0y6FwbpQuFdYm0vp44joSTeJrDgM6SNcZY2zq
 GVE6BW9nu66f6Oy71l2m+VnAcJ7HCfhF3AAAA
X-Change-ID: 20261231-b4-cv75-mmc-pinctrl-a9c966699fae
To: Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-gpio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, soc@lists.linux.dev, 
 Long Zhao <longzhao@ambarella.com>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798706916; l=1548;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=s/Eoc4rJ9cFtLoJdaiZKmf0LpUy++3McYIe+Jco22Cw=;
 b=VIywYA2P7UuZULWMeeAhnZaD5M+yqdx/u9HK6W1gm+wz/fuQKhiB+XYrVf3QkwKYw0/9ceM5W
 wP5rZqy/yIIB0Av2J+Pbc94+Mf/7RXH6+seXi67krxeUh5brrzpwS1X
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CV75 pin controller has a second IOMUX block at 0xe4011000 for the
SD/MMC pins. The block is write-only and only the SD pins are behind
it, so it is a second register window of the same pin controller
rather than a separate device.

Patch 1 extends the binding with the optional second window and names
both windows. Patch 2 teaches the driver to keep a shadow of the
write-only block and to route the SD pins there. Patch 3 describes the
window in cv75.dtsi.

The main IOMUX window stays the first entry, so a controller without
an SDIO IOMUX block keeps validating and working with a single
"iomux" window.

Verified with checkpatch, dt_binding_check, and a COMPILE_TEST arm64
build of drivers/pinctrl/.

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
Long Zhao (3):
      dt-bindings: pinctrl: ambarella: add CV75 SDIO IOMUX registers
      pinctrl: ambarella: add SDIO IOMUX support for CV75
      arm64: dts: ambarella: cv75: add the SDIO IOMUX window

 .../bindings/pinctrl/ambarella,cv75-pinctrl.yaml   | 17 ++++-
 arch/arm64/boot/dts/ambarella/cv75.dtsi            |  3 +-
 drivers/pinctrl/pinctrl-ambarella-cv75.c           |  6 ++
 drivers/pinctrl/pinctrl-ambarella.c                | 88 ++++++++++++++++++----
 drivers/pinctrl/pinctrl-ambarella.h                |  7 ++
 5 files changed, 103 insertions(+), 18 deletions(-)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261231-b4-cv75-mmc-pinctrl-a9c966699fae

Best regards,
--  
Long Zhao <longzhao@ambarella.com>

