From: Liu Yufei <lyf98405@gmail.com>
Subject: [PATCH 0/2] i2c: Add HiSilicon Hi3516CV610 I2C controller support
Date: Mon, 28 Dec 2026 17:01:02 +0800
Message-Id: <20261228-b4-hi3516cv610-i2c-v1-0-73099003ab35@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAE4lMmsC/yWMQQ7CIBBFr9LM2kkAW2K8inHBwCDjAg3TNiZN7
 27R5fv5722g3IQVrsMGjVdRedUD7GmAWEJ9MEo6GJxx3jp3QRqxyHmyPq7eGhQX0WSaKJEPYw5
 wiO/GWT6/6O3+Z13oyXHupf6goIzUQo2lT2lW2PcvwOK564wAAAA=
X-Change-ID: 20261228-b4-hi3516cv610-i2c-0fb5bdb6a4fa
To: Andi Shyti <andi.shyti@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-i2c@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Liu Yufei <lyf98405@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798448463; l=1589;
 i=lyf98405@gmail.com; s=20261028; h=from:subject:message-id;
 bh=LEVl2B2nulrnbUOSp6CpqBMzfhcpFXg3/IgEeoiq/oc=;
 b=w2l/dnhMKaOLDMqniHoAKWn4ktRZB1SB7jTevdRukhHULCuAOBIAFxJrkeoB3z9nuZJL9hRFL
 BAKJCSVyUZQAGKTEqB91DtevqkseZF+xuAx4U83JEXJn9PeU2bKhs/7
X-Developer-Key: i=lyf98405@gmail.com; a=ed25519;
 pk=lc+pS6pGKgsSIrWd9Plh5gs4dnZRQT6qkyv+hvAy7hs=
X-Endpoint-Received: by B4 Relay for lyf98405@gmail.com/20261028 with auth_id=1873
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds Devicetree bindings and a driver for the HiSilicon
Hi3516CV610 I2C controller.

The controller implements a hardware timing command sequence engine with
64-byte TX/RX FIFOs, supporting standard (100 kHz) and fast (400 kHz)
modes, single read/write transfers, and combined write-then-read transfers
via repeated START.

Tested on a HiSilicon Hi3516CV610 DEMB board against an on-panel Hynitron
CST3530 touch controller (address 0x58 on I2C1), covering single-byte
read/write, combined write-then-read (50 bytes and 72 bytes across FIFO
watermarks and full FIFO depth), and NACK/arbitration-lost error handling.

Public TRM: https://gitcode.com/HiSpark/Hi3516CV610

To: Andi Shyti <andi.shyti@kernel.org>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
Cc: linux-i2c@vger.kernel.org
Cc: devicetree@vger.kernel.org
Cc: linux-kernel@vger.kernel.org

---
Liu Yufei (2):
      dt-bindings: i2c: Add HiSilicon Hi3516CV610 I2C controller
      i2c: hi3516cv610: Add HiSilicon Hi3516CV610 I2C controller driver

 .../bindings/i2c/hisilicon,hi3516cv610-i2c.yaml    |  58 +++
 drivers/i2c/busses/Kconfig                         |  10 +
 drivers/i2c/busses/Makefile                        |   1 +
 drivers/i2c/busses/i2c-hi3516cv610.c               | 529 +++++++++++++++++++++
 4 files changed, 598 insertions(+)
---
base-commit: c03c1a14507dfaf8b856c2608f9ac216021fc222
change-id: 20261228-b4-hi3516cv610-i2c-0fb5bdb6a4fa

Best regards,
--  
Liu Yufei <lyf98405@gmail.com>

