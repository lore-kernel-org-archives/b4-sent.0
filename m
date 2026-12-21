From: Mayank Raut <msingh2127@gmail.com>
Date: Mon, 21 Dec 2026 09:38:20 +0000
Subject: [PATCH] dt-bindings: serial: amlogic,meson-uart: Add Amlogic SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-sc2-uart-v1-1-8e735643e1c2@gmail.com>
X-B4-Tracking: v=1; b=H4sIAIvzKGsC/yWMQQ7CMAwEv1L5jCViCCC+gjg4rtuGQ0BxiipV/
 TsJPc5qdlYwzVEN7t0KWb/R4jtVcIcOZOI0Ksa+MtCRLo7IoQnhzLmg7083z15ESKDqn6xDXP6
 px3Nnm8NLpbR/MwKbYsicZGpTK4UzJl0K7nl3hW37AZ7+qKKTAAAA
X-Change-ID: 20261221-sc2-uart-5d385a5ccc2c
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797845902; l=1794;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=huqfURNs+2fqXcKXBNHOA/X13vwoYqZvcCPoDF7OoH8=;
 b=XL971UlDl9NvMYmecj0Yx0hRueo89Fpv+PUgAfuZVzOR3JuwWI79ftMbn8x5wjV1RKwbhXkd0
 0oUC0WcN8woAe7z78LanacL1rtEavrR2dG8iS6g8ZawVt/OOfa4453i
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) UART supports the same divide-by-two mode
for the crystal clock as S4. Use amlogic,meson-s4-uart as the fallback
so the existing driver can select this mode for baud rate generation.

Link: https://nest-open-source.googlesource.com/manifest_repos/kernel/+/3826944a9160b6e9b8cc883d9696bc516f4cf019/drivers/amlogic/uart/meson_uart.c#349
Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
The Amlogic SC2 (S905X4) is a sibling of the S4 (S905Y4/S805X2) with the
same peripheral register map for most blocks. Mainline has no SC2
support yet; this is part of a set of small series adding it, ending
with the SC2 SoC and Jio JMSC200A board device trees.

Testing: Built on next-20261217 with the combined SC2 series.
The revised device tree has not yet been booted on the board.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.
---
 Documentation/devicetree/bindings/serial/amlogic,meson-uart.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/serial/amlogic,meson-uart.yaml b/Documentation/devicetree/bindings/serial/amlogic,meson-uart.yaml
index a2702319685d..037d73e38c29 100644
--- a/Documentation/devicetree/bindings/serial/amlogic,meson-uart.yaml
+++ b/Documentation/devicetree/bindings/serial/amlogic,meson-uart.yaml
@@ -60,6 +60,7 @@ properties:
               - amlogic,s6-uart
               - amlogic,s7-uart
               - amlogic,s7d-uart
+              - amlogic,sc2-uart
               - amlogic,t7-uart
           - const: amlogic,meson-s4-uart
 

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261221-sc2-uart-5d385a5ccc2c

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

