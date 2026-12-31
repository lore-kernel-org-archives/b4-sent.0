From: David Heidelberg <david@ixit.cz>
Subject: [PATCH 0/3] arm64: dts: qcom: Fill missing NFC compatibles
Date: Fri, 01 Jan 2027 00:45:49 +0100
Message-Id: <20270101-full-compatible-v1-0-346f70ac4091@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ5AMBBA4avIrDVphRJXEYtqp4zUT1pEIu6uW
 H6L9y4I6AkD1MkFHg8KtMwRIk1AD2rukZGJhoxnJRdcMLs7x/QyrWqjziGrDEpphckLJSFWq0d
 L53ds2t9h70bU27uB+34AdQEWRHMAAAA=
X-Change-ID: 20270101-full-compatible-8de66f1d45a6
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Jami Kettunen <jami.kettunen@somainline.org>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Marijn Suijten <marijn.suijten@somainline.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=685; i=david@ixit.cz;
 h=from:subject:message-id; bh=u0u6HnlOO3MXoy4zmdhlzWDlwmafHpyVwKavYxyya3Q=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrNuk1XTPNaXlT6JxZ5+4dM3OJkvGvTZwhl99VK
 TfpiasLkyuJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCazbpNQAKCRBgAj/E00kg
 cvG2EACzILH5Nzc0URqxGNNl3AUbIuUeS8j9IwV5xSehlsUx5w5jjRWOTlZLII+ar+kETtyfgUB
 DxEVYGAjt6V4mN5f2MgamjOkI6KpJrRK3Vv6aPYaOrp0b6Lw4xbCobreUps5/siEWuYUl2/sT8d
 wDuKnvDb3rmlmcPH1p1qL6WfrNOwLZgHx0LVVoL8j/ziKQmzjq+Cc/oWNMvWgpfgP/ZtnGUh5Mw
 eJdBWKP4c0zpuGCbUjTupxXlKIKk12xYkS9gnUSsSPfFCOok3zY2wndZ0X87KyQYMsJLjRC8CB6
 nRlLqMXAmkOeSbox6Q5ERxWfaevZcsquglM5DTaQYTq7yWBbdCyGx1DDVjhaRdoR0liilGCbaUV
 PojQe0vabk8KiNmi6q+8aTepT9ooHD61fFzoNEovZdWRD9V/CChk4cWVQBUpIQ6mEhdrdTzN3NH
 F9iePXRFsy0nqVU3frlaDbzrrNjVG8YPfnTj21ghtmiAS7NcV2J82+ysMj4igQJNs9ljKkWsYiz
 UvR3Gs5ep5Nu1WNG1L7jFl+vyV3Np3XWQItLuTVBUACiq1KM7SH1mRGiwnUgxQVR/t57bwxIGtr
 QWwD2uPJI4Wb/NjWWqTrao0xE9Uz0AoioMN2Y1KF9SC8w1IYS8Do9VTMcFxheaggxFMJezB1KQ6
 OUn1CNfVOxLygbA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Signed-off-by: David Heidelberg <david@ixit.cz>
---
David Heidelberg (3):
      arm64: dts: qcom: msm8998-oneplus: Complete NFC compatible
      arm64: dts: qcom: sm8250-sony-xperia: NFC uses PN557
      arm64: dts: qcom: sm8150-kumano: Complete NFC compatible

 arch/arm64/boot/dts/qcom/msm8998-oneplus-common.dtsi    | 3 ++-
 arch/arm64/boot/dts/qcom/sm8150-sony-xperia-kumano.dtsi | 3 ++-
 arch/arm64/boot/dts/qcom/sm8250-sony-xperia-edo.dtsi    | 3 ++-
 3 files changed, 6 insertions(+), 3 deletions(-)
---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270101-full-compatible-8de66f1d45a6

Best regards,
--  
David Heidelberg <david@ixit.cz>

