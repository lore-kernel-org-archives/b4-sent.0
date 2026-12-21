From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:48:58 +0000
Subject: [PATCH v2] ARM: dts: qcom: msm8974-hammerhead: Link the fuel gauge
 to its charger
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-hammerhead-gauge-supply-v2-1-6dd427d1acd4@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42PQQ6CMBBFr0K6drStBtSV9zAspmWgNVJICwRCu
 LstegCXb/Lz/p+VBfKWArtnK/M02WA7F0EeMqYNuobAVpGZ5DIXQkpQFzDYtuQNYQUNjjESxr5
 /L5Brrmspzki8ZlHQe6rtvMuf5ZfDqF6kh2RMCYWBQHl02qRTwpOjeYBfHU8hY8PQ+WWfOIkk+
 2vNJEBAQVjwK5G4YfEgF5892o6V27Z9AOBWkhb6AAAA
X-Change-ID: 20261122-b4-hammerhead-gauge-supply-6c0cf213ae0f
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839363; l=1916;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=LiHwfTaik9K8qw4LAF2HxUwNoL310SBHDCtsKL3dwOA=;
 b=ffI6si/6ModDvE39D1C3SgXc+dfm9UExZJLfG26c/nBXj05XZrUSlTdDuYr6+e9pfz00k+BAA
 dTGdY7DsWdcDJ0DvH1ijrwc4YsGWszZLMeJdLWDflmwdskkIqhsdpqu
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The max17048 driver takes the battery status from the power supply
that feeds the gauge, but the gauge node does not name one, so the
status reads Unknown whatever the charger is doing. Point it at the
bq24192 charger with power-supplies.

The driver passes its fwnode to the power supply core, and so finds the
supplier, only since commit d7dc0a8b2467 ("power: supply: max17040:
pass the device fwnode to the power supply core"). Before that commit
the property has no effect.

Tested on a Nexus 5 running a 6.16-based kernel with that commit
applied: with a charger attached the battery status reads Charging, as
the charger's does.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
Changes in v2:
- Cite the driver change by commit id; shorter changelog
- Sent under my real name; v1 went out as EMCP333 (Bjorn)
- Link to v1: https://lore.kernel.org/r/20261122-b4-hammerhead-gauge-supply-v1-1-7ea708ee19a7@enser.io
---
 arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts b/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
index e34d7b864e30..48be1f98358b 100644
--- a/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
+++ b/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
@@ -120,6 +120,7 @@ charger: bq24192@6b {
 	fuelgauge: max17048@36 {
 		compatible = "maxim,max17048";
 		reg = <0x36>;
+		power-supplies = <&charger>;
 
 		maxim,double-soc;
 		maxim,rcomp = /bits/ 8 <0x4d>;

---
base-commit: 909ef7a9a30fa139e69e555e3606680f5cca7726
change-id: 20261122-b4-hammerhead-gauge-supply-6c0cf213ae0f

Best regards,
--  
Erik Peterson <emcp@enser.io>

