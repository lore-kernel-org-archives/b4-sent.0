From: Cunhao Lu <1579567540@qq.com>
Date: Thu, 03 Dec 2026 13:20:42 +0800
Subject: [PATCH v2] dt-bindings: serial: snps-dw-apb-uart: Add RK3572
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-add-board-ok3572-c-serial-v2-1-4e5205e92e43@qq.com>
X-B4-Tracking: v=1; b=H4sIACn8EGsC/22Nyw6CMBBFf8V07ZiZNiBx5X8YFn0MUh9UWiQaw
 r9LYevyJPeeM4nE0XMSp90kIo8++dAtIPc7YVvdXRm8W1hIlCVJVKCdAxN0dBDuqjhKsJAV+gG
 VUdSgIyZViuX/itz4z+q+1Bunt7mxHbIwL1qfhhC/a3ykvNs6KOW/zkiAgAYbVxVaEfO57w82P
 EU9z/MP6l9w48oAAAA=
X-Change-ID: 20261203-add-board-ok3572-c-serial-8b31f0d1e136
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796275341; l=1440;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=qAARlx264eMG+GLqpq+OxuW42qg7i8K1mcTKXIAKYY0=;
 b=Z1uSgmSAjeq6eMg0OuA747mpZekf/rSY+ARHSUUTaxNVLzgF6gg0n4l6WOdZXes3codTmPNBV
 hw+LlL7w6nPB6fzJqMUaO+ne2KMvYl7jkyv6LflFKjPYdWd4QpB9wy4
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the RK3572 UART compatible using the Synopsys fallback.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
Acked-by: Rob Herring (Arm) <robh@kernel.org>
---
This is one of the subsystem submissions for RK3572 support.

This patch documents the RK3572 UART compatible. The controller uses
the existing snps,dw-apb-uart fallback in Devicetree.
---
Changes in v2:
- Split the original RK3572 support series by subsystem.
- Link to v1:
  https://patch.msgid.link/20261022-add-board-ok3572-c-v1-0-0b0fd85a31ee@qq.com
---
 Documentation/devicetree/bindings/serial/snps-dw-apb-uart.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/serial/snps-dw-apb-uart.yaml b/Documentation/devicetree/bindings/serial/snps-dw-apb-uart.yaml
index e2ca126d58ba..777abf72bcd0 100644
--- a/Documentation/devicetree/bindings/serial/snps-dw-apb-uart.yaml
+++ b/Documentation/devicetree/bindings/serial/snps-dw-apb-uart.yaml
@@ -79,6 +79,7 @@ properties:
               - rockchip,rk3528-uart
               - rockchip,rk3562-uart
               - rockchip,rk3568-uart
+              - rockchip,rk3572-uart
               - rockchip,rk3576-uart
               - rockchip,rk3588-uart
               - rockchip,rv1103b-uart

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261203-add-board-ok3572-c-serial-8b31f0d1e136

Best regards,
--  
Cunhao Lu <1579567540@qq.com>

