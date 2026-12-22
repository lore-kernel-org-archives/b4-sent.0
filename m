From: Anuj Tripathi <anuj.tripathi@oss.qualcomm.com>
Subject: [PATCH 0/2] arm64: dts: qcom: mahua/kalambo: Update tsens thermal
 zones
Date: Tue, 22 Dec 2026 17:36:54 +0530
Message-Id: <20261222-mahua_kalambo_dt_changes-v1-0-021a4fa31b3b@oss.qualcomm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAN5nKmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyMj3dzEjNLE+OzEnMTcpPz4lJJ4iLJi3VQDM1NLMxNL48S0FCWg9oK
 i1LTMCrDR0bG1tQBONy1aagAAAA==
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, anuj.tripathi@oss.qualcomm.com, 
 manaf.pallikunhi@oss.qualcomm.com, gaurav.kohli@oss.qualcomm.com
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797941218; l=1268;
 i=anuj.tripathi@oss.qualcomm.com; s=20261222; h=from:subject:message-id;
 bh=DAlkqVHOQ5iq60sX1Obt1FwCTfdCYYLV5v0TvDdZb0s=;
 b=Ht1Twjb0F8rtOD0fGbC/64NgWLGlDBIQo9folP+oxtrgY5Ls6tAUerQPM3HNi7Kgx/oCKI5E7
 pdBurswsIC6DgJZZ78/1Zrf7t65vB6JTPNNyaV+mOKvTnGvAylcE8gB
X-Developer-Key: i=anuj.tripathi@oss.qualcomm.com; a=ed25519;
 pk=1JuZ92kX+aAIZW1F95wqhbVN5B1IIE+XmkGFlma26bw=
X-Endpoint-Received: by B4 Relay for anuj.tripathi@oss.qualcomm.com/20261222 with auth_id=1961
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes the thermal zone description for Mahua and its
derivative Kalambo.

The first patch adds GPU cooling bindings to the Mahua-specific GPUSS
thermal zones, which were never wired up for GPU throttling.

The second patch drops the thermal sensors and thermal zones that are
inherited from Glymur and Mahua but are not present on Kalambo. To make
this possible, labels are added to the affected thermal zone nodes in
the Glymur and Mahua DTSI files so Kalambo can delete them. It also moves
the remaining GPUSS thermal zones to their Kalambo sensor channels.

Signed-off-by: Anuj Tripathi <anuj.tripathi@oss.qualcomm.com>
---
Anuj Tripathi (2):
      arm64: dts: qcom: mahua: Fix GPUSS 2-4 thermal zones
      arm64: dts: qcom: kalambo: Drop absent thermal zones

 arch/arm64/boot/dts/qcom/glymur.dtsi  | 42 ++++++++++++++---------------
 arch/arm64/boot/dts/qcom/kalambo.dtsi | 41 ++++++++++++++++++++++++++++
 arch/arm64/boot/dts/qcom/mahua.dtsi   | 51 ++++++++++++++++++++++++++---------
 3 files changed, 101 insertions(+), 33 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261222-mahua_kalambo_dt_changes-e06596493afd

Best regards,
-- 
Anuj Tripathi <anuj.tripathi@oss.qualcomm.com>

