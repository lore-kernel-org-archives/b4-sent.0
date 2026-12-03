From: Long Zhao <longzhao@ambarella.com>
Subject: [PATCH v2 0/3] i2c: add Ambarella IDC master for CV75
Date: Thu, 03 Dec 2026 12:35:14 +0800
Message-Id: <20261203-cv75-i2c-v2-0-8ed4bb03c85d@ambarella.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAILxEGsC/0XMyw6CMBCF4Vchs7amM0BRV76HYVHKIJNwMa1pN
 KTvbsWFy//k5NsgsBcOcCk28BwlyLrkoEMBbrTLnZX0uYE0GUSqlItNrYScstiRK/uK68FAvj8
 8D/LaqVube5TwXP17lyN+1x9CGv9IRKVVQ2dszGDwVJqrnTvreZrs0a0ztCmlDzqaNJOkAAAA
X-Change-ID: 20261124-cv75-i2c-a1b2c3d4e5f6
To: Andi Shyti <andi.shyti@kernel.org>, linux-i2c@vger.kernel.org
Cc: Long Zhao <zl020895@163.com>, linux-kernel@vger.kernel.org, 
 Long Zhao <longzhao@ambarella.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796272537; l=1644;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=yF93q91Mip3c2gxz/jCDoaXiK4fYTf/8nnlrMbGnSBM=;
 b=XTS9AF2WH32+rcJsCG5LkeGPGPjFoJkYcl2D0xrFAIPpcr/rcRKg1/XRckHkJilu09tPojAkZ
 6ZNWTT/IWt6CeB/uhIPekZTOu2vi2sPDGa/AMQf18lL1M/EbJPgaLnm
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the Ambarella I2C master binding and driver used on the CV75.
The driver supports standard, fast and fast-plus modes, 7-bit and
10-bit addressing, and repeated start.

Please take this series through the I2C tree. The CV75 SoC and DT
are already in linux-next; this series is the I2C binding and
driver only.

Tested on the CV75 EVK via the local cv75-mix branch with
CONFIG_I2C_AMBARELLA=y: controllers probe and bus transfers work.

Changes in v2:
- binding: drop ambarella,cv75-rct.h from the example and use
  clocks = <&rct 3>. (Krzysztof)
- binding: list clocks before interrupts in properties, required,
  and the example. (Sashiko)
- Link to v1: https://lore.kernel.org/r/20261201-cv75-i2c-v1-0-729176f61836@ambarella.com

To: Andi Shyti <andi.shyti@kernel.org>
To: linux-i2c@vger.kernel.org
Cc: Long Zhao <zl020895@163.com>
Cc: linux-kernel@vger.kernel.org

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
Long Zhao (3):
      dt-bindings: i2c: add Ambarella IDC controller
      i2c: ambarella: add IDC master for CV75
      MAINTAINERS: add Ambarella I2C controller

 .../bindings/i2c/ambarella,cv75-i2c.yaml           |  62 +++
 MAINTAINERS                                        |   7 +
 drivers/i2c/busses/Kconfig                         |  11 +
 drivers/i2c/busses/Makefile                        |   1 +
 drivers/i2c/busses/i2c-ambarella.c                 | 469 +++++++++++++++++++++
 5 files changed, 550 insertions(+)
---
base-commit: 34cf6dafc47441dfb6b356a095b89c3585a93714
change-id: 20261124-cv75-i2c-a1b2c3d4e5f6

Best regards,
--  
Long Zhao <longzhao@ambarella.com>

