From: Long Zhao <longzhao@ambarella.com>
Subject: [PATCH 0/3] i2c: add Ambarella IDC master for CV75
Date: Tue, 01 Dec 2026 18:46:37 +0800
Message-Id: <20261201-cv75-i2c-v1-0-729176f61836@ambarella.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAI2lDmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQyMT3eQyc1PdTKNk3UTDJKNk4xSTVNM0MyWg8oKi1LTMCrBR0bG1tQD
 W+b/+WgAAAA==
X-Change-ID: 20261124-cv75-i2c-a1b2c3d4e5f6
To: Andi Shyti <andi.shyti@kernel.org>, linux-i2c@vger.kernel.org
Cc: Long Zhao <zl020895@163.com>, linux-kernel@vger.kernel.org, 
 Long Zhao <longzhao@ambarella.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796122012; l=1579;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=sjkc4BEIIpL0AWZ9Lr6A6XnEzRqNV5V1Aj8r41Njoa4=;
 b=/mg8+FgDBf/KsMYX5jcP9oxvEG1Cvw+xdVFjnXEBVZNk73HReBmUkpsepQfCi7UhH47ELdsnz
 cforfSfw/PFADl7cCf1afPo+Xl2AMSmu34BzgKsFxXbz1AMaj6NFCRJ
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

The SoC support, including ARCH_AMBARELLA and the RCT clock ID
header used by the binding example, is in the arm-soc immutable
branch:

https://git.kernel.org/pub/scm/linux/kernel/git/soc/soc.git/log/?h=ambarella/common

Tested on the CV75 EVK via the local cv75-mix branch: the board
boots with CONFIG_I2C_AMBARELLA=y and the four I2C controllers
probe.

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

 .../bindings/i2c/ambarella,cv75-i2c.yaml           |  63 +++
 MAINTAINERS                                        |   7 +
 drivers/i2c/busses/Kconfig                         |  11 +
 drivers/i2c/busses/Makefile                        |   1 +
 drivers/i2c/busses/i2c-ambarella.c                 | 469 +++++++++++++++++++++
 5 files changed, 551 insertions(+)
---
base-commit: 34cf6dafc47441dfb6b356a095b89c3585a93714
change-id: 20261124-cv75-i2c-a1b2c3d4e5f6

Best regards,
--  
Long Zhao <longzhao@ambarella.com>

