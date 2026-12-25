From: David Heidelberg <david@ixit.cz>
Subject: [PATCH 0/3] power: supply: qcom_smbx: Add DCIN input
Date: Fri, 25 Dec 2026 06:07:07 +0100
Message-Id: <20261225-smbx-dcin-v1-0-c20bc0c253cd@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyNT3eLcpArdlOTMPN3U5DSj5BQjw2QLS0sloPqCotS0zAqwWdGxEH5
 xaVJWanIJyACl2loA4d9jj20AAAA=
X-Change-ID: 20261225-smbx-dcin-ecf2cd21c899
To: Casey Connolly <casey.connolly@linaro.org>, 
 Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 devicetree@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=927; i=david@ixit.cz;
 h=from:subject:message-id; bh=DwLWvcwcGKduH8qH2OoBoEJQ63Nv1L7Xs4+oAyHreWY=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrLfn+SbFLAXmWSOj3ZaNRPGAD/e7bMl21vbHGY
 BtLN/FYKaaJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCay35/gAKCRBgAj/E00kg
 cm79D/9B1gXu8s1waUlWVxIlG/iG39lHBl6WC5advk3gEwl4+uultxDonm78ClJurmsay0LmNnG
 32uqRzcKaULOP7fldqJ/K0McvzlzoXhiWInO0bHj+28mbj5oqt6Ry8xEPAk2sRaXfc9tD4ZiN8k
 U4rEnKeGfZbnPWZjlJqr1jsTBDuprcqIvmAuSFeaDrkDhcueeAS9Qh3iv+3jt2abwowoMcvyoic
 wxQK2ztKIEHNmE8zBB+Im1F8li5a776KXFtjjmScEPrsSDCm1/bGiGHCDEseBH3Utbbxe24jnju
 daKguCLyuWGiyZvNF+iFuRtpiIBmHfurcDUVnhm7zMjxJ5AOmzj1QMw2oTi8shG2YOgMmU2irum
 AsIic6h10gVeMTeCAWfNNxSro+UpTFcjj3AgGHiyYwjgIU/465C5EKaTcHoDxa6W6kDzwwXccra
 vrH5vEHCgdIf63KgeyUG5QPkddvLvg8QEDry6dKaSXNQriBVtGjPvme3Ww2+ZO3/5t81SQKge/p
 Mou4Dd5TMvBOZFDOrDTrX6ZiVmxmHS82MOIBClZhEy/l4en0hDxfeWHaMzX+HrEh7aiU5sbVW+L
 MVhc2/nW0YY3bZG9B0SLH/LA47WlbQHug1RcN94PMMij3Pgdbn577x3q9aHIVCgn+OTXcYFMOVI
 qqIJuGezeKfKzgg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Teach the Qualcomm SMB2 charger driver about the secondary DCIN input.
Will get useful for Pixel 3 / 3 XL wireless charging, but now mostly
prequisite for POWER_SUPPLY_PROP_CHARGE_BEHAVIOUR which is essential.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
David Heidelberg (3):
      dt-bindings: power: supply: qcom,pmi8998-charger: Add DCIN plugin interrupt
      power: supply: qcom_smbx: Configure the DCIN input
      arm64: dts: qcom: pmi8998: Add DCIN plugin interrupt to the charger

 .../power/supply/qcom,pmi8998-charger.yaml         |  3 +-
 arch/arm64/boot/dts/qcom/pmi8998.dtsi              |  6 +-
 drivers/power/supply/qcom_smbx.c                   | 99 ++++++++++++++++++++--
 3 files changed, 97 insertions(+), 11 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261225-smbx-dcin-ecf2cd21c899

Best regards,
--  
David Heidelberg <david@ixit.cz>

