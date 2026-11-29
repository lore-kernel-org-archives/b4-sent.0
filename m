From: =?utf-8?q?Alexandru_Andrie=C8=99?= <alex.andries.aa@gmail.com>
Subject: [PATCH 0/2] arm64: dts: qcom: sm8350: Add Xiaomi MIX 4
Date: Sun, 29 Nov 2026 20:17:28 +0100
Message-Id: <20261129-upstream-sm8350-xiaomi-odin-v1-v1-0-4711c4fec4bd@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNQQ6CMBBA0auQWTtJpyoBr2JY1HbQMWlLOkBIC
 He36vJt/t9BuQgr3JodCq+iklMFnRrwL5eejBKqwRrbEtkel0nnwi6ixu58NbiJy1EwB0m4EvI
 YyLcXb7reQI1MhUfZfoP78Lcujzf7+VuF4/gApnJ+4oIAAAA=
X-Change-ID: 20261129-upstream-sm8350-xiaomi-odin-v1-efd1c64c0890
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 =?utf-8?q?Alexandru_Andrie=C8=99?= <alex.andries.aa@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795979865; l=1283;
 i=alex.andries.aa@gmail.com; s=20261118; h=from:subject:message-id;
 bh=F/Kq38xn87H6TZZNt8FpOqb+KRmsVtOGPHJXWi3TDFQ=;
 b=ECh2zn8kKnPuHRiaPCOe7mPMuGpAfCxwJ+AD8j1VAYZ/yOPcKnc3wq6PkYerItoDUdLh5H18u
 GU7+MXbJSW2BPVd8yWJalcQd9u54+X1wqFpIMGu/d8B/FnwUWKadKc/
X-Developer-Key: i=alex.andries.aa@gmail.com; a=ed25519;
 pk=kNAqgavfB7uUd1mA8o8TszhGxzyqBwY71PGO/oK4v84=
X-Endpoint-Received: by B4 Relay for alex.andries.aa@gmail.com/20261118 with auth_id=1564
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds initial devicetree binding and board support for the
Xiaomi MIX 4 (xiaomi,odin), powered by the Qualcomm Snapdragon 888+
(SM8350) SoC, enabling hardware supported by upstream drivers and
bindings (regulators, PM8008I, PMK8350 RTC/VADC/thermistors, keys,
flash LED, UFS, USB 2.0 Type-C OTG, WCN6855 Wi-Fi/BT, GPU, Iris,
remoteprocs, NFC, and SPI IR LED). Display, touchscreen, audio,
haptics, and cameras will follow once their dependencies land.

Drafted and validated with assistance from Gemini 4 Neon (via
Antigravity). Verified with dt_binding_check, W=1 CHECK_DTBS=y (0
warnings), and boot-tested on hardware.

Signed-off-by: Alexandru Andrieș <alex.andries.aa@gmail.com>
---
Alexandru Andrieș (2):
      dt-bindings: arm: qcom: Document Xiaomi MIX 4 (odin)
      arm64: dts: qcom: sm8350: Add Xiaomi MIX 4

 Documentation/devicetree/bindings/arm/qcom.yaml |    1 +
 arch/arm64/boot/dts/qcom/Makefile               |    1 +
 arch/arm64/boot/dts/qcom/sm8350-xiaomi-odin.dts | 1396 +++++++++++++++++++++++
 3 files changed, 1398 insertions(+)
---
base-commit: f4585067150b85e33f60876149a6e742928da75e
change-id: 20261129-upstream-sm8350-xiaomi-odin-v1-efd1c64c0890

Best regards,
--  
Alexandru Andrieș <alex.andries.aa@gmail.com>

