From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:22:31 +0000
Subject: [PATCH v2] arm64: dts: qcom: sdm845-oneplus-fajita: Route the
 microphones to MCLK
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-fajita-codec-mclk-v2-1-ea85fb076a64@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WPQRKCMAxFr8J0bZRUZNSV93BYtCVIUFunrQwOw
 91t8QAuX+bn5WcWgTxTEOdiFp5GDuxsArkphOmVvRFwm1jIUtaIUoKuoFMDRwXGtWTgaR53wD1
 2qjrpri4PIq2+PHU8rdpr8+Pw1gOZmF05oVUg0F5Z0+dRxp2lKcJ6SErMoZ5DdP6zlhsxy/70G
 BEQiCptlMT2qNWFbHpwy040y7J8AdQuEuzuAAAA
X-Change-ID: 20261122-b4-fajita-codec-mclk-131fa49bf605
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Dylan Van Assche <me@dylanvanassche.be>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082554; l=2321;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=TUA0CbmkHM1JB9Kq8fx4NVdHYn1sXY1xLTp4XrDW9XM=;
 b=okJFIhbjr22n37evR6xhQrkVQJaOgGzHQEAgAgo5rqJjXHIewwdXp+cSsaTCXbamz0mQMMdoq
 vsBvCzO1gbqCVKTvy6QGGbnmpPaGW9T6pC+OMqFqkHcQwbyTahaR1Iy
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The WCD934x MCLK is a DAPM supply widget that the codec driver connects
to nothing, so boards route to it whatever needs it. fajita routes only
RX_BIAS, which only the playback paths use. A capture-only stream
therefore powers the microphone input, ADC, decimator and SLIMbus TX
path, but not the clock they run from, and records digital silence
until a playback stream has been started.

Route each analog microphone input to MCLK, as starqltechn and
matebook-e-2019 already do for their digital microphone inputs.

The OnePlus 6 (enchilada) has the same routing and probably the same
problem; it is left alone because it could not be tested.

Fixes: b7b734286856 ("arm64: dts: qcom: sdm845-oneplus-*: add audio devices")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Tested on a OnePlus 6T on v7.4-rc3: with no playback stream open, the
MCLK widget powers up while RX_BIAS stays off, and the bottom
microphone records signal instead of all zeros.
---
Changes in v2:
- Each MCLK route before its bias route, as starqltechn and matebook-e-2019 order them;
  the routes themselves are unchanged
- Test results below the --- line, not in the commit message
- Changelog: those boards route digital microphones to MCLK, not analog ones
- Sent under my real name; v1 went out as EMCP333
- Link to v1: https://lore.kernel.org/r/20261122-b4-fajita-codec-mclk-v1-1-ee4bca21d8ba@enser.io
---
 arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts b/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts
index e9d1a1c6ac59..7c5a1575e278 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts
@@ -50,10 +50,15 @@ &bq27441_fg {
 &sound {
 	model = "OnePlus 6T";
 	audio-routing = "RX_BIAS", "MCLK",
+			"AMIC1", "MCLK",
 			"AMIC1", "MIC BIAS3",
+			"AMIC2", "MCLK",
 			"AMIC2", "MIC BIAS2",
+			"AMIC3", "MCLK",
 			"AMIC3", "MIC BIAS4",
+			"AMIC4", "MCLK",
 			"AMIC4", "MIC BIAS1",
+			"AMIC5", "MCLK",
 			"AMIC5", "MIC BIAS3";
 };
 

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261122-b4-fajita-codec-mclk-131fa49bf605

Best regards,
--  
Erik Peterson <emcp@enser.io>

