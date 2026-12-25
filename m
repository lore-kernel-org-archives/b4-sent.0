From: David Heidelberg <david@ixit.cz>
Subject: [PATCH v2 0/4] power: supply: qcom_smbx: Add DCIN input
Date: Fri, 25 Dec 2026 20:28:52 +0100
Message-Id: <20261225-smbx-dcin-v2-0-fc07f2c9d1ab@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NQQ6CMBAAv0L27Jp2DUY8+Q/CwW4XWROLaZGgh
 L9L8epxksnMDEmiSoJzMUOUUZP2YQXaFcDdNdwE1a8MZOhoiUpMDzehZw0o3BJ7snyqKlj9Z5R
 Wp61VNz9OL3cXHnIgG52moY/vbTba7P3rjhYNMhnHhqk8sL/opMOeP9Asy/IFwrMT8bIAAAA=
X-Change-ID: 20261225-smbx-dcin-ecf2cd21c899
To: Casey Connolly <casey.connolly@linaro.org>, 
 Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 devicetree@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1875; i=david@ixit.cz;
 h=from:subject:message-id; bh=1R8+ycaSXrfrci18ljdMcLIN7Xny3hoHBNZOvouwnRk=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrLsP3HLtdK6+KCvelLUe1UImwaA0jeq8NS3LUP
 CcGEAy7JHSJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCay7D9wAKCRBgAj/E00kg
 ctTKEADSJaVnMJ+FYUlqYfEkUj3pVar0AdZSItPqy+7+sKDxna4JconNa+Fz2lqjFWVCYCszlhD
 c9z/unxLCJZ70E1XhkICYBH61zMQKk792ujaJd61C55VkJDYvla5fsMhnqen9r7lqpJiXpRtTER
 raPqGqxkZ/FiBWsBugl1XdcSWVnbk+mqA/DkTk2t+WyqRPhjvBfaf1eFV2L1DT+wOjswwMnKJ5W
 cVYXIFmJ+fYSRjcIhACni+owZgo4hHfbQhW4/FeKMAruX+2a4xc8hzvXMZgn+pWuqVk3NBM9xlt
 EFjpD2cT6V+kBeM5T+n4orpGMueC60f825yTvKNYH4c51sP7EsBX+1K+6CKgfzO+VYzdEtf1cIf
 PrAPifyhBqjUExipGm9xmr+3drPm4Kg1fWo4hinb/ATwJ5u8OvD1oRlPTNULoianouDJ3C7ZAKf
 DgrDJAqahkJh7cQfSRZeP3czsVXAJtdRvPsXgT/JOdlKhukSAUJB9OM7Y1P8rrArp+nhlwDKZBO
 iP8IvmthzigcBDEkjyPjfO8xAtvRZ4XwqQZM6Ugczctiqpqc2TX7bPeSS5K4Y7NXqiBj5REZHKj
 0v5lAo9K5cpHFOOiTZkwtpxl+bCzU1FoRriYbMU0XkwFL90qnyiWcCi1rt1FC/4rNSHcnc8KezZ
 rGbJLicJJP+LQoQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Teach the Qualcomm SMB2 charger driver about the secondary DCIN input.
Will get useful for Pixel 3 / 3 XL wireless charging, but now mostly
a prerequisite for POWER_SUPPLY_PROP_CHARGE_BEHAVIOUR which is essential.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
Changes in v2:
- Picked up R-b from Krzysztof.
- Factor out smb_init_regs() into a separate preparatory patch so DCIN
  register initialization can be run conditionally.
- Report POWER_SUPPLY_PROP_ONLINE for any valid input (USBIN or DCIN) so
  power_supply_am_i_supplied() and fuel gauges reflect DCIN charging.
- Gate USBIN IIO ADC reads in smb_get_iio_chan() on USB being online to
  avoid RRADC timeouts and dropped uevents during DCIN-only charging.
- Move DCIN hardware init writes into a separate sequence run only when
  dcin-plugin is described in DT, and mask DCIN_AICL_REF_SEL_CFG with
  DCIN_CONT_AICL_THRESHOLD_CFG_MASK.
- Wire up DCIN suspend and input current limit in smb_set_property() for
  POWER_SUPPLY_PROP_STATUS and POWER_SUPPLY_PROP_CURRENT_MAX.
- Link to v1: https://patch.msgid.link/20261225-smbx-dcin-v1-0-c20bc0c253cd@ixit.cz

---
David Heidelberg (4):
      dt-bindings: power: supply: qcom,pmi8998-charger: Add DCIN plugin interrupt
      power: supply: qcom_smbx: Factor out smb_init_regs() helper
      power: supply: qcom_smbx: Configure the DCIN input
      arm64: dts: qcom: pmi8998: Add DCIN plugin interrupt to the charger

 .../power/supply/qcom,pmi8998-charger.yaml         |   3 +-
 arch/arm64/boot/dts/qcom/pmi8998.dtsi              |   6 +-
 drivers/power/supply/qcom_smbx.c                   | 226 ++++++++++++++++++---
 3 files changed, 204 insertions(+), 31 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261225-smbx-dcin-ecf2cd21c899

Best regards,
--  
David Heidelberg <david@ixit.cz>

