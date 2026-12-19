From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH 0/2] pmdomain: amlogic: Add SC2 secure power controller
 support
Date: Sat, 19 Dec 2026 11:05:33 +0000
Message-Id: <20261219-sc2-pmdomain-v1-0-2f7aaddbde47@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAP1kJmsC/y2NwQrCMBBEf6Xs2QWTiq3+inhINhu7QtOSrVIo/
 XcT9fiGmTcbKGdhhWuzQea3qEypgDk0QINLD0YJhcEe7dlYc0Eli/MYptFJwr73FFqKXXQtlMm
 cOcr61d3uP9aXfzIt1VEb3imjzy7RUKNq8ydMvC74v+hg3z8oWHRUlwAAAA==
X-Change-ID: 20261219-sc2-pmdomain-88bcd3cf7fa3
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Ulf Hansson <ulfh@kernel.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jianxin Pan <jianxin.pan@amlogic.com>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797678335; l=1772;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=TY8HjwmjvUrfSQF6lymzo+mvF5p8aYzOW14JCAT+tEc=;
 b=X/9OUeQesMPm/v5i2Du6wIRrMtolyayT1q+x0huvW0J9VwFF9zYEWwrBr3/nJ65EHsszCWhHg
 yvM8n7nKLPVAfWPSEeMxKbCNF4XIOFUULd7Okj23s0MC2wPwoyYX1Rk
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) firmware controls 11 power domains. Add their
IDs and the SC2 compatible, then register the domains with the existing
Meson secure power controller driver. Keep the Ethernet domain on for
wake-up, as in the Amlogic vendor kernel.

The binding header uses the firmware IDs from Amlogic's sc2-pd.h [1]
and retains its copyright and (GPL-2.0+ OR MIT) license. This differs
from the GPL-2.0-only alternative preferred by checkpatch.

The forthcoming SC2 device tree includes the header from patch 1.
Could you make that patch available on an immutable branch for the
Amlogic DTS maintainers if the trees need to merge it separately?

Testing: Booted next-20261217 with the combined SC2 and thermal patches
on a Jio JMSC200A (S905X4) into Debian 13. The secure power controller
probed, USB gadget networking worked and Ethernet negotiated 100 Mb/s
full duplex. I did not test suspend or Ethernet wake-up.

[1] https://nest-open-source.googlesource.com/manifest_repos/kernel/+/3826944a9160b6e9b8cc883d9696bc516f4cf019/include/dt-bindings/power/sc2-pd.h

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.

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

