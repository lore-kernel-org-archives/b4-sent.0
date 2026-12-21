From: Xianwei Zhao <xianwei.zhao@amlogic.com>
Subject: [PATCH v7 0/3] Add PWM support Amlogic S7 S7D S6
Date: Mon, 21 Dec 2026 10:57:58 +0000
Message-Id: <20261221-s6-s7-pwm-v7-0-44a0e167d1a0@amlogic.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIADYGKWsC/23NTW7DIBCG4atErEsFg4fBXfUeVRf8Jkh1HJnKS
 RX57sWRWlO5yw94Xu6sxCnHwl4OdzbFOZc8nuugpwPzJ3s+Rp5D3QwEaKEAedG8EL9cBw5GajT
 OGFKa1feXKaZ8e7Te3us+5fI5Tl+P9CzX05+Kbiqz5IJripAIXG+cf7XDx3jM/tmPA1s7M2y2E
 9BaWC1S8LHe9Kj3Vm0WQbZWVYvkBKnkbIppb7vNGqDWdtUGMBaEREkU9hZ/rZRKtBarVb3uFQb
 ozX9Wb7Z+0FpdLQnlvVShCxb/2mVZvgEBELBB0AEAAA==
X-Change-ID: 20260325-s6-s7-pwm-281658b88736
To: =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <ukleinek@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: linux-pwm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, Xianwei Zhao <xianwei.zhao@amlogic.com>, 
 Junyi Zhao <junyi.zhao@amlogic.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Alexandre Mergnat <amergnat@baylibre.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797850680; l=2120;
 i=xianwei.zhao@amlogic.com; s=20251216; h=from:subject:message-id;
 bh=NAycCXgrU6PQtHmcFYeBdE2sNXFa0DEbyGJUtbCuBjY=;
 b=1f6A7wemlBF9y3cfw/LauUpxxiGrPm95gkrwQuWM+STF9Po6oqnL4//KOYpkWXKHfAdsOhrPM
 Yt3tPaunDBQCye3b5+t9k40GIdzXObkm8wR9XcW6XjUcz4oQx6Vm/je
X-Developer-Key: i=xianwei.zhao@amlogic.com; a=ed25519;
 pk=dWwxtWCxC6FHRurOmxEtr34SuBYU+WJowV/ZmRJ7H+k=
X-Endpoint-Received: by B4 Relay for xianwei.zhao@amlogic.com/20251216 with auth_id=578
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add bindings and driver support Amlogic S7/S7D/S6 SoCs.

Signed-off-by: Xianwei Zhao <xianwei.zhao@amlogic.com>
---
Changes in v7:
- Use MESON_NUM_PWMS instead of 2.
- Link to v6: https://lore.kernel.org/r/20261201-s6-s7-pwm-v6-0-703cc13d4da5@amlogic.com

Changes in v6:
- Drop the subject of [1/3] redundant characters "bindings".
- A maximum limit of 2 for npwm in func probe [2/3] and update the commit message.
- Link to v5: https://lore.kernel.org/r/20261130-s6-s7-pwm-v5-0-396935d2987d@amlogic.com

Changes in v5:
- Since [3/4] has already been merged, drop it from the series.
- Update the commit message of [2/4] to better match the actual change.
- In [4/4], add the missing space in the commit message and move private_data to a more appropriate location.
- Link to v4: https://lore.kernel.org/r/20260827-s6-s7-pwm-v4-0-d28a2015177d@amlogic.com

Changes in v4:
- It is divided into three submissions based on the function-driven part.
- Merge and modify functions for init clocks, According to Alexandre's suggestion.
- Link to v3: https://lore.kernel.org/r/20260521-s6-s7-pwm-v3-0-57b073fbafef@amlogic.com

Changes in v3:
- Use npwm instead of single_pwm in priv_data and format adjustments.
- Link to v2: https://lore.kernel.org/r/20260402-s6-s7-pwm-v2-0-657dce040956@amlogic.com

Changes in v2:
- Simpler s7 clock desc, and drop the example in bindings.
- Make minor changes to probe based on Martin's suggestion.
- Link to v1: https://lore.kernel.org/r/20260326-s6-s7-pwm-v1-0-67e2f72b98bc@amlogic.com

---
Junyi Zhao (1):
      dt-bindings: pwm: amlogic: Add S6, S7 and S7D PWM

Xianwei Zhao (2):
      pwm: meson: add the PWM count driver data
      pwm: meson: Add support for Amlogic S7

 .../devicetree/bindings/pwm/pwm-amlogic.yaml       | 19 ++++++++++++++
 drivers/pwm/pwm-meson.c                            | 30 +++++++++++++++++++---
 2 files changed, 46 insertions(+), 3 deletions(-)
---
base-commit: ed17ca6b91b8258eb5fe023992875cbb54d04614
change-id: 20260325-s6-s7-pwm-281658b88736

Best regards,
-- 
Xianwei Zhao <xianwei.zhao@amlogic.com>

