From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH v2 0/2] pmdomain: amlogic: Add SC2 secure power controller
 support
Date: Tue, 22 Dec 2026 09:08:09 +0000
Message-Id: <20261222-sc2-pmdomain-v2-0-9fd7065c6aec@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPk9KmsC/3WOyw6CMBBFf4V07RhaiEVX/Idh0ccUaqQlLRIM4
 d9t0a3Lc3PnzN1IxGAxkluxkYCLjda7BOxUEDUI1yNYnZiwkl0oo1eIisE0aj8K66BppNKVMty
 IiqSTKaCx66G7d1+OL/lANWdHbkgREWQQTg05yjZZg8N1ht8LnmuDjbMP72PWQrPuz4KFQgnMc
 CG0lhpr3vYpf56VH0m37/sH7qIcLOEAAAA=
X-Change-ID: 20261219-sc2-pmdomain-88bcd3cf7fa3
In-Reply-To: <20261219-sc2-pmdomain-v1-0-2f7aaddbde47@gmail.com>
References: <20261219-sc2-pmdomain-v1-0-2f7aaddbde47@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Ulf Hansson <ulfh@kernel.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jianxin Pan <jianxin.pan@amlogic.com>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, 
 Xianwei Zhao <xianwei.zhao@amlogic.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930490; l=2474;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=VoI70P3FlglUVLv4e+i3ayv91RAP5qZGoRCODbH1Mes=;
 b=1xjrOr9wTPtI1AtSg+6JQyzxWAkBZxePUb9VoSkcp3ETCZ8iSK1nSg0EM5bl8kfeBJJh8Vzka
 MtDkXLEfk5kDGse5CqIZcJDOzkyDh1PsBziw64dKL3CK51prmIPQnLx
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) firmware controls 11 power domains. Add their
IDs and the SC2 compatible, then register the domains with the existing
Meson secure power controller driver. Keep the Ethernet domain on for
wake-up, as in the Amlogic vendor kernel.

The SC2 device tree needs the power IDs from patch 1. Please make
the binding patch available on an immutable branch if needed.

The ID header in patch 1 is adapted from Amlogic's dual-licensed
sc2-pd.h [1], keeping its copyright notice.

Testing: Booted the combined SC2 series on next-20261217 on a Jio
JMSC200A. Unused clock and power domain shutdown were disabled.
The secure power controller probed and Ethernet negotiated 100 Mb/s
full duplex. Suspend and Ethernet wake-up were not tested.

[1] https://nest-open-source.googlesource.com/manifest_repos/kernel/+/3826944a9160b6e9b8cc883d9696bc516f4cf019/include/dt-bindings/power/sc2-pd.h

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
review, builds, hardware tests and drafting the submission.

---
Changes in v2:
- Use amlogic,sc2-pwrc in the binding and driver.
- Use GPL-2.0-only OR MIT for the adapted domain ID header.
- Move the source reference from the commit message to this letter.
- Link to v1: https://lore.kernel.org/r/20261219-sc2-pmdomain-v1-0-2f7aaddbde47@gmail.com

To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Neil Armstrong <neil.armstrong@linaro.org>
To: Kevin Hilman <khilman@baylibre.com>
To: Jerome Brunet <jbrunet@baylibre.com>
To: Martin Blumenstingl <martin.blumenstingl@googlemail.com>
To: Jianxin Pan <jianxin.pan@amlogic.com>
To: Ulf Hansson <ulfh@kernel.org>
Cc: devicetree@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-amlogic@lists.infradead.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-pm@vger.kernel.org

---
Mayank Raut (2):
      dt-bindings: power: amlogic,meson-sec-pwrc: Add SC2
      pmdomain: amlogic: meson-secure-pwrc: Add SC2

 .../bindings/power/amlogic,meson-sec-pwrc.yaml     |  1 +
 drivers/pmdomain/amlogic/meson-secure-pwrc.c       | 25 ++++++++++++++++++++++
 include/dt-bindings/power/amlogic,sc2-pwrc.h       | 21 ++++++++++++++++++
 3 files changed, 47 insertions(+)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261219-sc2-pmdomain-88bcd3cf7fa3

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

