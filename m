From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH 0/2] soc: amlogic: Add Amlogic SC2 identification
Date: Sun, 20 Dec 2026 13:22:38 +0000
Message-Id: <20261220-sc2-soc-v1-0-0aa7688ec65a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJ7WJ2sC/yWMQQ6CMBBFr0Jm7STtUCF6FeOiUwcpi2I6YEgId
 7eV5ft5/+2gkqMo3JsdsnyjxjkVsJcGwujTWzC+CgMZ6iyRQQ2EOgfszdVR6288tA6K/ckyxO1
 fejxP1pUnCUu9V4O9CnL2KYx1qiF2mGRb8KzbHo7jB3d6s1uSAAAA
X-Change-ID: 20261220-sc2-soc-705423a9bf34
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797772960; l=1270;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=qJrfqrn7besRW5ha5C/KH2jtxkRVKXwB5THMiH8HS8U=;
 b=zzrDI86TIJSC6uf9K2cx1r4bqHxk5T7+sbT3n5eTOvhjIwTaTl+6s6RJVeRz7fnuoKFuNjPer
 E9YKa23Xf1rD59jJohu44DDWiZwgqzz9k1ONQNbitCkv5zh0UsrPkI8
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) is a sibling of the S4 (S905Y4/S805X2) with the
same peripheral register map for most blocks. Mainline has no SC2
support yet; this is part of a set of small series adding it, ending
with the SC2 SoC and Jio JMSC200A board device trees.

Identify the SC2 family and S905X4 package in socinfo and document
the SC2 AO secure syscon with the existing Meson GX fallback.

Testing: Built on next-20261217 with the combined SC2 series.
The revised device tree has not yet been booted on the board.
On an earlier build with these socinfo changes, a Jio JMSC200A
reported SC2 (S905X4), revision 32:d - 2:a.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.

---
Mayank Raut (2):
      soc: amlogic: meson-gx-socinfo: Add SC2 and S905X4
      dt-bindings: arm: amlogic: meson-gx-ao-secure: Add Amlogic SC2

 .../devicetree/bindings/arm/amlogic/amlogic,meson-gx-ao-secure.yaml     | 1 +
 drivers/soc/amlogic/meson-gx-socinfo.c                                  | 2 ++
 2 files changed, 3 insertions(+)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261220-sc2-soc-705423a9bf34

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

