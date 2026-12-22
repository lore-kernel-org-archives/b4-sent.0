From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH v2 0/2] irqchip/meson-gpio: Add Amlogic SC2 support
Date: Tue, 22 Dec 2026 09:07:37 +0000
Message-Id: <20261222-sc2-irqchip-v2-0-7e272c4024ac@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANk9KmsC/22Oyw6CMBBFf4V07RharYgr/8Ow6GOgY6RgiwRD+
 HcpunR5JveeuTOLGAgju2QzCzhSpM6vIHYZM075BoHsykzk4sQFLyEaARSexlEPlqOVBVqjDme
 2NvqANU2b7VZ9Ob70Hc2QFCmhVUTQQXnj0inJ9BE8TgP8PhQp5igOXXhvq0aedP8HjBxykGVht
 JUo61xem1bRY2+6llXLsnwAHRm0498AAAA=
X-Change-ID: 20261219-sc2-irqchip-d1ed57edca38
In-Reply-To: <20261219-sc2-irqchip-v1-0-597cbd5e5f05@gmail.com>
References: <20261219-sc2-irqchip-v1-0-597cbd5e5f05@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930459; l=1937;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=UZs2vQtuGI9V5mYVUzLtZMgNPBevqTUWaoHsV3fVmqU=;
 b=m+RCsdplo7TOM1WaVtuI8wBowRxCNC7GvbXjqsB0QOk+uh2GwJnrL0AkmJMx5f2Gl6xPrpL6I
 L4WMMaWXkk/BhKVE45LHCpfckhu3Pj9Q7JmM8BRPPKotS4xAJP7Pmbo
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GPIO interrupt controller on Amlogic SC2 (S905X4) uses the S4
register layout but has 87 GPIO lines instead of 82. Add the SC2
compatible and reuse the S4 configuration with the SC2 line count.

This is part of the initial SC2 platform support. These two patches
apply independently of the other SC2 series.

Testing: Booted the combined SC2 series on next-20261217 on a Jio
JMSC200A. Unused clock and power domain shutdown were disabled.
The GPIO interrupt controller probed. I did not test an external
GPIO interrupt.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
review, builds, hardware tests and drafting the submission.

---
Changes in v2:
- Use amlogic,sc2-gpio-intc in the binding and the driver.
- Link to v1: https://lore.kernel.org/r/20261219-sc2-irqchip-v1-0-597cbd5e5f05@gmail.com

To: Thomas Gleixner <tglx@kernel.org>
To: Radu Rendec <radu@rendec.net>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Neil Armstrong <neil.armstrong@linaro.org>
To: Kevin Hilman <khilman@baylibre.com>
To: Jerome Brunet <jbrunet@baylibre.com>
To: Martin Blumenstingl <martin.blumenstingl@googlemail.com>
To: Heiner Kallweit <hkallweit1@gmail.com>
Cc: linux-kernel@vger.kernel.org
Cc: devicetree@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-amlogic@lists.infradead.org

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

