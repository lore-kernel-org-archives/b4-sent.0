From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH 0/2] irqchip/meson-gpio: Add Amlogic SC2 support
Date: Sat, 19 Dec 2026 10:50:06 +0000
Message-Id: <20261219-sc2-irqchip-v1-0-597cbd5e5f05@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAF5hJmsC/y2NSw7CMAxEr1J5jSUSPgWuglgkjiFmEYpdUKWqd
 ycBlm8082YGYxU2OHUzKL/F5FEquFUHlEO5MUqqDH7t9867Ixp5FH1SlgGT47TrOVHYHKAuBuW
 rTF/b+fJje8U709gUrRGDMUYNhXKLmixusfA04v+hh2X5AKXv3jqWAAAA
X-Change-ID: 20261219-sc2-irqchip-d1ed57edca38
To: Thomas Gleixner <tglx@kernel.org>, Radu Rendec <radu@rendec.net>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Heiner Kallweit <hkallweit1@gmail.com>, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797677426; l=1156;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=z0G1jeyQsYMX4uDFwFV1NquO5PZ3sEoUTsLuLt/T0Jw=;
 b=RkdOqLIg8WXpWarMCZM91QYrpiSsQeLFoAHJowDjlBYN9ogLzTfV2tHs4Y6MA4def+OmL1/Yr
 QD5tGUdVhCqCoDHFe7qktSEMv/TbeVT2bXNwWvrI2FpC0yPTzo7qXvC
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GPIO interrupt controller on Amlogic SC2 (S905X4) uses the S4
register layout but has 87 GPIO lines instead of 82. Add the SC2
compatible and reuse the S4 configuration with the SC2 line count.

This is part of the initial SC2 platform support. These two patches
apply independently of the other SC2 series.

Testing: Booted next-20261217 with the combined SC2 and thermal patches
on a Jio JMSC200A (S905X4) into Debian 13. The GPIO interrupt controller
probed. I did not test an external GPIO interrupt.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.

---
Mayank Raut (2):
      dt-bindings: interrupt-controller: amlogic,meson-gpio-intc: Add SC2
      irqchip/meson-gpio: Add support for Amlogic SC2

 .../bindings/interrupt-controller/amlogic,meson-gpio-intc.yaml       | 1 +
 drivers/irqchip/irq-meson-gpio.c                                     | 5 +++++
 2 files changed, 6 insertions(+)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261219-sc2-irqchip-d1ed57edca38

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

