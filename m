From: Nizat Mikayilli <nacht@dxdmail.cc>
Date: Fri, 25 Dec 2026 11:28:18 +0100
Subject: [PATCH 3/3] arm64: defconfig: Enable CS35L45 amplifier driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-gts9wifi-microphones-v1-3-eb9857ca21d5@dxdmail.cc>
References: <20261225-gts9wifi-microphones-v1-0-eb9857ca21d5@dxdmail.cc>
In-Reply-To: <20261225-gts9wifi-microphones-v1-0-eb9857ca21d5@dxdmail.cc>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798194504; l=771;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=VqC8Gz1oDHdLY13kt16nxHYwg7C6Myve11TP40VcdKc=;
 b=qsGsyYhafxiikQl7dOXxrmhjL24v/CWv/Pyg9XjprnSG5gFx2/a6GByHwFtwBlOeVmvw1kMoe
 dGYUnA5WPVTAkUPBOn5tpRn/QAWuoXvdjUIDumslbEMBjO7D5JEDBob
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SM8550-based Samsung Galaxy Tab S9 Wi-Fi uses four CS35L45 speaker
amplifiers. Without their driver the sound card doesn't probe, so the
microphones don't work either. Build it as a module.

Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
 arch/arm64/configs/defconfig | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/configs/defconfig b/arch/arm64/configs/defconfig
index 40202afc5e83..3e54bb2b1eac 100644
--- a/arch/arm64/configs/defconfig
+++ b/arch/arm64/configs/defconfig
@@ -1180,6 +1180,7 @@ CONFIG_SND_SOC_SOF_MT8186=m
 CONFIG_SND_SOC_SOF_MT8195=m
 CONFIG_SND_SOC_AK4613=m
 CONFIG_SND_SOC_AK4619=m
+CONFIG_SND_SOC_CS35L45_I2C=m
 CONFIG_SND_SOC_DA7213=m
 CONFIG_SND_SOC_ES7134=m
 CONFIG_SND_SOC_ES7241=m

-- 
2.56.1

