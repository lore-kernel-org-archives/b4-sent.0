From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:21:47 +0000
Subject: [PATCH v3] arm64: dts: qcom: sdm845-oneplus-fajita: Add the
 battery's design energy
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-fajita-battery-energy-v3-1-a08052d5ecfd@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42PQW6DMBBFrxJ53WnxxIDoqveIsrDNJzgLE9kOA
 kXcPTZdtKsoyzeaef/PQ0QEhyi+Dw8RMLvoJp/h+HEQdtT+AnJ9ZsEVN1Iyk1E06KtLmoxOCWE
 leITLSspyg75GV1e1yOe3gMEtu/p0/uV4N1fYVHxlw+gIMkF7O5ZRwS+PJdEexizL0uhimsK6F
 5xlkb3RZZYkyaIZqr7pOtXiBz4/+ukmUarM/OfJMS88nD3S2CNXrUJbq3+ebdueWkhY3D4BAAA
 =
X-Change-ID: 20261122-b4-fajita-battery-energy-4c26ed5e9505
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Rinat Muhamedgaliev <rinat.muhamedgaliev@gmail.com>, 
 Hex Lindqvist <hex@freenixos.com>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082516; l=1938;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=n6vb6djWGDFqlTOz3Py/VPtnqCxwhdGH9c3rRZK6rC4=;
 b=lu2UjtuVYOhasKEjLQR8EEa7OGp69yGcQAbN+0gX/MCKgbGJOg6+RodLMCJ6E+ypSRYQbbiAC
 3JpuUEfVaqtDR93ywkpZBNM7GFcHRXVHBoeDDTWLDD6CFjiMPLxJXmH
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The fajita battery node has charge-full-design-microamp-hours but no
energy-full-design-microwatt-hours. bq27xxx programs the design
capacity and design energy into the bq27411 data memory only when both
are given, so it programs neither and warns at every probe:

  bq27xxx-battery 10-0055: missing battery:energy-full-design-microwatt-hours

Add the design energy: the node's 3700 mAh at the BLP685 pack's rated
3.85 V is 14245 mWh (the pack label gives 14.24 Wh typical).

Fixes: 12dfb002ca01 ("arm64: dts: qcom: sdm845-oneplus-*: add fuel gauge")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Tested on a OnePlus 6T with a bq27411 gauge (DeviceType 0x0421): the
first boot with this change, on a 6.18-based kernel, logs "update
design-energy to 14245" and no warning; later boots, including
v7.4-rc3, log "design-energy has 14245", and energy_full_design reads
14245000.
---
Changes in v3:
- Move the test results out of the commit message (Konrad)
- Add the Fixes tag (sashiko-bot)
- Link to v2: https://lore.kernel.org/r/20261221-b4-fajita-battery-energy-v2-1-1bc32074e754@enser.io
---
 arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts b/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts
index e9d1a1c6ac59..dc3a7a8f97ba 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts
@@ -16,6 +16,7 @@ battery: battery {
 		compatible = "simple-battery";
 
 		charge-full-design-microamp-hours = <3700000>;
+		energy-full-design-microwatt-hours = <14245000>;
 		voltage-min-design-microvolt = <3400000>;
 		voltage-max-design-microvolt = <4400000>;
 

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261122-b4-fajita-battery-energy-4c26ed5e9505

Best regards,
--  
Erik Peterson <emcp@enser.io>

