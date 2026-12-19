From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH 0/2] reset: amlogic: Add Amlogic SC2 support
Date: Sat, 19 Dec 2026 10:59:08 +0000
Message-Id: <20261219-sc2-reset-v1-0-74419932c585@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAHxjJmsC/y3MQQrCMBCF4auUWTvQBBvRq4iLzHRqx0WUTJRC6
 d1NrMv/8fhWMMkqBpduhSwfNX2mGu7QAc8x3QV1rA2+98F5d0Zjj1lMCnIcXeCBqQ8T1P8ry6T
 Lz7re9rY3PYRLA9qDoglSjonnNjWKjphkKfj3T7BtX3ibNm2UAAAA
X-Change-ID: 20261219-sc2-reset-cad16c5cb06f
To: Philipp Zabel <p.zabel@pengutronix.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797677955; l=1102;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=q6KWkwDRX7XSDYmCvbQF5wcJIEJprdt10pWyu4Cougw=;
 b=d+t9UkRV8z1J2nE7DNxZ4N8Yq17GKSElikSiA27cTGDV3Gjl5IE+xnVC98TEQ/AHCq5cTcCj8
 L/RCB352+E4CwRqRCRlpwEiXNBjt+Za5YEYO5vpiHJVii9jiCCJd4xy
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) reset controller uses the S4 register layout
and the same indices for the reset lines common to both SoCs. Add the
SC2 compatible and reuse the S4 reset controller parameters.

These two patches apply independently of the other SC2 series.

Testing: Booted next-20261217 with the combined SC2 and thermal patches
on a Jio JMSC200A (S905X4) into Debian 13. The reset controller probed
and SSH worked over the USB gadget link. I did not test each reset
line individually.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.

---
Mayank Raut (2):
      dt-bindings: reset: amlogic,meson-reset: Add SC2
      reset: amlogic: Add SC2 reset controller

 Documentation/devicetree/bindings/reset/amlogic,meson-reset.yaml | 1 +
 drivers/reset/amlogic/reset-meson.c                              | 1 +
 2 files changed, 2 insertions(+)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261219-sc2-reset-cad16c5cb06f

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

