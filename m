From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:49:38 +0000
Subject: [PATCH v2] arm64: dts: qcom: sdm845-oneplus-fajita: Add the
 battery's design energy
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-fajita-battery-energy-v2-1-1bc32074e754@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42PQQ6CMBBFr2K6dpQ2UIMr72FYtOUDZVFMWwmEc
 Hdb9AAu3+TPmz8bC/AWgd1PG/OYbbCTSyDOJ2YG5XqQbRMzUQjJuRCkS+rUaKMirWKEXwkOvl+
 pNEKirVBXRcXS+sujs8uhfjZfDm89wsTsywmtAkh75cyQRxmvDkuk37EihwYb4uTXo+DMs+yPL
 jMnTgayK1pZ1+UND7j06MVOrNn3/QMnYWqq9gAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839397; l=2015;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=nDR0SQ7ze0TbKouQjy2jAkWuOGgN76N+MUhttyurTFc=;
 b=lrKpbiTK8UZhfMC4f7dpCjqUCyNht58JL5K+9ZJj7eykpWnS96NGe7cLAsSyJxaUx2+2wC8Wl
 Q3MmlIacvPoCQtDyUhmKkP7sCAOegcCY4K1RAUfFRdn1GhduXQGeVP9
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

Tested on a OnePlus 6T with a bq27411 gauge (DeviceType 0x0421): the
first boot with this change, on a 6.18-based kernel, logs "update
design-energy to 14245" and no warning; later boots, including
v7.4-rc3, log "design-energy has 14245", and energy_full_design reads
14245000.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
Changes in v2:
- Shorter changelog; the test kernels named
- Sent under my real name; v1 went out as EMCP333
- Link to v1: https://lore.kernel.org/r/20261122-b4-fajita-battery-energy-v1-1-ce6f0d69947e@enser.io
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
base-commit: 909ef7a9a30fa139e69e555e3606680f5cca7726
change-id: 20261122-b4-fajita-battery-energy-4c26ed5e9505

Best regards,
--  
Erik Peterson <emcp@enser.io>

