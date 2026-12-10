From: Xianwei Zhao <xianwei.zhao@amlogic.com>
Subject: [PATCH v4 0/2] thermal: Support Amlogic C3 thermal
Date: Thu, 10 Dec 2026 05:59:48 +0000
Message-Id: <20261210-c3-thermal-v4-0-ed58dd074bd0@amlogic.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANQ/GmsC/23MSwrDIBSF4a0Ex7XozdOOuo/SgZprIiSxaJCWk
 L3XBAoN7fAc+P6FBPQWA7lkC/EYbbBuSqM4ZUT3cuqQ2jZtAgxKVvOG6pzOPfpRDlSb1jAJSpk
 SSAIPj8Y+99jtnnZvw+z8a29Hvr1/M5FTRqu6MEIKwSvBrnIcXGf1WbuRbKEIXxjggCFhBZBzV
 SisBf7i/IMrDkwccJ6wVqYqRNlAWesjXtf1DU6UKtwgAQAA
X-Change-ID: 20250718-c3-thermal-cfdf0a2bbf52
To: Guillaume La Roque <glaroque@baylibre.com>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>
Cc: linux-pm@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, 
 Xianwei Zhao <xianwei.zhao@amlogic.com>, 
 Liming Xue <liming.xue@amlogic.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796882404; l=1588;
 i=xianwei.zhao@amlogic.com; s=20251216; h=from:subject:message-id;
 bh=nYFjdkLZ8MNOz+gAvLSWOjwiyeofih6bxCEBcKsodyQ=;
 b=c9+t+B4YQmhC3vfD/YI3QKAiJqMwrrS6nYp1zjVspSBdaNUGUWRZTNNqarp7Q2Aej2L99qddY
 JE3d1wxkGNcAKI9RoDN761mHqnVm6qLhG/CMlQnVqJ2Q1a6TJmKSAZ0
X-Developer-Key: i=xianwei.zhao@amlogic.com; a=ed25519;
 pk=dWwxtWCxC6FHRurOmxEtr34SuBYU+WJowV/ZmRJ7H+k=
X-Endpoint-Received: by B4 Relay for xianwei.zhao@amlogic.com/20251216 with auth_id=578
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add Amlogic C3 thermal compatible string, and device node. Use
amlogic,c3-cpu-thermal with amlogic,t7-thermal as a fallback compatible.

Signed-off-by: Xianwei Zhao <xianwei.zhao@amlogic.com>
---
Changes in v4:
- T7 introduced the use_sm method for accessing data, and C3 now follows the same approach as T7.
  This allows the existing driver to meet the requirements without any driver changes.
- Accordingly, the related binding and DTS changes have been updated, and the driver patch has been dropped.
- Since the changes are relatively substantial, the previous tags have been removed, and the patches need to be reviewed again.
- Link to v3: https://lore.kernel.org/r/20261209-c3-thermal-v3-0-cbf64958257c@amlogic.com

Changes in v3:
- No code change, only rebase code and add reviewed-by tags.
- Link to v2: https://lore.kernel.org/r/20250722-c3-thermal-v2-0-b2231b4be79e@amlogic.com

Changes in v2:
- Modify the binding file according to Rob's suggestion.
- Link to v1: https://lore.kernel.org/r/20250718-c3-thermal-v1-0-674f9a991690@amlogic.com

---
Xianwei Zhao (2):
      dt-bindings: thermal: amlogic: Add C3 CPU thermal compatible
      arm64: dts: amlogic: c3: Add tempsensor controller node

 .../devicetree/bindings/thermal/amlogic,thermal.yaml        |  4 ++++
 arch/arm64/boot/dts/amlogic/amlogic-c3.dtsi                 | 13 +++++++++++++
 2 files changed, 17 insertions(+)
---
base-commit: 706f2c822c2e65b77d2be43618f8ad38e89ae495
change-id: 20250718-c3-thermal-cfdf0a2bbf52

Best regards,
-- 
Xianwei Zhao <xianwei.zhao@amlogic.com>

