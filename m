From: Mayank Raut <msingh2127@gmail.com>
Date: Mon, 21 Dec 2026 09:32:54 +0000
Subject: [PATCH] dt-bindings: pwm: amlogic: Add Amlogic SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-sc2-pwm-v1-1-c99b6ad31f84@gmail.com>
X-B4-Tracking: v=1; b=H4sIAEXyKGsC/yWMQQ6CMBBFr0Jm7SS20pJ4FeOiUwYZEyvpgJIQ7
 m4ry/fz/ttAOQsrXJsNMn9E5Z0KmFMDcQzpwSh9YbBn6421BjVanL4v9J6G1vWdcxcDxZ4yD7L
 +S7f7wbrQk+Nc79WgoIyUQ4pjnWqIWky8znjUTQf7/gP9oN7ukgAAAA==
X-Change-ID: 20261221-sc2-pwm-66bf45d75531
To: =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <ukleinek@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Heiner Kallweit <hkallweit1@gmail.com>, linux-pwm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797845576; l=1741;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=emXePU3wkFRgafMV2vxG3wgCgFPGRVAg2cLWQKKVt8o=;
 b=WRNQKuFzsahU5DXWAp+v3RH6nGsRDmRaC56KaJAB9Z+Luj4yWf0tL0aLWq78qAs5RYQNt7b9/
 hUM5HtlHXZ7C2TDhmbA4S+kal7YgEDvgxvlSZ40EyIUh5DdbWeVogCE
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) PWM controller takes a separate input clock
for each of its two channels, as on S4. Use amlogic,meson-s4-pwm as
the fallback so the existing driver can use the per-channel clocks.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
The Amlogic SC2 (S905X4) is a sibling of the S4 (S905Y4/S805X2) with the
same peripheral register map for most blocks. Mainline has no SC2
support yet; this is part of a set of small series adding it, ending
with the SC2 SoC and Jio JMSC200A board device trees.

Testing: Built on next-20261217 with the combined SC2 series.
The revised device tree has not yet been booted on the board.
With the earlier SC2 compatible spelling and the same S4 fallback,
PWM E reported a period of 30518 ns on a Jio JMSC200A.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.
---
 Documentation/devicetree/bindings/pwm/pwm-amlogic.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/pwm/pwm-amlogic.yaml b/Documentation/devicetree/bindings/pwm/pwm-amlogic.yaml
index c337d85da40f..3c27d6971fcb 100644
--- a/Documentation/devicetree/bindings/pwm/pwm-amlogic.yaml
+++ b/Documentation/devicetree/bindings/pwm/pwm-amlogic.yaml
@@ -42,6 +42,7 @@ properties:
               - amlogic,a4-pwm
               - amlogic,a5-pwm
               - amlogic,c3-pwm
+              - amlogic,sc2-pwm
               - amlogic,t7-pwm
               - amlogic,meson-a1-pwm
           - const: amlogic,meson-s4-pwm

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261221-sc2-pwm-66bf45d75531

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

